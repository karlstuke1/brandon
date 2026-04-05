import SwiftUI
import UIKit

/// Modern Design System with dynamic theming, consistent spacing, and better visual hierarchy
class DesignSystemV2: ObservableObject {
    @MainActor static let shared = DesignSystemV2()
    
    @Published var currentTheme: Theme = .automatic
    @AppStorage("userTheme") private var storedTheme: String = "automatic"
    
    enum Theme: String, CaseIterable {
        case automatic
        case light
        case dark
        case sunrise // Warm morning colors
        case sunset  // Deep evening colors
        
        var displayName: String {
            switch self {
            case .automatic: return "System"
            case .light: return "Light"
            case .dark: return "Dark"
            case .sunrise: return "Sunrise"
            case .sunset: return "Sunset"
            }
        }
    }
    
    init() {
        self.currentTheme = Theme(rawValue: storedTheme) ?? .automatic
    }
    
    func setTheme(_ theme: Theme) {
        currentTheme = theme
        storedTheme = theme.rawValue
    }
    
    // MARK: - Modern Color System
    
    struct Colors {
        // Dynamic colors that adapt to theme
        static func primary(for theme: Theme? = nil, scheme: ColorScheme = .light) -> Color {
            let actualTheme = theme ?? Theme.automatic
            switch (actualTheme, scheme) {
            case (.automatic, .dark), (.dark, _):
                return Color(hex: "BB86FC") // Soft purple
            case (.sunrise, _):
                return Color(hex: "FF6B6B") // Warm coral
            case (.sunset, _):
                return Color(hex: "4ECDC4") // Teal
            default:
                return Color(hex: "9370DB") // Medium purple (more vibrant)
            }
        }
        
        static func secondary(for theme: Theme? = nil, scheme: ColorScheme = .light) -> Color {
            let actualTheme = theme ?? Theme.automatic
            switch (actualTheme, scheme) {
            case (.automatic, .dark), (.dark, _):
                return Color(hex: "03DAC6") // Cyan
            case (.sunrise, _):
                return Color(hex: "FFE66D") // Warm yellow
            case (.sunset, _):
                return Color(hex: "FF6B6B") // Coral
            default:
                return Color(hex: "C71585") // Medium violet red (matches original)
            }
        }
        
        static func accent(for theme: Theme? = nil, scheme: ColorScheme = .light) -> Color {
            let actualTheme = theme ?? Theme.automatic
            switch (actualTheme, scheme) {
            case (.automatic, .dark), (.dark, _):
                return Color(hex: "FFC107") // Amber
            case (.sunrise, _):
                return Color(hex: "4ECDC4") // Teal
            case (.sunset, _):
                return Color(hex: "FFE66D") // Yellow
            default:
                return Color(hex: "3B82F6") // Blue
            }
        }
        
        // Background colors with proper contrast
        static func background(for theme: Theme? = nil, scheme: ColorScheme = .light) -> Color {
            let actualTheme = theme ?? Theme.automatic
            switch (actualTheme, scheme) {
            case (.automatic, .dark), (.dark, _):
                return Color(hex: "121212")
            case (.sunrise, _):
                return Color(hex: "FFF0F5") // Slightly warmer
            case (.sunset, _):
                return Color(hex: "1A1A2E")
            default:
                return Color(hex: "F5F5F7") // Darker gray for better contrast
            }
        }
        
        static func surface(for theme: Theme? = nil, scheme: ColorScheme = .light) -> Color {
            let actualTheme = theme ?? Theme.automatic
            switch (actualTheme, scheme) {
            case (.automatic, .dark), (.dark, _):
                return Color(hex: "1E1E1E")
            case (.sunrise, _):
                return Color(hex: "FFFFFF")
            case (.sunset, _):
                return Color(hex: "16213E")
            default:
                return Color(hex: "FFFFFF")
            }
        }
        
        // Text colors with proper contrast ratios
        static func text(for theme: Theme? = nil, scheme: ColorScheme = .light, level: TextLevel = .primary) -> Color {
            let actualTheme = theme ?? Theme.automatic
            let isDark = actualTheme == .dark || (actualTheme == .automatic && scheme == .dark) || actualTheme == .sunset
            
            switch level {
            case .primary:
                return isDark ? Color.white : Color(hex: "1F2937")
            case .secondary:
                return isDark ? Color.white.opacity(0.7) : Color(hex: "6B7280")
            case .tertiary:
                return isDark ? Color.white.opacity(0.5) : Color(hex: "9CA3AF")
            case .disabled:
                return isDark ? Color.white.opacity(0.3) : Color(hex: "D1D5DB")
            }
        }
        
        enum TextLevel {
            case primary, secondary, tertiary, disabled
        }
        
        // Modern gradient system
        static func gradient(_ type: GradientType, for theme: Theme? = nil) -> LinearGradient {
            let actualTheme = theme ?? Theme.automatic
            switch type {
            case .primary:
                return LinearGradient(
                    colors: [primary(for: actualTheme), secondary(for: actualTheme)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            case .surface:
                return LinearGradient(
                    colors: [surface(for: actualTheme), surface(for: actualTheme).opacity(0.8)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            case .subtle:
                return LinearGradient(
                    colors: [primary(for: actualTheme).opacity(0.1), secondary(for: actualTheme).opacity(0.05)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
        
        enum GradientType {
            case primary, surface, subtle
        }
    }
    
    // MARK: - Modern Typography System
    
    struct Typography {
        // Base font sizes without unnecessary scaling
        private static let baseSizes: [TextStyle: CGFloat] = [
            .largeTitle: 34,
            .title: 28,
            .title2: 22,
            .title3: 20,
            .headline: 17,
            .body: 17,
            .callout: 16,
            .subheadline: 15,
            .footnote: 13,
            .caption: 12,
            .caption2: 11
        ]
        
        enum TextStyle {
            case largeTitle, title, title2, title3
            case headline, body, callout, subheadline
            case footnote, caption, caption2
            
            var size: CGFloat {
                Typography.baseSizes[self] ?? 17
            }
            
            var weight: Font.Weight {
                switch self {
                case .largeTitle, .title: return .bold
                case .title2, .title3, .headline: return .semibold
                case .callout, .subheadline: return .medium
                default: return .regular
                }
            }
            
            var lineSpacing: CGFloat {
                switch self {
                case .largeTitle, .title: return size * 0.05
                case .body, .callout: return size * 0.3
                default: return size * 0.2
                }
            }
        }
        
        static func font(_ style: TextStyle, design: Font.Design = .default) -> Font {
            .system(size: style.size, weight: style.weight, design: design)
        }
    }
    
    // MARK: - Consistent Spacing System
    
    struct Spacing {
        // Base unit for consistent spacing
        private static let unit: CGFloat = 4
        
        static let xxxs: CGFloat = unit * 0.5  // 2
        static let xxs: CGFloat = unit         // 4
        static let xs: CGFloat = unit * 2      // 8
        static let sm: CGFloat = unit * 3      // 12
        static let md: CGFloat = unit * 4      // 16
        static let lg: CGFloat = unit * 6      // 24
        static let xl: CGFloat = unit * 8      // 32
        static let xxl: CGFloat = unit * 12    // 48
        static let xxxl: CGFloat = unit * 16   // 64
        
        // Consistent padding presets
        struct Padding {
            static let minimal = EdgeInsets(top: xs, leading: xs, bottom: xs, trailing: xs)
            static let compact = EdgeInsets(top: sm, leading: sm, bottom: sm, trailing: sm)
            static let standard = EdgeInsets(top: md, leading: md, bottom: md, trailing: md)
            static let comfortable = EdgeInsets(top: lg, leading: lg, bottom: lg, trailing: lg)
        }
    }
    
    // MARK: - Modern Dimensions
    
    struct Dimensions {
        // Corner radius system
        struct CornerRadius {
            static let none: CGFloat = 0
            static let xs: CGFloat = 4
            static let sm: CGFloat = 8
            static let md: CGFloat = 12
            static let lg: CGFloat = 16
            static let xl: CGFloat = 20
            static let pill: CGFloat = 9999
        }
        
        // Button sizes
        struct Button {
            static let heightCompact: CGFloat = 36
            static let heightStandard: CGFloat = 44
            static let heightLarge: CGFloat = 52
            static let minWidth: CGFloat = 64
        }
        
        // Icon sizes
        struct Icon {
            static let xs: CGFloat = 16
            static let sm: CGFloat = 20
            static let md: CGFloat = 24
            static let lg: CGFloat = 32
            static let xl: CGFloat = 40
        }
        
        // Shadow system
        struct Shadow {
            static let none = ShadowStyle(color: .clear, radius: 0, x: 0, y: 0)
            static let sm = ShadowStyle(color: Color.black.opacity(0.08), radius: 3, x: 0, y: 1)
            static let md = ShadowStyle(color: Color.black.opacity(0.12), radius: 6, x: 0, y: 3)
            static let lg = ShadowStyle(color: Color.black.opacity(0.15), radius: 10, x: 0, y: 5)
            static let xl = ShadowStyle(color: Color.black.opacity(0.18), radius: 20, x: 0, y: 10)
        }
        
        struct ShadowStyle {
            let color: Color
            let radius: CGFloat
            let x: CGFloat
            let y: CGFloat
        }
    }
    
    // MARK: - Animation System
    
    struct Animation {
        // Modern spring animations
        static let springSnappy = SwiftUI.Animation.spring(response: 0.3, dampingFraction: 0.8)
        static let springBouncy = SwiftUI.Animation.spring(response: 0.4, dampingFraction: 0.6)
        static let springGentle = SwiftUI.Animation.spring(response: 0.5, dampingFraction: 0.9)
        
        // Timing curves
        static let easeInOut = SwiftUI.Animation.timingCurve(0.4, 0, 0.2, 1, duration: 0.3)
        static let easeOut = SwiftUI.Animation.timingCurve(0, 0, 0.2, 1, duration: 0.25)
        static let easeIn = SwiftUI.Animation.timingCurve(0.4, 0, 1, 1, duration: 0.25)
        
        // Interactive animations
        static let interactive = SwiftUI.Animation.interactiveSpring(response: 0.15, dampingFraction: 0.86, blendDuration: 0.25)
    }
}

// MARK: - Haptic Feedback System

struct Haptics {
    // Reuse system generators to avoid repeated allocations per tap.
    private static let impactLightGen   = UIImpactFeedbackGenerator(style: .light)
    private static let impactMediumGen  = UIImpactFeedbackGenerator(style: .medium)
    private static let impactHeavyGen   = UIImpactFeedbackGenerator(style: .heavy)
    private static let selectionGen     = UISelectionFeedbackGenerator()
    private static let notificationGen  = UINotificationFeedbackGenerator()

    // Impact haptics
    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        switch style {
        case .light:
            impactLightGen.prepare()
            impactLightGen.impactOccurred()
        case .medium:
            impactMediumGen.prepare()
            impactMediumGen.impactOccurred()
        case .heavy:
            impactHeavyGen.prepare()
            impactHeavyGen.impactOccurred()
        default:
            let gen = UIImpactFeedbackGenerator(style: style)
            gen.prepare()
            gen.impactOccurred()
        }
    }
    
    // Selection haptic
    static func selection() {
        selectionGen.prepare()
        selectionGen.selectionChanged()
    }
    
    // Notification haptics
    static func notification(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        notificationGen.prepare()
        notificationGen.notificationOccurred(type)
    }
    
    // Custom haptic patterns
    static func custom(intensity: CGFloat = 0.5, sharpness: CGFloat = 0.5) {
        if #available(iOS 13.0, *) {
            impactMediumGen.prepare()
            impactMediumGen.impactOccurred(intensity: intensity)
        }
    }
    
    // Contextual haptics
    static func messageReceived() { impact(.light) }
    static func messageSent() { impact(.medium) }
    static func buttonTap() { impact(.light) }
    static func levelUp() { notification(.success) }
    static func error() { notification(.error) }
    static func warning() { notification(.warning) }
    
    // Prewarm a couple of generators to reduce first-tap latency
    static func prewarm() {
        impactLightGen.prepare()
        impactMediumGen.prepare()
        selectionGen.prepare()
    }
}

// MARK: - Micro-interactions Catalog

struct MicroInteractions {
    // Button press scale
    static let buttonPressScale: CGFloat = 0.95
    
    // Message bubble entrance
    static let messageBubbleDelay: Double = 0.05
    
    // Typing indicator bounce
    static let typingIndicatorPhase: Double = 0.2
    
    // Heart animation
    static let heartBeatScale: CGFloat = 1.2
    static let heartBeatDuration: Double = 0.6
}

// MARK: - View Extensions

extension View {
    // Modern shadow with theme support
    func modernShadow(_ style: DesignSystemV2.Dimensions.ShadowStyle = DesignSystemV2.Dimensions.Shadow.md) -> some View {
        self.shadow(
            color: style.color,
            radius: style.radius,
            x: style.x,
            y: style.y
        )
    }
    
    // Adaptive padding
    func adaptivePadding(_ edges: Edge.Set = .all, _ size: CGFloat = DesignSystemV2.Spacing.md) -> some View {
        self.padding(edges, size)
    }
    
    // Theme-aware background
    func themedBackground() -> some View {
        self.background(DesignSystemV2.Colors.surface())
    }
}

// MARK: - Responsive Design Helpers

struct ResponsiveDesign {
    static var isCompact: Bool {
        UIScreen.main.bounds.width <= 375
    }
    
    static var isRegular: Bool {
        UIScreen.main.bounds.width > 375 && UIScreen.main.bounds.width < 768
    }
    
    static var isLarge: Bool {
        UIScreen.main.bounds.width >= 768
    }
    
    static func value<T>(compact: T, regular: T, large: T) -> T {
        if isCompact { return compact }
        if isLarge { return large }
        return regular
    }
}