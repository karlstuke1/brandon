import Foundation

enum PerformanceBudget {
    static let chatAverageFPS: Double = 55
    static let maxDroppedFramePercent: Double = 1.5

    static let sendToRenderP95Ms: Double = 70
    static let sendToTypingIndicatorP95Ms: Double = 180
    static let transitionStartMs: Double = 220
    static let coldLaunchToInteractiveP95Ms: Double = 1800

    static let rollingMetricSampleLimit: Int = 120
}
