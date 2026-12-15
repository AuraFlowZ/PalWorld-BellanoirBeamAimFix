-- BellanoirBeamAimFix
-- Fixes Bellanoir / Bellanoir Libero (NightLady) WarpBeam skills staying near-
-- horizontal on non-host / dedicated-server clients: client-side movement
-- smoothing & replication flatten Pitch toward 0 deg faster than vanilla
-- HommingStrength (0.35) can accumulate.  During the 3D aiming phase, this mod
-- raises HommingStrength so the game's own 3D aiming overrides the flattening.
-- Client-side only; pure Lua; no game assets modified.  MIT License.
local TAG = "BellanoirBeamAimFix"
local VERSION = "1.0.1"

-- Bellanoir / Bellanoir Libero (NightLady) WarpBeam 3D aim fix.
-- BP_Action_Unique_NightLady_WarpBeam_Straight_C derives from this class and
-- inherits AjustCharacterRotation, so one hook covers both skills.
--
-- Root cause (disassembly + dual-side live instrumentation on 1.0.3):
--   * Adjustbeam() rebuilds every beam each tick from the character's actor
--     rotation: beams pitch with the character.
--   * AjustCharacterRotation() aims with
--     RInterpTo(Current, FindLookAtRotation(...), DeltaTime * HommingStrength,
--     RotateSpeed), HommingStrength defaulting to 0.35 (RotateSpeed = 3.0).
--   * On Authority (single player, co-op host, and dedicated server itself),
--     0.35 accumulates smoothly and reaches steep targets (~42-76 deg) fine.
--   * On non-host SimulatedProxy clients, Unreal's character movement network
--     smoothing & movement replication continuously pull ActorRotation.Pitch
--     back toward 0 deg (every tick via smoothing and every ~50-100 ms on
--     network updates), overpowering vanilla 0.35 and pinning client Pitch to
--     ~0-1.8 deg (near-horizontal beams).
-- Fix: during the 3D aiming phase (StartHomming=true & MaintainHorizontal=false,
-- or BeamActing=true), raise HommingStrength to 1000.0 so DeltaTime *
-- HommingStrength * RotateSpeed >= 1.0 on every tick and the Blueprint's own
-- 3D aim immediately overrides the client-side pitch flattening.  The Blueprint
-- reads HommingStrength nowhere else (verified in disassembly).
--
-- Deliberately minimal runtime surface: this build performs ONLY reflected
-- bool reads and a DoubleProperty write.  This UE4SS build crashes on
-- non-primitive parameter marshaling (string->FName, table->FRotator) and on
-- some struct property reads, so anything of that kind is banned here.

local ACTION_BASE_CLASS = "/Game/Pal/Blueprint/Action/Waza/NightLady/BP_Action_Unique_NightLady_WarpBeam.BP_Action_Unique_NightLady_WarpBeam_C"
local HOOK_PATH = ACTION_BASE_CLASS .. ":AjustCharacterRotation"

local RETRY_DELAY_MS = 2000
local MAX_PRELOAD_ATTEMPTS = 15
-- 1000: interpolation reaches the aim within a tick or two.  25 was tried and
-- the visible recovery glide after every replication update read as stronger
-- twitching than an instant snap; raise above 1000 only if beams ever lag.
local BOOSTED_HOMMING = 1000.0

local hookRegistering = false
local preloadScheduled = false
local hookRegistered = false
local preloadAttempts = 0
local boostLogged = false
local loggedErrors = {}

local function log(message)
    print("[" .. TAG .. "] " .. message .. "\n")
end

local function logOnce(key, message)
    if loggedErrors[key] then return end
    loggedErrors[key] = true
    log("ERROR: " .. message)
end

local function getProperty(obj, name)
    return obj[name]
end

local function setProperty(obj, name, value)
    obj[name] = value
end

local function callGet(value)
    return value:get()
end

local function callIsValid(obj)
    return obj:IsValid()
end

local function unwrap(value)
    if value == nil then return nil end
    local ok, result = pcall(callGet, value)
    if ok and result ~= nil then return result end
    return value
end

local function isLiveObject(value)
    if value == nil then return false end
    local obj = unwrap(value)
    if obj == nil then return false end
    local ok, valid = pcall(callIsValid, obj)
    return ok and valid == true
end

local function readBoolRaw(instance, name)
    local ok, value = pcall(getProperty, instance, name)
    if not ok then return nil end
    value = unwrap(value)
    if type(value) == "boolean" then return value end
    return nil
end

local function readNumberRaw(instance, name)
    local ok, value = pcall(getProperty, instance, name)
    if not ok then return nil end
    value = unwrap(value)
    if type(value) == "number" then return value end
    return nil
end

local function onPreAjustCharacterRotation(self, _deltaTimeParam)
    local instance = unwrap(self)
    if not isLiveObject(instance) then return end

    local beamActing = readBoolRaw(instance, "BeamActing")
    if beamActing == nil then
        logOnce("beamacting", "BeamActing could not be read on the WarpBeam action")
        return
    end

    local shouldBoost = beamActing
    if not shouldBoost then
        local startHomming = readBoolRaw(instance, "StartHomming")
        local maintainHorizontal = readBoolRaw(instance, "MaintainHorizontal")
        shouldBoost = (startHomming == true and maintainHorizontal == false)
    end
    if not shouldBoost then return end

    local homming = readNumberRaw(instance, "HommingStrength")
    if homming == nil then
        logOnce("homming-read", "HommingStrength could not be read")
        return
    end

    if homming < BOOSTED_HOMMING then
        local ok, err = pcall(setProperty, instance, "HommingStrength", BOOSTED_HOMMING)
        if not ok then
            logOnce("homming-write", "HommingStrength could not be written: " .. tostring(err))
            return
        end
        if not boostLogged then
            boostLogged = true
            local startHomming = readBoolRaw(instance, "StartHomming")
            local maintainHorizontal = readBoolRaw(instance, "MaintainHorizontal")
            log("HommingStrength boost engaged (" .. tostring(homming) .. " -> " ..
                tostring(BOOSTED_HOMMING) .. ", BeamActing=" .. tostring(beamActing) ..
                ", StartHomming=" .. tostring(startHomming) ..
                ", MaintainHorizontal=" .. tostring(maintainHorizontal) .. ")")
        end
    end
end

local function onHookPreAjustCharacterRotation(self, deltaTime)
    local ok, err = pcall(onPreAjustCharacterRotation, self, deltaTime)
    if not ok then
        logOnce("hook-error", "AjustCharacterRotation pre-hook failed: " .. tostring(err))
    end
end

local function tryRegisterHooks()
    if hookRegistered or hookRegistering then return hookRegistered end
    if type(RegisterHook) ~= "function" then
        logOnce("register-api", "RegisterHook is unavailable")
        return false
    end
    hookRegistering = true

    local ok, preId, postId = pcall(RegisterHook, HOOK_PATH, onHookPreAjustCharacterRotation)
    if ok and (preId ~= nil or postId ~= nil) then
        hookRegistered = true
        log("hook registered: " .. HOOK_PATH)
    else
        local reason = (not ok) and tostring(preId) or "RegisterHook returned nil"
        logOnce("register", "could not register hook: " .. reason)
    end

    hookRegistering = false
    return hookRegistered
end

local function findActionClass()
    if type(StaticFindObject) == "function" then
        local ok, obj = pcall(StaticFindObject, ACTION_BASE_CLASS)
        if ok and isLiveObject(obj) then return obj end
    end
    if type(FindFirstOf) == "function" then
        local ok, obj = pcall(FindFirstOf, "BP_Action_Unique_NightLady_WarpBeam_C")
        if ok and isLiveObject(obj) then return obj end
    end
    return nil
end

-- Force-load the Blueprint class at startup so the hook registers within
-- seconds instead of waiting for the boss to stream in.  LoadAsset runs on
-- the game thread.
local function tryPreloadAndRegister()
    if hookRegistered then return true end

    if findActionClass() ~= nil then
        if tryRegisterHooks() then
            log("action class already loaded")
            return true
        end
        return false
    end

    if type(LoadAsset) == "function" then
        local ok, loaded = pcall(LoadAsset, ACTION_BASE_CLASS)
        if ok then
            if isLiveObject(loaded) or findActionClass() ~= nil then
                if tryRegisterHooks() then
                    log("action class preloaded")
                    return true
                end
                return false
            end
            if tryRegisterHooks() then
                log("action class preloaded")
                return true
            end
            logOnce("preload", "LoadAsset returned no live class for " .. ACTION_BASE_CLASS)
        else
            logOnce("preload", "LoadAsset failed: " .. tostring(loaded))
        end
    else
        logOnce("preload-api", "LoadAsset is unavailable; waiting for NotifyOnNewObject")
    end

    return false
end

local function runOnGameThread(fn)
    if type(ExecuteInGameThread) == "function" then
        local ok, err = pcall(ExecuteInGameThread, fn)
        if not ok then
            logOnce("game-thread", "ExecuteInGameThread failed: " .. tostring(err))
        end
        return ok
    end
    local ok, err = pcall(fn)
    if not ok then
        logOnce("game-thread-fallback", "direct preload execution failed: " .. tostring(err))
    end
    return ok
end

local function preloadLoop()
    if hookRegistered or preloadScheduled then return end
    if preloadAttempts >= MAX_PRELOAD_ATTEMPTS then
        logOnce("preload-limit", "preload retries exhausted; staying idle until NotifyOnNewObject fires")
        return
    end
    if type(ExecuteWithDelay) ~= "function" then
        logOnce("retry-api", "ExecuteWithDelay is unavailable; preload retry disabled")
        return
    end

    preloadScheduled = true
    preloadAttempts = preloadAttempts + 1
    local ok, err = pcall(ExecuteWithDelay, RETRY_DELAY_MS, function()
        preloadScheduled = false
        if hookRegistered then return end
        runOnGameThread(function()
            if hookRegistered then return end
            if not tryPreloadAndRegister() then
                preloadLoop()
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
    local ok, err = pcall(NotifyOnNewObject, ACTION_BASE_CLASS, function()
        if not hookRegistered then
            tryRegisterHooks()
        end
    end)
    if not ok then
        logOnce("notify-api", "NotifyOnNewObject failed: " .. tostring(err))
    end
end
preloadLoop()
