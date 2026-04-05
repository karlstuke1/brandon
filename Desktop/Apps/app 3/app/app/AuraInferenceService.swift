import Foundation

struct AuraInferenceResult {
    let envelope: AuraEnvelope
    let validationIssues: [String]
    let compiledContext: AuraCompiledContext
}

@MainActor
final class AuraInferenceService {
    static let shared = AuraInferenceService()

    private let normalizer = AuraPayloadNormalizer.shared

    private init() {}

    func generateEnvelope(
        userInput: String,
        allMessages: [ChatMessage],
        fanProfile: FanProfile?,
        stateSnapshot: AuraStateSnapshot
    ) async throws -> AuraInferenceResult {
        let nonSystem = allMessages.filter { $0.role != .system }
        let semanticRelics = await fetchSemanticRelics(for: userInput)
        let context = await AuraContextAssembler.shared.compileContext(
            userInput: userInput,
            recentMessages: nonSystem,
            fanProfile: fanProfile,
            semanticRelics: semanticRelics,
            stateSnapshot: stateSnapshot
        )

        let envelope = try await withCheckedThrowingContinuation { continuation in
            APIService.shared.sendAuraCompletion(context: context) { result in
                continuation.resume(with: result)
            }
        }

        let normalized = normalizer.normalize(envelope)
        guard let safeEnvelope = normalized.envelope else {
            throw NSError(domain: "AuraInferenceService", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid AURA envelope"])
        }

        return AuraInferenceResult(
            envelope: safeEnvelope,
            validationIssues: normalized.issues,
            compiledContext: context
        )
    }

    private func fetchSemanticRelics(for query: String) async -> [String] {
        guard let userID = UserTrackingService.shared.getCurrentUserId(),
              let url = URL(string: "\(SupabaseManager.shared.supabaseURL)/functions/v1/aura-retrieve-relics") else {
            return []
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(SupabaseManager.shared.supabaseAnonKey)", forHTTPHeaderField: "Authorization")

        let payload: [String: Any] = [
            "user_id": userID.uuidString,
            "query": query,
            "top_k": 3
        ]

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: payload)
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return []
            }

            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let relics = json["relics"] as? [String] else {
                return []
            }
            return Array(relics.prefix(3))
        } catch {
            print("AuraInferenceService: relic retrieval failed: \(error)")
            return []
        }
    }
}
