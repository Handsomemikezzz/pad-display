# PadDisplay Project Rules

## 应用更新与重装策略（`/Applications/PadDisplay.app`）

保持克制、按需重装：不要每次微小改动都覆盖 `/Applications/PadDisplay.app`，仅在存在**重大更新**且整轮开发与验证完成后，再执行重装。

### 1. 需要重装的场景（重大更新）
满足以下任一条件时，应在改动验证完成后重新安装到 `/Applications/PadDisplay.app`：
- **核心显示与安全逻辑变更**：虚拟屏创建/销毁生命周期、显示拓扑与分辨率/刷新率还原、状态机安全、Dock 避让、全局快捷键或系统资源修复（例如 ColorSync ICC 堆积修复）。
- **用户可见功能或预设变更**：新增/调整 iPad 机型与分辨率预设、状态栏菜单栏卡片 UI（`PopoverView.swift` / `StatusBarController.swift`）或交互流程变化。
- **应用包体与打包配置变更**：更新 `assets/AppIcon.icns`、`Info.plist` 字段、Bundle ID、版本号或 `scripts/build-app.sh` 打包逻辑。

### 2. 无需重装的场景（避免频繁重装）
以下情况**不要**触发重装：
- 仅修改文档（`README.md`、`CHANGELOG.md`、`CONTRIBUTING.md`、`SECURITY.md` 等）、`.github/` 模板或工作流、README 展示配图（`assets/banner.jpg`、`assets/*.svg`）、代码注释或独立诊断工具 `vdprobe`。
- 处于连续多步调试或迭代的**中间态**时，不要每改一处就反复重装；应等整轮改动全部验证通过后，再统一重装一次。

### 3. 安全执行与远程会话保护
- 安装命令：`scripts/build-app.sh --install`
- **执行前必须检查是否正在使用虚拟屏**（检查 `~/Library/Application Support/PadDisplay/session.json` 是否存在，或通过 `.build/debug/vdprobe --list` 查看当前是否挂载了 `PadDisplay` 虚拟屏）：
  - **未开启虚拟屏**：可直接运行 `scripts/build-app.sh --install`，并确认新进程上线与 `/Applications/PadDisplay.app` 二进制时间戳已更新。
  - **正在开启虚拟屏（可能正在 iPad 远程操控中）**：`--install` 会终止并重启 `PadDisplay` 进程，导致虚拟屏立即退出、远程画面中断；此时**不要静默重装**，应先提示用户并在征得同意后再执行（或建议用户在本次远程结束后运行 `scripts/build-app.sh --install`）。
