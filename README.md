<div align="center">

# 🔮 Bellanoir Beam Aim Fix

**Fix Bellanoir's Nightmare Ray & Bellanoir Libero's Nightmare Bloom never reaching aerial targets**

**修复贝菈诺娃的噩梦射线与贝菈露洁的噩梦绽放无法命中空中目标的问题**

![Palworld](https://img.shields.io/badge/Palworld-1.0.3_--_1.1-blue)
![UE4SS](https://img.shields.io/badge/UE4SS-Lua_Mod-green)
![Platform](https://img.shields.io/badge/Platform-Steam_only-orange)
![Install](https://img.shields.io/badge/Install-Client_only-success)
[![Steam Workshop](https://img.shields.io/badge/Steam-Workshop-1b2838?logo=steam)](https://steamcommunity.com/sharedfiles/filedetails/?id=3792272632)

A dedicated server / non-host LAN bug — install on the game client, the server needs nothing.
专服与非房主联机环境下的问题 —— 仅需在客户端安装，服务端无需任何改动。

</div>

---

## 📖 Overview | 概述

**English**

Bellanoir's Nightmare Ray and Bellanoir Libero's Nightmare Bloom fire a fan of eight lasers that sweep across the battlefield. On a dedicated server, or when you join a co-op session as a non-host client, the whole fan stays almost horizontal: ground enemies get swept, but locked aerial targets simply fly above the beams untouched. This mod makes the lasers follow the locked target's height, tilting up and down as needed.

**中文**

贝菈诺娃的噩梦射线和贝菈露洁的噩梦绽放会同时射出八道激光，在战场上形成一片扇形扫射。但在专用服务器上（或作为非房主加入他人联机房间时），这八道激光几乎始终保持水平：地面的敌人会被扫中，锁定的空中目标却从光束上方掠过，无法被命中。安装本 mod 后，激光会随锁定目标的高度上下调整，准确命中目标。

### 这个 bug 只在这些情况下出现 | Where the bug happens

| 游戏模式 Game Mode | 有没有 bug？ Affected? | 需要装吗？ Need this mod? |
| --- | --- | --- |
| 专用服务器 Dedicated Server | ❌ 光束是平的 horizontal beams | ✅ 客户端装 client |
| 联机当非房主客户端 Co-op as non-host client | ❌ 光束是平的 horizontal beams | ✅ 客户端装 client |
| 单人游戏 Single Player | ✅ 没有问题 unaffected | ❌ 不需要 no |
| 联机房主 Co-op as host | ✅ 没有问题 unaffected | ❌ 不需要 no |

---

## 🔍 Root Cause | 问题根源

**English**

The game rebuilds all eight lasers every frame using the caster's own facing direction (`ActorRotation`), and turns the caster toward the locked target with a smoothing rotation whose speed multiplier (`HommingStrength`) defaults to **0.35**.

On the game's authority side (single player, co-op host, and the dedicated server itself), nothing resets the caster's pitch, so **0.35** accumulates smoothly and aims up at aerial targets without issue. On a non-host client (`SimulatedProxy`), however, Unreal's character movement smoothing and movement replication continuously pull the client-side `Pitch` back toward **0°** (horizontal), overpowering the slow **0.35** interpolation and pinning the client's beams to roughly **0°–2°** (nearly horizontal).

**中文**

游戏每一帧都会按施放者自身的朝向（`ActorRotation`）重新计算这八道激光的方向，而身体转向锁定目标采用的是平滑旋转，转速乘数 `HommingStrength` 默认值为 **0.35**。

在权威端（单人游戏、联机房主，以及专用服务器本身），角色俯仰角不会被外力清零，因此 **0.35** 可以逐帧平滑累加并正常抬头对准空中目标；但在非房主客户端（`SimulatedProxy`）上，虚幻引擎的角色移动网络平滑与位移同步会持续把客户端本地的 `Pitch` 拉回 **0°**（水平面），完全压过缓慢的 **0.35** 插值，导致客户端上的激光被按死在 **0°–2°**（几乎水平）。

```text
RInterpTo(当前, FindLookAtRotation(...), DeltaTime * HommingStrength, RotateSpeed)
```

---

## 🛠️ How the fix works | 修复原理

**English**

During the skill's 3D aiming phase (`StartHomming == true` & `MaintainHorizontal == false`, or while `BeamActing == true`), the mod raises `HommingStrength` (a Blueprint property the skill only reads in its two aiming branches — verified by disassembling the skill's bytecode) so the game's own 3D aiming reaches the locked target within a single frame, overriding the client-side pitch flattening. That is all it does.

Nothing else is changed. The aiming logic, target prediction and the raid boss aim offset are the game's own code. The game resets the value on the next cast, so nothing carries over. The mod only reads a few on/off flags and writes one number per frame, keeping its footprint as small as possible.

**中文**

在技能进入 3D 瞄准阶段后（`StartHomming == true` 且 `MaintainHorizontal == false`，以及发射期间 `BeamActing == true`），本 mod 会临时调高上述 `HommingStrength` 值（该属性仅在技能的两处瞄准分支中被读取——已通过反汇编技能字节码验证），使游戏自带的 3D 瞄准在单帧内对准锁定目标，压过客户端网络同步对俯仰角的拉平。仅此而已。

其余一切保持不变：瞄准逻辑、目标预测以及 raid boss 的瞄准偏移均为游戏自身的代码；该参数会在下次施放时由游戏自动重置，不会残留。本 mod 每帧仅读取几个开关并写入一个数值，尽可能降低运行开销。

---

## 📦 Installation | 安装

> **CLIENT ONLY — install on the game client, NOT on the server**
>
> **只需客户端安装 —— 服务端不需要装任何 Mod，也不需要装 UE4SS**

### Requirements | 需求

- Palworld on Steam（Steam 版帕鲁），built on 1.0.3 and verified through 1.1（基于 1.0.3 构建，已实测兼容至 1.1）
- [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) installed on the **game client**（装在**游戏客户端**）

### Manual install | 手动安装

1. Install UE4SS into the game client first（先在游戏客户端安装 UE4SS）。You end up with a folder like（安装完成后会得到类似以下目录）:

   ```text
   ...\Pal\Binaries\Win64\ue4ss\
   ```

2. Copy the whole `BellanoirBeamAimFix` folder into（将整个 `BellanoirBeamAimFix` 文件夹复制到）the client's（客户端的）`...\Pal\Binaries\Win64\ue4ss\Mods\` — keep the `enabled.txt` inside（保留其中的 `enabled.txt`；如果直接从 GitHub 下载 ZIP，请将解压后的文件夹重命名为 `BellanoirBeamAimFix`）:

   ```text
   ...\Pal\Binaries\Win64\ue4ss\Mods\
   └── BellanoirBeamAimFix\
       ├── enabled.txt
       └── Scripts\
           └── main.lua
   ```

3. Start the game（启动游戏）。

### Steam Workshop | 创意工坊

Subscribe on [Steam Workshop (ID: 3792272632)](https://steamcommunity.com/sharedfiles/filedetails/?id=3792272632) — it declares the workshop UE4SS (`UE4SSExperimentalPW`) as a dependency and the mod manager sets everything up. You can also install the package with the official [Palworld Mod Uploader](https://github.com/pocketpairjp/PalworldModUploader).

前往 [Steam 创意工坊（ID: 3792272632）](https://steamcommunity.com/sharedfiles/filedetails/?id=3792272632) 直接订阅即可。本 mod 声明了工坊版 UE4SS（`UE4SSExperimentalPW`）依赖，Mod 管理器会自动完成配置。也可以使用官方的 [Palworld Mod Uploader](https://github.com/pocketpairjp/PalworldModUploader) 安装。

### About the server | 关于服务器

Server owners install nothing. The mod runs entirely inside each player's game client, works against a completely vanilla server, and does not interfere with other players in the session.

服主无需安装任何内容，服务器保持原样即可。mod 完全运行在每位玩家自己的客户端内，对纯净服务器同样有效，也不会影响同服其他未安装 mod 的玩家正常联机。

---

## ⚙️ Configuration | 配置

`BOOSTED_HOMMING` at the top of `Scripts/main.lua` (default `1000`) controls how hard the aim converges while firing（`Scripts\main.lua` 顶部的 `BOOSTED_HOMMING`，默认 `1000`，控制发射期间瞄准收敛的力度）.

- Beams lag behind fast vertical movers → raise it（若光束跟不上快速垂直移动的目标，请调大该值）
- Note on lowering it: on dedicated servers, client-side movement smoothing and network updates continuously pull pitch back toward horizontal; setting this too low (e.g. `15`–`25`) causes severe sawtooth jitter instead of smoothing it out（注意：在专用服务器上，客户端移动平滑与网络同步会持续将俯仰角拉回水平，将该值调得过低（例如 `15`–`25`）反而会导致更严重的锯齿状抽搐）
- Known limitation: for targets nearly straight overhead (~88°–90°), instant convergence near the vertical pole can cause slight visual jitter, which does not affect aiming（已知现象：当目标几乎位于正头顶 88°–90° 极限仰角时，由于接近垂直奇异点，光束可能出现轻微视觉抽搐，不影响正常瞄准）
- Edit the file and restart the game — note that Steam Workshop updates will overwrite `Scripts/main.lua`（修改后保存并重启游戏生效；注意 Steam 创意工坊更新会覆盖 `Scripts/main.lua`）

---

## ✅ Compatibility | 兼容性

- **Platform | 平台**: Steam version only, the only platform actually tested（仅支持 Steam 版，也是唯一经过实际测试的平台）. Game Pass / Microsoft Store version untested（Game Pass / 微软商店版未测试）.
- **Game version | 游戏版本**: built on **1.0.3** and verified through **1.1**（基于 **1.0.3** 构建，已实测兼容至 **1.1**）. The mod hooks the skill blueprint by name, so small patches should keep working; if a future update renames it, the mod logs one error line and stays idle instead of crashing（本 mod 通过技能蓝图名称挂钩，小幅更新通常不受影响；若官方在后续更新中重命名技能，mod 只会在日志中输出一行错误并保持空闲，不会导致游戏崩溃）.
- **Saves | 存档**: the mod never touches save data, only one runtime value on a temporary in-game object（不接触任何存档数据，仅修改运行时一个临时对象上的数值）.

---

## ⚠️ Disclaimer | 免责声明

**English**

- This mod is provided **as is**, with no warranty of any kind. The author is **not responsible** for crashes, corrupted saves, conflicts with other mods, or any other problems. **Back up your save data** (`...\Pal\Saved\SaveGames\`) before installing any mod.
- This is a fan-made, unofficial modification. It contains **no game assets** (Lua code only). **Palworld** and all related names and assets belong to **Pocketpair**. The author is not affiliated with Pocketpair in any way. If anything here infringes your rights, contact me and I will remove it.

**中文**

- 本 mod 按「现状」提供，不作任何担保。因使用本 mod 造成的任何后果（包括但不限于游戏崩溃、存档损坏、与其他 mod 的冲突），均由使用者自行承担，作者概不负责。安装任何 mod 前，请先备份存档（`...\Pal\Saved\SaveGames\`）。
- 本 mod 为玩家自制的非官方修改，**不包含任何游戏原始资源**（仅 Lua 代码）。帕鲁（Palworld）及所有相关名称、商标与素材的版权均归 **Pocketpair** 所有，作者与官方无任何关联。如内容涉及侵权，请联系我，我将立即移除。

---

## 🙏 Special Thanks | 特别鸣谢

- Thanks to **Zhipu AI (Z.ai)'s GLM-5.3-Flash** for assisting with the development of this mod（感谢智谱（Z.ai）的 **GLM-5.3-Flash** 在开发过程中提供的协助）.
- Thanks to the [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) team（感谢 UE4SS 团队）.

---

## 📜 License | 许可证

[MIT](./LICENSE) — free to use, modify and redistribute, just keep the credit.

采用 MIT 协议，可自由使用、修改与分发，仅需保留署名。
