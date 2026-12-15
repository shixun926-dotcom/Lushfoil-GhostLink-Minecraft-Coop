# 📸 Lushfoil GhostLink

为《Lushfoil Photography Sim》提供局域网联机、角色皮肤、摄影和地形导航功能，适用于 Windows 64 位。

[![Release](https://img.shields.io/badge/Release-v2.7.0-brightgreen.svg)](https://github.com/shixun926-dotcom/Lushfoil-GhostLink-Minecraft-Coop/releases/tag/v2.7.0) [![Game](https://img.shields.io/badge/Game-Lushfoil%20Photography%20Sim-blue.svg)](#) [![Engine](https://img.shields.io/badge/Unreal%20Engine-5.6%20%2B%20UE4SS-orange.svg)](#) [![Network](https://img.shields.io/badge/Network-LAN%20UDP%20%7C%20Radmin%20%7C%20ZeroTier-purple.svg)](#) [![License](https://img.shields.io/badge/License-MIT-lightgrey.svg)](LICENSE)

GhostLink 把单人摄影游戏扩展为可多人同游的摄影项目：在局域网内创建或加入房间，与彼此可见的 MC 风格角色同行，边走边举起相机取景，或低头查看实时生成的地形地图。所有能力通过 UE4SS 模组与独立启动器注入，无需 Steam 联机。

---

## 功能概览

- **联机与角色**：创建房间、搜索局域网房间或通过 IP 加入，查看队友位置并传送到队友身边。
- **角色与皮肤**：导入 `64×64` / `64×32` PNG 皮肤；联机时可见彼此外观、跑跳、蹲行、挥手与双手持图动作。
- **摄影与视角**：第 1 格相机，右键取景、滚轮变焦、左键拍照；`F5` 循环视角，`F6` / `F7` / `F8` 直切第一人称 / 背后跟随 / 正面回看。
- **手持地图**：第 2 格实时地图，低头阅读、抬头看路，`N` 切换附近 / 全图，`F9` 收起或恢复。
- **物品栏与动作**：九格物品栏，滚轮或数字键切换；空格跳跃、`Left Shift` 蹲下、`Left Ctrl` 疾跑，动作按键可自定义。

---

## ⬇️ 下载

> [![⬇️ 下载 v2.7.0 完整分发包](https://img.shields.io/badge/%E4%B8%8B%E8%BD%BD-v2.7.0%20Win64-brightgreen?style=for-the-badge)](https://github.com/shixun926-dotcom/Lushfoil-GhostLink-Minecraft-Coop/releases/download/v2.7.0/GhostLink-v2.7.0-Win64.zip)

- **完整分发包**：[`GhostLink-v2.7.0-Win64.zip`](https://github.com/shixun926-dotcom/Lushfoil-GhostLink-Minecraft-Coop/releases/download/v2.7.0/GhostLink-v2.7.0-Win64.zip)（含启动器、UE4SS 与全部脚本，适合全新安装或从旧版升级）
- 历史版本可在 [Releases 页面](https://github.com/shixun926-dotcom/Lushfoil-GhostLink-Minecraft-Coop/releases) 查看。

---

## 🗺️ 地图系统详解

**取用方式**：保持启动器运行并启用「显示物品栏与角色」，进入地图后走动或转动视角显示物品栏，按数字 `2` 或滚轮切到第 2 格。切到其他格子即可收起，后台仍持续记录足迹。

**第一人称**：平视时纸面位于画面下方；向下看约 45° 时双手把地图抬起并保持纸面稳定；抬头时地图沿画面下方放低。可边看边走、蹲行或疾跑。

**外部视角**：`F7` 背后跟随、`F8` 正面回看均可看到角色双手持图；低头时角色将地图抬高。外部视角显示双面图案，`F6` 切回第一人称继续阅读实时地图，保留此前的地图范围。

**联机可见性**：`N` 切换附近 / 全图、`F9` 暂时收起或恢复，队友端会同步对应动作。联机双方需使用相同版本的补丁才能互相看到持图。

**地图上的信息**：

- 白色箭头：自己与当前朝向
- 青色方块：同地图好友，名字旁显示平面距离；超出小地图范围的好友在边缘指示方向
- 红旗：本次地图开始显示时的位置
- 黄色轨迹：最近走过的路线；传送不会画出虚假的长直线
- 地图上方：游戏世界 `+X` 方向

**测绘范围与精度**：附近地图测绘玩家周围 256 米见方的区域，精细采样间距为 2 米；坡面阴影与等高线帮助辨认地形起伏。

**地形生成与缓存**：地图利用当前关卡的碰撞表面近似生成，首次进入从粗略版本逐步细化，按 16→32→64→128 网格逐轮补齐并缓存。缓存文件位于 `%ProgramData%\GhostLinkLushfoil\terrain3_地图名.txt`。浅色空白代表缺少地形采样；水面、室内、多层道路和分区加载场景可能不完整，不能据此判断路线必然可通行。

---

## 🖥️ 启动面板

![GhostLink 启动器面板](https://raw.githubusercontent.com/shixun926-dotcom/Lushfoil-GhostLink-Minecraft-Coop/main/docs/launcher-panel-v1.9.0.png)

面板沿用浅色文和猫咪主题，三大功能区集中在一屏内完成：

| 区域 | 内容 |
| :--- | :--- |
| **顶部栏** | 猫咪头像与品牌标识；「打开相册」；「▶ 启动游戏」 |
| **我的角色** | 模型选择、皮肤预览、导入 `64×64` / `64×32` PNG、显示物品栏与角色开关 |
| **联机大厅** | 房间名、创建 / 加入房间、附近房间列表、按 IP 搜索 |
| **房间队友** | 队友列表、跨地图显示队友、传送到队友 |
| **底部状态栏** | 联机状态与游戏运行状态实时提示 |

---

## ✨ 核心能力

| 功能 | 说明 |
| :--- | :--- |
| 🎒 9 格物品栏 | 经典像素风透明 HUD，滚轮与 `1`–`9` 切换；加载与菜单期间自动隐藏 |
| 📷 相机与拍照 | 第 1 格相机；右键单击取景、滚轮变焦、左键原版快门，照片保存至 `图片\Lushfoil_GhostLink_Photos\` |
| 🧱 MC 3D 人物与皮肤 | 4 款方块模型，支持导入标准 Minecraft 皮肤，皮肤哈希实时同步给队友 |
| 👋 动作同步 | 第 3–9 格左键挥手、按住连续挥动；队友端同步蹲起、疾跑摆臂与挥手 |
| 🏃 移动与碎屑 | `WASD`、空格跳跃、`Left Shift` 蹲下、`Left Ctrl` 疾跑；地面疾跑扬起碎屑 |
| 📡 局域网 UDP 联机 | 自研低延迟协议，房间自动发现，支持 Radmin / ZeroTier 直连 IP、跨地图队友与一键传送 |
| 🖼️ 面板内相册 | 启动面板「打开相册」查看游戏内拍摄的照片 |
| ⌨️ 可自定义按键 | 独立 `Controls.lua`，集中配置 Jump / Crouch / Sprint / Camera / Portrait |

---

## 🎮 完整按键表

| 按键 | 功能 |
| :---: | :--- |
| `W` `A` `S` `D` | 移动 |
| `空格` | 跳跃（落地后可再次跳跃） |
| `Left Shift` | 蹲下（按住），松开站起 |
| `Left Ctrl` | 疾跑（按住），松开恢复步行 |
| `I` | 原版「生成物品 2」，已从数字 `2` 移出 |
| `1` / `2` – `9` / 滚轮 | 第 1 格相机；第 2 格地图；第 3–9 格挥手 |
| 相机槽位 `鼠标右键` | 单击进入 / 退出放大取景 |
| 相机槽位 `鼠标左键` | 原版快门拍照 |
| 取景中 `Esc` | 退出取景（非取景时仍打开暂停菜单） |
| `V` / `B` | 举起或收起相机 / 切换横竖构图 |
| 地图第一人称 `N` | 切换附近 / 全图 |
| 地图第一人称 `F9` | 暂时收起 / 恢复地图 |
| 非相机非地图槽位 `鼠标左键` | 挥手，按住可连续挥动 |
| `F5` | 第一人称 → 背后跟随 → 正面回看 → 第一人称循环 |
| `F6` / `F7` / `F8` | 直切第一人称 / 背后跟随 / 正面回看 |

自定义按键编辑 `LushfoilSim\Binaries\Win64\ue4ss\Mods\GhostLinkLushfoil\Scripts\Controls.lua` 并重启游戏：

```lua
return {
    Jump = "SpaceBar",
    Crouch = "LeftShift",
    Sprint = "LeftControl",
    Camera = "V",
    Portrait = "B",
}
```

---

## 🚀 安装

1. 退出游戏和旧启动器，将完整包解压到临时文件夹。
2. 打开游戏安装根目录（应含 `LushfoilSim.exe` 与 `LushfoilSim` 文件夹）。
3. 将 `GhostLinkLushfoil.exe` 与 `LushfoilSim` 文件夹一起复制到根目录，合并同名文件夹；**不要再多套一层 `LushfoilSim`**。
4. 若已安装 UE4SS 或其他模组，先备份原启动器、`dwmapi.dll` 与 `ue4ss` 文件夹。已有兼容 UE4SS 时可只合并 `Mods` 下的 `GhostLinkLushfoil` 与 `shared`，保留原 `mods.txt`，并确保 `GhostLinkLushfoil : 1` 已启用。
5. 双方连入同一局域网，运行 `GhostLinkLushfoil.exe`，填写昵称并保存；房主创建房间，队友加入房间或用 IP 搜索；点击右上角「启动游戏」并保持启动器运行。

**从旧版升级**：覆盖启动器与脚本文件即可，保留自己的 `Controls.lua`、皮肤与个人配置。联机双方需使用相同版本的游戏和补丁；不同游戏版本或其他模组组合未逐一验证。

---

## 🗝️ 地图解锁与存档

启动器会在游戏未运行时，为兼容的已有存档解锁 10 个关卡入口，修改前自动备份存档。在启动器旁创建空文件 `DisableMapUnlock.txt` 可关闭自动解锁。

---

## 🏗️ 技术架构

```mermaid
flowchart LR
subgraph App["GhostLinkLushfoil.exe (.NET 独立单文件)"]
UI["浅色猫咪主题启动面板  
联机大厅 + MC 皮肤 PNG 解析"]
HUD["透明穿透 9 格 MC 物品栏 HUD  
挥手 / 相机抓拍"]
Core["GhostLink.Core (纯 UDP Mesh 房间协议)"]
UI <--> Core
HUD --> IPC
Core <--> IPC
end
IPC[("本地 IPC  
C:\ProgramData\GhostLinkLushfoil")]
subgraph UE5["LushfoilSim-Win64-Shipping.exe (UE 5.6 + UE4SS)"]
Lua["Mods/GhostLinkLushfoil/Scripts/main.lua"]
Atlas["Scripts/Atlas.lua  
地形采样 / 缓存 / 地图模式"]
Local["本地玩家控制  
速度 / 多视角 / 自身模型 / 疾跑碎屑"]
Remote["远端 3D 方块队友  
K2_TeleportTo 驱动 + 3D 名牌 + 持图状态"]
IPC <--> Lua
Lua <--> Atlas
Lua --> Local
Lua --> Remote
end
```

**关键工程实践**：

- **地形渐进式采样**：以关卡 `Landscape` / `LandscapeStreamingProxy` 等 actor 边界确定地图跨度，逐格线 trace 碰撞面并分类（水面 / 植被 / 地形 / 道路 / 岩石 / 雪地），按 16→32→64→128 网格逐轮补齐，单帧限时避免卡顿，结果缓存为 `GL3` 格式文本。
- **联机持图状态**：持图、抬头低头、附近 / 全图切换与暂时收起通过 IPC 状态位同步给房间内玩家；双手部件使用各自导入的皮肤贴图。
- **规避 UE5.6 `FHitResult` Lua 结构体崩溃**：部位移动与队友传送统一采用无 `FHitResult` 出参的 `AActor:K2_TeleportTo(FVector, FRotator)`。
- **第一人称零遮挡 + 完整头影**：自身头部启用 `bCastHiddenShadow = true` 并对主相机隐藏。
- **零侵入式像素物品栏**：`WS_EX_LAYERED | WS_EX_TRANSPARENT | WS_EX_NOACTIVATE` 叠加层绑定游戏前台进程，拍照瞬间隐藏 HUD。
- **疾跑碎屑池**：本地玩家与附近队友共用固定碎屑池，仅在落地疾跑时生成。

---

## ⚠️ 已知限制

- 地图为碰撞面近似结果，浅色空白代表缺少采样；水面、室内、多层道路与分区加载场景可能不完整，不能据此判断路线必然可通行。
- 地图缓存按地图名保存；关卡名称变化或地形修改后可能需要重新采样。
- 联机持图效果要求双方使用相同版本的补丁。
- 启动器需保持运行；退出启动器会断开联机。

---

## 🧹 卸载与恢复

关闭启动器与游戏。若安装前已备份，请还原对应文件；若此前未安装 UE4SS 且无其他模组，可移除 `GhostLinkLushfoil.exe`、Win64 下的 `dwmapi.dll` 及 `ue4ss` 文件夹。请保留游戏本体、照片、存档与 `%ProgramData%\GhostLinkLushfoil` 下的个人配置。UE4SS 许可文件位于 `LushfoilSim\Binaries\Win64\ue4ss\LICENSE`。

---

## 🤝 免责声明

- 本项目为开源非商业性质的玩家联机 Mod，不包含任何游戏本体文件，请支持原作开发团队。
- 基于 [MIT License](LICENSE) 开源。
