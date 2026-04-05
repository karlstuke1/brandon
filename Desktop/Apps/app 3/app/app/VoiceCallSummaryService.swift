import Foundation

enum VoiceCallSummaryError: LocalizedError {
    case emptyConversation
    case emptySummary

    var errorDescription: String? {
        switch self {
        case .emptyConversation:
            return "Voice call summary skipped because the conversation was empty."
        case .emptySummary:
            return "Voice call summary generation returned an empty response."
        }
    }
}

final class VoiceCallSummaryService {
    static let shared = VoiceCallSummaryService()

    private init() {}

    func updateFanProfileSummary(with conversationHistory: [ChatMessage]) async throws -> FanProfile {
        let sanitizedConversation = conversationHistory.filter {
            $0.role != .system && !$0.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }

        guard !sanitizedConversation.isEmpty else {
            throw VoiceCallSummaryError.emptyConversation
        }

        let existingProfile = PreferenceStore.shared.loadFanProfile() ?? .empty
        var fanProfilePayload: [String: String] = [:]
        let existingSummary = existingProfile.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        if !existingSummary.isEmpty {
            fanProfilePayload["Notes"] = existingSummary
        }

        let summary = try await requestSummary(
            conversationHistory: sanitizedConversation,
            fanProfile: fanProfilePayload
        ).trimmingCharacters(in: .whitespacesAndNewlines)

        guard !summary.isEmpty else {
            throw VoiceCallSummaryError.emptySummary
        }

        var updatedProfile = existingProfile
        updatedProfile.notes = summary
        PreferenceStore.shared.saveFanProfile(updatedProfile)
        NotificationCenter.default.post(name: .fanProfileDidUpdate, object: updatedProfile)
        return updatedProfile
    }

    private func requestSummary(
        conversationHistory: [ChatMessage],
        fanProfile: [String: String]
    ) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            APIService.shared.sendConversationSummary(
                conversationHistory: conversationHistory,
                fanProfile: fanProfile
            ) { result in
                continuation.resume(with: result)
            }
        }
    }
}
