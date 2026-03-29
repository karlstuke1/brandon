import SwiftUI

// MARK: - 1.1 Color Palette
extension Color {
    static let theme = Theme()
    
    struct Theme {
        let void = Color(hex: "000000")
        let obsidian = Color(hex: "0A0A0A")
        let graphite = Color(hex: "1A1A1A")
        let steel = Color(hex: "2A2A2A")
        let ash = Color(hex: "666666")
        let smoke = Color(hex: "999999")
        let bone = Color(hex: "E5E5E5")
        let white = Color(hex: "FFFFFF")
        let blood = Color(hex: "8B0000")
        let ember = Color(hex: "FF4500")
        let gold = Color(hex: "C9A227")
        let frost = Color(hex: "4A90D9")
        
        // Atmospheric
        let vignetteStart = Color(hex: "000000") // Pure black center
        let vignetteEnd = Color(hex: "0A0A0A")   // Slightly lighter edge
    }
}

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 0)
        }

        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue:  Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

// MARK: - 1.2 Typography System
extension Font {
    // Updated to Serif for mystic feel
    static let displayHero = Font.system(size: 48, weight: .light, design: .serif)
    static let displayLarge = Font.system(size: 36, weight: .light, design: .serif)
    static let displayScore = Font.system(size: 72, weight: .bold, design: .serif)
    static let headline = Font.system(size: 24, weight: .medium, design: .serif)
    
    // Keep body readable but slightly more classic
    static let bodyText = Font.system(size: 17, weight: .regular, design: .default)
    static let bodyEmphasis = Font.system(size: 17, weight: .semibold, design: .default)
    static let captionText = Font.system(size: 13, weight: .regular, design: .default)
    static let monoData = Font.system(size: 14, weight: .medium, design: .monospaced)
}

struct TypographyModifier: ViewModifier {
    enum Style {
        case displayHero, displayLarge, displayScore, headline, body, bodyEmphasis, caption, monoData
    }
    
    let style: Style
    
    func body(content: Content) -> some View {
        switch style {
        case .displayHero:
            content.font(.displayHero).tracking(2) // Increased tracking for elegance
        case .displayLarge:
            content.font(.displayLarge).tracking(1)
        case .displayScore:
            content.font(.displayScore)
        case .headline:
            content.font(.headline)
        case .body:
            content.font(.bodyText)
        case .bodyEmphasis:
            content.font(.bodyEmphasis)
        case .caption:
            content.font(.captionText).tracking(0.02 * 13)
        case .monoData:
            content.font(.monoData).tracking(0.05 * 14)
        }
    }
}

extension View {
    func style(_ style: TypographyModifier.Style) -> some View {
        modifier(TypographyModifier(style: style))
    }
}

// MARK: - Atmosphere Modifiers

struct MysticBackgroundModifier: ViewModifier {
    func body(content: Content) -> some View {
        ZStack {
            // Deep Vignette Background
            RadialGradient(
                gradient: Gradient(colors: [
                    Color(hex: "1A1A1A"), // Center: Slightly lighter
                    Color(hex: "000000")  // Edges: Pure void
                ]),
                center: .center,
                startRadius: 100,
                endRadius: 500
            )
            .ignoresSafeArea()
            
            // Grain Overlay
            GeometryReader { _ in
                Rectangle()
                    .fill(Color.white.opacity(0.03)) // Very subtle noise base
                    .blendMode(.overlay)
                    // In a real app, we'd use a Tiled Image or Custom Shader for grain.
                    // Here, we simulate it with a high-frequency pattern or just a texture if we had assets.
                    // Since we don't have assets, we'll use a ZStack of dot patterns or just keep the gradient which adds depth.
                    // Let's use a pattern for noise.
                
                // Noise Simulation (Simplified with particles in main view, here just atmosphere)
                Color.black.opacity(0.1) // Darken slightly
            }
            .ignoresSafeArea()
            
            content
        }
    }
}

extension View {
    func mysticBackground() -> some View {
        modifier(MysticBackgroundModifier())
    }
}

// MARK: - 1.4 Global Animation Curves
extension Animation {
    static let dramaticEnter = Animation.spring(response: 0.6, dampingFraction: 0.7)
    static let subtleShift = Animation.easeInOut(duration: 0.3)
    static let heavyPress = Animation.spring(response: 0.3, dampingFraction: 0.5)
    static let slowReveal = Animation.easeOut(duration: 0.8)
    static let pulse = Animation.easeInOut(duration: 1.2).repeatForever(autoreverses: true)
}

// MARK: - 1.5 Haptic Feedback Patterns
import UIKit

class Haptics {
    static let shared = Haptics()
    
    private init() {}
    
    func play(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.impactOccurred()
    }
    
    func notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(type)
    }
    
    func dramaticRumble() {
        // Custom pattern: 3x heavy at 0.15s intervals
        play(.heavy)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            self.play(.heavy)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) {
            self.play(.heavy)
        }
    }
}
