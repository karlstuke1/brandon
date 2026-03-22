import SwiftUI

struct LaunchScreen: View {
    @EnvironmentObject var appState: AppState
    @AppStorage("antalented.hasSeenLaunchAnimation") private var hasSeenLaunchAnimation = false
    
    // Animation State
    @State private var symbolTrim: CGFloat = 0.0
    @State private var symbolOpacity: Double = 0.0
    @State private var textOpacity: Double = 0.0
    @State private var textBlur: CGFloat = 10.0
    @State private var textSpacing: CGFloat = 10.0
    @State private var subtextOpacity: Double = 0.0
    @State private var ambientBreathing: Bool = false
    @State private var didStartSequence = false
    
    var body: some View {
        ZStack {
            // 1. Background: The Void with Subtle Breathing
            Color.theme.void
                .ignoresSafeArea()
            
            // Ambient "Hidden Potential" Light
            GeometryReader { geo in
                Circle()
                    .fill(
                        RadialGradient(
                            gradient: Gradient(colors: [
                                Color.theme.white.opacity(0.1),
                                Color.theme.void
                            ]),
                            center: .center,
                            startRadius: 1,
                            endRadius: 300
                        )
                    )
                    .frame(width: 600, height: 600)
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
                    .scaleEffect(ambientBreathing ? 1.1 : 0.9)
                    .opacity(ambientBreathing ? 0.2 : 0.1)
                    .blur(radius: 60)
            }
            
            VStack(spacing: 40) {
                // 2. The Symbol: Drawing Itself
                ZStack {
                    // Glow
                    SymbolShape()
                        .stroke(Color.theme.white.opacity(0.5), lineWidth: 4)
                        .blur(radius: 10)
                        .opacity(symbolOpacity)
                    
                    // Sharp Lines
                    SymbolShape()
                        .trim(from: 0, to: symbolTrim)
                        .stroke(Color.theme.white, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                        .frame(width: 100, height: 100)
                }
                .frame(width: 100, height: 100)
                
                // 3. The Text: Stoic Reveal (Blur + Spacing)
                VStack(spacing: 16) {
                    Text("ANTALENTED")
                        .font(.system(size: 28, weight: .light, design: .serif))
                        .foregroundColor(.theme.white)
                        .tracking(textSpacing)
                        .blur(radius: textBlur)
                        .opacity(textOpacity)
                    
                    Text("ARCHETYPE")
                        .font(.system(size: 14, weight: .medium, design: .default))
                        .foregroundColor(.theme.ash)
                        .tracking(textSpacing * 1.5)
                        .blur(radius: textBlur)
                        .opacity(textOpacity * 0.8)
                }
                
                // 4. The Subtext: Hidden Potential
                Text("KNOW THYSELF")
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundColor(.theme.gold)
                    .tracking(4)
                    .opacity(subtextOpacity)
                    .offset(y: subtextOpacity == 1.0 ? 0 : 10)
            }
            .offset(y: -20) // Visual balance
            
        }
        .onAppear {
            startCinematicSequence()
        }
    }
    
    private func startCinematicSequence() {
        guard !didStartSequence else { return }
        didStartSequence = true

        let isFastPath = hasSeenLaunchAnimation

        withAnimation(.easeInOut(duration: isFastPath ? 1.2 : 2.4).repeatForever(autoreverses: true)) {
            ambientBreathing = true
        }

        if isFastPath {
            symbolTrim = 1.0
            symbolOpacity = 1.0
            textOpacity = 1.0
            textBlur = 0
            textSpacing = 6
            subtextOpacity = 1.0

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                appState.advanceFromLaunch()
            }
            return
        }

        withAnimation(.easeInOut(duration: 0.45)) {
            symbolOpacity = 1.0
            symbolTrim = 1.0
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            Haptics.shared.play(.light)

            withAnimation(.easeOut(duration: 0.5)) {
                textOpacity = 1.0
                textBlur = 0
                textSpacing = 6
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
            withAnimation(.easeOut(duration: 0.35)) {
                subtextOpacity = 1.0
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            hasSeenLaunchAnimation = true
            appState.advanceFromLaunch()
        }
    }
}

// MARK: - Geometric Symbol
// An impossible triangle-inspired shape representing complexity and structure
struct SymbolShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        
        let w = rect.width
        let h = rect.height
        
        // Center point
        let cX = w / 2
        let cY = h / 2
        
        // Triangle Vertices
        let top = CGPoint(x: cX, y: 0)
        let botRight = CGPoint(x: w, y: h * 0.85)
        let botLeft = CGPoint(x: 0, y: h * 0.85)
        
        // Outer Triangle
        path.move(to: top)
        path.addLine(to: botRight)
        path.addLine(to: botLeft)
        path.closeSubpath()
        
        // Inner Detail (The "Hidden" Dimension)
        path.move(to: CGPoint(x: cX, y: h * 0.25))
        path.addLine(to: CGPoint(x: cX, y: h * 0.65)) // Vertical line down center
        
        // Cross lines
        path.move(to: CGPoint(x: w * 0.25, y: h * 0.65))
        path.addLine(to: CGPoint(x: w * 0.75, y: h * 0.65))
        
        return path
    }
}

#Preview {
    LaunchScreen()
        .environmentObject(AppState())
}
