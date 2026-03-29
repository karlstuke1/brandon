import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject var appState: AppState
    @State private var page = 0

    private let pages: [(String, String)] = [
        ("A sharper read on your own patterns.", "This onboarding is short. It looks at your decision style under pressure."),
        ("Not therapy. Not fluff.", "You will get a direct profile, a premium advisor, and daily follow-up guidance."),
        ("Start the sequence.", "Answer honestly. The result is stronger when you stop optimizing the image.")
    ]

    var body: some View {
        ZStack {
            QuestionSceneBackgroundView(descriptor: .onboarding(page: page), pointCloud: nil, phase: .idle, eventToken: page)
            Color.black.opacity(0.45).ignoresSafeArea()

            VStack(spacing: 24) {
                Spacer()
                Text("ONBOARDING")
                    .style(.monoData)
                    .foregroundColor(.theme.gold)

                Text(pages[page].0)
                    .style(.displayLarge)
                    .foregroundColor(.theme.bone)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)

                Text(pages[page].1)
                    .style(.body)
                    .foregroundColor(.theme.smoke)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)

                Spacer()

                Button(page == pages.count - 1 ? "Begin" : "Continue") {
                    if page < pages.count - 1 {
                        withAnimation { page += 1 }
                    } else {
                        appState.completeOnboarding()
                    }
                }
                .style(.bodyEmphasis)
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(LinearGradient(colors: [.theme.blood, .theme.ember], startPoint: .leading, endPoint: .trailing))
                .cornerRadius(14)
                .padding(.horizontal, 24)
                .padding(.bottom, 36)
            }
        }
    }
}
