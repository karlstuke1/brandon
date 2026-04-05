import Foundation

@MainActor
final class AuraBudgetService {
    static let shared = AuraBudgetService()

    private init() {}

    private struct BudgetRow: Decodable {
        let id: UUID
        let user_id: UUID
        let budget_date: String
        let tier: String
        let tokens_used: Int
        let whisper_count: Int
        let artifact_count: Int
        let token_budget: Int
        let whisper_cap: Int
        let artifact_cap: Int
    }

    func enforceEnvelope(_ envelope: AuraEnvelope) async -> AuraEnvelope {
        guard let userID = UserTrackingService.shared.getCurrentUserId() else {
            return envelope
        }

        let today = ISO8601DateFormatter().string(from: Date()).prefix(10)
        let row = await fetchOrCreateRow(userID: userID, date: String(today))
        guard var budget = row else { return envelope }

        var adjusted = envelope
        let estimatedTokens = estimateTokens(for: adjusted)
        let wouldExceedTokenBudget = budget.tokens_used + estimatedTokens > budget.token_budget

        if wouldExceedTokenBudget {
            adjusted = AuraEnvelope.fallbackAmbientThought(
                adjusted.fallbackDisplayText().isEmpty ? "...let's keep this simple tonight." : adjusted.fallbackDisplayText()
            )
        } else {
            var whisperConsumed = 0
            var artifactConsumed = 0
            adjusted.contentBlocks = adjusted.contentBlocks.map { block in
                switch block.type {
                case .somaticWhisper:
                    if budget.whisper_count + whisperConsumed >= budget.whisper_cap {
                        return AuraContentBlock(
                            type: .cognitiveHesitation,
                            text: block.text ?? "i almost sent a whisper.",
                            abortedText: "i was going to send a whisper...",
                            mediaPrompt: nil
                        )
                    }
                    whisperConsumed += 1
                    return block
                case .tactileArtifact:
                    if budget.artifact_count + artifactConsumed >= budget.artifact_cap {
                        return AuraContentBlock(
                            type: .ambientThought,
                            text: block.text ?? "i'll show you that another time.",
                            abortedText: nil,
                            mediaPrompt: nil
                        )
                    }
                    artifactConsumed += 1
                    return block
                default:
                    return block
                }
            }
        }

        budget = await updateBudgetRow(
            row: budget,
            additionalTokens: estimateTokens(for: adjusted),
            additionalWhispers: adjusted.contentBlocks.filter { if case .somaticWhisper = $0.type { return true } else { return false } }.count,
            additionalArtifacts: adjusted.contentBlocks.filter { if case .tactileArtifact = $0.type { return true } else { return false } }.count
        ) ?? budget

        _ = budget
        return adjusted
    }

    private func estimateTokens(for envelope: AuraEnvelope) -> Int {
        let textCount = envelope.internalMonologue.count
            + envelope.contentBlocks.reduce(into: 0) { partial, block in
                partial += block.text?.count ?? 0
                partial += block.abortedText?.count ?? 0
                partial += block.mediaPrompt?.count ?? 0
            }
        return max(1, Int(Double(textCount) / 4.0))
    }

    private func fetchOrCreateRow(userID: UUID, date: String) async -> BudgetRow? {
        do {
            let existing: [BudgetRow] = try await SupabaseManager.shared.client
                .from("aura_usage_budget")
                .select()
                .eq("user_id", value: userID)
                .eq("budget_date", value: date)
                .limit(1)
                .execute()
                .value

            if let first = existing.first {
                return first
            }

            struct InsertRow: Encodable {
                let user_id: UUID
                let budget_date: String
                let tier: String
            }

            let inserted: [BudgetRow] = try await SupabaseManager.shared.client
                .from("aura_usage_budget")
                .insert(InsertRow(user_id: userID, budget_date: date, tier: SubscriptionManager.shared.isSubscriber ? "paid" : "free"))
                .select()
                .limit(1)
                .execute()
                .value

            return inserted.first
        } catch {
            print("AuraBudgetService: fetch/create failed: \(error)")
            return nil
        }
    }

    private func updateBudgetRow(
        row: BudgetRow,
        additionalTokens: Int,
        additionalWhispers: Int,
        additionalArtifacts: Int
    ) async -> BudgetRow? {
        do {
            struct UpdateRow: Encodable {
                let tokens_used: Int
                let whisper_count: Int
                let artifact_count: Int
                let updated_at: String
            }

            let payload = UpdateRow(
                tokens_used: row.tokens_used + additionalTokens,
                whisper_count: row.whisper_count + additionalWhispers,
                artifact_count: row.artifact_count + additionalArtifacts,
                updated_at: Date().ISO8601Format()
            )

            let updated: [BudgetRow] = try await SupabaseManager.shared.client
                .from("aura_usage_budget")
                .update(payload)
                .eq("id", value: row.id)
                .select()
                .limit(1)
                .execute()
                .value

            return updated.first
        } catch {
            print("AuraBudgetService: update failed: \(error)")
            return nil
        }
    }
}
