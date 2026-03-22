import SwiftUI

struct QuotesView: View {
    @EnvironmentObject var appState: AppState

    private var quote: DailyQuoteModel? {
        appState.dailyQuote ?? appState.psychologyProfile.map(LocalAdvisorFallback.quote(for:))
    }

    var body: some View {
        ZStack {
            Color.theme.void.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 24) {
                header

                if let quote {
                    VStack(alignment: .leading, spacing: 22) {
                        Text("DAILY QUOTE")
                            .style(.monoData)
                            .foregroundColor(.theme.ember)

                        Text("“\(quote.quote)”")
                            .style(.displayLarge)
                            .foregroundColor(.theme.bone)
                            .multilineTextAlignment(.leading)

                        Text(quote.attribution)
                            .style(.caption)
                            .foregroundColor(.theme.gold)

                        Divider().background(Color.theme.steel)

                        VStack(alignment: .leading, spacing: 12) {
                            Text("Reflection prompt")
                                .style(.bodyEmphasis)
                                .foregroundColor(.theme.bone)
                            Text(quote.reflectionPrompt)
                                .style(.body)
                                .foregroundColor(.theme.smoke)
                        }

                        VStack(alignment: .leading, spacing: 12) {
                            Text("Mantra")
                                .style(.bodyEmphasis)
                                .foregroundColor(.theme.bone)
                            Text(quote.mantra.uppercased())
                                .style(.headline)
                                .foregroundColor(.theme.ember)
                        }
                    }
                    .padding(24)
                    .background(Color.theme.graphite.opacity(0.86))
                    .cornerRadius(22)
                    .overlay(
                        RoundedRectangle(cornerRadius: 22)
                            .stroke(Color.theme.gold.opacity(0.22), lineWidth: 1)
                    )
                } else {
                    ProgressView("Compiling quote…")
                        .tint(.theme.ember)
                        .foregroundColor(.theme.bone)
                }

                Spacer()

                Button("Refresh Quote") {
                    Task {
                        await appState.refreshQuoteCard()
                    }
                }
                .style(.bodyEmphasis)
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(
                    LinearGradient(
                        colors: [.theme.blood, .theme.ember],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .cornerRadius(12)
            }
            .padding()
        }
        .task {
            await appState.bootstrapPremiumContentIfNeeded()
        }
    }

    private var header: some View {
        HStack {
            Button(action: {
                withAnimation {
                    appState.currentScreen = .home
                }
            }) {
                Image(systemName: "chevron.left")
                    .foregroundColor(.theme.bone)
                    .padding(.trailing, 8)
            }

            Spacer()

            Text("DAILY QUOTES")
                .style(.monoData)
                .foregroundColor(.theme.ember)

            Spacer()

            Image(systemName: "chevron.left")
                .foregroundColor(.clear)
                .padding()
        }
    }
}
