import Foundation

enum AuraTelemetryEvent: String {
    case shardShown = "shard_shown"
    case shardSelected = "shard_selected"
    case whisperHoldStart = "whisper_hold_start"
    case whisperHoldComplete = "whisper_hold_complete"
    case artifactReveal = "artifact_reveal"
    case dwell = "dwell"
    case leanIn = "lean_in"
    case leanOut = "lean_out"
}

@MainActor
final class AuraTelemetryService {
    static let shared = AuraTelemetryService()

    private init() {}

    func track(_ event: AuraTelemetryEvent, metadata: [String: Any] = [:]) {
        guard FeatureFlags.shared.auraTelemetryEnabled else { return }
        guard let userID = UserTrackingService.shared.getCurrentUserId() else { return }

        struct EventPayload: Encodable {
            let user_id: UUID
            let event_name: String
            let metadata: [String: AnyCodable]
            let created_at: String
        }

        let wrapped = metadata.mapValues { AnyCodable($0) }
        let payload = EventPayload(
            user_id: userID,
            event_name: event.rawValue,
            metadata: wrapped,
            created_at: Date().ISO8601Format()
        )

        Task {
            do {
                try await SupabaseManager.shared.client
                    .from("aura_event_log")
                    .insert(payload)
                    .execute()
            } catch {
                print("AuraTelemetryService: track failed: \(error)")
            }
        }
    }
}
