import SwiftUI

enum DynamicTheme: String, CaseIterable, Codable, Hashable, Identifiable {
    case vietnam
    case neon
    case aurora
    case orbit
    case firefly
    case matrix
    case sunset
    case glass

    var id: String { rawValue }

    var name: String {
        switch self {
        case .vietnam: return "Việt Nam"
        case .neon: return "Neon Pulse"
        case .aurora: return "Aurora"
        case .orbit: return "Orbit"
        case .firefly: return "Firefly"
        case .matrix: return "Matrix"
        case .sunset: return "Sunset"
        case .glass: return "Glass"
        }
    }

    var subtitle: String {
        switch self {
        case .vietnam: return "Đỏ vàng • quốc kỳ"
        case .neon: return "Cyan hồng • điện tử"
        case .aurora: return "Xanh tím • cực quang"
        case .orbit: return "Quỹ đạo • không gian"
        case .firefly: return "Đom đóm • ánh vàng"
        case .matrix: return "Xanh lá • cyber"
        case .sunset: return "Cam hồng • hoàng hôn"
        case .glass: return "Trắng bạc • tối giản"
        }
    }

    var symbol: String {
        switch self {
        case .vietnam: return "star.fill"
        case .neon: return "bolt.fill"
        case .aurora: return "wave.3.right"
        case .orbit: return "circle.hexagongrid.fill"
        case .firefly: return "sparkles"
        case .matrix: return "terminal.fill"
        case .sunset: return "sun.max.fill"
        case .glass: return "circle.lefthalf.filled"
        }
    }

    var glyph: String {
        switch self {
        case .vietnam: return "🇻🇳"
        case .neon: return "⚡"
        case .aurora: return "✦"
        case .orbit: return "◎"
        case .firefly: return "✨"
        case .matrix: return "⌁"
        case .sunset: return "☀︎"
        case .glass: return "◐"
        }
    }

    var colors: [Color] {
        switch self {
        case .vietnam:
            return [Color(red: 0.95, green: 0.08, blue: 0.12), Color(red: 1.00, green: 0.78, blue: 0.10)]
        case .neon:
            return [Color.cyan, Color(red: 1.00, green: 0.18, blue: 0.72)]
        case .aurora:
            return [Color(red: 0.20, green: 0.95, blue: 0.72), Color(red: 0.36, green: 0.42, blue: 1.00), Color(red: 0.76, green: 0.26, blue: 0.98)]
        case .orbit:
            return [Color(red: 0.18, green: 0.48, blue: 1.00), Color(red: 0.58, green: 0.24, blue: 1.00)]
        case .firefly:
            return [Color(red: 1.00, green: 0.78, blue: 0.16), Color(red: 1.00, green: 0.38, blue: 0.08)]
        case .matrix:
            return [Color(red: 0.18, green: 1.00, blue: 0.42), Color(red: 0.02, green: 0.52, blue: 0.18)]
        case .sunset:
            return [Color(red: 1.00, green: 0.42, blue: 0.18), Color(red: 1.00, green: 0.18, blue: 0.52)]
        case .glass:
            return [Color.white, Color(red: 0.55, green: 0.68, blue: 0.82)]
        }
    }

    var accent: Color { colors.first ?? .white }
    var secondary: Color { colors.dropFirst().first ?? accent }
}
