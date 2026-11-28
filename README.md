<div align="center">

<img src="assets/banner.jpg" alt="Pocket Mac Banner" width="100%" style="border-radius: 12px; margin-bottom: 20px;">

# 📱 Pocket Mac

**一键在 Mac 上开启 iPad 满屏虚拟显示器 · 专为现代全面屏 iPad（Air / Pro / mini）打造的 HiDPI 远程伴侣**

[![macOS](https://img.shields.io/badge/macOS-14.0%2B%20(Sonoma%20%2F%20Sequoia)-000000?style=for-the-badge&logo=apple&logoColor=white)](https://apple.com)
[![Swift](https://img.shields.io/badge/Swift-6.2-F05138?style=for-the-badge&logo=swift&logoColor=white)](https://swift.org)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg?style=for-the-badge)](LICENSE)
[![Zero Permissions](https://img.shields.io/badge/Permissions-Zero%20(No%20Root%20%2F%20No%20AX)-10B981?style=for-the-badge)](#-核心特性与安全保证)
[![Architecture](https://img.shields.io/badge/Arch-Apple%20Silicon%20%2F%20Intel-8B5CF6?style=for-the-badge)](#-快速开始)
[![PRs Welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg?style=for-the-badge)](CONTRIBUTING.md)

<p align="center">
  <a href="#-为什么需要-pocket-mac">项目背景</a> •
  <a href="#-工作流程">工作流程</a> •
  <a href="#-两档-hidpi-精调预设">预设规格</a> •
  <a href="#-系统架构与安全机制">架构安全</a> •
  <a href="#-快速开始">快速开始</a> •
  <a href="#-横向方案对比">方案对比</a> •
  <a href="#-调试与自检">调试工具</a> •
  <a href="CHANGELOG.md">更新日志</a>
</p>

</div>

---

## 💡 为什么需要 Pocket Mac？

日常外出或离座时，我们常常需要用 iPad 通过 UU 远程连接 Mac 处理工作（写代码、看文档、执行脚本或审批流程）。但在 iPad 上远程桌面常常面临两个痛点：

1. **画面比例错位与黑边**：Mac 物理屏幕通常是 16:9 或 16:10，而 iPad 是 `4:3`、`59:41` 或 `3:2` 的屏幕比例。直接远程不仅上下会有黑边，超高分辨率下文字和按钮也会偏小。
2. **硬件诱骗器与现有方案痛点**：
   - **硬件 HDMI 诱骗插头 (Dummy Plug)**：无法随身携带，且只支持常见 16:9 分辨率，无法按不同 iPad 型号点对点适配。
   - **第三方重型工具**：依赖复杂的系统辅助权限、内核驱动或频繁修改物理屏，甚至在崩溃时导致物理显示器全黑无法复原。

**Pocket Mac 彻底解决了这些问题**：只需在菜单栏弹出卡片中选择你的 iPad 型号（支持 **Air / Pro / mini** 三大现代全面屏系列），即可在 macOS 中瞬时建立一块点对点比例的 HiDPI 虚拟屏，并自动适配 Dock 位置；iPad 端打开 UU 远程即可享受无黑边满屏 macOS 桌面！

---

## ✨ 核心特性与安全保证

- 🚀 **现代卡片式弹出面板**：点击菜单栏图标弹出原生 SwiftUI 卡片面板，支持 **Air / Pro / mini** 分组切换、密度一键切换与 4 栏实时规格摘要。
- 🛡️ **绝对安全 · 零黑屏风险**：**绝不禁用物理屏幕**。虚拟屏生命周期与进程严格绑定，若 App 退出、崩溃或被 `kill -9` 强杀，系统内核立即回收虚拟屏，主屏毫秒级回弹至物理显示器。
- 🔒 **零权限 & 纯本地**：不需 Accessibility（辅助功能）、不需 Screen Recording（屏幕录制）、不需 Root/Sudo 提权，不发起任何网络请求，纯本地隐私守护。
- 📱 **覆盖三大现代全面屏 iPad 系列**：聚焦全面屏 **Air / Pro / mini**（剔除旧款 Home 键机型与过小屏幕），每款提供「原生点对点」与「更多空间 1.2×」（mini 为「舒适大字 0.85×」）两档 HiDPI 预设。
- 🪟 **贴边小圆点退出与切模式入口**：类似 iOS「辅助触控」，平时只是贴在屏幕边缘的 32pt 半透明圆点，不挡应用；点一下展开胶囊（左半蓝色同屏秒切「切到更多空间 / 切到原生 / 切到舒适大字」，右半红色「退出」），再点才生效，4 秒无操作自动收起。可拖动，松手吸附左/右边缘并记住位置。
- ⚡ **轻量零外部依赖**：基于原生 Swift + CoreGraphics 私有桥接，打包体积极小，构建仅需 0.2 秒。

---

## 🔄 工作流程

<div align="center">
  <img src="assets/workflow.svg" alt="Pocket Mac 使用工作流" width="100%">
</div>

```
[Mac 菜单栏] ──(点击进入手机模式)──> [创建 HiDPI 竖屏] ──(自动移至原点 0,0)──> [成为 macOS 主屏幕]
                                                                                │
[安全退出 / 异常退出] <───(主屏毫秒级回滚原点) <─── [UU 远程 iPhone 端满屏操控] <──────┘
```

1. **点击启动**：点击菜单栏图标，在 **Air / Pro / mini** 系列标签中选择密度（「原生点对点」或「更多空间 1.2×」/「舒适大字 0.85×」）并点击对应机型。
2. **瞬时就绪**：macOS 自动将该虚拟屏平移至 `(0, 0)` 设为主屏幕，并自动把物理屏排到程序坞反侧，确保侧边/底部 Dock 留在虚拟屏上。
3. **客户端连入**：在 iPad 打开 UU 远程 App，在被控端屏幕列表中选择「Pocket Mac」虚拟屏，即刻享受满屏无黑边操控；需要切换密度时，点击面板或小圆点左半蓝色按钮即可同屏秒切，无需在 UU 中重新选屏。
4. **随时撤出**：点屏幕边缘小圆点展开胶囊右半边的红色「退出」（或用菜单栏面板 / 快捷键 `⌃⌥⌘9`），虚拟屏释放，所有显示拓扑完好还原。

---

## 📐 现代全面屏 iPad 系列预设

<div align="center">
  <img src="assets/presets.svg" alt="Pocket Mac 预设对比" width="100%">
</div>

| 系列 | 机型 | 适用代际 | 屏幕比例 | 原生点对点（HiDPI @2x） | 备用模式（同屏秒切） |
|---|---|---|---|---|---|
| **Air** | iPad Air 11" / 10.9" | Air 4/5 · M2/M3 · iPad 10/11 | `59:41` | `1180×820 pt` (`2360×1640 px`) | 更多空间 `1416×984 pt` (`2832×1968 px`) |
| **Air** | iPad Air 13" | Air M2 / M3 | `4:3` | `1366×1024 pt` (`2732×2048 px`) | 更多空间 `1640×1230 pt` (`3280×2460 px`) |
| **Pro** | iPad Pro 11" (M4+) | Pro 11" M4 / M5 | `1.45:1` | `1210×834 pt` (`2420×1668 px`) | 更多空间 `1452×1000 pt` (`2904×2000 px`) |
| **Pro** | iPad Pro 11" (M1–M2) | Pro 11" 2018–2022 | `1.43:1` | `1194×834 pt` (`2388×1668 px`) | 更多空间 `1432×1000 pt` (`2864×2000 px`) |
| **Pro** | iPad Pro 13" (M4+) | Pro 13" M4 / M5 | `4:3` | `1376×1032 pt` (`2752×2064 px`) | 更多空间 `1648×1236 pt` (`3296×2472 px`) |
| **Pro** | iPad Pro 12.9" (M1–M2) | Pro 12.9" 2018–2022 | `4:3` | `1366×1024 pt` (`2732×2048 px`) | 更多空间 `1640×1230 pt` (`3280×2460 px`) |
| **mini** | iPad mini 8.3" | mini 6 / A17 Pro | `3:2` | `1133×744 pt` (`2266×1488 px`) | 舒适大字 `964×632 pt` (`1928×1264 px`) |

---

## 🏛️ 系统架构与安全机制

<div align="center">
  <img src="assets/architecture.svg" alt="PadDisplay 架构图" width="100%">
</div>

### 1. 目标状态收敛型状态机 (`VirtualScreen.swift`)
PadDisplay（原 Pocket Mac）状态机采用单向目标收敛模型：
```
[ idle ] ──(enter)──> [ entering ] ──(stable)──> [ active ] ──(exit)──> [ exiting ] ──> [ idle ]
```
- **连击防抖**：用户快速连击面板或浮窗不会导致创建与销毁交织发生，执行器按步骤单步推进。
- **保护模式**：若系统 WindowServer 报告事务冲突，自动安全熔断并进入受控保护模式。

### 2. 进程绑定与零残留销毁
- 虚拟显示器（Vendor ID `0x5044`）由私有 `CGVirtualDisplay` 接口创建，并设有 `minLifetime = 2.5s` 最短生命周期限制以避免触发 WindowServer 竞态崩溃。
- **无需看门狗进程**：因为 PadDisplay 从不调用 `CGSConfigureDisplayEnabled` 禁用物理显示器，因此根本不存在物理屏全黑无法恢复的险情。只要进程结束，macOS 就会自动卸载虚拟屏，物理屏自动归位。

### 3. 程序坞侧边位置自适应 (`DisplayConfig.swift`)
- 实时读取 `com.apple.dock` 的 `orientation`：程序坞在右侧时把物理屏放到虚拟屏左侧，其余情况放在虚拟屏右侧，确保程序坞贴在虚拟屏外边缘不丢失；退出时按进入前快照恢复原显示器原点。

---

## 📊 横向方案对比

| 对比维度 | 🔌 硬件 HDMI 诱骗插头 | 🛠️ 重型虚拟屏工具 | 📱 **PadDisplay** |
|---|---|---|---|
| **iPad 专属比例** | ❌ 仅限常见横屏 (16:9) | ⚠️ 需手动配置复杂参数 | ✅ **开箱即用 Air / Pro / mini 满屏无黑边** |
| **物理屏安全性** | ❌ 物理拔插容易松动失联 | ⚠️ 禁用物理屏可能导致黑屏死锁 | ✅ **绝不禁用物理屏，零黑屏隐患** |
| **异常恢复机制** | ❌ 硬件持续常驻，无法自动复原 | ⚠️ 依赖后台守护看门狗 | ✅ **进程内核级绑定，秒级安全还原** |
| **系统权限要求** | 不需要 | ❌ 需辅助功能、屏幕录制等高危权限 | ✅ **完全零权限，纯本地离线** |
| **内存与资源占用** | 无软件界面 | ❌ 往往占用上百 MB 内存与后台守护 | ✅ **单二进制运行，极速启动** |
| **退出便捷度** | 需物理拔掉插头 | 需在远程微小菜单里艰难点击 | ✅ **SwiftUI 卡片面板 + 贴边小圆点退出入口** |

---

## 🚀 快速开始

### 系统要求
- macOS 14.0 (Sonoma) 或更高版本
- 芯片：Apple Silicon (M1/M2/M3/M4 系列) 或 Intel Mac

### 方式一：下载 DMG 安装包（推荐）

前往 [Releases 页面](https://github.com/Handsomemikezzz/pad-display/releases) 下载最新的 `PadDisplay.dmg`：
1. 打开 `PadDisplay.dmg` 镜像文件。
2. 将 **PadDisplay** 拖入系统的 **Applications（应用程序）** 文件夹。
3. 双击启动，macOS 菜单栏将即刻常驻 iPad 图标。

### 方式二：从源码一键构建并安装

```bash
# 1. 克隆代码仓库
git clone https://github.com/Handsomemikezzz/pad-display.git
cd pad-display

# 2. 一键编译并安装到 /Applications
scripts/build-app.sh --install
```

### 方式三：手动编译开发版

```bash
swift build -c release
.build/release/PadDisplay
```

---

## 🎮 使用与退出指南

启动后，PadDisplay 将常驻于屏幕顶部的 macOS 系统菜单栏：

<div align="center">
  <img src="assets/logo.svg" width="64" height="64" alt="PadDisplay Icon">
</div>

### 退出虚拟屏的 4 种安全方式（任何一种均可）：
1. 🔴 **贴边小圆点**：虚拟屏边缘的半透明小圆点（默认在左侧中部）。点一下展开胶囊：左半蓝色同屏切模式（「切到更多空间 / 切到原生 / 切到舒适大字」），右半红色「退出」，再点对应的半边才生效（防误触），4 秒无操作自动收起；拖动圆点可换位置，松手吸附到最近的左/右边缘，位置会被记住。
2. 📱 **系统菜单栏卡片**：点击菜单栏 iPad 图标 › 点击右上角「退出虚拟屏」。
3. ⌨️ **全局快捷键**：按下 `⌃ control + ⌥ option + ⌘ command + 9` 瞬间撤出。
4. 🛑 **直接退出应用**：在弹出面板右下角点击「退出」或在终端 `killall PadDisplay`，虚拟屏由系统底层立即销毁，主屏无缝回归物理屏。

---

## 🧪 调试与自检

PadDisplay 内置了完备的自动化质量验证工具：

```bash
# 1. 代表机型自检（Air 11" / Pro 11" M4+ / Pro 13" M4+ / mini 8.3"）：含 Dock 外侧与同屏切换校验
.build/debug/PadDisplay --selftest

# 2. 高频压力测试：随机进入、快速切换、频繁退出压测 40 轮
.build/debug/PadDisplay --stress 40

# 3. 进程异常退出恢复测试：进入 Air 11" 原生模式并在 5 秒后退出，可配合 kill -9 测试内核回收能力
.build/debug/PadDisplay --enter air-11-native --exit-after 5

# 4. 独立显示器探测工具：查看当前系统所有在线显示器、ID、分辨率与原点坐标
.build/debug/vdprobe --list
```

---

## 🗺️ 路线图 (Roadmap)

- [x] 基于 `CGVirtualDisplay` 的 HiDPI 虚拟屏创建与安全拓扑
- [x] 现代全面屏 iPad 系列预设（Air / Pro / mini）与同屏秒切备用模式
- [x] 原生 SwiftUI 卡片式弹出面板与深浅色自适应
- [x] 程序坞侧边位置自适应拓扑
- [x] 贴边可拖动、防误触的小圆点切换与退出入口
- [x] 全局紧急撤出快捷键 (`⌃⌥⌘9`)
- [x] 自动化自检与混沌压力测试套件
- [ ] 随登录自动启动（基于 `SMAppService`）开关
- [ ] 智能感应 UU 客户端断开连接后自动延时还原模式

---

## 🤝 参与贡献

欢迎对 PadDisplay 进行代码改进或提交建议！在提交代码前，请参阅 [CONTRIBUTING.md](CONTRIBUTING.md)。

- 发现 Bug？欢迎提交 [Issue 报告](https://github.com/Handsomemikezzz/pad-display/issues/new?template=bug_report.md)
- 想要适配新分辨率或新特性？欢迎提交 [功能建议](https://github.com/Handsomemikezzz/pad-display/issues/new?template=feature_request.md)

---

## 📄 开源许可证与致谢

- 本项目基于 **[MIT License](LICENSE)** 开源。
- **致谢与渊源**：
  - 显示拓扑核心代码借鉴并深度重构自 [UUyc companion](https://github.com/aoyamashou/UUyc-companion)（作者 @aoyamashou，采用 MIT 开源协议）。
  - 感谢社区在 macOS `CGVirtualDisplay` 私有显示器接口探索上的开创性研究。
