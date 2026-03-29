import SwiftUI

struct LaunchScreen: View {
    @EnvironmentObject var appState: AppState
    @State private var didAdvance = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [.theme.void, .theme.obsidian, .theme.graphite], startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()

            VStack(spacing: 18) {
                Circle()
                    .fill(LinearGradient(colors: [.theme.frost, .theme.ember], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 92, height: 92)
                    .overlay(Image(systemName: "eye.trianglebadge.exclamationmark").font(.system(size: 32, weight: .bold)).foregroundColor(.white))

                Text("ANTALENTED")
                    .style(.displayLarge)
                    .foregroundColor(.theme.bone)

                Text("ARCHETYPE")
                    .style(.monoData)
                    .foregroundColor(.theme.gold)
            }
        }
        .task {
            guard !didAdvance else { return }
            didAdvance = true
            try? await Task.sleep(nanoseconds: 900_000_000)
            appState.advanceFromLaunch()
        }
    }
}
