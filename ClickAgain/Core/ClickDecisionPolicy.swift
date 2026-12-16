// [INPUT]: 依赖 Core/DockClickModels 中的值类型与配置定义
// [OUTPUT]: 提供无副作用的 Dock 左键最小化/还原判定规则、鼠标中键新开窗口判定规则、三层应用匹配算法与屏幕边缘预过滤函数
// [POS]: Core 模块的纯业务逻辑核心，被 DockClickEngine 调用并由 ClickDecisionPolicyTests 覆盖测试
// [PROTOCOL]: Update this header on change, then check GEMINI.md

import CoreGraphics
import Foundation

// ============================================================================
// 纯函数判定引擎（零系统副作用，100% 确定性）
// ============================================================================

enum ClickDecisionPolicy {

    /// 快速判断点击坐标是否位于任意显示器的底/左/右边缘区域，过滤绝大多数屏内普通点击。
    static func isNearAnyScreenEdge(
        point: CGPoint,
        screenBounds: [CGRect],
        margin: CGFloat = 220
    ) -> Bool {
        guard !screenBounds.isEmpty else { return true }
        for rect in screenBounds {
            guard rect.contains(point) else { continue }
            let nearBottom = (rect.maxY - point.y) <= margin
            let nearLeft = (point.x - rect.minX) <= margin
            let nearRight = (rect.maxX - point.x) <= margin
            if nearBottom || nearLeft || nearRight {
                return true
            }
        }
        return false
    }

    /// 三层匹配算法：判断 Dock 图标是否对应给定的正在运行应用。
    /// 1. 优先比较 Bundle Identifier（最可靠，兼容 Safari Cryptex 路径与多语言本地化名称）
    /// 2. 其次比较解析软链接后的标准化 Bundle URL
    /// 3. 最后在双方无冲突 Bundle ID 时回退到应用名称比对
    static func matches(dockItem: DockItemInfo, runningApp: RunningAppSnapshot) -> Bool {
        if let dockBundleID = normalizedIdentifier(dockItem.resolvedBundleIdentifier),
           let appBundleID = normalizedIdentifier(runningApp.bundleIdentifier) {
            return dockBundleID == appBundleID
        }

        if let dockURL = normalizedURL(dockItem.bundleURL),
           let appURL = normalizedURL(runningApp.bundleURL) {
            if dockURL == appURL {
                return true
            }
        }

        if let dockTitle = dockItem.title?.trimmingCharacters(in: .whitespacesAndNewlines),
           let appName = runningApp.localizedName?.trimmingCharacters(in: .whitespacesAndNewlines),
           !dockTitle.isEmpty,
           !appName.isEmpty {
            return dockTitle.localizedCaseInsensitiveCompare(appName) == .orderedSame
        }

        return false
    }

    /// 三层匹配算法：判断两次读取到的 Dock 图标是否指向同一个应用程序。
    static func matches(_ lhs: DockItemInfo, _ rhs: DockItemInfo) -> Bool {
        if let leftBundleID = normalizedIdentifier(lhs.resolvedBundleIdentifier),
           let rightBundleID = normalizedIdentifier(rhs.resolvedBundleIdentifier) {
            return leftBundleID == rightBundleID
        }

        if let leftURL = normalizedURL(lhs.bundleURL),
           let rightURL = normalizedURL(rhs.bundleURL) {
            if leftURL == rightURL {
                return true
            }
        }

        if let leftTitle = lhs.title?.trimmingCharacters(in: .whitespacesAndNewlines),
           let rightTitle = rhs.title?.trimmingCharacters(in: .whitespacesAndNewlines),
           !leftTitle.isEmpty,
           !rightTitle.isEmpty {
            return leftTitle.localizedCaseInsensitiveCompare(rightTitle) == .orderedSame
        }

        return false
    }

    /// 评估鼠标按下事件是否应当进入候选跟踪。
    static func evaluateMouseDown(
        location: CGPoint,
        timestamp: TimeInterval,
        clickCount: Int64,
        modifiers: ModifierMask,
        dockItem: DockItemInfo?,
        frontmostApp: RunningAppSnapshot?,
        hasVisibleWindow: Bool,
        config: ClickPolicyConfig
    ) -> Result<MouseDownRecord, IgnoreReason> {
        guard config.isEnabled else {
            return .failure(.disabled)
        }
        guard modifiers.intersection(.anyBlockingModifier).isEmpty else {
            return .failure(.modifierHeld)
        }
        guard clickCount == 1 else {
            return .failure(.notSingleClick)
        }
        guard let dockItem, dockItem.isApplicationDockItem else {
            return .failure(.notDockApplicationItem)
        }
        guard dockItem.isRunning else {
            return .failure(.appNotRunning)
        }
        guard let frontmostApp, matches(dockItem: dockItem, runningApp: frontmostApp) else {
            return .failure(.notFrontmostApp)
        }
        if let bundleID = normalizedIdentifier(frontmostApp.bundleIdentifier),
           config.excludedBundleIdentifiers.contains(where: { $0.lowercased() == bundleID }) {
            return .failure(.excludedApp)
        }
        guard !frontmostApp.isHidden else {
            return .failure(.appAlreadyHidden)
        }
        guard hasVisibleWindow else {
            return .failure(.noVisibleWindow)
        }

        return .success(
            MouseDownRecord(
                location: location,
                timestamp: timestamp,
                frontmostApp: frontmostApp,
                dockItem: dockItem
            )
        )
    }

    /// 评估鼠标抬起事件是否构成一次有效的“再次点击最小化/隐藏”。
    static func evaluateMouseUp(
        downRecord: MouseDownRecord,
        upLocation: CGPoint,
        upTimestamp: TimeInterval,
        modifiers: ModifierMask,
        releaseDockItem: DockItemInfo?,
        lastTriggeredTimestamp: TimeInterval?,
        config: ClickPolicyConfig
    ) -> ClickDecision {
        guard config.isEnabled else {
            return .ignore(.disabled)
        }
        guard modifiers.intersection(.anyBlockingModifier).isEmpty else {
            return .ignore(.modifierHeld)
        }

        let dragDistance = hypot(
            upLocation.x - downRecord.location.x,
            upLocation.y - downRecord.location.y
        )
        guard dragDistance <= config.maxDragDistance else {
            return .ignore(.dragExceeded)
        }

        let duration = upTimestamp - downRecord.timestamp
        guard duration >= 0, duration <= config.maxClickDuration else {
            return .ignore(.longPressExceeded)
        }

        guard let releaseDockItem,
              releaseDockItem.isApplicationDockItem,
              matches(dockItem: releaseDockItem, runningApp: downRecord.frontmostApp) else {
            return .ignore(.differentDockItemOnRelease)
        }

        if let lastTriggeredTimestamp,
           (upTimestamp - lastTriggeredTimestamp) < config.cooldownInterval {
            return .ignore(.cooldownActive)
        }

        return .perform(target: downRecord.frontmostApp, behavior: config.behavior)
    }

    // ========================================================================
    // 最小化窗口还原判定（再次点击 Dock 图标时一次性还原全部窗口）
    // ========================================================================

    /// 允许进入“还原候选”评估的忽略原因：本次点击不会触发收起动作，
    /// 但被点击的应用可能带有 ClickAgain 最小化的窗口，应进入还原跟踪。
    static let restoreEligibleReasons: Set<IgnoreReason> = [
        .notFrontmostApp,
        .noVisibleWindow,
        .appAlreadyHidden
    ]

    /// 评估一次被忽略的 Dock 按下是否应进入“还原全部窗口”候选跟踪。
    /// 仅当被点击图标对应的应用存在 ClickAgain 登记的最小化窗口时成立。
    static func evaluateRestoreMouseDown(
        location: CGPoint,
        timestamp: TimeInterval,
        clickCount: Int64,
        modifiers: ModifierMask,
        dockItem: DockItemInfo?,
        ignoredReason: IgnoreReason,
        restorableApps: [RunningAppSnapshot],
        config: ClickPolicyConfig
    ) -> Result<RestoreCandidateRecord, IgnoreReason> {
        guard config.isEnabled else {
            return .failure(.disabled)
        }
        guard restoreEligibleReasons.contains(ignoredReason) else {
            return .failure(ignoredReason)
        }
        guard modifiers.intersection(.anyBlockingModifier).isEmpty else {
            return .failure(.modifierHeld)
        }
        guard clickCount == 1 else {
            return .failure(.notSingleClick)
        }
        guard let dockItem, dockItem.isApplicationDockItem else {
            return .failure(.notDockApplicationItem)
        }
        guard dockItem.isRunning else {
            return .failure(.appNotRunning)
        }
        guard let target = restorableApps.first(where: { matches(dockItem: dockItem, runningApp: $0) }) else {
            return .failure(.noTrackedWindows)
        }

        return .success(
            RestoreCandidateRecord(
                location: location,
                timestamp: timestamp,
                targetApp: target,
                dockItem: dockItem
            )
        )
    }

    /// 评估还原候选的抬起事件是否构成一次有效的“还原全部窗口”点击。
    static func evaluateRestoreMouseUp(
        candidateRecord: RestoreCandidateRecord,
        upLocation: CGPoint,
        upTimestamp: TimeInterval,
        modifiers: ModifierMask,
        releaseDockItem: DockItemInfo?,
        config: ClickPolicyConfig
    ) -> Result<RunningAppSnapshot, IgnoreReason> {
        guard config.isEnabled else {
            return .failure(.disabled)
        }
        guard modifiers.intersection(.anyBlockingModifier).isEmpty else {
            return .failure(.modifierHeld)
        }

        let dragDistance = hypot(
            upLocation.x - candidateRecord.location.x,
            upLocation.y - candidateRecord.location.y
        )
        guard dragDistance <= config.maxDragDistance else {
            return .failure(.dragExceeded)
        }

        let duration = upTimestamp - candidateRecord.timestamp
        guard duration >= 0, duration <= config.maxClickDuration else {
            return .failure(.longPressExceeded)
        }

        guard let releaseDockItem,
              releaseDockItem.isApplicationDockItem,
              matches(dockItem: releaseDockItem, runningApp: candidateRecord.targetApp) else {
            return .failure(.differentDockItemOnRelease)
        }

        return .success(candidateRecord.targetApp)
    }

    // ========================================================================
    // 鼠标中键点击 Dock 图标新开窗口判定
    // ========================================================================

    /// 评估鼠标中键按下事件是否应进入“新开窗口”跟踪。
    /// 支持前台应用、后台应用与尚未启动的应用，不要求当前已运行或有可见窗口。
    static func evaluateMiddleMouseDown(
        location: CGPoint,
        timestamp: TimeInterval,
        clickCount: Int64,
        modifiers: ModifierMask,
        dockItem: DockItemInfo?,
        config: ClickPolicyConfig
    ) -> Result<MiddleClickDownRecord, IgnoreReason> {
        guard config.isEnabled else {
            return .failure(.disabled)
        }
        guard config.middleClickNewWindowEnabled else {
            return .failure(.middleClickDisabled)
        }
        guard modifiers.intersection(.anyBlockingModifier).isEmpty else {
            return .failure(.modifierHeld)
        }
        guard clickCount == 1 else {
            return .failure(.notSingleClick)
        }
        guard let dockItem, dockItem.isApplicationDockItem else {
            return .failure(.notDockApplicationItem)
        }

        return .success(
            MiddleClickDownRecord(
                location: location,
                timestamp: timestamp,
                dockItem: dockItem
            )
        )
    }

    /// 评估鼠标中键抬起事件是否构成一次有效的“新开窗口”点击。
    static func evaluateMiddleMouseUp(
        downRecord: MiddleClickDownRecord,
        upLocation: CGPoint,
        upTimestamp: TimeInterval,
        modifiers: ModifierMask,
        releaseDockItem: DockItemInfo?,
        lastTriggeredTimestamp: TimeInterval?,
        config: ClickPolicyConfig
    ) -> Result<DockItemInfo, IgnoreReason> {
        guard config.isEnabled else {
            return .failure(.disabled)
        }
        guard config.middleClickNewWindowEnabled else {
            return .failure(.middleClickDisabled)
        }
        guard modifiers.intersection(.anyBlockingModifier).isEmpty else {
            return .failure(.modifierHeld)
        }

        let dragDistance = hypot(
            upLocation.x - downRecord.location.x,
            upLocation.y - downRecord.location.y
        )
        guard dragDistance <= config.maxDragDistance else {
            return .failure(.dragExceeded)
        }

        let duration = upTimestamp - downRecord.timestamp
        guard duration >= 0, duration <= config.maxClickDuration else {
            return .failure(.longPressExceeded)
        }

        guard let releaseDockItem,
              releaseDockItem.isApplicationDockItem,
              matches(downRecord.dockItem, releaseDockItem) else {
            return .failure(.differentDockItemOnRelease)
        }

        if let lastTriggeredTimestamp,
           (upTimestamp - lastTriggeredTimestamp) < config.cooldownInterval {
            return .failure(.cooldownActive)
        }

        return .success(releaseDockItem)
    }

    // ========================================================================
    // 内部规范化辅助
    // ========================================================================

    private static func normalizedIdentifier(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else {
            return nil
        }
        return trimmed.lowercased()
    }

    private static func normalizedURL(_ url: URL?) -> URL? {
        url?.standardizedFileURL.resolvingSymlinksInPath()
    }
}
