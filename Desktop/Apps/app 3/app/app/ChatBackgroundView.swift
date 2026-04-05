import SwiftUI
import CoreMotion

/// A beautiful background view with fluid, animated colorful gradients and particle effects.
struct ChatBackgroundView: View {
    let isUserScrolling: Bool
    let effectLevel: VisualEffectLevel

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // Number of color blobs (reduced for phones)
    private let blobCount: Int
    
    // Motion manager for parallax effect
    @StateObject private var motionManager = MotionManager()
    
    // Each blob has its own provider for static random properties
    @State private var providers: [BlobProvider] = []
    @State private var particles: [Particle] = []
    @State private var lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
    
    // Animation states
    @State private var isAnimating = false
    
    init(
        isUserScrolling: Bool = false,
        effectLevel: VisualEffectLevel = .balanced
    ) {
        self.isUserScrolling = isUserScrolling
        self.effectLevel = effectLevel

        // Tune counts based on device size
        let baseBlobCount = ResponsiveDesign.isCompact ? 3 : 5
        switch effectLevel {
        case .full:
            self.blobCount = baseBlobCount
        case .balanced:
            self.blobCount = max(2, baseBlobCount - 1)
        case .minimal:
            self.blobCount = 2
        }
        // Initialize blob providers with random values
        _providers = State(initialValue: (0..<self.blobCount).map { _ in BlobProvider() })
        _particles = State(initialValue: (0..<effectLevel.maxBackgroundParticles).map { _ in Particle() })
    }
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Base color for the background
                DesignSystemV2.Colors.background(scheme: colorScheme)
                    .ignoresSafeArea()
                
                // Subtle pattern overlay
                Image("noise_pattern")
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .blendMode(.overlay)
                    .opacity(0.05)
                    .ignoresSafeArea()
                
                if !(reduceMotion || lowPowerMode) {
                    // Animated blobs
                    ZStack {
                        ForEach(0..<blobCount, id: \.self) { i in
                            let provider = providers[i]
                            Circle()
                                .fill(
                                    RadialGradient(
                                        gradient: Gradient(colors: [
                                            blobColor(for: i).opacity(0.7),
                                            blobColor(for: i).opacity(0.0)
                                        ]),
                                        center: .center,
                                        startRadius: 50,
                                        endRadius: geometry.size.height / provider.sizeRatio
                                    )
                                )
                                .frame(
                                    width: geometry.size.height / provider.sizeRatio,
                                    height: geometry.size.height / provider.sizeRatio
                                )
                                .offset(
                                    x: provider.offset.width + motionParallaxOffset(for: geometry).width * provider.parallaxFactor,
                                    y: provider.offset.height + motionParallaxOffset(for: geometry).height * provider.parallaxFactor
                                )
                                .rotationEffect(.degrees(provider.startAngle + (isAnimating && !isUserScrolling ? 360 : 0)))
                                .animation(
                                    Animation.linear(duration: provider.orbitDuration)
                                        .repeatForever(autoreverses: false),
                                    value: isAnimating
                                )
                        }
                    }
                    .blur(radius: effectiveBlurRadius)
                    
                    // Particle system
                    if !isUserScrolling {
                        ZStack {
                            ForEach(particles.indices, id: \.self) { index in
                                Circle()
                                    .fill(particleColor(for: index))
                                    .frame(width: particles[index].size, height: particles[index].size)
                                    .offset(
                                        x: particles[index].position.x * geometry.size.width,
                                        y: particles[index].position.y * geometry.size.height
                                    )
                                    .opacity(particles[index].opacity)
                                    .blur(radius: particles[index].size / 3)
                            }
                        }
                        .opacity(effectLevel == .full ? 0.7 : 0.5)
                    }
                } else {
                    // Lightweight fallback for Reduce Motion / Low Power
                    DesignSystemV2.Colors.gradient(.subtle)
                        .ignoresSafeArea()
                        .opacity(0.6)
                }
                
                // Subtle gradient overlay
                LinearGradient(
                    gradient: Gradient(colors: [
                        Color.white.opacity(0.1),
                        Color.white.opacity(0.0)
                    ]),
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
            }
            .onAppear {
                // Start all blob animations with slight delays for more organic feel
                isAnimating = true
                if !(reduceMotion || lowPowerMode) {
                    // Animate particles
                    for i in particles.indices {
                        animateParticle(at: i)
                    }
                }
            }
        }
    }
    
    // Get color for blob based on index
    private func blobColor(for index: Int) -> Color {
        let colors: [Color] = [
            DesignSystemV2.Colors.primary(scheme: colorScheme),
            DesignSystemV2.Colors.secondary(scheme: colorScheme),
            DesignSystemV2.Colors.accent(scheme: colorScheme),
            DesignSystemV2.Colors.primary(scheme: colorScheme).opacity(0.8),
            DesignSystemV2.Colors.secondary(scheme: colorScheme).opacity(0.8),
            DesignSystemV2.Colors.accent(scheme: colorScheme).opacity(0.8)
        ]
        return colors[index % colors.count]
    }
    
    // Get color for particle based on index
    private func particleColor(for index: Int) -> Color {
        let colors: [Color] = [
            DesignSystemV2.Colors.primary(scheme: colorScheme).opacity(0.5),
            DesignSystemV2.Colors.secondary(scheme: colorScheme).opacity(0.5),
            DesignSystemV2.Colors.accent(scheme: colorScheme).opacity(0.5),
            Color.white.opacity(0.5)
        ]
        return colors[index % colors.count]
    }
    
    // Calculate parallax offset based on device motion
    private func motionParallaxOffset(for geometry: GeometryProxy) -> CGSize {
        guard effectLevel.allowsMotionParallax, !isUserScrolling else {
            return .zero
        }
        let maxOffset: CGFloat = 20
        return CGSize(
            width: motionManager.roll * maxOffset,
            height: motionManager.pitch * maxOffset
        )
    }

    private var effectiveBlurRadius: CGFloat {
        24 * effectLevel.blurMultiplier
    }
    
    // Animate a single particle
    private func animateParticle(at index: Int) {
        let duration = Double.random(in: 5...15)
        
        withAnimation(Animation.easeInOut(duration: duration).repeatForever(autoreverses: true)) {
            // Animate to a new random position
            particles[index].position = CGPoint(
                x: CGFloat.random(in: 0.1...0.9),
                y: CGFloat.random(in: 0.1...0.9)
            )
            
            // Animate opacity
            particles[index].opacity = Double.random(in: 0.3...0.7)
        }
        
        // Schedule next animation with slight delay
        DispatchQueue.main.asyncAfter(deadline: .now() + duration * 0.8) {
            animateParticle(at: index)
        }
    }
}

/// Helper class for blob configuration
private class BlobProvider: ObservableObject {
    /// Random offset for the blob's center relative to its quadrant (in points)
    let offset: CGSize
    /// Random size ratio (blob size relative to screen height)
    let sizeRatio: CGFloat
    /// Random starting angle for rotation animation
    let startAngle: Double
    /// Duration of one full orbit (rotation) in seconds
    let orbitDuration: Double
    /// Parallax factor (how much the blob moves with device motion)
    let parallaxFactor: CGFloat
    
    init() {
        // Randomize blob attributes for organic variation
        self.sizeRatio = CGFloat.random(in: 0.8...1.6)
        self.offset = CGSize(
            width: CGFloat.random(in: -180...180),
            height: CGFloat.random(in: -180...180)
        )
        self.startAngle = Double.random(in: 0..<360)
        self.orbitDuration = Double.random(in: 60...120)
        self.parallaxFactor = CGFloat.random(in: 0.5...1.5)
    }
}

/// Particle for the background effect
private struct Particle {
    /// Position as percentage of screen (0-1)
    var position: CGPoint
    /// Size in points
    var size: CGFloat
    /// Opacity (0-1)
    var opacity: Double
    
    init() {
        self.position = CGPoint(
            x: CGFloat.random(in: 0...1),
            y: CGFloat.random(in: 0...1)
        )
        self.size = CGFloat.random(in: 2...6)
        self.opacity = Double.random(in: 0.2...0.6)
    }
}

/// Motion manager for parallax effect
class MotionManager: ObservableObject {
    @Published var pitch: Double = 0
    @Published var roll: Double = 0
    
    private let motionManager = CMMotionManager()
    
    init() {
        motionManager.deviceMotionUpdateInterval = 1/30 // throttle for perf
        motionManager.startDeviceMotionUpdates(to: .main) { [weak self] data, error in
            guard let data = data, error == nil else { return }
            
            // Scale and limit the motion values
            self?.pitch = min(max(-0.5, data.attitude.pitch / .pi), 0.5)
            self?.roll = min(max(-0.5, data.attitude.roll / .pi), 0.5)
        }
    }
    
    deinit {
        motionManager.stopDeviceMotionUpdates()
    }
}
