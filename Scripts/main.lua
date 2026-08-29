-- BellanoirBeamAimFix
-- Fixes Bellanoir / Bellanoir Libero (NightLady) WarpBeam skills aiming near-
-- horizontally and missing aerial targets: the Blueprint's aim interpolation
-- (HommingStrength 0.35) converges far too slowly for steep targets.  While
-- the beams are firing, this mod raises HommingStrength so the game's own 3D
-- aiming reaches the locked target almost instantly.
-- Client-side only; pure Lua; no game assets modified.  MIT License.
local TAG = "BellanoirBeamAimFix"
local VERSION = "1.0.0"

-- Bellanoir / Bellanoir Libero (NightLady) WarpBeam 3D aim fix.
-- BP_Action_Unique_NightLady_WarpBeam_Straight_C derives from this class and
-- inherits AjustCharacterRotation, so one hook covers both skills.
--
-- Root cause (disassembly + instrumented live casts):
--   * Adjustbeam() rebuilds every beam each tick from the character's actor
--     rotation: beams pitch with the character.
--   * AjustCharacterRotation() aims with
--     RInterpTo(Current, FindLookAtRotation(...), DeltaTime * HommingStrength,
--     RotateSpeed), HommingStrength defaulting to 0.35.  That convergence is
--     far too slow for steep targets, so the beams stay near-horizontal for
--     most of the cast; the server's (low) pitch replicates to clients, whose
--     beams then render horizontal as well.
-- Fix: while the action is in its firing state (BeamActing=true), raise
-- HommingStrength so the interpolation reaches the Blueprint's own aim within
-- a tick or two.  The Blueprint reads this property nowhere else (verified in
-- the disassembly); the pre-beam horizontal charge phase simply converges
-- faster, which is harmless.
--
-- Deliberately minimal runtime surface: this build performs ONLY reflected
-- bool reads and a DoubleProperty write.  This UE4SS build crashes on
-- non-primitive parameter marshaling (string->FName, table->FRotator) and on
-- some struct property reads, so anything of that kind is banned here.

local ACTION_BASE_CLASS = "/Game/Pal/Blueprint/Action/Waza/NightLady/BP_Action_Unique_NightLady_WarpBeam.BP_Action_Unique_NightLady_WarpBeam_C"
local HOOK_PATH = ACTION_BASE_CLASS .. ":AjustCharacterRotation"

local RETRY_DELAY_MS = 5000
-- 1000: interpolation reaches the aim within a tick or two.  25 was tried and
-- the visible recovery glide after every replication update read as stronger
-- twitching than an instant snap; raise above 1000 only if beams ever lag.
local BOOSTED_HOMMING = 1000.0

local hookRegistering = false
local retryScheduled = false
local hookRegistered = false
local castLogged = false
local boostLogged = false
local lastError = nil

local function log(message)
    print("[" .. TAG .. "] " .. message .. "\n")
end

local function logOnce(key, message)
    if lastError == key then return end
    lastError = key
    log("ERROR: " .. message)
end

local function unwrap(value)
    if value == nil then return nil end
    local ok, result = pcall(function() return value:get() end)
    if ok and result ~= nil then return result end
    return value
end

local function isLiveObject(value)
    if value == nil then return false end
    local obj = unwrap(value)
    if obj == nil then return false end
    local ok, valid = pcall(function() return obj:IsValid() end)
    return ok and valid == true
end

local function readBool(instance, name)
    if not isLiveObject(instance) then return nil end
    local ok, value = pcall(function() return instance[name] end)
    if not ok then return nil end
    value = unwrap(value)
    if type(value) == "boolean" then return value end
    return nil
end

local function readNumber(instance, name)
    if not isLiveObject(instance) then return nil end
    local ok, value = pcall(function() return instance[name] end)
    if not ok then return nil end
    value = unwrap(value)
    if type(value) == "number" then return value end
    return nil
end

local function onPreAjustCharacterRotation(self, deltaTimeParam)
    local instance = unwrap(self)
    if not isLiveObject(instance) then return end

    local beamActing = readBool(instance, "BeamActing")
    if beamActing == nil then
        logOnce("beamacting", "BeamActing could not be read on the WarpBeam action")
        return
    end

    if not beamActing then
        castLogged = false
        return
    end

    local startHomming = readBool(instance, "StartHomming")
    local maintainHorizontal = readBool(instance, "MaintainHorizontal")
    if startHomming == nil or maintainHorizontal == nil then
        logOnce("flags", "StartHomming/MaintainHorizontal could not be read")
        return
    end

    if not castLogged then
        castLogged = true
        log("cast: BeamActing=true StartHomming=" .. tostring(startHomming) ..
            " MaintainHorizontal=" .. tostring(maintainHorizontal))
    end

    local homming = readNumber(instance, "HommingStrength")
    if homming == nil then
        logOnce("homming-read", "HommingStrength could not be read")
        return
    end
    if homming < BOOSTED_HOMMING then
        local ok = pcall(function() instance.HommingStrength = BOOSTED_HOMMING end)
        if ok and not boostLogged then
            boostLogged = true
            log("HommingStrength boost engaged (fast aim convergence)")
        end
    end
end

local function tryRegisterHooks()
    if hookRegistered or hookRegistering then return hookRegistered end
    hookRegistering = true

    local ok, preId, postId = pcall(RegisterHook, HOOK_PATH,
        function(self, deltaTime)
            local success, err = pcall(onPreAjustCharacterRotation, self, deltaTime)
            if not success then
                logOnce("hook-error", "AjustCharacterRotation pre-hook failed: " .. tostring(err))
            end
        end,
        function(self, deltaTime)
        end)
    if ok and (preId ~= nil or postId ~= nil) then
        hookRegistered = true
        log("hook registered: " .. HOOK_PATH)
    else
        logOnce("register", "could not register hook: " .. tostring(ok))
    end

    hookRegistering = false
    return hookRegistered
end

local function scheduleRetry()
    if hookRegistered or retryScheduled then return end
    if type(ExecuteWithDelay) ~= "function" then
        logOnce("retry-api", "ExecuteWithDelay is unavailable; hook retry disabled")
        return
    end
    retryScheduled = true
    local ok, err = pcall(ExecuteWithDelay, RETRY_DELAY_MS, function()
        retryScheduled = false
        if not tryRegisterHooks() then scheduleRetry() end
    end)
    if not ok then
        retryScheduled = false
        logOnce("retry-schedule", "could not schedule hook retry: " .. tostring(err))
    end
end

-- Force-load the Blueprint class at startup so the hook registers within
-- seconds instead of waiting for the boss to stream in.  LoadAsset runs on
-- the game thread.
local preloadScheduled = false

local function tryPreloadAndRegister()
    if hookRegistered then return true end

    local classObj = nil
    if type(FindFirstOf) == "function" then
        pcall(function() classObj = FindFirstOf("BP_Action_Unique_NightLady_WarpBeam_C") end)
    end
    if isLiveObject(classObj) then
        log("action class already loaded")
        return tryRegisterHooks()
    end

    if type(LoadAsset) == "function" then
        local ok, loaded = pcall(LoadAsset, ACTION_BASE_CLASS)
        if ok and loaded ~= nil then
            log("action class preloaded")
            return tryRegisterHooks()
        end
        logOnce("preload", "LoadAsset unavailable or failed: " .. tostring(ok))
    end

    return false
end

local function preloadLoop()
    if hookRegistered or preloadScheduled then return end
    preloadScheduled = true
    local ok, err = pcall(ExecuteWithDelay, 2000, function()
        pcall(ExecuteInGameThread, function()
            preloadScheduled = false
            if hookRegistered then return end
            if not tryPreloadAndRegister() then
                preloadLoop()
                scheduleRetry()
            end
        end)
    end)
    if not ok then
        preloadScheduled = false
        logOnce("preload-loop", "could not schedule preload loop: " .. tostring(err))
    end
end

log("initialized v" .. VERSION)
if type(NotifyOnNewObject) == "function" then
    pcall(NotifyOnNewObject, ACTION_BASE_CLASS, function()
        if not tryRegisterHooks() then scheduleRetry() end
    end)
end
preloadLoop()
scheduleRetry()
