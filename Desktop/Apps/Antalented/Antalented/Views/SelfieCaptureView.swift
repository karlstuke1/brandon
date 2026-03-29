import SwiftUI

struct SelfieCaptureView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        ZStack {
            QuestionSceneBackgroundView(descriptor: .analysisSequence, pointCloud: FacePointCloudModel.procedural, phase: .idle, eventToken: 0)
            Color.black.opacity(0.42).ignoresSafeArea()

            VStack(spacing: 24) {
                Spacer()

                Text("SELFIE STEP")
                    .style(.monoData)
                    .foregroundColor(.theme.gold)

                Text("You can continue without a selfie.")
                    .style(.headline)
                    .foregroundColor(.theme.bone)
                    .multilineTextAlignment(.center)

                Text("The app can use a procedural face lattice fallback if you want to keep moving.")
                    .style(.body)
                    .foregroundColor(.theme.smoke)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)

                Circle()
                    .fill(Color.theme.graphite)
                    .frame(width: 220, height: 220)
                    .overlay(Image(systemName: "person.crop.circle").font(.system(size: 92)).foregroundColor(.theme.ash))
                    .overlay(Circle().stroke(Color.theme.steel, lineWidth: 1))

                Button("Continue") {
                    appState.facePointCloud = FacePointCloudModel.procedural
                    appState.completeSelfieCapture()
                }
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
