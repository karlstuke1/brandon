import SwiftUI

struct AvatarStageRootView: View {
    @ObservedObject private var avatarOrchestrator = AvatarOrchestrator.shared

    private let fallbackImageName = "Screenshot 2025-02-09 at 16.16.49"

    var body: some View {
        CallAvatarSceneView(
            phase: avatarOrchestrator.phase,
            speakingLevel: Double(avatarOrchestrator.speakingAmplitude),
            fallbackImageName: fallbackImageName,
            showsStatusPill: avatarOrchestrator.isCallPresented,
            enablesSceneGestures: false
        )
        .ignoresSafeArea()
        .task {
            avatarOrchestrator.activateStage()
        }
    }
}
