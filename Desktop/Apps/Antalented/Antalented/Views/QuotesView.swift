import SwiftUI

struct QuotesView: View {
    @EnvironmentObject var appState: AppState

    private var quote: DailyQuoteModel? {
        appState.dailyQuote ?? appState.psychologyProfile.map(LocalAdvisorFallback.quote(for:))
    }

    var body: some View {
        ZStack {
            Color.theme.void.ignoresSafeArea()
            VStack(spacing: 20) {
                HStack {
                    Button("Back") { appState.currentScreen = .home }
                        .style(.caption)
                        .foregroundColor(.theme.gold)
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)

                Spacer()

                if let quote {
                    Text("\"\(quote.quote)\"")
                        .style(.displayLarge)
                        .foregroundColor(.theme.bone)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                    Text(quote.attribution)
                        .style(.monoData)
                        .foregroundColor(.theme.gold)
                    Text(quote.reflectionPrompt)
                        .style(.body)
                        .foregroundColor(.theme.smoke)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                }

                Spacer()
            }
        }
    }
}
