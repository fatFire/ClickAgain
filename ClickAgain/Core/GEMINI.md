# Core/
> L2 | Parent: ../GEMINI.md

Member list
- `DockClickModels.swift`: 领域值类型与枚举（`MinimizeBehavior`、`DockItemInfo`、`RunningAppSnapshot`、`MouseDownRecord`、`RestoreCandidateRecord`、`MiddleClickDownRecord`、`ClickPolicyConfig`、`ClickDecision`、`IgnoreReason`、`EngineStatus`、`WindowActionResult`）
- `ClickDecisionPolicy.swift`: 无副作用纯判定引擎，负责三层应用匹配、屏幕边缘预过滤、左键收起/还原判定与鼠标中键点击 Dock 新开窗口判定
- `AccessibilityPermission.swift`: `AXIsProcessTrusted` 权限查询、系统弹窗申请与辅助功能设置面板跳转
- `DockInspector.swift`: `com.apple.dock` 辅助功能探针，按坐标查询 `AXDockItem` 并缓存解析出的 Bundle Identifier
- `WindowController.swift`: 基于 `CGWindowList` 与 `AXUIElement` 执行多窗口同时最小化/还原、应用隐藏、全部应用批量同刻最小化，以及通过 `NewWindowMenuMatcher` 触发原生菜单栏“新建窗口”（含 `⌘N` 兜底与未运行应用启动）
- `DockClickEngine.swift`: 主 RunLoop 绑定的 `CGEventTap` 监听引擎，捕获左键最小化/一键还原与鼠标中键新开窗口、执行全部最小化批量动作，并自动恢复超时禁用与睡眠唤醒状态
- `GlobalHotkeyCenter.swift`: Carbon `RegisterEventHotKey` 全局快捷键注册中心、`GlobalHotkeyPreset` 预设与 `CustomGlobalHotkey` 自定义组合键模型，为全部最小化提供免 TCC 权限的热键触发
- `ReleaseUpdater.swift`: `SemanticVersion` 版本比较、GitHub Releases 实时检查、流式下载 DMG、静默挂载校验及原子替换重启的一键更新引擎
- `StatusTrioModels.swift`: 菜单栏图标主样式 `MenuBarIconStyle`、多样式组合配置 `StatusTrioIconOptions`（外框形状/中央内容/底部音量/顶部标识）、5 套精选预设 `StatusTrioPreset` 与实时状态快照 `StatusTrioSnapshot`
- `StatusTrioIconRenderer.swift`: Status Trio 多样式菜单栏图标矢量渲染器，支持圆形/圆角方/直角方、四点/弧条音量与 CoreText 居中文字（致谢 Apache-2.0 开源项目 `lingyired/status-trio`）
- `StatusTrioMonitor.swift`: 免额外权限的轻量硬件状态监听器，基于 IOKit、CoreWLAN/Network、CoreAudio 与 Carbon TIS 按需实时采集电量、Wi-Fi 信号、连续音量与当前键盘输入法

[PROTOCOL]: Update this header on change, then check GEMINI.md
