# 📸 Lushfoil GhostLink (Minecraft Edition) — 摄影模拟局域网联机 & 我的世界皮肤 Mod

> **和朋友化身「我的世界」方块摄影师，一起在虚幻 5 写实风景里结伴拍照！**  
> 为 **《Lushfoil Photography Sim》（Unreal Engine 5.6）** 打造的**纯局域网 UDP 联机 Mod** ——  
> **4 款 MC 人物模型 + 导入任意 Minecraft 皮肤 PNG · 经典蹲跑与低头可见自身模型 · 底部 9 格 MC 物品栏与左键相机拍照 · 一键传送队友 · 无需 Steam，离线即玩！**

[![Release](https://img.shields.io/badge/Release-v1.1.5-brightgreen.svg)](https://github.com/shixun926-dotcom/Lushfoil-GhostLink-Minecraft-Coop/releases)
[![Game](https://img.shields.io/badge/Game-Lushfoil%20Photography%20Sim-blue.svg)](#)
[![Engine](https://img.shields.io/badge/Unreal%20Engine-5.6%20%2B%20UE4SS%20v4.0-orange.svg)](#)
[![Network](https://img.shields.io/badge/Network-LAN%20UDP%20%7C%20Radmin%20%7C%20ZeroTier-purple.svg)](#)
[![License](https://img.shields.io/badge/License-MIT-lightgrey.svg)](LICENSE)

---

## ✨ 核心亮点

| 特性 | 说明 |
| :--- | :--- |
| 🧱 **我的世界 3D 人物 + 自定义皮肤导入** | 内置 **Steve（经典宽臂）/ Alex（纤细窄臂）/ 摄影师 Steve / 探险家 Alex** 4 款 3D 方块模型；支持**导入任意标准 Minecraft 皮肤 `.png`（`64×64` / `64×32` / 高清）**，自动持久化保存并实时同步配色给全房间队友！ |
| 📷 **我的世界 9 格底部物品栏 + 左键拍照** | 游戏前台自动显示经典像素风 **9 格底部物品栏**（透明穿透、绝不抢焦点），第 1 格配备像素相机，按 `1`–`9` 切换，选中相机按**鼠标左键**瞬间隐藏 HUD 拍摄纯净高清照片保存到相册，并同步举相机动作！ |
| 🏃 **MC 同款走路 / 疾跑 / 潜行蹲起** | 支持 `Shift` 疾跑加速、`Ctrl` / `C` 潜行下蹲（视角平滑下沉），队友端同步可见经典我的世界**前倾蹲起打招呼**与**疾跑摆臂**动画！ |
| 👀 **低头可见自身模型 + 完整头影** | 第一人称低头即可看到自己的 MC 躯干、手臂、双腿与鞋子；自身头部采用 UE5 隐藏阴影技术（`bCastHiddenShadow`），既**零遮挡视线**，又让阳光下的**地面影子拥有完整方块头**！ |
| 📡 **纯局域网 UDP 联机，无需 Steam** | 复用自研低延迟 GhostLink UDP 协议，完全绕开游戏原生联机与 Steam，支持局域网自动发现房间、**Radmin LAN / ZeroTier 直连 IP（一键粘贴）**与**一键传送到队友身边**。 |

---

## 🚀 30 秒快速上手（玩家版）

### 1. 下载并覆盖安装
前往 **[Releases 页面](https://github.com/shixun926-dotcom/Lushfoil-GhostLink-Minecraft-Coop/releases)** 下载完整直覆包 `Lushfoil-GhostLink-MC-v1.1.5-Full.zip`（内置 UE4SS v4.0.0 与独立单文件控制台，**无需安装 .NET**）：
- 将压缩包内全部文件和文件夹**直接复制到游戏根目录**（与 `LushfoilSim` 文件夹同级），提示重复时点击**替换**即可。

### 2. 配置皮肤 & 创建/加入房间
1. 双击游戏根目录下的 **`GhostLinkLushfoil.exe`** 打开联机控制台。
2. 顶部设置**昵称**，右侧选择**我的世界人物模型**或点击 **“📂 导入皮肤 (.png)”** 导入你喜欢的 MC 皮肤（自动持久保存，下次启动自动加载）。
3. **房主**点**创建房间**，把顶部显示的本机 IP（优先展示 Radmin `26.x.x.x`）发给队友；**队友**在房间列表加入（或粘贴房主 IP 点**搜索此 IP** 后加入）。

### 3. 启动游戏结伴拍照
1. 点击左上角绿色按钮 **“▶ 启动 Lushfoil 游戏”**（自动启动 `LushfoilSim\Binaries\Win64\LushfoilSim-Win64-Shipping.exe`）。
2. 双方进入同一摄影地图即可实时看到对方的 3D 我的世界人物与头顶名牌；若距离远，在控制台点击 **“传送到选中队友”** 一键汇合！

---

## 🎮 游戏内操作一览

| 按键 | 功能 |
| :---: | :--- |
| **`1` – `9`** | 切换底部我的世界 9 格物品栏（第 1 格为相机） |
| **`鼠标左键`** | 选中第 1 格相机时拍摄纯净高清照片（保存至 `图片\Lushfoil_GhostLink_Photos\`） |
| **`Left Shift`** | 我的世界同款疾跑加速（奔跑时自动垂臂收起相机，0 视线遮挡） |
| **`Left Ctrl` / `C`** | 我的世界同款潜行蹲起（视角下沉，队友同步可见前倾蹲起动作） |

---

## 🏗️ 技术架构

```mermaid
flowchart LR
    subgraph App["GhostLinkLushfoil.exe (.NET 10 独立单文件)"]
        UI["联机大厅 + MC 皮肤 PNG 解析器"]
        HUD["透明穿透 9 格 MC 物品栏 HUD + 左键无痕截屏"]
        Core["GhostLink.Core (纯 UDP Mesh 房间协议)"]
        UI <--> Core
        HUD --> IPC
        Core <--> IPC
    end

    IPC[("锁无关本地 IPC<br/>C:\\ProgramData\\GhostLinkLushfoil")]

    subgraph UE5["LushfoilSim-Win64-Shipping.exe (UE 5.6 + UE4SS v4.0)"]
        Lua["Mods/GhostLinkLushfoil/Scripts/main.lua (~60Hz)"]
        Local["本地玩家控制<br/>速度 / 蹲起视角 / 隐藏阴影自身模型"]
        Remote["远端 3D 方块队友<br/>K2_TeleportTo 无崩溃驱动 + 3D 名牌"]
        IPC <--> Lua
        Lua --> Local
        Lua --> Remote
    end
```

### 关键工程实践
- **规避 UE5.6 `FHitResult` Lua 结构体崩溃**：所有 3D 部位移动与队友传送统一采用无 `FHitResult` 出参的 `AActor:K2_TeleportTo(FVector, FRotator)`，彻底杜绝 UE4SS 在 UE 5.6 下的空指针闪退。
- **第一人称零遮挡 + 完整头影**：自身头部启用 `bCastHiddenShadow = true` 并对主相机隐藏；疾跑时自动垂臂收起相机并加入速度前向预测补偿。
- **零侵入式像素物品栏**：通过 `WS_EX_LAYERED | WS_EX_TRANSPARENT | WS_EX_NOACTIVATE` 叠加层严格绑定 `LushfoilSim*` 前台进程，拍照瞬间自动隐藏 HUD 保证成片纯净。

---

## 🛠️ 源码结构与编译（开发者）

```text
GhostLinkLushfoil/
├── src/
│   ├── GhostLink.Core/        # 独立局域网 UDP 联机核心库
│   ├── GhostLinkLushfoil.csproj
│   ├── MainForm.cs            # 暗黑风格联机控制台与皮肤持久化管理
│   ├── MinecraftSkinService.cs# 标准 64x64 / 64x32 MC 皮肤 PNG 解析与预览
│   ├── HotbarOverlayForm.cs   # 透明穿透 MC 9 格物品栏与左键相机抓拍
│   └── IpcBridge.cs           # 原子文件本地 IPC 桥接
└── ue4ss_mod/
    └── GhostLinkLushfoil/
        ├── enabled.txt
        └── Scripts/main.lua   # UE5.6 3D MC 人物渲染、蹲跑物理与自身模型脚本
```

### 编译命令
```bash
dotnet publish src/GhostLinkLushfoil.csproj -c Release -r win-x64 \
  --self-contained true -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true
```

---

## 🤝 免责声明
- 本项目为开源非商业性质的玩家联机 Mod，不包含任何游戏本体文件，请支持原作开发团队。
- 基于 [MIT License](LICENSE) 开源。
