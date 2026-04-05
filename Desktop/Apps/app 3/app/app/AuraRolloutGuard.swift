import Foundation

@MainActor
final class AuraRolloutGuard {
    static let shared = AuraRolloutGuard()

    private init() {}

    func shouldForceMinimalVisualTier(snapshot: PerformanceSnapshot) -> Bool {
        let fpsMiss = snapshot.approximateFPS > 0 && snapshot.approximateFPS < PerformanceBudget.chatAverageFPS * 0.85
        let dropMiss = snapshot.droppedFramePercent > PerformanceBudget.maxDroppedFramePercent * 1.15
        let sendMiss = snapshot.sendToRenderP95Ms > PerformanceBudget.sendToRenderP95Ms * 1.15
        return fpsMiss || dropMiss || sendMiss
    }
}
