import SwiftUI

struct TasksView: View {
    @EnvironmentObject var appState: AppState

    private var missions: [MissionCardModel] {
        appState.missionDeck.isEmpty ? appState.psychologyProfile.map(LocalAdvisorFallback.missions(for:)) ?? [] : appState.missionDeck
    }

    var body: some View {
        ZStack {
            Color.theme.void.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 16) {
                    header
                    ForEach(missions) { mission in
                        VStack(alignment: .leading, spacing: 10) {
                            Text(mission.title)
                                .style(.headline)
                                .foregroundColor(.theme.bone)
                            Text(mission.whyItMatters)
                                .style(.body)
                                .foregroundColor(.theme.smoke)
                            Text(mission.instruction)
                                .style(.body)
                                .foregroundColor(.theme.bone)
                            Button(mission.isCompleted ? "Completed" : "Mark complete") {
                                appState.toggleMissionCompletion(mission)
                            }
                            .style(.caption)
                            .foregroundColor(.theme.gold)
                        }
                        .padding(18)
                        .background(Color.theme.graphite.opacity(0.84))
                        .cornerRadius(18)
                    }
                }
                .padding(20)
            }
        }
    }

    private var header: some View {
        HStack {
            Button("Back") { appState.currentScreen = .home }
                .style(.caption)
                .foregroundColor(.theme.gold)
            Spacer()
            Text("MISSIONS")
                .style(.monoData)
                .foregroundColor(.theme.ash)
            Spacer()
            Color.clear.frame(width: 40)
        }
    }
}
