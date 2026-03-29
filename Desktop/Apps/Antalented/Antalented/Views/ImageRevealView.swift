import SwiftUI

struct ImageRevealView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        let archetype = appState.calculatedArchetype

        ZStack {
            LinearGradient(colors: archetype?.cardGradient ?? [.theme.void, .theme.graphite], startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()

            VStack(spacing: 22) {
                Spacer()
                Text("PROFILE READY")
                    .style(.monoData)
                    .foregroundColor(.theme.gold)

                Text(archetype?.name ?? "Your Archetype")
                    .style(.displayHero)
                    .foregroundColor(.theme.bone)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)

                Text(archetype?.subtitle ?? "")
                    .style(.body)
                    .foregroundColor(.theme.smoke)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)

                RoundedRectangle(cornerRadius: 24)
                    .fill(Color.black.opacity(0.22))
                    .frame(height: 320)
                    .overlay(
                        VStack(spacing: 14) {
                            Image(systemName: "person.crop.square.filled.and.at.rectangle")
                                .font(.system(size: 82))
                                .foregroundColor(.theme.bone.opacity(0.8))
                            Text(archetype?.rarityPercentile ?? "Top 1%")
                                .style(.monoData)
                                .foregroundColor(.theme.gold)
                        }
                    )
                    .padding(.horizontal, 24)

                Button("Continue") { appState.completeImageReveal() }
                    .style(.bodyEmphasis)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(LinearGradient(colors: [.theme.blood, .theme.ember], startPoint: .leading, endPoint: .trailing))
                    .cornerRadius(14)
                    .padding(.horizontal, 24)
                Spacer()
            }
        }
    }
}
