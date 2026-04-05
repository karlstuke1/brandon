import SwiftUI

/// DesignSystem defines the app's visual language including colors, typography, spacing, and animations.
enum DesignSystem {
    // MARK: - Colors
    enum Colors {
        // Primary palette
        static let primary = Color(hex: "8A2BE2") // Deep purple
        static let secondary = Color(hex: "FF69B4") // Hot pink
        static let accent = Color(hex: "1E90FF") // Dodger blue
        
        // Background colors
        static let backgroundPrimary = Color(hex: "E6E8F4") // Darker for contrast
        static let backgroundSecondary = Color(hex: "E0E2F0")
        
        // Text colors
        static let textPrimary = Color(hex: "1A1A2E")
        static let textSecondary = Color(hex: "4A4A68")
        static let textTertiary = Color(hex: "8E8EA0")
        
        // Message bubble colors
        static let userBubbleStart = Color(hex: "9370DB") // MediumPurple
        static let userBubbleEnd = Color(hex: "C71585") // MediumVioletRed
        static let assistantBubbleStart = Color(hex: "FFFFFF")
        static let assistantBubbleEnd = Color(hex: "F0F4FF")
        
        // UI element colors
        static let shadow = Color.black.opacity(0.1)
        static let overlay = Color.white.opacity(0.2)
        
        // Dark mode variants
        static let primaryDark = Color(hex: "9D4EFF")
        static let secondaryDark = Color(hex: "FF8AC4")
        static let accentDark = Color(hex: "47A3FF")
        static let backgroundPrimaryDark = Color(hex: "1A1A2E")
        static let backgroundSecondaryDark = Color(hex: "252538")
        
        // Gradient presets
        static let userGradient = LinearGradient(
            gradient: Gradient(colors: [userBubbleStart, userBubbleEnd]),
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        
        static let assistantGradient = LinearGradient(
            gradient: Gradient(colors: [assistantBubbleStart, assistantBubbleEnd]),
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        
        static let backgroundGradient = LinearGradient(
            gradient: Gradient(colors: [
                Color(hex: "483D8B"), // DarkSlateBlue
                Color(hex: "6A5ACD")  // SlateBlue
            ]),
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        
        static let callBackgroundGradient = LinearGradient(
            gradient: Gradient(colors: [
                Color(hex: "2A1758"),
                Color(hex: "1A1A2E")
            ]),
            startPoint: .top,
            endPoint: .bottom
        )
    }
    
    // MARK: - Typography
    enum Typography {
        // Font sizes
        static let title: Font = .system(size: 24 * 1.2, weight: .semibold)
        static let subtitle: Font = .system(size: 18 * 1.2, weight: .medium)
        static let body: Font = .system(size: 16 * 1.2, weight: .regular)
        static let caption: Font = .system(size: 14 * 1.2, weight: .regular)
        static let inputText: Font = .system(size: 17 * 1.2, weight: .regular)
        
        // Line heights (as multipliers)
        static let titleLineHeight: CGFloat = 1.3
        static let bodyLineHeight: CGFloat = 1.5
        static let captionLineHeight: CGFloat = 1.2
        
        // Letter spacing
        static let titleLetterSpacing: CGFloat = -0.5
        static let bodyLetterSpacing: CGFloat = 0.2
    }
    
    // MARK: - Dimensions
    enum Dimensions {
        // Corner radii
        static let cornerRadiusLarge: CGFloat = 16
        static let cornerRadiusMedium: CGFloat = 12
        static let cornerRadiusSmall: CGFloat = 8
        
        // Message bubble specific
        static let messageBubbleRadius: CGFloat = 18
        static let messageBubbleSmallRadius: CGFloat = 6
        
        // Spacing
        static let spacingSmall: CGFloat = 8
        static let spacingMedium: CGFloat = 16
        static let spacingLarge: CGFloat = 24
        
        // Shadows
        static let shadowSmall: CGFloat = 2
        static let shadowMedium: CGFloat = 4
        static let shadowLarge: CGFloat = 8
        
        // Icon sizes
        static let iconSmall: CGFloat = 20
        static let iconMedium: CGFloat = 24
        static let iconLarge: CGFloat = 32
        
        // Avatar sizes
        static let avatarSmall: CGFloat = 32
        static let avatarMedium: CGFloat = 48
        static let avatarLarge: CGFloat = 120
    }
    
    // MARK: - Animations
    enum Animations {
        // Durations
        static let durationFast: Double = 0.2
        static let durationMedium: Double = 0.3
        static let durationSlow: Double = 0.5
        
        // Spring configurations
        static let springBouncy = Animation.spring(response: 0.3, dampingFraction: 0.7, blendDuration: 0.3)
        static let springGentle = Animation.spring(response: 0.5, dampingFraction: 0.9, blendDuration: 0.3)
        
        // Easing curves
        static let easeOut = Animation.easeOut(duration: durationMedium)
        static let easeInOut = Animation.easeInOut(duration: durationMedium)
        
        // Repeated animations
        static func pulse(duration: Double = 1.5) -> Animation {
            Animation.easeInOut(duration: duration)
                .repeatForever(autoreverses: true)
        }
        
        static func wave(duration: Double = 1.0, delay: Double = 0.0) -> Animation {
            Animation.easeInOut(duration: duration)
                .repeatForever(autoreverses: true)
                .delay(delay)
        }
    }
}

// MARK: - Helper Extensions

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
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

extension View {
    // Apply standard shadow
    func standardShadow(radius: CGFloat = DesignSystem.Dimensions.shadowSmall) -> some View {
        self.shadow(
            color: DesignSystem.Colors.shadow,
            radius: radius,
            x: 0,
            y: radius / 2
        )
    }
    
    // Apply inner shadow (overlay technique)
    func innerShadow(color: Color = DesignSystem.Colors.shadow.opacity(0.5), radius: CGFloat = 3) -> some View {
        self.overlay(
            RoundedRectangle(cornerRadius: DesignSystem.Dimensions.cornerRadiusMedium)
                .stroke(color, lineWidth: 1)
                .blur(radius: radius)
                .mask(
                    RoundedRectangle(cornerRadius: DesignSystem.Dimensions.cornerRadiusMedium)
                )
        )
    }
    
    // Apply glow effect
    func glow(color: Color = DesignSystem.Colors.primary, radius: CGFloat = 10) -> some View {
        self.shadow(color: color.opacity(0.5), radius: radius, x: 0, y: 0)
    }
}

// MARK: - Typography
struct DesignSystemTypography {
    static let title = Font.system(.title, design: .rounded).weight(.bold)
    static let subtitle = Font.system(.headline, design: .rounded)
    static let body = Font.system(.body, design: .rounded)
    static let caption = Font.system(.caption, design: .rounded)
    static let inputText = Font.system(.body, design: .rounded)
}

extension Font {
    // Example helper – use everywhere instead of fixed sizes
    static func dsTitle() -> Font { .system(.title2, design: .rounded).weight(.semibold) }
} 