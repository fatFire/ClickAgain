// [INPUT]: 依赖 AppKit (NSWorkspace, NSRunningApplication)、ApplicationServices (AXUIElement)、CoreGraphics (CGWindowList) 与 DockClickModels
// [OUTPUT]: 提供当前空间可见窗口检测、多窗口并发同时最小化/还原（动画同刻启动）、应用隐藏与全部应用批量同时最小化能力
// [POS]: Core 模块的窗口执行器，被 DockClickEngine 在判定通过后调用
// [PROTOCOL]: Update this header on change, then check GEMINI.md

import AppKit
import ApplicationServices
import CoreGraphics
import Foundation
import os

// ============================================================================
// AX/CG 桥接工具：仅含不可变常量与无共享状态的纯 IPC 函数，可从并发任务安全调用
// ============================================================================

private enum WindowAccessBridge {
    static let fullScreenAttribute = "AXFullScreen"

    static let minimizableSubroles: Set<String> = [
        kAXStandardWindowSubrole,
        kAXDialogSubrole,
        kAXFloatingWindowSubrole,
        kAXSystemFloatingWindowSubrole,
    ]

    /// AXUIElement 的并发桥接包装：AX 客户端 API 是进程间 IPC 句柄，本身可从任意线程调用。
    struct WindowBox: @unchecked Sendable {
        let element: AXUIElement
    }

    enum MinimizeOutcome: Sendable {
        case minimized
        case skipped
        case fullscreen
    }

    // --------------------------------------------------------------------
    // 属性读写原语
    // --------------------------------------------------------------------

    static func copyStringAttribute(_ attribute: String, from element: AXUIElement) -> String? {
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        guard status == .success else { return nil }
        return value as? String
    }

    static func copyBoolAttribute(_ attribute: String, from element: AXUIElement) -> Bool? {
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        guard status == .success else { return nil }
        return (value as? NSNumber)?.boolValue
    }

    /// 在确认属性可写后写入布尔属性值，返回是否写入成功。
    static func setBoolAttribute(_ attribute: String, on element: AXUIElement, to value: Bool) -> Bool {
        var isSettable = DarwinBoolean(false)
        let settableStatus = AXUIElementIsAttributeSettable(
            element,
            attribute as CFString,
            &isSettable
        )
        guard settableStatus == .success, isSettable.boolValue else {
            return false
        }

        let valueRef: CFBoolean = value ? kCFBooleanTrue : kCFBooleanFalse
        return AXUIElementSetAttributeValue(element, attribute as CFString, valueRef) == .success
    }

    // --------------------------------------------------------------------
    // 窗口查询
    // --------------------------------------------------------------------

    /// 判断目标应用在当前桌面空间是否至少存在一个可见普通窗口。
    /// 使用 `.optionOnScreenOnly` 自动感知多桌面（Spaces），避免误操作位于其他空间的应用。
    static func hasVisibleWindowOnCurrentSpace(for pid: pid_t) -> Bool {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let windowList = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return false
        }

        for info in windowList {
            guard let ownerPID = info[kCGWindowOwnerPID as String] as? pid_t,
                  ownerPID == pid else {
                continue
            }

            // 仅统计普通窗口层（Layer 0），排除菜单栏、状态图标与悬浮提示
            let layer = info[kCGWindowLayer as String] as? Int ?? -1
            guard layer == 0 else { continue }

            let alpha = info[kCGWindowAlpha as String] as? Double ?? 1.0
            guard alpha > 0.01 else { continue }

            guard let boundsDict = info[kCGWindowBounds as String] as? [String: Any],
                  let bounds = CGRect(dictionaryRepresentation: boundsDict as CFDictionary),
                  bounds.width > 1,
                  bounds.height > 1 else {
                continue
            }

            return true
        }

        return false
    }

    /// 读取应用的全部 AX 窗口引用（单次 IPC）。
    static func axWindows(ofApplication pid: pid_t) -> [AXUIElement]? {
        let appElement = AXUIElementCreateApplication(pid)
        var windowsRef: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(
            appElement,
            kAXWindowsAttribute as CFString,
            &windowsRef
        )
        guard status == .success, let windows = windowsRef as? [AXUIElement], !windows.isEmpty else {
            return nil
        }
        return windows
    }

    // --------------------------------------------------------------------
    // 单窗口工作单元
    // --------------------------------------------------------------------

    /// 单窗口候选过滤与最小化写入：跳过非标准窗口、已最小化窗口与原生全屏窗口。
    static func minimizeWindow(_ box: WindowBox) -> MinimizeOutcome {
        let window = box.element

        // 跳过非标准窗口（例如 Finder 桌面背景层或不可见辅助面板）
        guard let subrole = copyStringAttribute(kAXSubroleAttribute, from: window),
              minimizableSubroles.contains(subrole) else {
            return .skipped
        }

        // 跳过已经最小化的窗口
        if copyBoolAttribute(kAXMinimizedAttribute, from: window) == true {
            return .skipped
        }

        // 原生全屏窗口不支持 AXMinimized，跳过以避免异常状态
        if copyBoolAttribute(fullScreenAttribute, from: window) == true {
            return .fullscreen
        }

        return setBoolAttribute(kAXMinimizedAttribute, on: window, to: true) ? .minimized : .skipped
    }

    /// 单窗口还原写入：仅在当前确实处于最小化状态时写入 false，重复还原自动幂等跳过。
    static func restoreWindow(_ box: WindowBox) -> Bool {
        let window = box.element
        guard copyBoolAttribute(kAXMinimizedAttribute, from: window) == true else {
            return false
        }
        return setBoolAttribute(kAXMinimizedAttribute, on: window, to: false)
    }

    // --------------------------------------------------------------------
    // 并发批量执行：所有 AXMinimized 写入同刻发出，收起/还原动画同时启动
    // --------------------------------------------------------------------

    /// 并发同时最小化一组窗口，返回成功最小化的窗口列表与“仅剩全屏窗口”诊断。
    static func minimizeWindowsTogether(_ boxes: [WindowBox]) async -> (minimized: [AXUIElement], fullscreenOnly: Bool) {
        guard !boxes.isEmpty else { return ([], false) }

        let outcomes = await withTaskGroup(of: (WindowBox, MinimizeOutcome).self) { group in
            for box in boxes {
                group.addTask { (box, minimizeWindow(box)) }
            }

            var collected: [(WindowBox, MinimizeOutcome)] = []
            for await outcome in group {
                collected.append(outcome)
            }
            return collected
        }

        let minimized = outcomes.filter { $0.1 == .minimized }.map(\.0.element)
        let fullscreenOnly = minimized.isEmpty && outcomes.contains { $0.1 == .fullscreen }
        return (minimized, fullscreenOnly)
    }

    /// 并发同时还原一组窗口，返回实际还原的窗口数量。
    static func restoreWindowsTogether(_ boxes: [WindowBox]) async -> Int {
        guard !boxes.isEmpty else { return 0 }

        return await withTaskGroup(of: Bool.self) { group in
            for box in boxes {
                group.addTask { restoreWindow(box) }
            }

            var restoredCount = 0
            for await succeeded in group where succeeded {
                restoredCount += 1
            }
            return restoredCount
        }
    }
}

// ============================================================================
// 窗口控制器：检测当前空间可见窗口并并发执行最小化、批量最小化或隐藏
// ============================================================================

@MainActor
final class WindowController {
    private static let logger = Logger(subsystem: "com.clickagain.app", category: "WindowController")

    /// 判断目标应用在当前桌面空间是否至少存在一个可见普通窗口。
    func hasVisibleWindowOnCurrentSpace(for pid: pid_t) -> Bool {
        WindowAccessBridge.hasVisibleWindowOnCurrentSpace(for: pid)
    }

    /// 对目标应用执行最小化或隐藏操作，并返回本次实际最小化的窗口引用（供还原登记）。
    /// 多窗口时所有收起动画同时启动，不再逐个错峰播放。
    func performAction(
        _ behavior: MinimizeBehavior,
        on app: NSRunningApplication,
        fallbackToHide: Bool
    ) async -> (result: WindowActionResult, minimizedWindows: [AXUIElement]) {
        guard hasVisibleWindowOnCurrentSpace(for: app.processIdentifier) else {
            return (.skippedNoVisibleWindow, [])
        }

        switch behavior {
        case .hideApplication:
            return (hideApplication(app), [])

        case .minimizeWindows:
            return await minimizeVisibleWindows(of: app, fallbackToHide: fallbackToHide)
        }
    }

    /// 一次性同时最小化所有常规应用在当前空间的可见窗口（跳过自身、排除名单、全屏窗口与不可最小化窗口）。
    /// 跨应用并发派发 IPC，所有窗口在同一瞬间收起。返回逐应用的执行结果与最小化窗口引用，供“再次点击全部还原”。
    func minimizeAllVisibleWindows(
        excludedBundleIdentifiers: Set<String>
    ) async -> (appCount: Int, windowCount: Int, records: [(snapshot: RunningAppSnapshot, windows: [AXUIElement])]) {
        let ownBundleID = Bundle.main.bundleIdentifier?.lowercased()
        let excludedIDs = Set(excludedBundleIdentifiers.map { $0.lowercased() })

        // 预筛选目标应用（NSWorkspace 本地查询，无 IPC），仅向并发任务传递 Sendable 基础值
        let targets = NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap { app -> (pid: pid_t, bundleID: String, name: String?, bundleURL: URL?, hidden: Bool)? in
                guard let bundleID = app.bundleIdentifier,
                      bundleID.lowercased() != ownBundleID,
                      !excludedIDs.contains(bundleID.lowercased()) else {
                    return nil
                }
                return (app.processIdentifier, bundleID, app.localizedName, app.bundleURL, app.isHidden)
            }

        struct AppOutcome: Sendable {
            let snapshot: RunningAppSnapshot
            let windows: [WindowAccessBridge.WindowBox]
        }

        // 跨应用并发处理：每个应用内部再并发写入其全部窗口
        let outcomes = await withTaskGroup(of: AppOutcome?.self) { group in
            for target in targets {
                group.addTask {
                    guard WindowAccessBridge.hasVisibleWindowOnCurrentSpace(for: target.pid) else {
                        return nil
                    }
                    guard let windows = WindowAccessBridge.axWindows(ofApplication: target.pid) else {
                        return nil
                    }

                    let (minimized, _) = await WindowAccessBridge.minimizeWindowsTogether(
                        windows.map(WindowAccessBridge.WindowBox.init)
                    )
                    guard !minimized.isEmpty else { return nil }

                    let snapshot = RunningAppSnapshot(
                        processIdentifier: target.pid,
                        bundleIdentifier: target.bundleID,
                        bundleURL: target.bundleURL,
                        localizedName: target.name,
                        isHidden: target.hidden
                    )
                    return AppOutcome(
                        snapshot: snapshot,
                        windows: minimized.map(WindowAccessBridge.WindowBox.init)
                    )
                }
            }

            var collected: [AppOutcome] = []
            for await outcome in group {
                if let outcome {
                    collected.append(outcome)
                }
            }
            return collected
        }

        var windowCount = 0
        var records: [(snapshot: RunningAppSnapshot, windows: [AXUIElement])] = []
        for outcome in outcomes {
            windowCount += outcome.windows.count
            records.append((snapshot: outcome.snapshot, windows: outcome.windows.map(\.element)))
        }

        return (records.count, windowCount, records)
    }

    /// 并发还原一组由 ClickAgain 最小化的窗口；已被手动还原、已关闭或暂不可写的窗口自动跳过。
    func restoreMinimizedWindows(_ windows: [AXUIElement]) async -> Int {
        await WindowAccessBridge.restoreWindowsTogether(
            windows.map(WindowAccessBridge.WindowBox.init)
        )
    }

    // ========================================================================
    // 最小化与隐藏的具体实现
    // ========================================================================

    private func minimizeVisibleWindows(
        of app: NSRunningApplication,
        fallbackToHide: Bool
    ) async -> (result: WindowActionResult, minimizedWindows: [AXUIElement]) {
        guard let windows = WindowAccessBridge.axWindows(ofApplication: app.processIdentifier) else {
            if fallbackToHide {
                Self.logger.debug("AX 窗口列表不可用，回退为隐藏应用")
                return (hideApplication(app), [])
            }
            return (.skippedNoVisibleWindow, [])
        }

        let (minimized, fullscreenOnly) = await WindowAccessBridge.minimizeWindowsTogether(
            windows.map(WindowAccessBridge.WindowBox.init)
        )

        if !minimized.isEmpty {
            Self.logger.info(
                "已同时最小化 \(app.localizedName ?? "Unknown", privacy: .public) 的 \(minimized.count) 个窗口"
            )
            return (.minimized(windowCount: minimized.count), minimized)
        }

        if fullscreenOnly {
            Self.logger.info("目标应用当前仅存在原生全屏窗口，已跳过最小化")
            return (.skippedFullscreenOnly, [])
        }

        if fallbackToHide {
            Self.logger.debug("目标应用无支持 AXMinimized 的标准窗口，回退为隐藏应用")
            return (hideApplication(app), [])
        }

        return (.skippedNoVisibleWindow, [])
    }

    private func hideApplication(_ app: NSRunningApplication) -> WindowActionResult {
        if app.hide() {
            Self.logger.info("已隐藏应用: \(app.localizedName ?? "Unknown", privacy: .public)")
            return .hidApplication
        }
        return .failed("无法隐藏应用 \(app.localizedName ?? "")")
    }
}
