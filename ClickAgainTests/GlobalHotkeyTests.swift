// [INPUT]: 依赖 Testing 框架、Carbon.HIToolbox (kVK 键码与修饰键常量) 与 @testable import ClickAgain
// [OUTPUT]: 验证 GlobalHotkeyPreset 与 CustomGlobalHotkey 键码/修饰键映射、展示符号及全部最小化快捷键偏好持久化
// [POS]: ClickAgainTests 模块的全局热键单元测试集
// [PROTOCOL]: Update this header on change, then check GEMINI.md

import AppKit
import Carbon.HIToolbox
import Foundation
import Testing
@testable import ClickAgain

// ============================================================================
// 全部最小化快捷键预设单元测试
// ============================================================================

@Suite("GlobalHotkeyPreset 快捷键预设")
struct GlobalHotkeyPresetTests {

    @Test("预设键码与修饰键掩码正确映射 Carbon 常量")
    func presetCarbonMappings() {
        #expect(GlobalHotkeyPreset.controlOptionEscape.carbonKeyCode == UInt32(kVK_Escape))
        #expect(GlobalHotkeyPreset.commandOptionControlEscape.carbonKeyCode == UInt32(kVK_Escape))
        #expect(GlobalHotkeyPreset.commandOptionControlM.carbonKeyCode == UInt32(kVK_ANSI_M))
        #expect(GlobalHotkeyPreset.controlOptionEscape.carbonModifiers == UInt32(controlKey | optionKey))
        #expect(GlobalHotkeyPreset.commandOptionControlM.carbonModifiers == UInt32(cmdKey | optionKey | controlKey))
        #expect(
            GlobalHotkeyPreset.commandOptionControlEscape.carbonModifiers
                == UInt32(cmdKey | optionKey | controlKey)
        )
    }

    @Test("展示符号互不相同且与原始值一一对应")
    func presetDisplaySymbolsAndRawValues() {
        let symbols = Set(GlobalHotkeyPreset.allCases.map(\.displaySymbol))
        #expect(symbols.count == GlobalHotkeyPreset.allCases.count)
        #expect(GlobalHotkeyPreset(rawValue: "controlOptionEscape") == .controlOptionEscape)
        #expect(GlobalHotkeyPreset(rawValue: "commandOptionControlM") == .commandOptionControlM)
        #expect(GlobalHotkeyPreset(rawValue: "unknown-preset") == nil)
    }
}


@Suite("CustomGlobalHotkey 自定义组合键")
struct CustomGlobalHotkeyTests {

    @Test("AppKit 修饰键正确转换成 Carbon 掩码并生成展示符号")
    func modifierConversionAndDisplay() {
        let modifiers = CustomGlobalHotkey.carbonModifiers(
            from: [.command, .shift, .capsLock]
        )
        #expect(modifiers == UInt32(cmdKey | shiftKey))

        let hotkey = CustomGlobalHotkey(
            keyCode: UInt32(kVK_ANSI_M),
            carbonModifiers: modifiers,
            keyDisplayName: "M"
        )
        #expect(hotkey.isValid)
        #expect(hotkey.displaySymbol == "⇧⌘M")
    }

    @Test("只有 Shift 或没有修饰键的组合键无效")
    func invalidModifiers() {
        let shiftOnly = CustomGlobalHotkey(
            keyCode: UInt32(kVK_ANSI_M),
            carbonModifiers: UInt32(shiftKey),
            keyDisplayName: "M"
        )
        let plain = CustomGlobalHotkey(
            keyCode: UInt32(kVK_ANSI_M),
            carbonModifiers: 0,
            keyDisplayName: "M"
        )
        #expect(!shiftOnly.isValid)
        #expect(!plain.isValid)
    }

    @Test("特殊键与普通字符键展示名正确")
    func keyDisplayNames() {
        #expect(CustomGlobalHotkey.keyDisplayName(
            keyCode: UInt16(kVK_Space),
            charactersIgnoringModifiers: " "
        ) == "Space")
        #expect(CustomGlobalHotkey.keyDisplayName(
            keyCode: UInt16(kVK_Escape),
            charactersIgnoringModifiers: nil
        ) == "Esc")
        #expect(CustomGlobalHotkey.keyDisplayName(
            keyCode: UInt16(kVK_ANSI_M),
            charactersIgnoringModifiers: "m"
        ) == "M")
    }
}

// ============================================================================
// 全部最小化快捷键偏好持久化测试
// ============================================================================

@Suite("全部最小化快捷键偏好持久化")
@MainActor
struct GlobalHotkeyPreferencesTests {

    @Test("快捷键默认关闭、预设默认 ⌃⌥Esc，写入后能正确还原")
    func hotkeyPreferencesRoundTrip() throws {
        let suiteName = "com.clickagain.tests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = PreferencesStore(defaults: defaults)
        #expect(store.minimizeAllHotkeyEnabled == false)
        #expect(store.minimizeAllHotkeyPreset == .controlOptionEscape)
        #expect(store.minimizeAllHotkeyUsesCustom == false)
        #expect(store.minimizeAllCustomHotkey == nil)

        store.minimizeAllHotkeyEnabled = true
        store.minimizeAllHotkeyPreset = .commandOptionControlM
        store.minimizeAllHotkeyUsesCustom = true
        store.minimizeAllCustomHotkey = CustomGlobalHotkey(
            keyCode: UInt32(kVK_Space),
            carbonModifiers: UInt32(controlKey | optionKey),
            keyDisplayName: "Space"
        )

        let reloaded = PreferencesStore(defaults: defaults)
        #expect(reloaded.minimizeAllHotkeyEnabled == true)
        #expect(reloaded.minimizeAllHotkeyPreset == .commandOptionControlM)
        #expect(reloaded.minimizeAllHotkeyPreset.carbonKeyCode == UInt32(kVK_ANSI_M))
        #expect(reloaded.minimizeAllHotkeyUsesCustom == true)
        #expect(reloaded.minimizeAllCustomHotkey?.keyCode == UInt32(kVK_Space))
        #expect(reloaded.minimizeAllCustomHotkey?.displaySymbol == "⌃⌥Space")
    }
}
