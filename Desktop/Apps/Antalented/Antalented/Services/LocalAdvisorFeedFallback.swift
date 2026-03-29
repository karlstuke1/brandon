import Foundation

enum LocalAdvisorFeedFallback {
    static func starterBlocks() -> [AdvisorFeedBlock] {
        [AdvisorFeedBlock(type: .assistantMessage, body: "Type what you want help with. I will keep it short and practical.", accentHex: "F97316")]
    }
}
