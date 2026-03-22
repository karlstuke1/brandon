import SwiftUI

struct DashboardView: View {
    @EnvironmentObject var appState: AppState

    private var archetype: ArchetypeModel? { appState.calculatedArchetype }
    private var profile: PsychologyProfileModel? { appState.psychologyProfile }
    private var dossier: DossierInsightBundle? {
        appState.dossierInsights ?? appState.psychologyProfile.map(LocalAdvisorFallback.dossier(for:))
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    DossierHeaderCard(archetype: archetype, profile: profile)

                    if let dossier {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("PRIMARY ANALYSIS")
                                .style(.monoData)
                                .foregroundColor(.theme.ember)
                            Text(dossier.opening)
                                .style(.body)
                                .foregroundColor(.theme.bone)
                                .lineSpacing(5)
                        }
                    }

                    if let profile {
                        VStack(alignment: .leading, spacing: 18) {
                            Text("PSYCHOLOGICAL MARKERS")
                                .style(.monoData)
                                .foregroundColor(.theme.ember)

                            TraitBar(label: "Machiavellian Index", percent: Double(profile.machiavellianIndex) / 100.0, color: .theme.ember)
                            TraitBar(label: "Resilience Quotient", percent: Double(profile.resilienceIndex) / 100.0, color: .theme.frost)
                            TraitBar(label: "Pattern Recognition", percent: Double(profile.cognitionIndex) / 100.0, color: .theme.gold)
                            TraitBar(label: "Shadow Depth", percent: Double(profile.shadowIndex) / 100.0, color: .theme.blood)
                        }
                    }

                    if let dossier {
                        ForEach(dossier.sections) { section in
                            VStack(alignment: .leading, spacing: 10) {
                                Text(section.title.uppercased())
                                    .style(.monoData)
                                    .foregroundColor(.theme.ember)
                                Text(section.body)
                                    .style(.body)
                                    .foregroundColor(.theme.bone)
                                    .lineSpacing(5)
                            }
                            .padding(18)
                            .background(Color.theme.graphite.opacity(0.82))
                            .cornerRadius(18)
                            .overlay(
                                RoundedRectangle(cornerRadius: 18)
                                    .stroke(Color.theme.steel, lineWidth: 1)
                            )
                        }
                    }

                    if let profile {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("INTEGRATION DIRECTIVE")
                                .style(.monoData)
                                .foregroundColor(.theme.ember)
                            Text(profile.integrationDirective)
                                .style(.headline)
                                .foregroundColor(.theme.gold)
                            Text(profile.narrativeSummary)
                                .style(.body)
                                .foregroundColor(.theme.smoke)
                        }
                        .padding(18)
                        .background(Color.theme.graphite.opacity(0.82))
                        .cornerRadius(18)
                    }

                    Button("Refresh Dossier") {
                        Task {
                            await appState.refreshDossierCard()
                        }
                    }
                    .style(.bodyEmphasis)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(
                        LinearGradient(
                            colors: [.theme.blood, .theme.ember],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .cornerRadius(14)

                    Spacer().frame(height: 40)
                }
                .padding(24)
            }

            Button(action: {
                withAnimation {
                    appState.currentScreen = .home
                }
            }) {
                Text("Done")
                    .style(.bodyEmphasis)
                    .foregroundColor(.theme.ember)
                    .padding()
            }
        }
        .task {
            await appState.bootstrapPremiumContentIfNeeded()
        }
        .refreshable {
            await appState.refreshDossierCard()
        }
    }
}

private struct DossierHeaderCard: View {
    let archetype: ArchetypeModel?
    let profile: PsychologyProfileModel?

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(
                colors: archetype?.cardGradient ?? [.black, .gray],
                startPoint: .bottomLeading,
                endPoint: .topTrailing
            )

            VStack(alignment: .leading, spacing: 10) {
                Text("ARCHETYPE DOSSIER")
                    .style(.monoData)
                    .foregroundColor(.theme.ash)

                Text(profile?.archetypeName ?? archetype?.name ?? "Unknown Profile")
                    .style(.displayLarge)
                    .foregroundColor(.theme.bone)

                Text(profile?.archetypeSubtitle ?? archetype?.subtitle ?? "")
                    .style(.body)
                    .foregroundColor(.theme.bone.opacity(0.85))

                HStack(spacing: 14) {
                    if let threat = profile?.threatLevel {
                        Label("\(threat)", systemImage: "bolt.fill")
                    }
                    if let dominant = profile?.dominantVector {
                        Label(dominant, systemImage: "scope")
                    }
                }
                .font(.caption)
                .foregroundColor(.theme.gold)
            }
            .padding(24)
        }
        .frame(height: 240)
        .cornerRadius(24)
        .shadow(color: .black.opacity(0.4), radius: 20, y: 12)
    }
}

struct TraitBar: View {
    let label: String
    let percent: Double
    let color: Color

    @State private var animatedPercent: Double = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(label)
                    .style(.caption)
                    .foregroundColor(.theme.bone)
                Spacer()
                Text("\(Int(percent * 100))%")
                    .style(.monoData)
                    .foregroundColor(.theme.ash)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Rectangle().fill(Color.theme.steel)
                    Rectangle()
                        .fill(color)
                        .frame(width: geo.size.width * animatedPercent)
                }
            }
            .frame(height: 6)
            .cornerRadius(3)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 1.0).delay(0.2)) {
                animatedPercent = percent
            }
        }
    }
}
