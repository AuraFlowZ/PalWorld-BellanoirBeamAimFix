<div align="center">

# 🔮 Bellanoir Beam Aim Fix

**Fix Bellanoir's Nightmare Ray & Bellanoir Libero's Nightmare Bloom never reaching aerial targets**

**修复贝拉诺娃的噩梦射线与贝菈露洁的噩梦绽放无法命中空中目标的问题**

![Palworld](https://img.shields.io/badge/Palworld-1.0.3-blue)
![UE4SS](https://img.shields.io/badge/UE4SS-Lua_Mod-green)
![Platform](https://img.shields.io/badge/Platform-Steam_only-orange)
![Install](https://img.shields.io/badge/Install-Client_only-success)

A dedicated server / non-host LAN bug — install on the game client, the server needs nothing.
专服与非房主联机环境下的问题 —— 仅需在客户端安装，服务端无需任何改动。

</div>

---

## 📖 Overview | 概述

**English**

Bellanoir's Nightmare Ray and Bellanoir Libero's Nightmare Bloom fire a fan of eight lasers that sweep across the battlefield. On a dedicated server, or when you join a co-op session as a non-host client, the whole fan stays almost horizontal: ground enemies get swept, but locked aerial targets simply fly above the beams untouched. This mod makes the lasers follow the locked target's height, tilting up and down as needed.

**中文**

贝拉诺娃的噩梦射线和贝菈露洁的噩梦绽放会同时射出八道激光，在战场上形成一片扇形扫射。但在专用服务器上（或作为非房主加入他人联机房间时），这八道激光几乎始终保持水平：地面的敌人会被扫中，锁定的空中目标却从光束上方掠过，无法被命中。安装本 mod 后，激光会随锁定目标的高度上下调整，准确命中目标。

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

The game rebuilds all eight lasers every frame using the caster's own facing direction, and turns the caster toward the locked target with a smoothing rotation whose speed multiplier (`HommingStrength`) defaults to **0.35**, meaning the body only turns a few percent per frame. A target sitting 40 to 90 degrees above you needs more turning than the cast time allows, so the lasers stay pinned near the horizon while the lock-on itself works perfectly.

In single player or as the co-op host, this smoothing runs on your own machine at full speed and lands in time, which is why those modes are unaffected. On a dedicated server, and for non-host clients whose aiming state comes from the server, the slow crawl is what you actually get.

**中文**

游戏每一帧都会按施放者自身的朝向重新计算这八道激光的方向，而身体转向锁定目标采用的是平滑旋转，每帧仅转动很小幅度，转速由 `HommingStrength` 参数控制，默认值为 **0.35**。当目标位于上方 40–90 度范围内时，该转速不足以在技能持续时间内完成转向，激光因此始终贴着地平线扫射。锁定功能本身完全正常，问题仅在于身体未能及时转过去。

在单人游戏或联机房主模式下，转身动作在本机以全速运算，能够及时完成，因此不会出现此问题；而在专用服务器上以及作为非房主客户端时，角色的姿态来自服务器端的模拟，缓慢的转身过程会如实呈现，问题便随之暴露。

```text
RInterpTo(当前, FindLookAtRotation(...), DeltaTime * HommingStrength, RotateSpeed)
```

---

## 🛠️ How the fix works | 修复原理

**English**

While the lasers are firing (`BeamActing == true`), the mod raises `HommingStrength` (a Blueprint property the skill only reads in its two aiming branches — verified by disassembling the skill's bytecode) so the game's own 3D aiming reaches the locked target within a frame or two. That is all it does.

Nothing else is changed. The aiming logic, target prediction and the raid boss aim offset are the game's own code. The horizontal charge-up before the beams simply turns faster too. The game resets the value on the next cast, so nothing carries over. The mod only reads a few on/off flags and writes one number per frame, keeping its footprint as small as possible.

**中文**

激光发射期间（`BeamActing == true`），本 mod 会临时调高上述 `HommingStrength` 值（该属性仅在技能的两处瞄准分支中被读取——已通过反汇编技能字节码验证），使游戏自带的 3D 瞄准在一两帧内对准锁定目标。仅此而已。

其余一切保持不变：瞄准逻辑、目标预测以及 raid boss 的瞄准偏移均为游戏自身的代码；发射前的水平蓄力阶段只是转向也随之加快；该参数会在下次施放时由游戏自动重置，不会残留。本 mod 每帧仅读取几个开关并写入一个数值，尽可能降低运行开销。

---

## 📦 Installation | 安装

> **CLIENT ONLY — install on the game client, NOT on the server**
>
> **只需客户端安装 —— 服务端不需要装任何 Mod，也不需要装 UE4SS**

### Requirements | 需求

- Palworld on Steam（Steam 版帕鲁），built and tested on 1.0.3
- [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) installed on the **game client**（装在**游戏客户端**）

### Manual install | 手动安装

1. Install UE4SS into the game client first（先在游戏客户端安装 UE4SS）。You end up with a folder like（安装完成后会得到类似以下目录）:

   ```text
   ...\Pal\Binaries\Win64\ue4ss\
   ```

2. Copy the whole `BellanoirBeamAimFix` folder into（将整个 `BellanoirBeamAimFix` 文件夹复制到）the client's（客户端的）`...\Pal\Binaries\Win64\ue4ss\Mods\` — keep the `enabled.txt` inside（保留其中的 `enabled.txt`）:

   ```text
   ...\Pal\Binaries\Win64\ue4ss\Mods\
   └── BellanoirBeamAimFix\
       ├── enabled.txt
       └── Scripts\
           └── main.lua
   ```

3. Start the game（启动游戏）。

### Steam Workshop | 创意工坊

Subscribe to the mod — it declares the workshop UE4SS (`UE4SSExperimentalPW`) as a dependency and the mod manager sets everything up. You can also install the package with the official [Palworld Mod Uploader](https://github.com/pocketpairjp/PalworldModUploader).

直接订阅即可。本 mod 声明了工坊版 UE4SS（`UE4SSExperimentalPW`）依赖，Mod 管理器会自动完成配置。也可以使用官方的 [Palworld Mod Uploader](https://github.com/pocketpairjp/PalworldModUploader) 安装。

### About the server | 关于服务器

Server owners install nothing. The mod runs entirely inside each player's game client and works against a completely vanilla server. Players without the mod keep seeing the horizontal beams; it does not bother anyone.

服主无需安装任何内容，服务器保持原样即可。mod 完全运行在每位玩家自己的客户端内，对纯净服务器同样有效；未安装 mod 的玩家看到的仍是水平的激光，互不影响。

---

## ⚙️ Configuration | 配置

`BOOSTED_HOMMING` at the top of `Scripts/main.lua` (default `1000`) controls how hard the aim converges while firing（`Scripts\main.lua` 顶部的 `BOOSTED_HOMMING`，默认 `1000`，控制发射期间瞄准收敛的力度）.

- Beams lag behind fast vertical movers → raise it（若光束跟不上快速垂直移动的目标，请调大该值）
- Slight beam jitter → lower it toward `8`–`12`（若出现轻微光束抖动，可调低至 8–12 左右）
- Edit the file and restart the game（修改后保存文件并重启游戏即可生效）

---

## ✅ Compatibility | 兼容性

- **Platform | 平台**: Steam version only, the only platform actually tested（仅支持 Steam 版，也是唯一经过实际测试的平台）. Game Pass / Microsoft Store version untested（Game Pass / 微软商店版未测试）.
- **Game version | 游戏版本**: built and tested on **1.0.3**（基于 **1.0.3** 构建与测试）. The mod hooks the skill blueprint by name, so small patches should keep working; if a future update renames it, the mod logs one error line and stays idle instead of crashing（本 mod 通过技能蓝图名称挂钩，小幅更新通常不受影响；若官方在后续更新中重命名技能，mod 只会在日志中输出一行错误并保持空闲，不会导致游戏崩溃）.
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
