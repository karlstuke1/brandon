import SwiftUI

struct AvatarExperienceRootView: View {
    @ObservedObject private var avatarOrchestrator = AvatarOrchestrator.shared

    var body: some View {
        ZStack {
            ContentView()
                .zIndex(0)

            if avatarOrchestrator.isCallPresented {
                CallView(isCallActive: callBinding)
                    .zIndex(1)
                    .transition(.opacity)
            }
        }
        .background(Color.black.ignoresSafeArea())
        .animation(.easeInOut(duration: 0.24), value: avatarOrchestrator.isCallPresented)
    }

    private var callBinding: Binding<Bool> {
        Binding(
            get: { avatarOrchestrator.isCallPresented },
            set: { isPresented in
                if isPresented {
                    avatarOrchestrator.presentCallOverlay()
                } else {
                    avatarOrchestrator.dismissCallOverlay()
                }
            }
        )
    }
}
