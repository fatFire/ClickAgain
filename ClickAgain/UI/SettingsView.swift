// [INPUT]: 依赖 SwiftUI、AppKit (NSOpenPanel)、UniformTypeIdentifiers、App/AppState、MenuBarIconPickerSection、StatusBadgeView 与 StudioAttributionView
// [OUTPUT]: 提供完整的原生 macOS 偏好设置、权限引导与关于窗口 SettingsView（含中键新开窗口、状态栏图标画廊、全部最小化预设/自定义快捷键录制、实时更新、开源致谢与灵感提供）
// [POS]: UI 模块的深度配置视图，承载所有偏好开关、排除应用列表、辅助功能权限诊断、在线更新与开源致谢
// [PROTOCOL]: Update this header on change, then check GEMINI.md

import AppKit
import Carbon.HIToolbox
import Observation
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    private enum SettingsTab: Hashable {
        case general
        case exclusions
        case permissions
        case about
    }

    @Bindable var appState: AppState
    @State private var selectedTab: SettingsTab = .general
    @State private var runningApps: [ExcludedAppEntry] = []
    @State private var hotkeyRecorder = HotkeyRecorder()

    var body: some View {
        TabView(selection: $selectedTab) {
            generalTab
                .tag(SettingsTab.general)
                .tabItem {
                    Label("通用", systemImage: "slider.horizontal.3")
                }

            exclusionsTab
                .tag(SettingsTab.exclusions)
                .tabItem {
                    Label("排除应用", systemImage: "nosign")
                }

            permissionsTab
                .tag(SettingsTab.permissions)
                .tabItem {
                    Label("权限与状态", systemImage: "lock.shield")
                }

            aboutTab
                .tag(SettingsTab.about)
                .tabItem {
                    Label("关于", systemImage: "info.circle")
                }
        }
        .padding(18)
        .frame(width: 520, height: 500)
        .onDisappear {
            hotkeyRecorder.stop()
        }
        .onAppear {
            appState.refreshPermissionStatus()
            runningApps = appState.runningRegularApps()
            if !appState.hasAccessibilityPermission {
                selectedTab = .permissions
            }
        }
    }

    // ========================================================================
    // 标签 1：通用与行为模式（含中键新开窗口、状态栏图标切换与全部最小化）
    // ========================================================================

    private var generalTab: some View {
        Form {
            Section {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("启用 Dock 再次点击收起")
                            .font(.body)
                        Text("当应用处于前台且有可见窗口时，再次点击其 Dock 图标即可收起")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: $appState.isEnabled)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }

                Picker("触发方式", selection: $appState.behavior) {
                    ForEach(MinimizeBehavior.allCases) { mode in
                        Text(mode.title)
                            .tag(mode)
                    }
                }
                .pickerStyle(.radioGroup)

                Text(appState.behavior.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if appState.behavior == .minimizeWindows {
                    Toggle(isOn: $appState.fallbackToHideWhenUnminimizable) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("不支持最小化时自动回退为隐藏")
                            Text("兼容无标准最小化按钮的应用或自定义面板窗口")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                Text("窗口行为")
            }

            Section {
                Toggle(isOn: $appState.middleClickNewWindowEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("鼠标中键点击 Dock 图标新开窗口")
                        Text("中键点击访达、Safari、Chrome、Edge 等应用图标时自动新建窗口；未运行的应用将直接启动")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("中键快捷操作")
            }

            MenuBarIconPickerSection(appState: appState)

            Section {
                Toggle(isOn: $appState.minimizeAllHotkeyEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("启用“全部最小化”快捷键")
                        Text("按下快捷键将最小化所有应用的可见窗口，跳过全屏窗口与排除名单中的应用")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                if appState.minimizeAllHotkeyEnabled {
                    Picker("快捷键", selection: hotkeySelectionBinding) {
                        ForEach(GlobalHotkeyPreset.allCases) { preset in
                            Text(preset.displaySymbol).tag(preset.rawValue)
                        }
                        Text(customHotkeyPickerTitle).tag("custom")
                    }

                    if appState.minimizeAllHotkeyUsesCustom {
                        HStack {
                            Text("自定义快捷键")
                            Spacer()
                            Button {
                                hotkeyRecorder.toggle { hotkey in
                                    appState.minimizeAllCustomHotkey = hotkey
                                    appState.minimizeAllHotkeyUsesCustom = true
                                }
                            } label: {
                                Text(hotkeyRecorder.isRecording
                                     ? "请按下组合键…"
                                     : (appState.minimizeAllCustomHotkey?.displaySymbol ?? "点击录制"))
                                    .font(.body.monospaced())
                                    .frame(minWidth: 110)
                            }
                            .buttonStyle(.bordered)
                            .tint(hotkeyRecorder.isRecording ? Color.orange : Color.accentColor)

                            if appState.minimizeAllCustomHotkey != nil {
                                Button("恢复默认") {
                                    hotkeyRecorder.stop()
                                    appState.minimizeAllHotkeyPreset = .controlOptionEscape
                                    appState.minimizeAllHotkeyUsesCustom = false
                                }
                            }
                        }

                        Text(hotkeyRecorder.isRecording
                             ? "按下带 ⌘、⌃ 或 ⌥ 的组合键完成录制（可再加 ⇧）；单独按 Esc 取消。"
                             : "点击右侧按钮后直接按键盘录制，至少包含 ⌘、⌃、⌥ 之一。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    if appState.minimizeAllHotkeyRegistrationFailed {
                        Label(
                            "“\(appState.minimizeAllHotkeyDisplaySymbol)”注册失败，可能已被系统或其他应用占用，请换一个组合键。",
                            systemImage: "exclamationmark.triangle.fill"
                        )
                        .font(.caption)
                        .foregroundStyle(.orange)
                    }

                    Text("快捷键受 ClickAgain 主开关与辅助功能权限共同控制，无需额外系统权限；最小化后的窗口可在下次点击其 Dock 图标时一键全部还原。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("全部最小化")
            }

            Section {
                Toggle(isOn: Binding(
                    get: { appState.launchAtLoginEnabled },
                    set: { appState.setLaunchAtLogin($0) }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("登录 macOS 时自动启动")
                        Text(appState.launchAtLoginHint)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("系统集成")
            }
        }
        .formStyle(.grouped)
    }

    private var customHotkeyPickerTitle: String {
        if let customHotkey = appState.minimizeAllCustomHotkey {
            return "自定义（\(customHotkey.displaySymbol)）"
        }
        return "自定义…"
    }

    /// Picker 用字符串标签同时承载三个预设与“自定义”选项。
    private var hotkeySelectionBinding: Binding<String> {
        Binding(
            get: {
                appState.minimizeAllHotkeyUsesCustom
                    ? "custom"
                    : appState.minimizeAllHotkeyPreset.rawValue
            },
            set: { selection in
                hotkeyRecorder.stop()
                if selection == "custom" {
                    appState.minimizeAllHotkeyUsesCustom = true
                } else if let preset = GlobalHotkeyPreset(rawValue: selection) {
                    appState.minimizeAllHotkeyPreset = preset
                    appState.minimizeAllHotkeyUsesCustom = false
                }
            }
        )
    }

    // ========================================================================
    // 标签 2：排除应用名单
    // ========================================================================

    private var exclusionsTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("列表中的应用在点击其 Dock 图标时将保持 macOS 原生行为，不会被自动最小化或隐藏。")
                .font(.caption)
                .foregroundStyle(.secondary)

            if appState.excludedApps.isEmpty {
                ContentUnavailableView(
                    "暂无排除应用",
                    systemImage: "checkmark.circle",
                    description: Text("所有常规应用均可使用再次点击 Dock 图标收起功能")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(appState.excludedApps) { entry in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.displayName)
                                    .font(.body)
                                Text(entry.bundleIdentifier)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(role: .destructive) {
                                appState.removeExcludedApp(bundleIdentifier: entry.bundleIdentifier)
                                runningApps = appState.runningRegularApps()
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                            .help("移除排除")
                        }
                        .padding(.vertical, 2)
                    }
                }
                .listStyle(.inset(alternatesRowBackgrounds: true))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }

            HStack {
                Menu("从正在运行的应用添加") {
                    if runningApps.isEmpty {
                        Text("没有可添加的运行中应用")
                    } else {
                        ForEach(runningApps) { app in
                            Button(app.displayName) {
                                appState.addExcludedApp(
                                    bundleIdentifier: app.bundleIdentifier,
                                    displayName: app.displayName
                                )
                                runningApps = appState.runningRegularApps()
                            }
                        }
                    }
                }
                .onHover { _ in
                    runningApps = appState.runningRegularApps()
                }

                Button("从应用程序选择…") {
                    pickApplicationBundle()
                }

                Spacer()
            }
        }
    }

    // ========================================================================
    // 标签 3：权限向导与运行诊断
    // ========================================================================

    private var permissionsTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("辅助功能权限")
                        .font(.headline)
                    Text(
                        appState.hasAccessibilityPermission
                            ? "已授权，ClickAgain 正在正常监听 Dock 图标点击。"
                            : "尚未授权，请按以下步骤启用权限，无需重启应用。"
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                Spacer()
                StatusBadgeView(status: appState.engineStatus)
            }
            .padding(14)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 10) {
                stepRow(
                    number: "1",
                    title: "打开“系统设置 → 隐私与安全性 → 辅助功能”",
                    detail: "点击下方按钮可直接跳转至辅助功能授权列表。"
                )
                stepRow(
                    number: "2",
                    title: "勾选开启 ClickAgain",
                    detail: "若列表中尚未出现 ClickAgain，可点击左下角“+”手动添加应用。"
                )
                stepRow(
                    number: "3",
                    title: "自动生效",
                    detail: "授权完成后状态会自动变为“运行中”，点击任意前台应用的 Dock 图标即可体验。"
                )
            }

            if let lastAction = appState.lastAction {
                HStack(spacing: 8) {
                    Image(systemName: "clock")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("最近操作：\(actionSummaryText(for: lastAction))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 8))
            }

            Spacer()

            HStack {
                Button("请求并打开系统设置") {
                    appState.requestAccessibilityPermission()
                }
                .buttonStyle(.borderedProminent)

                Button("重新检测权限") {
                    appState.refreshPermissionStatus()
                }
                .buttonStyle(.bordered)

                Spacer()
            }
        }
    }

    // ========================================================================
    // 标签 4：软件介绍、实时更新与开源致谢
    // ========================================================================

    private var aboutTab: some View {
        ScrollView {
            VStack(spacing: 12) {
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 60, height: 60)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .shadow(color: .black.opacity(0.10), radius: 5, y: 2.5)
                    .padding(.top, 4)

                VStack(spacing: 3) {
                    Text("ClickAgain")
                        .font(.title3.weight(.semibold))
                    Text("当前版本 v\(appVersionText)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text("再次点击程序坞（Dock）中已激活应用的图标，即可自动最小化窗口或隐藏到后台，亦支持鼠标中键快速新开窗口。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 20)

                HStack(spacing: 12) {
                    StudioAttributionView(font: .caption)

                    Button {
                        appState.openGitHubRepository()
                    } label: {
                        Label("GitHub 点个 Star", systemImage: "star.fill")
                            .font(.caption.weight(.medium))
                    }
                    .buttonStyle(.bordered)
                    .tint(.orange)
                    .controlSize(.small)
                }

                aboutUpdateCard

                openSourceAttributionCard
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity)
        }
    }

    private var openSourceAttributionCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "heart.text.square.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.pink)
                Text("开源致谢")
                    .font(.caption.weight(.semibold))
                Spacer()
            }

            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 2.5) {
                    HStack(spacing: 6) {
                        Text("Status Trio")
                            .font(.caption.weight(.semibold))
                        Text("Apache-2.0")
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(.quaternary.opacity(0.8), in: Capsule())
                    }

                    Text("Copyright 2026 lingyired · iPhone Duo 融合状态栏图标与多样式几何设计改编自 lingyired/status-trio。")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 6)

                Button {
                    appState.openStatusTrioRepository()
                } label: {
                    Text("访问项目 ↗")
                        .font(.caption2.weight(.medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }

            Divider()
                .opacity(0.4)

            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 2.5) {
                    HStack(spacing: 6) {
                        Text("Panstanic")
                            .font(.caption.weight(.semibold))
                        Text("灵感提供")
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(.quaternary.opacity(0.8), in: Capsule())
                    }

                    Text("产品体验细节与创意灵感来源。")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 6)

                Button {
                    appState.openInspirationWebsite()
                } label: {
                    Text("访问网站 ↗")
                        .font(.caption2.weight(.medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }
        }
        .padding(12)
        .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    @ViewBuilder
    private var aboutUpdateCard: some View {
        VStack(spacing: 8) {
            switch appState.updateStatus {
            case .idle:
                HStack {
                    Text("实时连接 GitHub Releases 检查最新版本")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("检查更新") {
                        appState.checkForUpdates()
                    }
                    .controlSize(.small)
                }

            case .checking:
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text("正在查询 GitHub 最新 Release…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                }

            case .upToDate(let latestVersion, _):
                HStack {
                    Label("已是最新版本（\(latestVersion)）", systemImage: "checkmark.circle.fill")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.green)
                    Spacer()
                    Button("重新检查") {
                        appState.checkForUpdates()
                    }
                    .controlSize(.small)
                }

            case .updateAvailable(let info):
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Label("发现新版本 \(info.tagName)", systemImage: "sparkles")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.accentColor)
                        Spacer()
                        Button("查看说明") {
                            appState.openReleasePage()
                        }
                        .buttonStyle(.link)
                        .font(.caption)
                        Button("一键更新") {
                            appState.installAvailableUpdate()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                    if !info.releaseNotes.isEmpty {
                        Text(info.releaseNotes)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }

            case .downloading(let progress, let targetVersion):
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("正在下载 \(targetVersion)…")
                            .font(.caption.weight(.medium))
                        Spacer()
                        Text("\(Int((progress * 100).rounded()))%")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    ProgressView(value: progress)
                        .progressViewStyle(.linear)
                }

            case .installing(let targetVersion):
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text("正在校验并安装 \(targetVersion)，完成后将自动重启…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                }

            case .failed(let message):
                HStack(spacing: 8) {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .lineLimit(2)
                    Spacer()
                    Button("重试") {
                        appState.checkForUpdates()
                    }
                    .controlSize(.small)
                }
            }
        }
        .padding(12)
        .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var appVersionText: String {
        let shortVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.1.1"
        let buildNumber = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "6"
        return "\(shortVersion) (\(buildNumber))"
    }

    private func actionSummaryText(for record: LastActionRecord) -> String {
        switch record.result {
        case .minimized(let count):
            "已最小化 \(record.appName)（\(count) 个窗口）"
        case .hidApplication:
            "已隐藏 \(record.appName)"
        case .skippedNoVisibleWindow:
            "\(record.appName) 当前无可见窗口"
        case .skippedFullscreenOnly:
            "已跳过全屏窗口 \(record.appName)"
        case .restored(let count):
            "已还原 \(record.appName)（\(count) 个窗口）"
        case .openedNewWindow:
            "已为 \(record.appName) 新建窗口"
        case .failed:
            "操作 \(record.appName) 失败"
        }
    }

    private func stepRow(number: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number)
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 20, height: 20)
                .background(Color.accentColor, in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func pickApplicationBundle() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.applicationBundle]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.directoryURL = URL(fileURLWithPath: "/Applications")

        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let bundle = Bundle(url: url),
              let bundleID = bundle.bundleIdentifier else {
            return
        }
        let displayName = (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (bundle.object(forInfoDictionaryKey: "CFBundleName") as? String)
            ?? url.deletingPathExtension().lastPathComponent

        appState.addExcludedApp(bundleIdentifier: bundleID, displayName: displayName)
        runningApps = appState.runningRegularApps()
    }
}


// ============================================================================
// 自定义快捷键录制器（本地 keyDown 监听，不需要额外系统权限）
// ============================================================================

@MainActor
@Observable
final class HotkeyRecorder {
    private(set) var isRecording = false
    private var eventMonitor: Any?
    private var onCapture: ((CustomGlobalHotkey) -> Void)?

    func toggle(onCapture: @escaping (CustomGlobalHotkey) -> Void) {
        if isRecording {
            stop()
        } else {
            start(onCapture: onCapture)
        }
    }

    func start(onCapture: @escaping (CustomGlobalHotkey) -> Void) {
        stop()
        self.onCapture = onCapture
        isRecording = true
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            MainActor.assumeIsolated {
                self?.handle(event)
            }
            // 录制期间吞掉按键，避免组合键同时触发设置窗口里的其他操作。
            return nil
        }
    }

    func stop() {
        if let eventMonitor {
            NSEvent.removeMonitor(eventMonitor)
        }
        eventMonitor = nil
        onCapture = nil
        isRecording = false
    }

    private func handle(_ event: NSEvent) {
        let flags = event.modifierFlags.intersection([.command, .control, .option, .shift])

        // 单独按 Esc 取消；带修饰键的 Esc 本身仍可录制为组合键。
        if Int(event.keyCode) == kVK_Escape, flags.isEmpty {
            stop()
            return
        }

        let carbonModifiers = CustomGlobalHotkey.carbonModifiers(from: flags)
        let hotkey = CustomGlobalHotkey(
            keyCode: UInt32(event.keyCode),
            carbonModifiers: carbonModifiers,
            keyDisplayName: CustomGlobalHotkey.keyDisplayName(
                keyCode: event.keyCode,
                charactersIgnoringModifiers: event.charactersIgnoringModifiers
            )
        )
        guard hotkey.isValid else {
            // 没有 ⌘/⌃/⌥ 时继续等待，避免把普通按键设成全局热键。
            return
        }

        let capture = onCapture
        stop()
        capture?(hotkey)
    }
}
