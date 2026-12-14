// [INPUT]: 依赖 Carbon.HIToolbox (RegisterEventHotKey)、AppKit 与 os.Logger
// [OUTPUT]: 提供免系统权限的 Carbon 全局快捷键注册中心与“全部最小化”快捷键预设模型
// [POS]: Core 模块的全局热键子系统，由 AppState 注册并在按下时回调 DockClickEngine.performMinimizeAll
// [PROTOCOL]: Update this header on change, then check GEMINI.md

import AppKit
import Carbon.HIToolbox
import Foundation
import os

// ============================================================================
// 全部最小化快捷键预设（固定组合键，无需任何 TCC 系统权限）
// ============================================================================

enum GlobalHotkeyPreset: String, CaseIterable, Identifiable, Codable, Sendable {
    /// ⌃⌥Esc：贴近直觉的默认组合，系统与常见应用默认均未占用。
    case controlOptionEscape
    /// ⌘⌥⌃M：三修饰键组合，几乎不会被任何应用或系统快捷键占用。
    case commandOptionControlM
    /// ⌘⌥⌃Esc：三修饰键加 Esc 的最保守组合。
    case commandOptionControlEscape

    var id: String { rawValue }

    /// Carbon 虚拟键码。
    var carbonKeyCode: UInt32 {
        switch self {
        case .controlOptionEscape, .commandOptionControlEscape:
            UInt32(kVK_Escape)
        case .commandOptionControlM:
            UInt32(kVK_ANSI_M)
        }
    }

    /// Carbon 修饰键掩码。
    var carbonModifiers: UInt32 {
        switch self {
        case .controlOptionEscape:
            UInt32(controlKey | optionKey)
        case .commandOptionControlM, .commandOptionControlEscape:
            UInt32(cmdKey | optionKey | controlKey)
        }
    }

    /// 菜单栏与设置界面展示的快捷键符号。
    var displaySymbol: String {
        switch self {
        case .controlOptionEscape:
            "⌃⌥Esc"
        case .commandOptionControlM:
            "⌘⌥⌃M"
        case .commandOptionControlEscape:
            "⌘⌥⌃Esc"
        }
    }
}

// ============================================================================
// Carbon 全局快捷键注册中心
// ============================================================================

@MainActor
final class GlobalHotkeyCenter {
    private static let logger = Logger(subsystem: "com.clickagain.app", category: "GlobalHotkeyCenter")

    /// 热键签名（'CAGA'）与编号：用于在 Carbon 事件回调中识别本应用注册的热键。
    /// 在 C 回调中使用字面量比对，避免 Swift 6 并发模式下跨隔离访问静态常量。
    private static let hotkeySignature: OSType = 0x43_41_47_41
    private static let hotkeyID: UInt32 = 1

    private var eventHandler: EventHandlerRef?
    private var hotKeyRef: EventHotKeyRef?
    private(set) var activePreset: GlobalHotkeyPreset?

    var onTrigger: (() -> Void)?

    init() {
        installEventHandler()
    }

    /// 按预设注册全局快捷键；传入 nil 表示注销当前热键（重复注册会自动先注销旧项）。
    func updateRegistration(preset: GlobalHotkeyPreset?) {
        unregisterCurrentHotkey()

        guard let preset else { return }

        var newRef: EventHotKeyRef?
        let hotkeyID = EventHotKeyID(
            signature: Self.hotkeySignature,
            id: Self.hotkeyID
        )
        let status = RegisterEventHotKey(
            preset.carbonKeyCode,
            preset.carbonModifiers,
            hotkeyID,
            GetApplicationEventTarget(),
            0,
            &newRef
        )

        guard status == noErr, let newRef else {
            Self.logger.error("注册全局快捷键失败: OSStatus \(status, privacy: .public)")
            return
        }

        hotKeyRef = newRef
        activePreset = preset
        Self.logger.info("已注册全部最小化快捷键: \(preset.displaySymbol, privacy: .public)")
    }

    private func unregisterCurrentHotkey() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
        }
        hotKeyRef = nil
        activePreset = nil
    }

    // ========================================================================
    // Carbon 键盘事件处理器（一次性安装，运行于主线程）
    // ========================================================================

    private func installEventHandler() {
        guard eventHandler == nil else { return }

        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let callback: EventHandlerUPP = { _, event, userData in
            guard let event, let userData else { return noErr }

            var hotkeyID = EventHotKeyID()
            let status = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotkeyID
            )
            // 与 GlobalHotkeyCenter.hotkeySignature/hotkeyID 字面量保持一致
            guard status == noErr,
                  hotkeyID.signature == 0x43_41_47_41,
                  hotkeyID.id == 1 else {
                return noErr
            }

            let center = Unmanaged<GlobalHotkeyCenter>.fromOpaque(userData).takeUnretainedValue()
            MainActor.assumeIsolated {
                center.onTrigger?()
            }
            return noErr
        }

        let installStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            callback,
            1,
            &eventSpec,
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandler
        )

        if installStatus != noErr {
            Self.logger.error("安装 Carbon 热键处理器失败: OSStatus \(installStatus, privacy: .public)")
        }
    }
}
