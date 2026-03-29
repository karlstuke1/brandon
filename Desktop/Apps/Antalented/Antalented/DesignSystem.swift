import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct ThemePalette {
    let void = Color(hex: "05070B")
    let obsidian = Color(hex: "0D1117")
    let graphite = Color(hex: "1A2230")
    let steel = Color(hex: "334155")
    let frost = Color(hex: "8BD3F7")
    let bone = Color(hex: "F4F1EA")
    let smoke = Color(hex: "C5CED9")
    let ash = Color(hex: "8B97A8")
    let ember = Color(hex: "F97316")
    let gold = Color(hex: "EAB308")
    let blood = Color(hex: "B91C1C")
    let white = Color.white
}

extension Color {
    static let theme = ThemePalette()

    init(hex: String, alpha: Double = 1.0) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)

        let r, g, b: Double
        switch cleaned.count {
        case 3:
            r = Double((value >> 8) & 0xF) / 15.0
            g = Double((value >> 4) & 0xF) / 15.0
            b = Double(value & 0xF) / 15.0
        default:
            r = Double((value >> 16) & 0xFF) / 255.0
            g = Double((value >> 8) & 0xFF) / 255.0
            b = Double(value & 0xFF) / 255.0
        }

        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

enum AppTextStyle {
    case caption
    case monoData
    case body
    case bodyEmphasis
    case headline
    case displayLarge
    case displayHero
    case displayScore

    var font: Font {
        switch self {
        case .caption:
            return .system(size: 13, weight: .medium, design: .rounded)
        case .monoData:
            return .system(size: 12, weight: .semibold, design: .monospaced)
        case .body:
            return .system(size: 16, weight: .regular, design: .rounded)
        case .bodyEmphasis:
            return .system(size: 16, weight: .semibold, design: .rounded)
        case .headline:
            return .system(size: 22, weight: .bold, design: .rounded)
        case .displayLarge:
            return .system(size: 30, weight: .black, design: .rounded)
        case .displayHero:
            return .system(size: 40, weight: .black, design: .rounded)
        case .displayScore:
            return .system(size: 54, weight: .black, design: .rounded)
        }
    }

    var tracking: CGFloat {
        switch self {
        case .monoData: return 1.6
        case .displayHero: return 0.4
        default: return 0
        }
    }
}

private struct AppTextStyleModifier: ViewModifier {
    let style: AppTextStyle

    func body(content: Content) -> some View {
        content
            .font(style.font)
            .tracking(style.tracking)
    }
}

extension View {
    func style(_ style: AppTextStyle) -> some View {
        modifier(AppTextStyleModifier(style: style))
    }
}

final class Haptics {
    static let shared = Haptics()

    enum Impact {
        case light
        case medium
        case heavy
    }

    enum Notice {
        case success
        case warning
        case error
    }

    private init() {}

    func play(_ impact: Impact) {
        #if canImport(UIKit)
        let style: UIImpactFeedbackGenerator.FeedbackStyle
        switch impact {
        case .light: style = .light
        case .medium: style = .medium
        case .heavy: style = .heavy
        }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
        #endif
    }

    func notify(_ notice: Notice) {
        #if canImport(UIKit)
        let type: UINotificationFeedbackGenerator.FeedbackType
        switch notice {
        case .success: type = .success
        case .warning: type = .warning
        case .error: type = .error
        }
        UINotificationFeedbackGenerator().notificationOccurred(type)
        #endif
    }

    func dramaticRumble() {
        play(.heavy)
    }
}
