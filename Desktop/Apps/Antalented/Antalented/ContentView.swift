import SwiftUI

struct ContentView: View {
    @EnvironmentObject var appState: AppState
    
    var body: some View {
        ZStack {
            // Global Atmospheric Background
            RadialGradient(
                gradient: Gradient(colors: [
                    Color(hex: "1A1A1A"), // Inner: Dark Grey
                    Color(hex: "050505")  // Outer: Near Black
                ]),
                center: .center,
                startRadius: 50,
                endRadius: 600
            )
            .ignoresSafeArea()
            
            // Film Grain / Noise Overlay
            // Using a geometric pattern to simulate noise efficiently
            GeometryReader { geometry in
                ZStack {
                    Color.white.opacity(0.02)
                    .blendMode(.overlay)
                }
            }
            .ignoresSafeArea()
            .allowsHitTesting(false) // Pass touches through
            
            switch appState.currentScreen {
            case .launch:
                LaunchScreen()
            case .onboarding:
                OnboardingView()
            case .quiz:
                QuizView()
            case .selfieCapture:
                SelfieCaptureView()
            case .analysis:
                AnalysisView()
            case .imageReveal:
                PersonalizedPreviewPaywallView(mode: .postAnalysis)
            case .paywall:
                PersonalizedPreviewPaywallView(mode: .postAnalysis)
            case .resultReveal:
                ResultRevealView()
            case .home:
                HomeMenuView()
            case .aiChat:
                AIChatView()
            case .tasks:
                TasksView()
            case .quotes:
                QuotesView()
            case .dashboard:
                DashboardView()
            }
        }
        .preferredColorScheme(.dark)
        .animation(.easeInOut(duration: 0.3), value: appState.currentScreen)
    }
}
