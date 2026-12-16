// [INPUT]: 依赖 CoreGraphics (CGEventTap)、AppKit (NSWorkspace)、DockInspector、WindowController 与 ClickDecisionPolicy
// [OUTPUT]: 提供全局鼠标事件监听引擎 DockClickEngine：捕获 Dock 左键单击触发多窗口同时最小化/隐藏、同刻一键还原、鼠标中键点击 Dock 新开窗口与全部最小化批量动作
// [POS]: Core 模块的运行时编排器，由 AppState 持有并控制启停，另由 GlobalHotkeyCenter 触发 performMinimizeAll
// [PROTOCOL]: Update this header on change, then check GEMINI.md

import AppKit
import CoreGraphics
import Foundation
import os

// ============================================================================
// 全局 Dock 点击监听引擎
// ============================================================================

@MainActor
final class DockClickEngine {
    private static let logger = Logger(subsystem: "com.clickagain.app", category: "DockClickEngine")

    /// 在鼠标抬起后短暂延迟执行，让 Dock 先完成自身的按压态复原与常规处理，避免状态卡滞。
    private static let postClickExecutionDelay: Duration = .milliseconds(45)

    private let dockInspector: DockInspector
    private let windowController: WindowController

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var wakeObserver: NSObjectProtocol?

    private var pendingDownRecord: MouseDownRecord?
    private var lastTriggeredByPID: [pid_t: TimeInterval] = [:]
    private var pendingExecutionTask: Task<Void, Never>?
    private var pendingRestoreCandidate: RestoreCandidateRecord?
    private var pendingRestoreTask: Task<Void, Never>?
    private var pendingMiddleDownRecord: MiddleClickDownRecord?
    private var lastMiddleTriggeredByKey: [String: TimeInterval] = [:]
    private var pendingMiddleExecutionTask: Task<Void, Never>?
    private var minimizeAllTask: Task<Void, Never>?

    /// 登记由 ClickAgain 最小化的窗口，用于“再次点击 Dock 图标时一次性全部还原”。
    private struct RestorableApp {
        var snapshot: RunningAppSnapshot
        var windows: [AXUIElement]
    }

    private var restorableApps: [pid_t: RestorableApp] = [:]

    private(set) var status: EngineStatus = .stopped {
        didSet {
            if status != oldValue {
                onStatusChange?(status)
            }
        }
    }

    var config: ClickPolicyConfig
    var onStatusChange: ((EngineStatus) -> Void)?
    var onActionExecuted: ((LastActionRecord) -> Void)?

    init(
        config: ClickPolicyConfig = .default,
        dockInspector: DockInspector = DockInspector(),
        windowController: WindowController = WindowController()
    ) {
        self.config = config
        self.dockInspector = dockInspector
        self.windowController = windowController
    }

    // ========================================================================
    // 生命周期控制：启动、停止与睡眠唤醒恢复
    // ========================================================================

    func start() {
        guard AccessibilityPermission.isTrusted else {
            stopEventTapOnly()
            status = .waitingForPermission
            return
        }

        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: true)
            status = .running
            return
        }

        let mask =
            (CGEventMask(1) << CGEventType.leftMouseDown.rawValue)
            | (CGEventMask(1) << CGEventType.leftMouseUp.rawValue)
            | (CGEventMask(1) << CGEventType.otherMouseDown.rawValue)
            | (CGEventMask(1) << CGEventType.otherMouseUp.rawValue)

        let userInfo = Unmanaged.passUnretained(self).toOpaque()

        // 使用 .defaultTap 仅依赖单一“辅助功能”权限（避免额外索要“输入监控”权限），
        // 回调中始终原样透传事件，绝不阻塞或吞掉系统点击。
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .tailAppendEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: Self.eventTapCallback,
            userInfo: userInfo
        ) else {
            Self.logger.error("创建 CGEventTap 失败")
            status = .failed("无法创建全局事件监听，请检查辅助功能权限并重试")
            return
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        eventTap = tap
        runLoopSource = source
        installWakeObserver()
        status = .running
        Self.logger.info("DockClickEngine 已启动")
    }

    func stop() {
        pendingExecutionTask?.cancel()
        pendingExecutionTask = nil
        pendingRestoreTask?.cancel()
        pendingRestoreTask = nil
        pendingMiddleExecutionTask?.cancel()
        pendingMiddleExecutionTask = nil
        minimizeAllTask?.cancel()
        minimizeAllTask = nil
        pendingDownRecord = nil
        pendingRestoreCandidate = nil
        pendingMiddleDownRecord = nil
        removeWakeObserver()
        stopEventTapOnly()
        status = .stopped
        Self.logger.info("DockClickEngine 已停止")
    }

    private func stopEventTapOnly() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        eventTap = nil
        runLoopSource = nil
    }

    private func installWakeObserver() {
        guard wakeObserver == nil else { return }
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.handleSystemWake()
            }
        }
    }

    private func removeWakeObserver() {
        if let wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
            self.wakeObserver = nil
        }
    }

    private func handleSystemWake() {
        dockInspector.invalidateDockCache()
        pendingDownRecord = nil
        pendingRestoreCandidate = nil
        pendingMiddleDownRecord = nil
        guard config.isEnabled, AccessibilityPermission.isTrusted else { return }
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: true)
            Self.logger.info("系统唤醒后已重新激活 CGEventTap")
        } else {
            start()
        }
    }

    // ========================================================================
    // CGEventTap C 回调桥接（绑定于主 RunLoop）
    // ========================================================================

    private static let eventTapCallback: CGEventTapCallBack = { _, type, event, userInfo in
        guard let userInfo else {
            return Unmanaged.passUnretained(event)
        }

        // 在进入 MainActor 前将非 Sendable 的 CGEvent 提取为纯值类型，满足 Swift 6 零数据竞争检查
        let location = event.location
        let modifiers = ModifierMask(cgEventFlags: event.flags)
        let clickCount = event.getIntegerValueField(.mouseEventClickState)
        let buttonNumber = event.getIntegerValueField(.mouseEventButtonNumber)

        let engine = Unmanaged<DockClickEngine>.fromOpaque(userInfo).takeUnretainedValue()
        MainActor.assumeIsolated {
            engine.handleEventPayload(
                type: type,
                location: location,
                modifiers: modifiers,
                clickCount: clickCount,
                buttonNumber: buttonNumber
            )
        }
        return Unmanaged.passUnretained(event)
    }

    private func handleEventPayload(
        type: CGEventType,
        location: CGPoint,
        modifiers: ModifierMask,
        clickCount: Int64,
        buttonNumber: Int64
    ) {
        // 关键容错：系统在超时或负载高峰时可能临时禁用 EventTap，必须立即恢复
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
                Self.logger.warning("EventTap 被系统暂时禁用，已自动重新启用")
            }
            pendingDownRecord = nil
            pendingRestoreCandidate = nil
            pendingMiddleDownRecord = nil
            return
        }

        switch type {
        case .leftMouseDown:
            handleLeftMouseDown(location: location, modifiers: modifiers, clickCount: clickCount)
        case .leftMouseUp:
            handleLeftMouseUp(location: location, modifiers: modifiers)
        case .otherMouseDown where buttonNumber == 2:
            handleMiddleMouseDown(location: location, modifiers: modifiers, clickCount: clickCount)
        case .otherMouseUp where buttonNumber == 2:
            handleMiddleMouseUp(location: location, modifiers: modifiers)
        default:
            break
        }
    }

    // ========================================================================
    // 鼠标按下与抬起的状态机处理
    // ========================================================================

    private func handleLeftMouseDown(location: CGPoint, modifiers: ModifierMask, clickCount: Int64) {
        pendingDownRecord = nil
        pendingRestoreCandidate = nil

        guard config.isEnabled else { return }

        let screenBounds = dockInspector.activeDisplayBounds()
        guard ClickDecisionPolicy.isNearAnyScreenEdge(point: location, screenBounds: screenBounds) else {
            return
        }

        let dockItem = dockInspector.dockItem(at: location)
        let frontmostSnapshot = currentFrontmostAppSnapshot()
        let hasVisibleWindow = frontmostSnapshot.map {
            windowController.hasVisibleWindowOnCurrentSpace(for: $0.processIdentifier)
        } ?? false

        let downTimestamp = ProcessInfo.processInfo.systemUptime
        let evaluation = ClickDecisionPolicy.evaluateMouseDown(
            location: location,
            timestamp: downTimestamp,
            clickCount: clickCount,
            modifiers: modifiers,
            dockItem: dockItem,
            frontmostApp: frontmostSnapshot,
            hasVisibleWindow: hasVisibleWindow,
            config: config
        )

        switch evaluation {
        case .success(let record):
            pendingDownRecord = record
        case .failure(let reason):
            if dockItem?.isApplicationDockItem == true {
                Self.logger.debug("忽略 Dock 按下: \(reason.rawValue, privacy: .public)")
            }
            evaluateRestoreCandidate(
                location: location,
                timestamp: downTimestamp,
                clickCount: clickCount,
                modifiers: modifiers,
                dockItem: dockItem,
                ignoredReason: reason
            )
        }
    }

    private func handleLeftMouseUp(location: CGPoint, modifiers: ModifierMask) {
        if let downRecord = pendingDownRecord {
            pendingDownRecord = nil
            concludeMinimizeClick(
                downRecord: downRecord,
                upLocation: location,
                modifiers: modifiers
            )
            return
        }

        guard let candidate = pendingRestoreCandidate else { return }
        pendingRestoreCandidate = nil

        let upTimestamp = ProcessInfo.processInfo.systemUptime
        let releaseDockItem = dockInspector.dockItem(at: location)

        let decision = ClickDecisionPolicy.evaluateRestoreMouseUp(
            candidateRecord: candidate,
            upLocation: location,
            upTimestamp: upTimestamp,
            modifiers: modifiers,
            releaseDockItem: releaseDockItem,
            config: config
        )

        switch decision {
        case .success(let target):
            scheduleRestore(for: target)
        case .failure(let reason):
            Self.logger.debug("忽略还原点击: \(reason.rawValue, privacy: .public)")
        }
    }

    private func concludeMinimizeClick(
        downRecord: MouseDownRecord,
        upLocation: CGPoint,
        modifiers: ModifierMask
    ) {
        let upTimestamp = ProcessInfo.processInfo.systemUptime
        let releaseDockItem = dockInspector.dockItem(at: upLocation)
        let lastTriggered = lastTriggeredByPID[downRecord.frontmostApp.processIdentifier]

        let decision = ClickDecisionPolicy.evaluateMouseUp(
            downRecord: downRecord,
            upLocation: upLocation,
            upTimestamp: upTimestamp,
            modifiers: modifiers,
            releaseDockItem: releaseDockItem,
            lastTriggeredTimestamp: lastTriggered,
            config: config
        )

        switch decision {
        case .perform(let target, let behavior):
            lastTriggeredByPID[target.processIdentifier] = upTimestamp
            scheduleWindowAction(for: target, behavior: behavior)

        case .ignore(let reason):
            Self.logger.debug("忽略 Dock 抬起: \(reason.rawValue, privacy: .public)")
        }
    }

    private func scheduleWindowAction(for target: RunningAppSnapshot, behavior: MinimizeBehavior) {
        pendingExecutionTask?.cancel()
        let fallbackToHide = config.fallbackToHideWhenUnminimizable

        pendingExecutionTask = Task { [weak self] in
            try? await Task.sleep(for: Self.postClickExecutionDelay)
            guard !Task.isCancelled, let self else { return }

            // 再次确认目标应用仍为当前活跃应用，防止极短时间内已切换窗口
            guard let frontmost = NSWorkspace.shared.frontmostApplication,
                  frontmost.processIdentifier == target.processIdentifier else {
                return
            }

            let (result, minimizedWindows) = await self.windowController.performAction(
                behavior,
                on: frontmost,
                fallbackToHide: fallbackToHide
            )

            self.registerMinimizedWindows(minimizedWindows, snapshot: target)

            let record = LastActionRecord(
                appName: frontmost.localizedName ?? target.localizedName ?? "未知应用",
                bundleIdentifier: frontmost.bundleIdentifier ?? target.bundleIdentifier,
                result: result,
                timestamp: Date()
            )
            self.onActionExecuted?(record)
        }
    }

    // ========================================================================
    // 鼠标中键点击 Dock 图标：新开一个窗口
    // ========================================================================

    private func handleMiddleMouseDown(location: CGPoint, modifiers: ModifierMask, clickCount: Int64) {
        pendingMiddleDownRecord = nil

        guard config.isEnabled, config.middleClickNewWindowEnabled else { return }

        let screenBounds = dockInspector.activeDisplayBounds()
        guard ClickDecisionPolicy.isNearAnyScreenEdge(point: location, screenBounds: screenBounds) else {
            return
        }

        let dockItem = dockInspector.dockItem(at: location)
        let downTimestamp = ProcessInfo.processInfo.systemUptime
        let evaluation = ClickDecisionPolicy.evaluateMiddleMouseDown(
            location: location,
            timestamp: downTimestamp,
            clickCount: clickCount,
            modifiers: modifiers,
            dockItem: dockItem,
            config: config
        )

        switch evaluation {
        case .success(let record):
            pendingMiddleDownRecord = record
        case .failure(let reason):
            if dockItem?.isApplicationDockItem == true {
                Self.logger.debug("忽略中键 Dock 按下: \(reason.rawValue, privacy: .public)")
            }
        }
    }

    private func handleMiddleMouseUp(location: CGPoint, modifiers: ModifierMask) {
        guard let downRecord = pendingMiddleDownRecord else { return }
        pendingMiddleDownRecord = nil

        let upTimestamp = ProcessInfo.processInfo.systemUptime
        let releaseDockItem = dockInspector.dockItem(at: location)
        let cooldownKey = middleClickCooldownKey(for: downRecord.dockItem)
        let lastTriggered = lastMiddleTriggeredByKey[cooldownKey]

        let evaluation = ClickDecisionPolicy.evaluateMiddleMouseUp(
            downRecord: downRecord,
            upLocation: location,
            upTimestamp: upTimestamp,
            modifiers: modifiers,
            releaseDockItem: releaseDockItem,
            lastTriggeredTimestamp: lastTriggered,
            config: config
        )

        switch evaluation {
        case .success(let targetDockItem):
            lastMiddleTriggeredByKey[cooldownKey] = upTimestamp
            scheduleMiddleClickNewWindow(for: targetDockItem)
        case .failure(let reason):
            Self.logger.debug("忽略中键 Dock 抬起: \(reason.rawValue, privacy: .public)")
        }
    }

    private func scheduleMiddleClickNewWindow(for dockItem: DockItemInfo) {
        pendingMiddleExecutionTask?.cancel()
        pendingMiddleExecutionTask = Task { [weak self] in
            try? await Task.sleep(for: Self.postClickExecutionDelay)
            guard !Task.isCancelled, let self else { return }

            let outcome = await self.windowController.openNewWindow(for: dockItem)
            let record = LastActionRecord(
                appName: outcome.appName,
                bundleIdentifier: outcome.bundleIdentifier,
                result: outcome.result,
                timestamp: Date()
            )
            self.onActionExecuted?(record)
        }
    }

    private func middleClickCooldownKey(for dockItem: DockItemInfo) -> String {
        if let bundleID = dockItem.resolvedBundleIdentifier?.lowercased(), !bundleID.isEmpty {
            return bundleID
        }
        if let url = dockItem.bundleURL?.standardizedFileURL.path, !url.isEmpty {
            return url
        }
        return dockItem.title?.lowercased() ?? "unknown"
    }

    // ========================================================================
    // 全部最小化（全局快捷键入口）
    // ========================================================================

    /// 最小化所有常规应用在当前空间的可见窗口（跨应用并发派发，全部窗口同刻收起），并登记结果供后续一键还原。
    func performMinimizeAll() {
        guard config.isEnabled else { return }
        guard minimizeAllTask == nil else { return }

        minimizeAllTask = Task { [weak self] in
            guard let self else { return }
            defer { self.minimizeAllTask = nil }

            let outcome = await self.windowController.minimizeAllVisibleWindows(
                excludedBundleIdentifiers: self.config.excludedBundleIdentifiers
            )

            for entry in outcome.records {
                self.registerMinimizedWindows(entry.windows, snapshot: entry.snapshot)
            }

            guard outcome.windowCount > 0 else { return }

            Self.logger.info(
                "全部最小化：共同时最小化 \(outcome.appCount) 个应用的 \(outcome.windowCount) 个窗口"
            )
            self.onActionExecuted?(
                LastActionRecord(
                    appName: "全部应用",
                    bundleIdentifier: nil,
                    result: .minimized(windowCount: outcome.windowCount),
                    timestamp: Date()
                )
            )
        }
    }

    // ========================================================================
    // 最小化窗口登记与还原
    // ========================================================================

    /// 评估被忽略的 Dock 按下是否命中“存在 ClickAgain 最小化窗口”的应用图标。
    private func evaluateRestoreCandidate(
        location: CGPoint,
        timestamp: TimeInterval,
        clickCount: Int64,
        modifiers: ModifierMask,
        dockItem: DockItemInfo?,
        ignoredReason: IgnoreReason
    ) {
        pruneTerminatedApps()

        let result = ClickDecisionPolicy.evaluateRestoreMouseDown(
            location: location,
            timestamp: timestamp,
            clickCount: clickCount,
            modifiers: modifiers,
            dockItem: dockItem,
            ignoredReason: ignoredReason,
            restorableApps: restorableApps.values.map(\.snapshot),
            config: config
        )

        switch result {
        case .success(let record):
            pendingRestoreCandidate = record
        case .failure(let reason):
            if dockItem?.isApplicationDockItem == true {
                Self.logger.debug("忽略还原按下: \(reason.rawValue, privacy: .public)")
            }
        }
    }

    /// 在抬起并确认后延迟还原，让 Dock 先完成自身的激活与单窗恢复处理。
    private func scheduleRestore(for target: RunningAppSnapshot) {
        pendingRestoreTask?.cancel()
        guard let entry = restorableApps[target.processIdentifier] else { return }
        let windows = entry.windows

        pendingRestoreTask = Task { [weak self] in
            try? await Task.sleep(for: Self.postClickExecutionDelay)
            guard !Task.isCancelled, let self else { return }

            let restoredCount = await self.windowController.restoreMinimizedWindows(windows)
            self.restorableApps.removeValue(forKey: target.processIdentifier)

            guard restoredCount > 0 else { return }

            Self.logger.info(
                "已还原 \(target.localizedName ?? "Unknown", privacy: .public) 的 \(restoredCount) 个窗口"
            )
            self.onActionExecuted?(
                LastActionRecord(
                    appName: target.localizedName ?? "未知应用",
                    bundleIdentifier: target.bundleIdentifier,
                    result: .restored(windowCount: restoredCount),
                    timestamp: Date()
                )
            )
        }
    }

    /// 登记新一批由 ClickAgain 最小化的窗口；同一应用重复触发时合并追加并刷新快照。
    private func registerMinimizedWindows(_ windows: [AXUIElement], snapshot: RunningAppSnapshot) {
        guard !windows.isEmpty else { return }

        if var existing = restorableApps[snapshot.processIdentifier] {
            existing.windows.append(contentsOf: windows)
            if existing.windows.count > Self.restorableWindowsPerAppLimit {
                existing.windows.removeFirst(existing.windows.count - Self.restorableWindowsPerAppLimit)
            }
            existing.snapshot = snapshot
            restorableApps[snapshot.processIdentifier] = existing
        } else {
            restorableApps[snapshot.processIdentifier] = RestorableApp(snapshot: snapshot, windows: windows)
        }

        if restorableApps.count > Self.restorableAppsLimit {
            restorableApps.removeAll(keepingCapacity: true)
        }
    }

    /// 清理已退出进程的登记项，防止 PID 复用或应用重启后误还原。
    private func pruneTerminatedApps() {
        guard !restorableApps.isEmpty else { return }
        let runningPIDs = Set(NSWorkspace.shared.runningApplications.map(\.processIdentifier))
        restorableApps = restorableApps.filter { runningPIDs.contains($0.key) }
    }

    private static let restorableWindowsPerAppLimit = 64
    private static let restorableAppsLimit = 24

    private func currentFrontmostAppSnapshot() -> RunningAppSnapshot? {
        guard let app = NSWorkspace.shared.frontmostApplication else {
            return nil
        }
        return RunningAppSnapshot(
            processIdentifier: app.processIdentifier,
            bundleIdentifier: app.bundleIdentifier,
            bundleURL: app.bundleURL,
            localizedName: app.localizedName,
            isHidden: app.isHidden
        )
    }
}
