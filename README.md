# 📸 Lushfoil GhostLink v2.5.3「双手持图联机版」发布说明

> 相对 v1.9.0，本次更新把地图做成可双手持握的游戏内物品：第 2 格实时地图支持第一人称阅读、背后与正面视角展示，联机双方可以互相看到拿起、抬高和收起地图的动作。地形按当前关卡碰撞面近似生成并逐次细化，队友位置与行走足迹直接叠加在纸面上。

[![Release](https://img.shields.io/badge/Release-v2.5.3-brightgreen.svg)](https://github.com/shixun926-dotcom/Lushfoil-GhostLink-Minecraft-Coop/releases/tag/v2.5.3)
[![Game](https://img.shields.io/badge/Game-Lushfoil%20Photography%20Sim-blue.svg)](#)
[![Engine](https://img.shields.io/badge/Unreal%20Engine-5.6%20%2B%20UE4SS-orange.svg)](#)
[![Network](https://img.shields.io/badge/Network-LAN%20UDP%20%7C%20Radmin%20%7C%20ZeroTier-purple.svg)](#)
[![License](https://img.shields.io/badge/License-MIT-lightgrey.svg)](LICENSE)

---

## ⬇️ 下载

> [![⬇️ 下载 v2.5.3 完整分发包](https://img.shields.io/badge/%E4%B8%8B%E8%BD%BD-v2.5.3%20%E5%AE%8C%E6%95%B4%E5%88%86%E5%8F%91%E5%8C%85-brightgreen?style=for-the-badge)](https://github.com/shixun926-dotcom/Lushfoil-GhostLink-Minecraft-Coop/releases/download/v2.5.3/Lushfoil-GhostLink-WenHe-v2.5.3-Full.zip)

- **完整分发包**：[`Lushfoil-GhostLink-WenHe-v2.5.3-Full.zip`](https://github.com/shixun926-dotcom/Lushfoil-GhostLink-Minecraft-Coop/releases/download/v2.5.3/Lushfoil-GhostLink-WenHe-v2.5.3-Full.zip)（含启动器、UE4SS 与全部脚本，适合全新安装或从 v1.x 升级）
- **仅升级补丁**：[`Lushfoil-GhostLink-WenHe-v2.5.3-Upgrade-from-2.5.2.zip`](https://github.com/shixun926-dotcom/Lushfoil-GhostLink-Minecraft-Coop/releases/download/v2.5.3/Lushfoil-GhostLink-WenHe-v2.5.3-Upgrade-from-2.5.2.zip)（仅替换 `main.lua` 与 `Atlas.lua`，不改动 `Controls.lua`、皮肤与配置；**仅适用于 v2.5.2**）

所有版本可在 [Releases 页面](https://github.com/shixun926-dotcom/Lushfoil-GhostLink-Minecraft-Coop/releases) 查看。

---

## 🗺️ 本次更新核心

| 项目 | v1.9.0 | v2.5.3 |
| :--- | :--- | :--- |
| **地图** | 无游戏内地图 | 第 2 格实时地图，基于关卡碰撞面近似生成，16→32→64→128 逐次细化并缓存 |
| **持图动作** | 无 | 双手举起地图；第一人称低头抬高、抬头放低；F7 / F8 可见完整持图姿态 |
| **联机持图** | 无 | 队友可见拿起、抬高、收起地图；持图时使用各自的自定义皮肤 |
| **地图信息** | 无 | 白色箭头（自己与朝向）、青色方块队友（平面距离 + 边缘方向指示）、红旗起点、黄色行走轨迹 |
| **地图操作** | 无 | `N` 切换附近 / 全图，`F9` 暂时收起 / 恢复；切回第 2 格默认显示附近 |
| **视角** | F5 循环 + F6/F7/F8 直切 | 修复持图黑帧与原地跳跃；正面回看保持移动方向不变 |
| **按键冲突** | 数字 `2` 为物品槽 | 原版「生成物品 2」改到 `I`，数字 `2` 专用于地图 |

---

## 🗺️ 地图系统详解

**取用方式**：保持启动器运行并启用「显示物品栏与角色」，进入地图后走动或转动视角显示物品栏，按数字 `2` 或滚轮切到第 2 格。切到其他格子即可收起，后台仍持续记录足迹。

**第一人称**：平视时纸面位于画面下方；向下看约 45° 时双手把地图抬起并保持纸面稳定；抬头时地图沿画面下方放低。可边看边走、蹲行或疾跑。

**外部视角**：`F7` 背后跟随、`F8` 正面回看均可看到角色双手持图；低头时角色将地图抬高。外部视角显示双面图案，`F6` 切回第一人称继续阅读实时地图，保留此前的地图范围。

**联机可见性**：`N` 切换附近 / 全图、`F9` 暂时收起或恢复，队友端会同步对应动作。联机双方需使用相同版本补丁才能互相看到持图。

**地图上的信息**：

- 白色箭头：自己与当前朝向
- 青色方块：同地图好友，名字旁显示平面距离；超出小地图范围的好友在边缘指示方向
- 红旗：本次地图开始显示时的位置
- 黄色轨迹：最近走过的路线；传送不会画出虚假的长直线
- 地图上方：游戏世界 `+X` 方向

**地形生成与缓存**：地图利用当前关卡的碰撞表面近似生成，首次进入从粗略版本逐步细化。缓存文件位于 `%ProgramData%\GhostLinkLushfoil\terrain3_地图名.txt`。浅色空白代表缺少地形采样；水面、室内、多层道路和分区加载场景可能不完整，不能据此判断路线必然可通行。

---

## 🖥️ 启动面板

![GhostLink v1.9.0 猫咪启动器面板](https://raw.githubusercontent.com/shixun926-dotcom/Lushfoil-GhostLink-Minecraft-Coop/main/docs/launcher-panel-v1.9.0.png)

面板沿用浅色文和猫咪主题，三大功能区集中在一屏内完成：

| 区域 | 内容 |
| :--- | :--- |
| **顶部栏** | 猫咪头像与品牌标识；「打开相册」；「▶ 启动游戏」 |
| **我的角色** | 模型选择、皮肤预览、导入 `64×64` / `64×32` PNG、显示物品栏与角色开关 |
| **联机大厅** | 房间名、创建 / 加入房间、附近房间列表、按 IP 搜索 |
| **房间队友** | 队友列表、跨地图显示队友、传送到队友 |
| **底部状态栏** | 联机状态与游戏运行状态实时提示 |

---

## ✨ 已保留的能力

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

## 🚀 安装与升级

### 全新安装

1. 退出游戏和旧启动器，将完整包解压到临时文件夹。
2. 打开游戏安装根目录（应含 `LushfoilSim.exe` 与 `LushfoilSim` 文件夹）。
3. 将 `GhostLinkLushfoil.exe` 与 `LushfoilSim` 文件夹一起复制到根目录，合并同名文件夹；**不要再多套一层 `LushfoilSim`**。
4. 若已安装 UE4SS 或其他模组，先备份原启动器、`dwmapi.dll` 与 `ue4ss` 文件夹。已有兼容 UE4SS 时可只合并 `Mods` 下的 `GhostLinkLushfoil` 与 `shared`，保留原 `mods.txt`，并确保 `GhostLinkLushfoil : 1` 已启用。
5. 双方连入同一局域网，运行 `GhostLinkLushfoil.exe`，填写昵称并保存；房主创建房间，队友加入房间或用 IP 搜索；点击右上角「启动游戏」并保持启动器运行。

### 从旧版升级

| 当前版本 | 操作 |
| :--- | :--- |
| **v2.5.2** | 下载仅升级补丁，替换 `main.lua` 与 `Atlas.lua`；保留自己的 `Controls.lua` 与皮肤 |
| **v2.1 – v2.5.1** | 使用完整包：替换根目录 `GhostLinkLushfoil.exe`，将 `main.lua` 与 `Atlas.lua` 放入 `Scripts` 目录；保留 `Controls.lua` |
| **v1.x** | 使用完整包，按「全新安装」覆盖；保留 `Controls.lua` 与个人文件 |

联机双方需使用相同版本的游戏和补丁。不同游戏版本或其他模组组合未逐一验证。

---

## 🏗️ 技术架构

```mermaid
flowchart LR
    subgraph App["GhostLinkLushfoil.exe (.NET 独立单文件)"]
        UI["浅色猫咪主题启动面板<br/>联机大厅 + MC 皮肤 PNG 解析"]
        HUD["透明穿透 9 格 MC 物品栏 HUD<br/>挥手 / 相机抓拍"]
        Core["GhostLink.Core (纯 UDP Mesh 房间协议)"]
        UI <--> Core
        HUD --> IPC
        Core <--> IPC
    end

    IPC[("本地 IPC<br/>C:\ProgramData\GhostLinkLushfoil")]

    subgraph UE5["LushfoilSim-Win64-Shipping.exe (UE 5.6 + UE4SS)"]
        Lua["Mods/GhostLinkLushfoil/Scripts/main.lua"]
        Atlas["Scripts/Atlas.lua<br/>地形采样 / 缓存 / 地图模式"]
        Local["本地玩家控制<br/>速度 / 多视角 / 自身模型 / 疾跑碎屑"]
        Remote["远端 3D 方块队友<br/>K2_TeleportTo 驱动 + 3D 名牌 + 持图状态"]
        IPC <--> Lua
        Lua <--> Atlas
        Lua --> Local
        Lua --> Remote
    end
```

**关键工程实践**：

- **地形渐进式采样**：以关卡 `Landscape` / `LandscapeStreamingProxy` 等 actor 边界确定地图跨度，逐格线_trace 碰撞面并分类（水面 / 植被 / 地形 / 道路 / 岩石 / 雪地），按 16→32→64→128 网格逐轮补齐，单帧限时避免卡顿，结果缓存为 `GL3` 格式文本。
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

## 📋 版本演进

| 版本 | 主要内容 |
| :--- | :--- |
| **v2.5.3** | 联机双手持图同步、原地跳跃修复后的地图显示 |
| **v2.5.2** | 地图显示与原地跳跃修复 |
| **v2.5.1** | 持图黑帧修复 |
| **v2.5** | 多视角与第一人称地图 |
| **v2.4** | 双手动态地图 |
| **v2.3** | 行走持图与皮肤 |
| **v2.2** | 手持地图 |
| **v2.1** | 像素地图 |
| **v2.0** | 过肩视角与联机动作修复 |
| **v1.9.0** | 猫咪启动器面板、疾跑碎屑粒子、物品栏显隐优化 |
| **v1.1.5** | 4 款 MC 人物、皮肤导入、UDP 联机、一键传送 |

---

## ⚠️ 卸载与恢复

关闭启动器与游戏。若安装前已备份，请还原对应文件；若此前未安装 UE4SS 且无其他模组，可移除 `GhostLinkLushfoil.exe`、Win64 下的 `dwmapi.dll` 及 `ue4ss` 文件夹。请保留游戏本体、照片、存档与 `%ProgramData%\GhostLinkLushfoil` 下的个人配置。UE4SS 许可文件位于 `LushfoilSim\Binaries\Win64\ue4ss\LICENSE`。

---

## 🤝 免责声明

- 本项目为开源非商业性质的玩家联机 Mod，不包含任何游戏本体文件，请支持原作开发团队。
- 基于 [MIT License](LICENSE) 开源。
