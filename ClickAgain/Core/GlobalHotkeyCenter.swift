// [INPUT]: 依赖 Carbon.HIToolbox (RegisterEventHotKey)、AppKit 与 os.Logger
// [OUTPUT]: 提供免系统权限的 Carbon 全局快捷键注册中心、“全部最小化”快捷键预设与用户自定义组合键模型
// [POS]: Core 模块的全局热键子系统，由 AppState 注册并在按下时回调 DockClickEngine.performMinimizeAll
// [PROTOCOL]: Update this header on change, then check GEMINI.md

import AppKit
import Carbon.HIToolbox
import Foundation
import os

// ============================================================================
// 全部最小化快捷键预设与自定义组合键（无需任何 TCC 系统权限）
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
// 用户自定义全部最小化组合键
// ============================================================================

/// 用户在设置中录制的组合键。只持久化 Carbon 键码、修饰键掩码与按键展示名，
/// 不依赖当前键盘布局即可在重启后恢复注册与界面展示。
struct CustomGlobalHotkey: Codable, Equatable, Sendable {
    let keyCode: UInt32
    let carbonModifiers: UInt32
    let keyDisplayName: String

    /// 至少包含 Command、Control、Option 之一，避免把普通打字按键注册成全局热键。
    var isValid: Bool {
        let requiredModifiers = UInt32(cmdKey | controlKey | optionKey)
        return carbonModifiers & requiredModifiers != 0
            && !keyDisplayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var displaySymbol: String {
        Self.modifierSymbol(for: carbonModifiers) + keyDisplayName
    }

    /// 把 AppKit 修饰键标志转换成 Carbon RegisterEventHotKey 使用的掩码。
    static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var modifiers: UInt32 = 0
        if flags.contains(.control) { modifiers |= UInt32(controlKey) }
        if flags.contains(.option) { modifiers |= UInt32(optionKey) }
        if flags.contains(.shift) { modifiers |= UInt32(shiftKey) }
        if flags.contains(.command) { modifiers |= UInt32(cmdKey) }
        return modifiers
    }

    static func modifierSymbol(for carbonModifiers: UInt32) -> String {
        var symbol = ""
        if carbonModifiers & UInt32(controlKey) != 0 { symbol += "⌃" }
        if carbonModifiers & UInt32(optionKey) != 0 { symbol += "⌥" }
        if carbonModifiers & UInt32(shiftKey) != 0 { symbol += "⇧" }
        if carbonModifiers & UInt32(cmdKey) != 0 { symbol += "⌘" }
        return symbol
    }

    /// 特殊键使用固定名称；普通字符键使用忽略修饰键后的字符并转大写。
    static func keyDisplayName(
        keyCode: UInt16,
        charactersIgnoringModifiers: String?
    ) -> String {
        switch Int(keyCode) {
        case kVK_Escape: return "Esc"
        case kVK_Space: return "Space"
        case kVK_Return: return "↩"
        case kVK_Tab: return "⇥"
        case kVK_Delete: return "⌫"
        case kVK_ForwardDelete: return "⌦"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        case kVK_Home: return "↖"
        case kVK_End: return "↘"
        case kVK_PageUp: return "⇞"
        case kVK_PageDown: return "⇟"
        case kVK_F1: return "F1"
        case kVK_F2: return "F2"
        case kVK_F3: return "F3"
        case kVK_F4: return "F4"
        case kVK_F5: return "F5"
        case kVK_F6: return "F6"
        case kVK_F7: return "F7"
        case kVK_F8: return "F8"
        case kVK_F9: return "F9"
        case kVK_F10: return "F10"
        case kVK_F11: return "F11"
        case kVK_F12: return "F12"
        default:
            let character = charactersIgnoringModifiers?
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .uppercased() ?? ""
            return character.isEmpty ? "Key \(keyCode)" : character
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
    private(set) var activeDisplaySymbol: String?

    var onTrigger: (() -> Void)?

    init() {
        installEventHandler()
    }

    /// 按预设注册全局快捷键；传入 nil 表示注销当前热键（重复注册会自动先注销旧项）。
    /// 返回 false 表示组合键可能已被系统或其他应用占用，调用方可据此提示用户更换。
    @discardableResult
    func updateRegistration(preset: GlobalHotkeyPreset?) -> Bool {
        guard let preset else {
            unregisterCurrentHotkey()
            return true
        }
        return register(
            keyCode: preset.carbonKeyCode,
            carbonModifiers: preset.carbonModifiers,
            displaySymbol: preset.displaySymbol,
            preset: preset
        )
    }

    /// 按用户录制的自定义组合键注册；传入 nil 或无效组合键表示注销当前热键。
    @discardableResult
    func updateRegistration(custom: CustomGlobalHotkey?) -> Bool {
        guard let custom, custom.isValid else {
            unregisterCurrentHotkey()
            return custom == nil
        }
        return register(
            keyCode: custom.keyCode,
            carbonModifiers: custom.carbonModifiers,
            displaySymbol: custom.displaySymbol,
            preset: nil
        )
    }

    private func register(
        keyCode: UInt32,
        carbonModifiers: UInt32,
        displaySymbol: String,
        preset: GlobalHotkeyPreset?
    ) -> Bool {
        unregisterCurrentHotkey()

        var newRef: EventHotKeyRef?
        let hotkeyID = EventHotKeyID(
            signature: Self.hotkeySignature,
            id: Self.hotkeyID
        )
        let status = RegisterEventHotKey(
            keyCode,
            carbonModifiers,
            hotkeyID,
            GetApplicationEventTarget(),
            0,
            &newRef
        )

        guard status == noErr, let newRef else {
            Self.logger.error("注册全局快捷键失败: OSStatus \(status, privacy: .public)")
            return false
        }

        hotKeyRef = newRef
        activePreset = preset
        activeDisplaySymbol = displaySymbol
        Self.logger.info("已注册全部最小化快捷键: \(displaySymbol, privacy: .public)")
        return true
    }

    private func unregisterCurrentHotkey() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
        }
        hotKeyRef = nil
        activePreset = nil
        activeDisplaySymbol = nil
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
