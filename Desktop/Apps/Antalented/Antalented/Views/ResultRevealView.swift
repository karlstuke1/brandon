import SwiftUI

struct ResultRevealView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        let archetype = appState.calculatedArchetype
        let profile = appState.psychologyProfile

        ZStack {
            LinearGradient(colors: archetype?.cardGradient ?? [.theme.void, .theme.graphite], startPoint: .bottomLeading, endPoint: .topTrailing)
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 20) {
                    Text("UNLOCKED")
                        .style(.monoData)
                        .foregroundColor(.theme.gold)
                        .padding(.top, 28)

                    Text(archetype?.name ?? "Your Profile")
                        .style(.displayHero)
                        .foregroundColor(.theme.bone)
                        .multilineTextAlignment(.center)

                    Text(archetype?.subtitle ?? "")
                        .style(.body)
                        .foregroundColor(.theme.smoke)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)

                    if let profile {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Dominant vector: \(profile.dominantVector)")
                            Text("Pressure point: \(profile.pressurePoint)")
                            Text(profile.narrativeSummary)
                        }
                        .style(.body)
                        .foregroundColor(.theme.bone)
                        .padding(18)
                        .background(Color.black.opacity(0.25))
                        .cornerRadius(18)
                        .padding(.horizontal, 20)
                    }

                    Button("Open Home") { appState.finishReveal() }
                        .style(.bodyEmphasis)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(LinearGradient(colors: [.theme.blood, .theme.ember], startPoint: .leading, endPoint: .trailing))
                        .cornerRadius(14)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 40)
                }
            }
        }
    }
}
