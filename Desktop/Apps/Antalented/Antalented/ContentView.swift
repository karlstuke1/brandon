import SwiftUI

struct ContentView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        Group {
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
                ImageRevealView()
            case .paywall:
                PaywallView()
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
        .background(Color.theme.void.ignoresSafeArea())
    }
}
