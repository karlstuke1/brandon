import SwiftUI

struct HomeMenuView: View {
    @EnvironmentObject var appState: AppState

    private var displayBrief: HomeBriefModel? {
        appState.homeBrief ?? appState.psychologyProfile.map(LocalAdvisorFallback.homeBrief(for:))
    }

    var body: some View {
        ZStack {
            Color.theme.void.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 20) {
                    Text("TODAY")
                        .style(.monoData)
                        .foregroundColor(.theme.gold)
                        .padding(.top, 20)

                    Text(appState.psychologyProfile?.archetypeName ?? "Welcome Back")
                        .style(.headline)
                        .foregroundColor(.theme.bone)

                    if let brief = displayBrief {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(brief.status)
                                .style(.monoData)
                                .foregroundColor(.theme.ember)
                            Text(brief.headline)
                                .style(.headline)
                                .foregroundColor(.theme.bone)
                            Text(brief.body)
                                .style(.body)
                                .foregroundColor(.theme.smoke)
                        }
                        .padding(18)
                        .background(Color.theme.graphite.opacity(0.86))
                        .cornerRadius(18)
                        .padding(.horizontal, 20)
                    }

                    VStack(spacing: 12) {
                        menuButton("Live Dossier", icon: "message.badge.waveform", destination: .aiChat)
                        menuButton("Missions", icon: "list.bullet.clipboard", destination: .tasks)
                        menuButton("Wisdom", icon: "quote.opening", destination: .quotes)
                        menuButton("Dossier", icon: "person.crop.circle", destination: .dashboard)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 30)
                }
            }
        }
        .task { await appState.bootstrapPremiumContentIfNeeded() }
    }

    private func menuButton(_ title: String, icon: String, destination: AppScreen) -> some View {
        Button {
            withAnimation { appState.currentScreen = destination }
        } label: {
            HStack {
                Image(systemName: icon).foregroundColor(.theme.gold)
                Text(title)
                    .style(.bodyEmphasis)
                    .foregroundColor(.theme.bone)
                Spacer()
                Image(systemName: "chevron.right").foregroundColor(.theme.ash)
            }
            .padding(18)
            .background(Color.theme.graphite.opacity(0.84))
            .cornerRadius(16)
        }
        .buttonStyle(.plain)
    }
}
