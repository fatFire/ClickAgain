// [INPUT]: 依赖 Foundation (UserDefaults)、Core/DockClickModels (MinimizeBehavior, ClickPolicyConfig) 与 Core/GlobalHotkeyCenter (GlobalHotkeyPreset)
// [OUTPUT]: 提供用户偏好持久化模型 ExcludedAppEntry 与存储封装 PreferencesStore（开关、动作模式、回退隐藏、排除名单与全部最小化快捷键）
// [POS]: Storage 模块的唯一持久化入口，由 AppState 读取并同步给 DockClickEngine 与 GlobalHotkeyCenter
// [PROTOCOL]: Update this header on change, then check GEMINI.md

import Foundation

// ============================================================================
// 排除应用条目模型
// ============================================================================

struct ExcludedAppEntry: Codable, Hashable, Identifiable, Sendable {
    let bundleIdentifier: String
    let displayName: String

    var id: String { bundleIdentifier.lowercased() }
}

// ============================================================================
// 偏好设置持久化存储
// ============================================================================

@MainActor
final class PreferencesStore {
    private enum Key {
        static let isEnabled = "clickagain.isEnabled"
        static let behavior = "clickagain.behavior"
        static let fallbackToHide = "clickagain.fallbackToHideWhenUnminimizable"
        static let excludedApps = "clickagain.excludedApps"
        static let hasLaunchedBefore = "clickagain.hasLaunchedBefore"
        static let minimizeAllHotkeyEnabled = "clickagain.minimizeAllHotkeyEnabled"
        static let minimizeAllHotkeyPreset = "clickagain.minimizeAllHotkeyPreset"
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var isEnabled: Bool {
        get {
            if defaults.object(forKey: Key.isEnabled) == nil {
                return true
            }
            return defaults.bool(forKey: Key.isEnabled)
        }
        set {
            defaults.set(newValue, forKey: Key.isEnabled)
        }
    }

    var behavior: MinimizeBehavior {
        get {
            guard let raw = defaults.string(forKey: Key.behavior),
                  let parsed = MinimizeBehavior(rawValue: raw) else {
                return .minimizeWindows
            }
            return parsed
        }
        set {
            defaults.set(newValue.rawValue, forKey: Key.behavior)
        }
    }

    var fallbackToHideWhenUnminimizable: Bool {
        get {
            if defaults.object(forKey: Key.fallbackToHide) == nil {
                return true
            }
            return defaults.bool(forKey: Key.fallbackToHide)
        }
        set {
            defaults.set(newValue, forKey: Key.fallbackToHide)
        }
    }

    var excludedApps: [ExcludedAppEntry] {
        get {
            guard let data = defaults.data(forKey: Key.excludedApps),
                  let decoded = try? JSONDecoder().decode([ExcludedAppEntry].self, from: data) else {
                return []
            }
            return decoded
        }
        set {
            if let encoded = try? JSONEncoder().encode(newValue) {
                defaults.set(encoded, forKey: Key.excludedApps)
            }
        }
    }

    var hasLaunchedBefore: Bool {
        get { defaults.bool(forKey: Key.hasLaunchedBefore) }
        set { defaults.set(newValue, forKey: Key.hasLaunchedBefore) }
    }

    /// “全部最小化”全局快捷键开关（默认关闭，开启后无需任何额外系统权限）。
    var minimizeAllHotkeyEnabled: Bool {
        get { defaults.bool(forKey: Key.minimizeAllHotkeyEnabled) }
        set { defaults.set(newValue, forKey: Key.minimizeAllHotkeyEnabled) }
    }

    /// “全部最小化”快捷键组合预设（默认 ⌃⌥Esc）。
    var minimizeAllHotkeyPreset: GlobalHotkeyPreset {
        get {
            guard let raw = defaults.string(forKey: Key.minimizeAllHotkeyPreset),
                  let preset = GlobalHotkeyPreset(rawValue: raw) else {
                return .controlOptionEscape
            }
            return preset
        }
        set {
            defaults.set(newValue.rawValue, forKey: Key.minimizeAllHotkeyPreset)
        }
    }

    /// 组装传递给核心判定引擎的策略配置快照。
    func makePolicyConfig() -> ClickPolicyConfig {
        var config = ClickPolicyConfig.default
        config.isEnabled = isEnabled
        config.behavior = behavior
        config.excludedBundleIdentifiers = Set(excludedApps.map(\.bundleIdentifier))
        config.fallbackToHideWhenUnminimizable = fallbackToHideWhenUnminimizable
        return config
    }
}
