import SwiftUI

struct DashboardView: View {
    @EnvironmentObject var appState: AppState

    private var dossier: DossierInsightBundle? {
        appState.dossierInsights ?? appState.psychologyProfile.map(LocalAdvisorFallback.dossier(for:))
    }

    var body: some View {
        ZStack {
            Color.theme.void.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        Button("Back") { appState.currentScreen = .home }
                            .style(.caption)
                            .foregroundColor(.theme.gold)
                        Spacer()
                    }
                    .padding(.top, 20)

                    if let profile = appState.psychologyProfile {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(profile.archetypeName)
                                .style(.displayLarge)
                                .foregroundColor(.theme.bone)
                            Text(profile.archetypeSubtitle)
                                .style(.body)
                                .foregroundColor(.theme.smoke)
                            Text(profile.integrationDirective)
                                .style(.bodyEmphasis)
                                .foregroundColor(.theme.gold)
                        }
                        .padding(18)
                        .background(Color.theme.graphite.opacity(0.84))
                        .cornerRadius(18)
                    }

                    if let dossier {
                        Text(dossier.opening)
                            .style(.body)
                            .foregroundColor(.theme.smoke)
                        ForEach(dossier.sections) { section in
                            VStack(alignment: .leading, spacing: 8) {
                                Text(section.title)
                                    .style(.monoData)
                                    .foregroundColor(.theme.ember)
                                Text(section.body)
                                    .style(.body)
                                    .foregroundColor(.theme.bone)
                            }
                            .padding(18)
                            .background(Color.theme.graphite.opacity(0.84))
                            .cornerRadius(18)
                        }
                    }
                }
                .padding(20)
            }
        }
    }
}
