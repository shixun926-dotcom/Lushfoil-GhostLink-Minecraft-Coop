# 📸 Lushfoil GhostLink v1.9.0「文和启动器版」发布说明

> 相对已发布的 v1.1.5，这是一次大版本更新：全新浅色文和猫咪主题启动面板、9 格物品栏与相机系统重构、疾跑碎屑粒子、完整动作与视角系统、跨地图队友显示与一键传送。联机体验全面升级。

[![Release](https://img.shields.io/badge/Release-v1.9.0-brightgreen.svg)](https://github.com/shixun926-dotcom/Lushfoil-GhostLink-Minecraft-Coop/releases/tag/v1.9.0)
[![Game](https://img.shields.io/badge/Game-Lushfoil%20Photography%20Sim-blue.svg)](#)
[![Engine](https://img.shields.io/badge/Unreal%20Engine-5.6%20%2B%20UE4SS-orange.svg)](#)
[![Network](https://img.shields.io/badge/Network-LAN%20UDP%20%7C%20Radmin%20%7C%20ZeroTier-purple.svg)](#)
[![License](https://img.shields.io/badge/License-MIT-lightgrey.svg)](LICENSE)

---

## 🖥️ 全新启动面板

![GhostLink v1.9.0 猫咪启动器面板](https://raw.githubusercontent.com/shixun926-dotcom/Lushfoil-GhostLink-Minecraft-Coop/main/docs/launcher-panel-v1.9.0.png)

面板按三大功能区重新排布，所有状态集中在一屏内完成：

| 区域 | 内容 |
| :--- | :--- |
| **顶部栏** | 猫咪头像与 `GhostLink · Lushfoil 摄影联机` 品牌标识；「打开相册」；「▶ 启动游戏」 |
| **我的角色** | 昵称输入与「保存」；实时皮肤预览；4 款人物模型标签页（Steve / Alex / 摄影师 / 探险家）；「导入皮肤」「恢复默认」；皮肤自动加载提示；「显示物品栏与角色」开关 |
| **联机大厅** | 本机 IP（多网卡并列展示）；房间名与「创建房间」；附近房间列表与「刷新」「加入房间」；房主 IP「输入地址」「粘贴」「搜索 IP」 |
| **房间队友** | 队友列表；「跨地图显示队友」开关；「传送到队友」 |
| **底部状态栏** | 联机状态与游戏运行状态实时提示 |

---

## ✨ 本次更新亮点（相对 v1.1.5）

| 项目 | v1.1.5 | v1.9.0 |
| :--- | :--- | :--- |
| **启动面板** | 深色传统联机控制台 | 全新浅色猫咪主题面板，分区清晰、状态一屏可见 |
| **疾跑碎屑粒子** | 无 | 地面疾跑脚后扬起碎屑；站立 / 蹲下 / 腾空不产生；举起相机自动隐藏；联机双方同版可见自己与队友的碎屑 |
| **物品栏** | 进入地图即显示 | 游戏加载与启动菜单期间自动隐藏，进入地图后首次走动或转动视角才显示；保留滚轮与数字键切换 |
| **相机** | 左键拍照 | 右键单击进入取景（不必按住）、滚轮变焦、左键使用原版快门，Esc 或换物品收起；V 手动举起、B 横竖构图 |
| **动作** | 蹲起、疾跑摆臂、持相机 | 新增非相机槽位左键挥手（按住连续挥动），第一人称显示右臂，F7 / F8 查看完整模型 |
| **提示信息** | 蹲下 / 疾跑固定提示常驻 | 移除固定动作提示，保留滚轮、数字键、相机与视角提示 |
| **队友显示** | 同地图显示 | 新增「跨地图显示队友」开关 |
| **相册** | 无面板入口 | 面板内「打开相册」直接查看照片 |
| **按键配置** | 硬编码 | 独立 `Controls.lua`，可自定义 Jump / Crouch / Sprint / Camera / Portrait |

---

## ✨ 完整功能一览

| 特性 | 说明 |
| :--- | :--- |
| 🧱 **我的世界 3D 人物 + 自定义皮肤导入** | 内置 **Steve（经典宽臂）/ Alex（纤细窄臂）/ 摄影师 Steve / 探险家 Alex** 4 款 1:1 比例方块模型，完整 6 面头 + 帽子层；支持导入任意标准 Minecraft 皮肤 `.png`（`64×64` / `64×32`），自动持久化保存，实时同步皮肤哈希给全房间队友 |
| 🎒 **9 格底部物品栏** | 经典像素风 9 格物品栏，透明穿透、不抢焦点；滚轮与数字键 `1`–`9` 切换；加载与菜单期间自动隐藏，进入地图首次移动才显示 |
| 📷 **相机与拍照** | 第 1 格像素相机；右键单击取景、滚轮变焦、左键原版快门拍照，照片保存至 `图片\Lushfoil_GhostLink_Photos\`；Esc 退出取景；V / B 举起与横竖构图 |
| 👋 **挥手与动作同步** | 非相机槽位左键挥手、按住连续挥动；队友端同步可见蹲起、疾跑摆臂与挥手动作；动作仅用于展示，不改动场景物体 |
| 🏃 **MC 同款移动 + 疾跑碎屑** | `WASD` 移动、空格跳跃（落地可再跳）、`Left Shift` 蹲下、`Left Ctrl` 疾跑；地面疾跑扬起碎屑，站立 / 蹲下 / 腾空不产生，举相机时隐藏 |
| 👀 **多视角与自身模型** | `F5` 循环、`F6` 第一人称、`F7` 背后跟随、`F8` 正面视角；第一人称隐藏自身模型但保留完整方块头地面阴影（`bCastHiddenShadow`） |
| 📡 **纯局域网 UDP 联机** | 自研低延迟 GhostLink UDP 协议，绕开 Steam 与游戏原生联机；自动发现房间，支持 Radmin LAN / ZeroTier 直连 IP、粘贴 IP 搜索、跨地图队友显示与一键传送 |
| 🖼️ **面板内相册** | 启动面板「打开相册」直接查看游戏内拍摄的照片 |
| ⌨️ **可自定义按键** | `Controls.lua` 集中配置 Jump / Crouch / Sprint / Camera / Portrait，改完重启游戏生效 |

---

## 🚀 快速上手

### 1. 下载并覆盖安装

> [![⬇️ 下载 v1.9.0 完整分发包](https://img.shields.io/badge/%E4%B8%8B%E8%BD%BD-v1.9.0%20%E5%AE%8C%E6%95%B4%E5%88%86%E5%8F%91%E5%8C%85-brightgreen?style=for-the-badge)](https://github.com/shixun926-dotcom/Lushfoil-GhostLink-Minecraft-Coop/releases/download/v1.9.0/Lushfoil-GhostLink-WenHe-v1.9.0-Full.zip)

下载 **v1.9.0** 完整分发包 [`Lushfoil-GhostLink-WenHe-v1.9.0-Full.zip`](https://github.com/shixun926-dotcom/Lushfoil-GhostLink-Minecraft-Coop/releases/download/v1.9.0/Lushfoil-GhostLink-WenHe-v1.9.0-Full.zip)（内置 UE4SS 与独立单文件启动器，**无需安装 .NET**）。也可在 [Releases 页面](https://github.com/shixun926-dotcom/Lushfoil-GhostLink-Minecraft-Coop/releases) 查看全部版本。

- 本包**不含游戏本体**，每位玩家需自行安装游戏，目录内应有 `LushfoilSim\Binaries\Win64\LushfoilSim-Win64-Shipping.exe`。
- 退出游戏与旧启动器，将压缩包内全部文件和文件夹**直接复制到游戏根目录**（与 `LushfoilSim` 文件夹同级），提示重复时选择**替换目标中的文件**。不要再多套一层 `LushfoilSim`。
- 若已安装 UE4SS 或其他模组，请先备份原启动器、`dwmapi.dll` 与 `ue4ss` 文件夹；可只合并 `Mods` 下的 `GhostLinkLushfoil` 与 `shared`，保留自己的 `mods.txt`，并确保 `GhostLinkLushfoil : 1` 已启用。更新时请保留自己修改过的 `Controls.lua`。

### 2. 配置角色 & 创建/加入房间

1. 双击游戏根目录的**猫咪图标** `GhostLinkLushfoil.exe` 打开启动面板，填写昵称并点「保存」。
2. 在「我的角色」选择 4 款模型之一，或点「导入皮肤」导入 `64×64` / `64×32` 的 PNG 皮肤，实时预览并同步给队友。
3. 房主填写房间名并点「创建房间」；队友在「附近的房间」点「加入房间」。找不到房间时粘贴房主 IP 点「搜索 IP」。

### 3. 启动游戏结伴拍照

1. 点右上角「启动游戏」，保持启动面板运行。
2. 双方进入同一张摄影地图后，走动或转动视角即可显示物品栏与角色。
3. 距离较远时，在「房间队友」点「传送到队友」一键汇合。

---

## 🎮 游戏内操作一览

| 按键 | 功能 |
| :---: | :--- |
| `W` `A` `S` `D` | 移动 |
| `空格` | 跳跃（落地后可再次跳跃） |
| `Left Shift` | 蹲下（按住），松开站起 |
| `Left Ctrl` | 疾跑（按住），松开恢复步行；两个键同时按优先蹲下 |
| `1` – `9` / 滚轮 | 切换 9 格物品栏，九格循环 |
| 相机槽位 `鼠标右键` | 单击进入 / 退出放大取景（不必按住） |
| 相机槽位 `鼠标左键` | 使用原版快门拍照 |
| 取景中 `Esc` | 退出取景（非取景时仍打开暂停菜单） |
| `V` / `B` | 举起或收起相机 / 切换横竖构图 |
| 非相机槽位 `鼠标左键` | 挥手，按住可连续挥动 |
| `F5` / `F6` | 循环切换视角 / 返回第一人称 |
| `F7` / `F8` | 背后跟随 / 正面看自己 |

自定义按键请编辑 `LushfoilSim\Binaries\Win64\ue4ss\Mods\GhostLinkLushfoil\Scripts\Controls.lua`：

```lua
return {
    Jump = "SpaceBar",
    Crouch = "LeftShift",
    Sprint = "LeftControl",
    Camera = "V",
    Portrait = "B",
}
```

用英文输入法修改双引号内的 UE 键名，避免与其他功能键冲突，保存后重启游戏。

---

## 📋 版本演进

| 版本 | 主要内容 |
| :--- | :--- |
| **v1.9.0** | 猫咪启动器面板、疾跑碎屑粒子、物品栏显隐优化、固定提示精简 |
| **v1.8** | 9 格物品栏与挥手动作 |
| **v1.7** | 相机取景与动作补丁 |
| **v1.6** | 跳跃 / 蹲下 / 疾跑动作补丁 |
| **v1.5** | 视角切换与简体中文补丁 |
| **v1.1.5** | 4 款 MC 人物、皮肤导入、UDP 联机、一键传送 |

---

## 🏗️ 技术架构

```mermaid
flowchart LR
    subgraph App["GhostLinkLushfoil.exe (.NET 独立单文件)"]
        UI["文和猫咪主题启动面板<br/>联机大厅 + MC 皮肤 PNG 解析"]
        HUD["透明穿透 9 格 MC 物品栏 HUD<br/>挥手 / 相机抓拍"]
        Core["GhostLink.Core (纯 UDP Mesh 房间协议)"]
        UI <--> Core
        HUD --> IPC
        Core <--> IPC
    end

    IPC[("本地 IPC<br/>C:\ProgramData\GhostLinkLushfoil")]

    subgraph UE5["LushfoilSim-Win64-Shipping.exe (UE 5.6 + UE4SS)"]
        Lua["Mods/GhostLinkLushfoil/Scripts/main.lua"]
        Local["本地玩家控制<br/>速度 / 蹲起视角 / 隐藏阴影自身模型 / 疾跑碎屑"]
        Remote["远端 3D 方块队友<br/>K2_TeleportTo 无崩溃驱动 + 3D 名牌"]
        IPC <--> Lua
        Lua --> Local
        Lua --> Remote
    end
```

### 关键工程实践

- **规避 UE5.6 `FHitResult` Lua 结构体崩溃**：3D 部位移动与队友传送统一采用无 `FHitResult` 出参的 `AActor:K2_TeleportTo(FVector, FRotator)`，杜绝 UE4SS 空指针闪退。
- **第一人称零遮挡 + 完整头影**：自身头部启用 `bCastHiddenShadow = true` 并对主相机隐藏，阳光下的地面影子保留完整方块头。
- **零侵入式像素物品栏**：通过 `WS_EX_LAYERED | WS_EX_TRANSPARENT | WS_EX_NOACTIVATE` 叠加层绑定 `LushfoilSim*` 前台进程，拍照瞬间隐藏 HUD 保证成片纯净。
- **疾跑碎屑池**：本地玩家与附近队友共用固定碎屑池，仅在落地疾跑时生成，举相机与离地自动抑制。

---

## ⚠️ 卸载与恢复

关闭启动器与游戏。若安装前已备份，请还原对应文件；若此前未安装 UE4SS 且无其他模组，可移除本包新增的 `GhostLinkLushfoil.exe`、Win64 下的 `dwmapi.dll` 及 `ue4ss` 文件夹。请保留游戏本体、照片与存档。UE4SS 许可文件位于 `LushfoilSim\Binaries\Win64\ue4ss\LICENSE`。

---

## 🤝 免责声明

- 本项目为开源非商业性质的玩家联机 Mod，不包含任何游戏本体文件，请支持原作开发团队。
- 基于 [MIT License](LICENSE) 开源。
