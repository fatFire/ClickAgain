// [INPUT]: 依赖 Observation、AppKit、Core 模块（引擎、权限、ReleaseUpdater、GlobalHotkeyCenter、StatusTrioMonitor 与 StatusTrioIconRenderer）、Storage/PreferencesStore、App/LaunchAtLoginManager
// [OUTPUT]: 提供全局可观察应用状态协调器 AppState，统一驱动菜单栏界面、设置窗口、底层监听引擎、中键新开窗口、iPhone Duo 状态栏图标、全部最小化预设/自定义热键与在线更新流程
// [POS]: App 模块的状态中枢，连接 SwiftUI 视图层、Dock 事件引擎、硬件状态监听器、全局热键与 GitHub Release 更新服务
// [PROTOCOL]: Update this header on change, then check GEMINI.md

import AppKit
import Foundation
import Observation

// ============================================================================
// 全局应用状态协调器
// ============================================================================

@MainActor
@Observable
final class AppState {
    static let githubRepositoryURL = URL(
        string: "https://github.com/\(ReleaseUpdater.repositoryOwner)/\(ReleaseUpdater.repositoryName)"
    )!
    static let inspirationWebsiteURL = URL(string: "https://www.panstanic.com")!

    private let preferences: PreferencesStore
    private let engine: DockClickEngine
    private let launchAtLoginManager: LaunchAtLoginManager
    private let updater: ReleaseUpdater
    private let hotkeyCenter: GlobalHotkeyCenter
    private let statusTrioMonitor: StatusTrioMonitor
    private let isTestEnvironment: Bool

    private var permissionPollingTask: Task<Void, Never>?
    private var updateTask: Task<Void, Never>?

    var isEnabled: Bool {
        didSet {
            preferences.isEnabled = isEnabled
            syncEngineWithCurrentState()
        }
    }

    var behavior: MinimizeBehavior {
        didSet {
            preferences.behavior = behavior
            engine.config = preferences.makePolicyConfig()
        }
    }

    var fallbackToHideWhenUnminimizable: Bool {
        didSet {
            preferences.fallbackToHideWhenUnminimizable = fallbackToHideWhenUnminimizable
            engine.config = preferences.makePolicyConfig()
        }
    }

    var excludedApps: [ExcludedAppEntry] {
        didSet {
            preferences.excludedApps = excludedApps
            engine.config = preferences.makePolicyConfig()
        }
    }

    var minimizeAllHotkeyEnabled: Bool {
        didSet {
            preferences.minimizeAllHotkeyEnabled = minimizeAllHotkeyEnabled
            syncHotkeyRegistration()
        }
    }

    var minimizeAllHotkeyPreset: GlobalHotkeyPreset {
        didSet {
            preferences.minimizeAllHotkeyPreset = minimizeAllHotkeyPreset
            syncHotkeyRegistration()
        }
    }

    var minimizeAllHotkeyUsesCustom: Bool {
        didSet {
            preferences.minimizeAllHotkeyUsesCustom = minimizeAllHotkeyUsesCustom
            syncHotkeyRegistration()
        }
    }

    var minimizeAllCustomHotkey: CustomGlobalHotkey? {
        didSet {
            preferences.minimizeAllCustomHotkey = minimizeAllCustomHotkey
            syncHotkeyRegistration()
        }
    }

    /// 当前组合键注册失败（通常是已被系统或其他应用占用）时为 true，供设置界面提示。
    private(set) var minimizeAllHotkeyRegistrationFailed = false

    var minimizeAllHotkeyDisplaySymbol: String {
        if minimizeAllHotkeyUsesCustom {
            return minimizeAllCustomHotkey?.displaySymbol ?? "未录制"
        }
        return minimizeAllHotkeyPreset.displaySymbol
    }

    var middleClickNewWindowEnabled: Bool {
        didSet {
            preferences.middleClickNewWindowEnabled = middleClickNewWindowEnabled
            engine.config = preferences.makePolicyConfig()
        }
    }

    var menuBarIconStyle: MenuBarIconStyle {
        didSet {
            preferences.menuBarIconStyle = menuBarIconStyle
            syncStatusTrioMonitor()
        }
    }

    var statusTrioIconOptions: StatusTrioIconOptions {
        didSet {
            preferences.statusTrioIconOptions = statusTrioIconOptions
            refreshStatusTrioMenuBarImage()
        }
    }

    private(set) var hasAccessibilityPermission: Bool
    private(set) var engineStatus: EngineStatus = .stopped
    private(set) var lastAction: LastActionRecord?
    private(set) var launchAtLoginEnabled: Bool
    private(set) var launchAtLoginError: String?
    private(set) var updateStatus: UpdateStatus = .idle
    private(set) var statusTrioSnapshot: StatusTrioSnapshot = .preview
    private(set) var statusTrioMenuBarImage: NSImage

    var currentVersionString: String {
        updater.currentVersionString
    }

    init(
        preferences: PreferencesStore = PreferencesStore(),
        launchAtLoginManager: LaunchAtLoginManager = LaunchAtLoginManager(),
        updater: ReleaseUpdater = ReleaseUpdater(),
        isTestEnvironment: Bool = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    ) {
        self.preferences = preferences
        self.launchAtLoginManager = launchAtLoginManager
        self.updater = updater
        self.isTestEnvironment = isTestEnvironment

        self.isEnabled = preferences.isEnabled
        self.behavior = preferences.behavior
        self.fallbackToHideWhenUnminimizable = preferences.fallbackToHideWhenUnminimizable
        self.excludedApps = preferences.excludedApps
        self.minimizeAllHotkeyEnabled = preferences.minimizeAllHotkeyEnabled
        self.minimizeAllHotkeyPreset = preferences.minimizeAllHotkeyPreset
        self.minimizeAllHotkeyUsesCustom = preferences.minimizeAllHotkeyUsesCustom
        self.minimizeAllCustomHotkey = preferences.minimizeAllCustomHotkey
        self.middleClickNewWindowEnabled = preferences.middleClickNewWindowEnabled
        self.menuBarIconStyle = preferences.menuBarIconStyle
        let initialTrioOptions = preferences.statusTrioIconOptions
        self.statusTrioIconOptions = initialTrioOptions
        self.hasAccessibilityPermission = isTestEnvironment ? false : AccessibilityPermission.isTrusted
        self.launchAtLoginEnabled = isTestEnvironment ? false : launchAtLoginManager.isEnabled
        let backingScale = NSScreen.main?.backingScaleFactor ?? 2
        self.statusTrioMenuBarImage = StatusTrioIconRenderer.renderTemplateImage(
            snapshot: .preview,
            options: initialTrioOptions,
            pointSize: 20,
            scale: backingScale
        )

        let policyConfig = preferences.makePolicyConfig()
        self.engine = DockClickEngine(config: policyConfig)

        self.hotkeyCenter = GlobalHotkeyCenter()
        self.statusTrioMonitor = StatusTrioMonitor()

        self.engine.onStatusChange = { [weak self] newStatus in
            self?.engineStatus = newStatus
        }
        self.engine.onActionExecuted = { [weak self] record in
            self?.lastAction = record
        }

        self.hotkeyCenter.onTrigger = { [weak self] in
            self?.engine.performMinimizeAll()
        }

        self.statusTrioMonitor.onSnapshotChange = { [weak self] snapshot in
            guard let self else { return }
            self.statusTrioSnapshot = snapshot
            self.refreshStatusTrioMenuBarImage()
        }

        if !isTestEnvironment {
            syncEngineWithCurrentState()
            syncStatusTrioMonitor()
            if !hasAccessibilityPermission {
                startPermissionPolling()
            }
            scheduleSilentStartupUpdateCheck()
        }
    }

    // ========================================================================
    // 权限检查与引导
    // ========================================================================

    func refreshPermissionStatus() {
        let trusted = AccessibilityPermission.isTrusted
        hasAccessibilityPermission = trusted
        launchAtLoginEnabled = launchAtLoginManager.isEnabled

        if trusted {
            stopPermissionPolling()
        } else {
            startPermissionPolling()
        }
        syncEngineWithCurrentState()
    }

    func requestAccessibilityPermission() {
        _ = AccessibilityPermission.requestPromptIfNeeded()
        AccessibilityPermission.openSystemSettings()
        startPermissionPolling()
    }

    func openAccessibilitySettings() {
        AccessibilityPermission.openSystemSettings()
        startPermissionPolling()
    }

    // ========================================================================
    // GitHub Release 实时检查更新与一键更新
    // ========================================================================

    func checkForUpdates(silentOnFailure: Bool = false) {
        guard !isTestEnvironment else { return }
        if case .downloading = updateStatus { return }
        if case .installing = updateStatus { return }

        updateTask?.cancel()
        if !silentOnFailure {
            updateStatus = .checking
        }

        updateTask = Task { [weak self] in
            guard let self else { return }
            do {
                let release = try await self.updater.fetchLatestRelease()
                guard !Task.isCancelled else { return }
                if let updateInfo = try ReleaseUpdater.evaluate(
                    release: release,
                    currentVersion: self.updater.currentVersion
                ) {
                    self.updateStatus = .updateAvailable(updateInfo)
                } else {
                    self.updateStatus = .upToDate(latestVersion: release.tagName, checkedAt: Date())
                }
            } catch {
                guard !Task.isCancelled else { return }
                if !silentOnFailure {
                    self.updateStatus = .failed(error.localizedDescription)
                }
            }
        }
    }

    func installAvailableUpdate() {
        guard case .updateAvailable(let info) = updateStatus else { return }
        updateTask?.cancel()
        updateStatus = .downloading(progress: 0, targetVersion: info.tagName)

        updateTask = Task { [weak self] in
            guard let self else { return }
            do {
                try await self.updater.downloadAndInstall(
                    update: info,
                    onProgress: { [weak self] progress in
                        self?.updateStatus = .downloading(progress: progress, targetVersion: info.tagName)
                    },
                    onStageInstalling: { [weak self] in
                        self?.updateStatus = .installing(targetVersion: info.tagName)
                    }
                )
            } catch {
                guard !Task.isCancelled else { return }
                self.updateStatus = .failed(error.localizedDescription)
            }
        }
    }

    func openReleasePage() {
        let targetURL = updateStatus.availableUpdate?.releasePageURL ?? ReleaseUpdater.releasesPageURL
        NSWorkspace.shared.open(targetURL)
    }

    func openGitHubRepository() {
        NSWorkspace.shared.open(Self.githubRepositoryURL)
    }

    func openStatusTrioRepository() {
        NSWorkspace.shared.open(StatusTrioIconRenderer.statusTrioRepositoryURL)
    }

    func openInspirationWebsite() {
        NSWorkspace.shared.open(Self.inspirationWebsiteURL)
    }

    func applyStatusTrioPreset(_ preset: StatusTrioPreset) {
        statusTrioIconOptions = preset.options
        menuBarIconStyle = .statusTrio
    }

    private func refreshStatusTrioMenuBarImage() {
        let scale = NSScreen.main?.backingScaleFactor ?? 2
        statusTrioMenuBarImage = StatusTrioIconRenderer.renderTemplateImage(
            snapshot: statusTrioSnapshot,
            options: statusTrioIconOptions,
            pointSize: 20,
            scale: scale
        )
    }

    // ========================================================================
    // 登录自启动与排除名单管理
    // ========================================================================

    func setLaunchAtLogin(_ enabled: Bool) {
        let result = launchAtLoginManager.setEnabled(enabled)
        launchAtLoginEnabled = result.isEnabled
        launchAtLoginError = result.errorMessage
    }

    var launchAtLoginHint: String {
        launchAtLoginError ?? launchAtLoginManager.statusDescription
    }

    func addExcludedApp(bundleIdentifier: String, displayName: String) {
        let normalizedID = bundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedID.isEmpty else { return }
        guard !excludedApps.contains(where: { $0.bundleIdentifier.caseInsensitiveCompare(normalizedID) == .orderedSame }) else {
            return
        }
        excludedApps.append(ExcludedAppEntry(bundleIdentifier: normalizedID, displayName: displayName))
        excludedApps.sort { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
    }

    func removeExcludedApp(bundleIdentifier: String) {
        excludedApps.removeAll { $0.bundleIdentifier.caseInsensitiveCompare(bundleIdentifier) == .orderedSame }
    }

    /// 返回当前正在运行且具有常规 Dock 图标的应用列表，供用户快速加入排除名单。
    func runningRegularApps() -> [ExcludedAppEntry] {
        let ownBundleID = Bundle.main.bundleIdentifier?.lowercased()
        let excludedIDs = Set(excludedApps.map { $0.bundleIdentifier.lowercased() })

        return NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap { app -> ExcludedAppEntry? in
                guard let bundleID = app.bundleIdentifier,
                      bundleID.lowercased() != ownBundleID,
                      !excludedIDs.contains(bundleID.lowercased()) else {
                    return nil
                }
                let name = app.localizedName ?? bundleID
                return ExcludedAppEntry(bundleIdentifier: bundleID, displayName: name)
            }
            .sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
    }

    // ========================================================================
    // 内部引擎同步、权限轮询与静默启动检查
    // ========================================================================

    private func syncEngineWithCurrentState() {
        engine.config = preferences.makePolicyConfig()
        syncHotkeyRegistration()
        guard !isTestEnvironment else { return }

        guard isEnabled else {
            engine.stop()
            return
        }

        guard hasAccessibilityPermission else {
            engine.stop()
            engineStatus = .waitingForPermission
            return
        }

        engine.start()
    }

    /// 全部最小化快捷键：仅在主开关与功能开关均开启且辅助功能已授权时注册
    /// （批量最小化依赖 AXUIElement 写入，权限缺失时注册也无实际效果）。
    private func syncHotkeyRegistration() {
        guard !isTestEnvironment else { return }
        let shouldRegister = isEnabled && minimizeAllHotkeyEnabled && hasAccessibilityPermission
        guard shouldRegister else {
            hotkeyCenter.updateRegistration(preset: nil)
            minimizeAllHotkeyRegistrationFailed = false
            return
        }

        if minimizeAllHotkeyUsesCustom {
            guard let customHotkey = minimizeAllCustomHotkey, customHotkey.isValid else {
                // 已选择自定义但尚未录制：不注册，也不算注册失败。
                hotkeyCenter.updateRegistration(custom: nil)
                minimizeAllHotkeyRegistrationFailed = false
                return
            }
            minimizeAllHotkeyRegistrationFailed = !hotkeyCenter.updateRegistration(custom: customHotkey)
        } else {
            minimizeAllHotkeyRegistrationFailed = !hotkeyCenter.updateRegistration(preset: minimizeAllHotkeyPreset)
        }
    }

    /// 仅当用户切换为 iPhone Duo 信号图标时才启动硬件监听器，默认图标下零额外系统开销。
    private func syncStatusTrioMonitor() {
        guard !isTestEnvironment else { return }
        switch menuBarIconStyle {
        case .classic:
            statusTrioMonitor.stop()
        case .statusTrio:
            statusTrioMonitor.start()
        }
    }

    private func startPermissionPolling() {
        guard !isTestEnvironment, permissionPollingTask == nil else { return }
        permissionPollingTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled, let self else { break }
                if AccessibilityPermission.isTrusted {
                    self.hasAccessibilityPermission = true
                    self.syncEngineWithCurrentState()
                    self.permissionPollingTask = nil
                    break
                }
            }
        }
    }

    private func stopPermissionPolling() {
        permissionPollingTask?.cancel()
        permissionPollingTask = nil
    }

    private func scheduleSilentStartupUpdateCheck() {
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled, let self else { return }
            self.checkForUpdates(silentOnFailure: true)
        }
    }
}
