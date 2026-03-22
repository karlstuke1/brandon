import SwiftUI

struct TasksView: View {
    @EnvironmentObject var appState: AppState

    private var missions: [MissionCardModel] {
        if !appState.missionDeck.isEmpty {
            return appState.missionDeck
        }

        if let profile = appState.psychologyProfile {
            return LocalAdvisorFallback.missions(for: profile)
        }

        return []
    }

    var body: some View {
        ZStack {
            Color.theme.void.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header

                    if appState.isGeneratingPremiumContent && appState.missionDeck.isEmpty {
                        ProgressView("Compiling directives…")
                            .tint(.theme.ember)
                            .foregroundColor(.theme.bone)
                    }

                    ForEach(missions) { mission in
                        MissionCardView(
                            mission: mission,
                            onToggle: {
                                Haptics.shared.notify(.success)
                                appState.toggleMissionCompletion(mission)
                            }
                        )
                    }

                    Spacer().frame(height: 40)
                }
                .padding()
            }
            .refreshable {
                await appState.refreshMissionDeck()
            }
        }
        .task {
            await appState.bootstrapPremiumContentIfNeeded()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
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

                Button("New directives") {
                    Task {
                        await appState.refreshMissionDeck()
                    }
                }
                .style(.caption)
                .foregroundColor(.theme.ember)
            }

            Text("TASKS & JOURNAL")
                .style(.monoData)
                .foregroundColor(.theme.ember)

            Text("Daily dominance protocol")
                .style(.headline)
                .foregroundColor(.theme.bone)

            Text("Concrete actions that keep the profile useful instead of theatrical.")
                .style(.body)
                .foregroundColor(.theme.smoke)
        }
    }
}

private struct MissionCardView: View {
    let mission: MissionCardModel
    let onToggle: () -> Void

    private var statusColor: Color {
        mission.isCompleted ? .theme.gold : .theme.ember
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(mission.ritualOpening.uppercased())
                        .style(.caption)
                        .foregroundColor(statusColor)

                    Text(mission.title)
                        .style(.headline)
                        .foregroundColor(.theme.bone)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    Text("\(mission.durationMinutes) min")
                        .style(.bodyEmphasis)
                        .foregroundColor(.theme.bone)
                    Text(mission.difficulty.uppercased())
                        .style(.caption)
                        .foregroundColor(.theme.ash)
                }
            }

            Text(mission.whyItMatters)
                .style(.body)
                .foregroundColor(.theme.smoke)

            Text(mission.instruction)
                .style(.body)
                .foregroundColor(.theme.bone)
                .lineSpacing(4)

            HStack(spacing: 12) {
                Label(mission.category.capitalized, systemImage: "scope")
                    .font(.caption)
                    .foregroundColor(.theme.ash)

                Label(mission.successMarker, systemImage: "checkmark.circle")
                    .font(.caption)
                    .foregroundColor(.theme.ash)
            }

            Button(action: onToggle) {
                Text(mission.isCompleted ? "Completed" : "Mark Complete")
                    .style(.bodyEmphasis)
                    .foregroundColor(mission.isCompleted ? .theme.void : .white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        mission.isCompleted
                        ? AnyView(Color.theme.gold)
                        : AnyView(
                            LinearGradient(
                                colors: [.theme.blood, .theme.ember],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                    )
                    .cornerRadius(12)
            }
            .buttonStyle(.plain)
        }
        .padding(18)
        .background(Color.theme.graphite.opacity(0.82))
        .cornerRadius(18)
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(statusColor.opacity(0.25), lineWidth: 1)
        )
    }
}
