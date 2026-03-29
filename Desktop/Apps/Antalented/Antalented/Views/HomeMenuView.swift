import SwiftUI

struct HomeMenuView: View {
    @EnvironmentObject var appState: AppState

    private var displayBrief: HomeBriefModel? {
        appState.homeBrief ?? appState.psychologyProfile.map(LocalAdvisorFallback.homeBrief(for:))
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.3).ignoresSafeArea()

            ScrollView {
                VStack(spacing: 24) {
                    header

                    if appState.isGeneratingPremiumContent && appState.homeBrief == nil {
                        ProgressView("Loading today's guidance…")
                            .tint(.theme.ember)
                            .foregroundColor(.theme.bone)
                            .padding()
                    }

                    if let brief = displayBrief {
                        DossierBriefCard(brief: brief) { action in
                            Haptics.shared.play(.light)
                            appState.queueQuickAction(action)
                        }
                    }

                    if let error = appState.premiumErrorMessage, !error.isEmpty {
                        Text(error)
                            .style(.caption)
                            .foregroundColor(.theme.ash)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                    }

                    featureGrid
                    Spacer().frame(height: 32)
                }
                .padding(.bottom, 40)
            }
            .refreshable {
                await appState.bootstrapPremiumContent(force: true)
            }
        }
        .task {
            await appState.bootstrapPremiumContentIfNeeded()
        }
    }

    private var header: some View {
        VStack(spacing: 10) {
            Text("TODAY")
                .style(.monoData)
                .foregroundColor(.theme.ember)
                .padding(.top, 20)

            Text(appState.psychologyProfile?.archetypeName ?? "Welcome Back")
                .style(.headline)
                .foregroundColor(.theme.bone)

            if let profile = appState.psychologyProfile {
                HStack(spacing: 12) {
                    Label("Focus: \(profile.dominantVector)", systemImage: "scope")
                    Text("Growth edge: \(profile.pressurePoint)")
                }
                .font(.caption)
                .foregroundColor(.theme.smoke)
            }
        }
    }

    private var featureGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
            MenuCard(
                title: "Live Dossier",
                icon: "waveform.path.ecg",
                color: .theme.ember,
                description: "Interactive guidance"
            ) {
                withAnimation {
                    appState.currentScreen = .aiChat
                }
            }

            MenuCard(
                title: "Missions",
                icon: "list.bullet.clipboard",
                color: .theme.frost,
                description: "Actionable exercises"
            ) {
                withAnimation {
                    appState.currentScreen = .tasks
                }
            }

            MenuCard(
                title: "Wisdom",
                icon: "quote.opening",
                color: .theme.gold,
                description: "Quote + reflection"
            ) {
                withAnimation {
                    appState.currentScreen = .quotes
                }
            }

            MenuCard(
                title: "Dossier",
                icon: "person.crop.circle",
                color: .theme.blood,
                description: "Profile insights"
            ) {
                withAnimation {
                    appState.currentScreen = .dashboard
                }
            }
        }
        .padding(.horizontal)
    }
}

private struct DossierBriefCard: View {
    let brief: HomeBriefModel
    let onTapQuickAction: (QuickActionModel) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(brief.status)
                .style(.monoData)
                .foregroundColor(.theme.ember)

            Text(brief.headline)
                .style(.headline)
                .foregroundColor(.theme.bone)

            Text(brief.subheadline)
                .style(.bodyEmphasis)
                .foregroundColor(.theme.gold)

            Text(brief.body)
                .style(.body)
                .foregroundColor(.theme.smoke)
                .lineSpacing(4)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(brief.quickActions) { action in
                        Button(action.title) {
                            onTapQuickAction(action)
                        }
                        .buttonStyle(QuickActionChipStyle())
                    }
                }
            }
        }
        .padding(20)
        .background(Color.theme.graphite.opacity(0.85))
        .cornerRadius(18)
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.theme.ember.opacity(0.25), lineWidth: 1)
        )
        .padding(.horizontal)
    }
}

private struct QuickActionChipStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .style(.caption)
            .foregroundColor(.theme.bone)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color.theme.steel.opacity(configuration.isPressed ? 0.95 : 0.8))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.theme.ember.opacity(0.25), lineWidth: 1)
            )
            .cornerRadius(10)
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
    }
}

struct MenuCard: View {
    let title: String
    let icon: String
    let color: Color
    let description: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: icon)
                        .font(.system(size: 24))
                        .foregroundColor(color)
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 12))
                        .foregroundColor(.theme.ash)
                }

                Spacer()

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .style(.headline)
                        .foregroundColor(.theme.bone)

                    Text(description)
                        .style(.caption)
                        .foregroundColor(.theme.smoke)
                }
            }
            .padding()
            .frame(height: 160)
            .background(Color.theme.graphite.opacity(0.8))
            .cornerRadius(16)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(color.opacity(0.3), lineWidth: 1)
            )
            .shadow(color: color.opacity(0.1), radius: 10, x: 0, y: 5)
        }
        .buttonStyle(PlainButtonStyle())
    }
}
