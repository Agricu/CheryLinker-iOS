import SwiftUI

/// 与 Android 版一致的暗色配色。
extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }

    static let clBg = Color(hex: 0x070A0F)
    static let clCard = Color(hex: 0x11161E)
    static let clCardDeep = Color(hex: 0x0E141C)
    static let clLine = Color(hex: 0x232C38)
    static let clSub = Color(hex: 0x98A2B3)
    static let clAccent = Color(hex: 0x5AC8FA)
    static let clViolet = Color(hex: 0x8B7DFF)
    static let clMint = Color(hex: 0x66E3B4)
    static let clDanger = Color(hex: 0xFF9A94)
    static let clText = Color(hex: 0xE6ECF3)
}

struct HeroStyle: Identifiable {
    let id: Int
    let name: String
    let top: Color
    let bottom: Color
    let glowA: Color
    let glowB: Color

    static let all: [HeroStyle] = [
        HeroStyle(id: 0, name: "星夜蓝紫",
                  top: Color(hex: 0x242A4A), bottom: Color(hex: 0x0A0D16),
                  glowA: Color(hex: 0x7C6CFF), glowB: Color(hex: 0x2B6CFF)),
        HeroStyle(id: 1, name: "深海青",
                  top: Color(hex: 0x10303B), bottom: Color(hex: 0x070D12),
                  glowA: Color(hex: 0x37E6C4), glowB: Color(hex: 0x2C8CFF)),
        HeroStyle(id: 2, name: "暮光紫",
                  top: Color(hex: 0x35203F), bottom: Color(hex: 0x0C0A12),
                  glowA: Color(hex: 0xFF6FB5), glowB: Color(hex: 0x8B5CF6))
    ]

    static func style(_ index: Int) -> HeroStyle {
        all[min(max(index, 0), all.count - 1)]
    }
}

enum Fmt {
    /// 12.0 → "12"，12.34 → "12.3"
    static func number(_ value: Double?) -> String? {
        guard let value, value.isFinite else { return nil }
        if value == value.rounded() { return String(Int(value)) }
        return String(format: "%.1f", value)
    }

    static func km(_ value: Double?) -> String {
        guard let text = number(value) else { return "--" }
        return "\(text) km"
    }

    static func percent(_ value: Double?) -> String {
        guard let value else { return "--" }
        return "\(Int(value.rounded()))%"
    }
}

enum Haptics {
    static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func warning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
}
