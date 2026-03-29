import SwiftUI

struct AnalysisView: View {
    @EnvironmentObject var appState: AppState
    @State private var progress: Double = 0

    var body: some View {
        ZStack {
            QuestionSceneBackgroundView(descriptor: .analysisSequence, pointCloud: appState.facePointCloud, phase: .answerSelected, eventToken: Int(progress * 100))
            Color.black.opacity(0.46).ignoresSafeArea()

            VStack(spacing: 20) {
                Spacer()

                Text("ANALYZING")
                    .style(.monoData)
                    .foregroundColor(.theme.gold)

                Text("Compiling your dossier")
                    .style(.displayLarge)
                    .foregroundColor(.theme.bone)
                    .multilineTextAlignment(.center)

                ProgressView(value: progress)
                    .tint(.theme.ember)
                    .scaleEffect(x: 1, y: 2)
                    .padding(.horizontal, 28)

                Text("\(Int(progress * 100))%")
                    .style(.monoData)
                    .foregroundColor(.theme.ash)

                Spacer()
            }
        }
        .task {
            guard progress == 0 else { return }
            while progress < 1 {
                try? await Task.sleep(nanoseconds: 180_000_000)
                progress = min(1, progress + 0.1)
            }
            appState.completeAnalysis()
        }
    }
}
