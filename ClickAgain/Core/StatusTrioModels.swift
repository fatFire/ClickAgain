// [INPUT]: 依赖 Foundation 基础类型
// [OUTPUT]: 提供菜单栏图标主样式 MenuBarIconStyle、多样式组合配置 StatusTrioIconOptions（外框形状/中央内容/底部音量/顶部标识）、5 套精选预设 StatusTrioPreset 与实时状态快照 StatusTrioSnapshot（含 Wi-Fi/音量/输入法映射纯函数）
// [POS]: Core 模块的菜单栏图标领域模型层，供 StatusTrioIconRenderer、StatusTrioMonitor、PreferencesStore 与 SettingsView 共享
// [PROTOCOL]: Update this header on change, then check GEMINI.md
//
// Attribution:
// Status Trio — Copyright 2026 lingyired (https://github.com/lingyired/status-trio)
// Multi-style status icon model adapted under the Apache License, Version 2.0.
// Modified for ClickAgain by QingTengStudio (2026).

import Foundation

// ============================================================================
// 菜单栏图标主样式与 Status Trio 多维度配置模型
// ============================================================================

/// 菜单栏常驻图标的一级模式：默认经典图标或 Status Trio 融合状态图标。
enum MenuBarIconStyle: String, CaseIterable, Identifiable, Codable, Sendable {
    case classic
    case statusTrio

    var id: String { rawValue }
}

/// 外环几何轮廓（对应 Status Trio 的圆形 / 圆角方形 / 直角方形）。
enum TrioRingShape: String, CaseIterable, Identifiable, Codable, Sendable {
    case circle
    case roundedSquare
    case square

    var id: String { rawValue }

    var title: String {
        switch self {
        case .circle: "圆形"
        case .roundedSquare: "圆角方"
        case .square: "直角方"
        }
    }
}

/// 中央槽位展示内容。
enum TrioCenterContent: String, CaseIterable, Identifiable, Codable, Sendable {
    case wifi
    case batteryPercentage
    case inputSource

    var id: String { rawValue }

    var title: String {
        switch self {
        case .wifi: "Wi-Fi"
        case .batteryPercentage: "电量数字"
        case .inputSource: "输入法"
        }
    }
}

/// 底部音量指示器风格。
enum TrioFooterStyle: String, CaseIterable, Identifiable, Codable, Sendable {
    case dots
    case arc

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dots: "四点"
        case .arc: "弧条"
        }
    }
}

/// 顶部外环缺口标识。
enum TrioTopMarker: String, CaseIterable, Identifiable, Codable, Sendable {
    case chargingBolt
    case percentage
    case none

    var id: String { rawValue }

    var title: String {
        switch self {
        case .chargingBolt: "充电闪电"
        case .percentage: "电量数字"
        case .none: "无"
        }
    }
}

/// Status Trio 融合状态图标的完整可组合配置（54 种自由组合）。
struct StatusTrioIconOptions: Equatable, Hashable, Codable, Sendable {
    var ringShape: TrioRingShape
    var centerContent: TrioCenterContent
    var footerStyle: TrioFooterStyle
    var topMarker: TrioTopMarker

    static let classicDuo = StatusTrioIconOptions(
        ringShape: .circle,
        centerContent: .wifi,
        footerStyle: .dots,
        topMarker: .chargingBolt
    )

    static let roundedSquareDuo = StatusTrioIconOptions(
        ringShape: .roundedSquare,
        centerContent: .wifi,
        footerStyle: .dots,
        topMarker: .chargingBolt
    )

    static let sharpSquareDuo = StatusTrioIconOptions(
        ringShape: .square,
        centerContent: .wifi,
        footerStyle: .dots,
        topMarker: .chargingBolt
    )

    static let batteryNumberRing = StatusTrioIconOptions(
        ringShape: .circle,
        centerContent: .batteryPercentage,
        footerStyle: .arc,
        topMarker: .none
    )

    static let inputSourceSquare = StatusTrioIconOptions(
        ringShape: .roundedSquare,
        centerContent: .inputSource,
        footerStyle: .dots,
        topMarker: .percentage
    )
}

/// 设置页展示的 5 套精选 Status Trio 视觉预设（点击一键应用，下方仍可微调任意维度）。
enum StatusTrioPreset: String, CaseIterable, Identifiable, Sendable {
    case classicDuo
    case roundedSquareDuo
    case sharpSquareDuo
    case batteryNumberRing
    case inputSourceSquare

    var id: String { rawValue }

    var title: String {
        switch self {
        case .classicDuo: "经典圆环"
        case .roundedSquareDuo: "圆角方环"
        case .sharpSquareDuo: "直角方环"
        case .batteryNumberRing: "电量数字环"
        case .inputSourceSquare: "输入法方环"
        }
    }

    var subtitle: String {
        switch self {
        case .classicDuo: "圆环 · Wi-Fi · 四点"
        case .roundedSquareDuo: "圆角方 · Wi-Fi · 四点"
        case .sharpSquareDuo: "直角方 · Wi-Fi · 刻度"
        case .batteryNumberRing: "圆环 · 电量 · 弧条"
        case .inputSourceSquare: "方环 · 中/英 · 电量"
        }
    }

    var options: StatusTrioIconOptions {
        switch self {
        case .classicDuo: .classicDuo
        case .roundedSquareDuo: .roundedSquareDuo
        case .sharpSquareDuo: .sharpSquareDuo
        case .batteryNumberRing: .batteryNumberRing
        case .inputSourceSquare: .inputSourceSquare
        }
    }
}

// ============================================================================
// Status Trio 实时系统状态快照与纯映射规则
// ============================================================================

enum TrioWiFiState: Equatable, Sendable {
    case connected(bars: Int)
    case off
    case disconnected
    case noInternet
}

struct StatusTrioSnapshot: Equatable, Sendable {
    var batteryProgress: Double
    var isBatteryPresent: Bool
    var isCharging: Bool
    var wifiState: TrioWiFiState
    var volumeScalar: Double
    var volumeSteps: Int
    var inputSourceBadge: String

    var batteryPercentage: Int {
        Int((min(1.0, max(0.0, batteryProgress)) * 100.0).rounded())
    }

    /// 预览与初始占位状态。
    static let preview = StatusTrioSnapshot(
        batteryProgress: 0.72,
        isBatteryPresent: true,
        isCharging: false,
        wifiState: .connected(bars: 3),
        volumeScalar: 0.50,
        volumeSteps: 2,
        inputSourceBadge: "中"
    )

    /// 将 Wi-Fi RSSI（dBm）映射为 0~3 格信号（与 Status Trio 保持一致）。
    static func wifiBars(rssi: Int?) -> Int {
        guard let rssi else { return 0 }
        switch rssi {
        case (-70)...:
            return 3
        case -78 ... -71:
            return 2
        case -88 ... -79:
            return 1
        default:
            return 0
        }
    }

    /// 将系统输出音量标量（0.0...1.0）与静音态映射为底部 0~4 颗音量圆点。
    static func volumeSteps(scalar: Double?, isMuted: Bool) -> Int {
        guard let scalar, scalar.isFinite else { return 0 }
        let clamped = min(1.0, max(0.0, scalar))
        if isMuted || clamped == 0 { return 0 }
        if clamped <= 0.25 { return 1 }
        if clamped <= 0.50 { return 2 }
        if clamped <= 0.75 { return 3 }
        return 4
    }

    /// 将 macOS TIS 输入法元数据映射为单字符/双字符图标徽标（如 中 / A / あ / 한）。
    static func inputSourceBadge(sourceID: String?, languages: [String], localizedName: String?) -> String {
        let lowerID = (sourceID ?? "").lowercased()
        let lowerName = (localizedName ?? "").lowercased()
        let primaryLang = languages.first?.lowercased() ?? ""

        if lowerID.contains("pinyin") || lowerID.contains("wubi") || lowerID.contains("shuangpin")
            || lowerID.contains("sogou") || lowerID.contains("rime") || lowerID.contains("squirrel")
            || lowerID.contains("scim") || lowerID.contains("tcim") || lowerID.contains("zhuyin")
            || lowerID.contains("cangjie") || primaryLang.hasPrefix("zh")
            || lowerName.contains("拼音") || lowerName.contains("中文") || lowerName.contains("五笔") {
            return "中"
        }

        if primaryLang.hasPrefix("ja") || lowerID.contains("kotoeri") || lowerID.contains("japanese") {
            return "あ"
        }

        if primaryLang.hasPrefix("ko") || lowerID.contains("korean") || lowerID.contains("hangul") {
            return "한"
        }

        if primaryLang.hasPrefix("en") || lowerID.contains("abc") || lowerID.contains("us") || lowerID.contains("roman") {
            return "A"
        }

        if let first = primaryLang.split(separator: "-").first, !first.isEmpty {
            return String(first.prefix(2)).uppercased()
        }

        return "A"
    }
}
