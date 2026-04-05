import SwiftUI

/// Modern, sophisticated background with subtle animations following best practices
struct ModernChatBackground: View {
    @StateObject private var designSystem = DesignSystemV2.shared
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    
    // Subtle animation states
    @State private var gradientRotation: Double = 0
    @State private var meshOffset: CGFloat = 0
    
    var body: some View {
        ZStack {
            // Base background color
            DesignSystemV2.Colors.background(scheme: colorScheme)
                .ignoresSafeArea()
            
            // Subtle gradient mesh
            meshGradient
                .ignoresSafeArea()
            
            // Noise texture for depth (very subtle)
            noiseOverlay
                .ignoresSafeArea()
        }
        .onAppear {
            startSubtleAnimations()
        }
    }
    
    // MARK: - Gradient Mesh
    
    private var meshGradient: some View {
        Canvas { context, size in
            // Create a subtle gradient mesh effect
            let colors = gradientColors
            
            // Draw soft gradient blobs
            for (index, position) in meshPositions.enumerated() {
                let color = colors[index % colors.count]
                let center = CGPoint(
                    x: size.width * position.x,
                    y: size.height * position.y
                )
                
                // Create radial gradient
                let gradient = Gradient(colors: [
                    color.opacity(0.15),
                    color.opacity(0.05),
                    color.opacity(0)
                ])
                
                
                // Draw soft circle
                context.fill(
                    Circle().path(in: CGRect(
                        x: center.x - size.width * 0.4,
                        y: center.y - size.width * 0.4,
                        width: size.width * 0.8,
                        height: size.width * 0.8
                    )),
                    with: .radialGradient(
                        gradient,
                        center: center,
                        startRadius: 0,
                        endRadius: size.width * 0.4
                    )
                )
            }
        }
        .blur(radius: 30) // Lighter blur for performance
        .rotationEffect(.degrees(reduceMotion ? 0 : gradientRotation))
        .drawingGroup() // offload to Metal where possible
    }
    
    // MARK: - Noise Overlay
    
    private var noiseOverlay: some View {
        // Subtle noise texture for sophistication
        Rectangle()
            .fill(
                ImagePaint(
                    image: Image(systemName: "circle.fill"),
                    scale: 0.01
                )
                .opacity(0.02)
            )
            .blendMode(.overlay)
    }
    
    // MARK: - Helper Properties
    
    private var gradientColors: [Color] {
        [
            DesignSystemV2.Colors.primary(scheme: colorScheme),
            DesignSystemV2.Colors.secondary(scheme: colorScheme),
            DesignSystemV2.Colors.accent(scheme: colorScheme)
        ]
    }
    
    private let meshPositions: [(x: CGFloat, y: CGFloat)] = [
        (0.2, 0.3),
        (0.8, 0.2),
        (0.5, 0.7),
        (0.1, 0.8),
        (0.9, 0.6)
    ]
    
    // MARK: - Subtle Animations
    
    private func startSubtleAnimations() {
        // Only animate if motion isn't reduced
        guard !reduceMotion else {
            gradientRotation = 0
            return
        }
        withAnimation(
            Animation.linear(duration: 180).repeatForever(autoreverses: false)
        ) { gradientRotation = 360 }
    }
}

/// Alternative minimalist background option
struct MinimalChatBackground: View {
    @Environment(\.colorScheme) var colorScheme
    
    var body: some View {
        ZStack {
            // Base background with subtle gradient
            LinearGradient(
                colors: [
                    DesignSystemV2.Colors.background(scheme: colorScheme),
                    DesignSystemV2.Colors.background(scheme: colorScheme).opacity(0.98),
                    DesignSystemV2.Colors.surface(scheme: colorScheme).opacity(0.5)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            
            // Very subtle texture overlay for depth
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.02),
                            Color.clear,
                            Color.black.opacity(0.02)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .ignoresSafeArea()
                .blendMode(.overlay)
        }
    }
}

/// Sophisticated mesh gradient background
struct MeshGradientBackground: View {
    @Environment(\.colorScheme) var colorScheme
    @State private var animateGradient = false
    
    var body: some View {
        ZStack {
            // Base color
            DesignSystemV2.Colors.background(scheme: colorScheme)
                .ignoresSafeArea()
            
            // Mesh gradient effect using multiple layers
            ForEach(0..<3) { index in
                ellipseMesh(for: index)
            }
            .compositingGroup()
            .blur(radius: 80)
            .opacity(0.5)
            .ignoresSafeArea()
        }
    }
    
    @ViewBuilder
    private func ellipseMesh(for index: Int) -> some View {
        let colors = [
            DesignSystemV2.Colors.primary(scheme: colorScheme),
            DesignSystemV2.Colors.secondary(scheme: colorScheme),
            DesignSystemV2.Colors.accent(scheme: colorScheme)
        ]
        
        Ellipse()
            .fill(colors[index % colors.count])
            .frame(width: 300, height: 300)
            .offset(
                x: index == 0 ? -100 : index == 1 ? 100 : 0,
                y: index == 0 ? -150 : index == 1 ? 0 : 150
            )
            .scaleEffect(animateGradient ? 1.2 : 1.0)
            .animation(
                Animation.easeInOut(duration: Double.random(in: 8...12))
                    .repeatForever(autoreverses: true)
                    .delay(Double(index) * 0.5),
                value: animateGradient
            )
            .onAppear {
                animateGradient = true
            }
    }
}

// MARK: - Background Style Options

enum BackgroundStyle: String, CaseIterable {
    case modern = "Modern Gradient"
    case minimal = "Minimal"
    case mesh = "Mesh Gradient"
    
    @ViewBuilder
    var view: some View {
        switch self {
        case .modern:
            ModernChatBackground()
        case .minimal:
            MinimalChatBackground()
        case .mesh:
            MeshGradientBackground()
        }
    }
}

// MARK: - Preview Provider

struct ChatBackgroundPreviews: PreviewProvider {
    static var previews: some View {
        VStack {
            // Preview all styles
            ForEach(BackgroundStyle.allCases, id: \.self) { style in
                style.view
                    .frame(height: 200)
                    .cornerRadius(20)
                    .padding()
                    .overlay(
                        Text(style.rawValue)
                            .font(.caption)
                            .padding(8)
                            .background(.ultraThinMaterial)
                            .cornerRadius(8)
                            .padding()
                    )
            }
        }
        .previewLayout(.sizeThatFits)
    }
}