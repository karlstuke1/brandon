import SwiftUI

struct RelationshipProgressBar: View {
    @Binding var currentProgress: Double // 0.0 to 1.0
    @Binding var isLevelingUp: Bool
    let currentLevel: Int
    
    @State private var sparkleAnimation = false
    @State private var pulseAnimation = false
    @State private var showLevelUpEffect = false
    
    // Gradient colors for the progress bar
    private let progressGradient = LinearGradient(
        gradient: Gradient(colors: [
            Color(red: 1.0, green: 0.4, blue: 0.6),
            Color(red: 1.0, green: 0.2, blue: 0.5),
            Color(red: 0.9, green: 0.1, blue: 0.4)
        ]),
        startPoint: .leading,
        endPoint: .trailing
    )

    private var progressBarWidth: CGFloat {
        UIScreen.main.bounds.width <= 430 ? 84 : (ResponsiveDesign.isCompact ? 92 : 120)
    }

    private var containerHorizontalPadding: CGFloat {
        UIScreen.main.bounds.width <= 430 ? 6 : (ResponsiveDesign.isCompact ? 8 : 12)
    }

    private var containerVerticalPadding: CGFloat {
        UIScreen.main.bounds.width <= 430 ? 5 : (ResponsiveDesign.isCompact ? 6 : 8)
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            // Level indicator with progressive glow
            HStack(spacing: 4) {
                ForEach(0..<5) { index in
                    HeartIndicator(
                        index: index,
                        currentLevel: currentLevel,
                        progress: currentProgress,
                        pulseAnimation: pulseAnimation
                    )
                }
            }
            
            // Progress bar
            ZStack(alignment: .leading) {
                // Background
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.gray.opacity(0.2))
                    .frame(width: progressBarWidth, height: 4)
                
                // Progress fill
                RoundedRectangle(cornerRadius: 8)
                    .fill(progressGradient)
                    .frame(width: progressBarWidth * currentProgress, height: 4)
                    .animation(.spring(response: 0.5, dampingFraction: 0.8), value: currentProgress)
                    .overlay(
                        // Shimmer effect
                        RoundedRectangle(cornerRadius: 8)
                            .fill(
                                LinearGradient(
                                    gradient: Gradient(colors: [
                                        Color.white.opacity(0.0),
                                        Color.white.opacity(0.3),
                                        Color.white.opacity(0.0)
                                    ]),
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .offset(x: sparkleAnimation ? progressBarWidth : -40)
                            .animation(
                                Animation.linear(duration: 1.5)
                                    .repeatForever(autoreverses: false),
                                value: sparkleAnimation
                            )
                            .allowsHitTesting(false)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            
            // Sparkle particles for level up
            if showLevelUpEffect {
                SparkleEffect()
                    .frame(width: progressBarWidth, height: 50)
                    .offset(y: -25)
                    .transition(.opacity)
                    .zIndex(10)
            }
        }
        .padding(.horizontal, containerHorizontalPadding)
        .padding(.vertical, containerVerticalPadding)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white.opacity(0.1))
                .background(.ultraThinMaterial)
                .cornerRadius(12)
        )
        .scaleEffect(isLevelingUp ? 1.1 : 1.0)
        .animation(.spring(response: 0.3, dampingFraction: 0.5), value: isLevelingUp)
        .onAppear {
            sparkleAnimation = true
        }
        .onChange(of: isLevelingUp) { newValue in
            if newValue {
                // Trigger level up animations
                withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) {
                    showLevelUpEffect = true
                    pulseAnimation = true
                }
                
                // Haptic feedback
                let impactHeavy = UIImpactFeedbackGenerator(style: .heavy)
                impactHeavy.impactOccurred()
                
                // Reset animations after delay
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                    withAnimation {
                        showLevelUpEffect = false
                        pulseAnimation = false
                        isLevelingUp = false
                    }
                }
            }
        }
    }
}

// Sparkle effect for level up
struct SparkleEffect: View {
    @State private var sparkles: [Sparkle] = []
    
    struct Sparkle: Identifiable {
        let id = UUID()
        let x: CGFloat
        let y: CGFloat
        let scale: CGFloat
        let delay: Double
    }
    
    var body: some View {
        ZStack {
            ForEach(sparkles) { sparkle in
                Image(systemName: "sparkle")
                    .font(.system(size: 12))
                    .foregroundColor(.yellow)
                    .scaleEffect(sparkle.scale)
                    .position(x: sparkle.x, y: sparkle.y)
                    .opacity(0)
                    .animation(
                        Animation.easeOut(duration: 1.0)
                            .delay(sparkle.delay),
                        value: sparkles.count
                    )
                    .onAppear {
                        withAnimation(
                            Animation.easeOut(duration: 1.0)
                                .delay(sparkle.delay)
                        ) {
                            // Animate opacity
                        }
                    }
                    .modifier(SparkleModifier(delay: sparkle.delay))
            }
        }
        .onAppear {
            // Generate random sparkles
            for i in 0..<8 {
                sparkles.append(
                    Sparkle(
                        x: CGFloat.random(in: 20...100),
                        y: CGFloat.random(in: 10...40),
                        scale: CGFloat.random(in: 0.5...1.2),
                        delay: Double(i) * 0.1
                    )
                )
            }
        }
    }
}

// Modifier for sparkle animation
struct SparkleModifier: ViewModifier {
    let delay: Double
    @State private var isAnimating = false
    
    func body(content: Content) -> some View {
        content
            .scaleEffect(isAnimating ? 0 : 1)
            .opacity(isAnimating ? 0 : 1)
            .offset(y: isAnimating ? -20 : 0)
            .onAppear {
                withAnimation(
                    Animation.easeOut(duration: 1.0)
                        .delay(delay)
                ) {
                    isAnimating = true
                }
            }
    }
}

// Heart indicator with progressive glow effect
struct HeartIndicator: View {
    let index: Int
    let currentLevel: Int
    let progress: Double
    let pulseAnimation: Bool
    
    @State private var glowAnimation = false
    
    // Calculate if this heart should glow based on progress
    var shouldGlow: Bool {
        return index == currentLevel && progress > 0.3
    }
    
    // Calculate glow intensity based on progress
    var glowIntensity: Double {
        if index < currentLevel {
            return 0.8 // Filled hearts have constant glow
        } else if index == currentLevel {
            // Progressive glow for the current level heart
            return progress * 0.8
        }
        return 0
    }
    
    // Heart color with gradient
    var heartColor: Color {
        if index < currentLevel {
            return Color.pink
        } else if index == currentLevel && progress > 0 {
            // Gradient transition for current heart
            return Color.pink.opacity(0.5 + progress * 0.5)
        }
        return Color.gray.opacity(0.5) // Increased opacity for better visibility
    }
    
    var body: some View {
        ZStack {
            // Glow layer (behind the heart)
            if glowIntensity > 0 {
                Image(systemName: "heart.fill")
                    .font(.system(size: 8))
                    .foregroundColor(Color.pink)
                    .blur(radius: glowAnimation ? 4 : 2)
                    .opacity(glowIntensity)
                    .scaleEffect(glowAnimation ? 1.5 : 1.2)
                    .animation(
                        Animation.easeInOut(duration: 1.5)
                            .repeatForever(autoreverses: true),
                        value: glowAnimation
                    )
            }
            
            // Main heart
            Image(systemName: index < currentLevel ? "heart.fill" : "heart")
                .font(.system(size: 12)) // Increased size for visibility
                .foregroundStyle(
                    LinearGradient(
                        gradient: Gradient(colors: [
                            heartColor,
                            heartColor.opacity(0.8)
                        ]),
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .scaleEffect(pulseAnimation && index == currentLevel - 1 ? 1.3 : 1.0)
                .shadow(color: heartColor, radius: glowIntensity * 3)
                .animation(.spring(response: 0.3, dampingFraction: 0.5), value: pulseAnimation)
                .animation(.easeInOut(duration: 0.5), value: heartColor)
        }
        .onAppear {
            glowAnimation = true
        }
    }
}

// Preview provider
struct RelationshipProgressBar_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 20) {
            RelationshipProgressBar(
                currentProgress: .constant(0.3),
                isLevelingUp: .constant(false),
                currentLevel: 1
            )
            
            RelationshipProgressBar(
                currentProgress: .constant(0.7),
                isLevelingUp: .constant(false),
                currentLevel: 3
            )
            
            RelationshipProgressBar(
                currentProgress: .constant(0.95),
                isLevelingUp: .constant(true),
                currentLevel: 4
            )
        }
        .padding()
        .background(Color.gray)
    }
}
