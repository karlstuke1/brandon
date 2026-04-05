import Foundation

final class AuraPayloadNormalizer {
    static let shared = AuraPayloadNormalizer()

    private init() {}

    func normalize(rawJSON: String) -> AuraValidationResult {
        guard let jsonData = extractJSONObjectData(from: rawJSON) else {
            return AuraValidationResult(
                envelope: AuraEnvelope.fallbackAmbientThought("..."),
                issues: ["Malformed JSON payload"]
            )
        }

        do {
            let decoded = try JSONDecoder().decode(AuraEnvelope.self, from: jsonData)
            return normalize(decoded)
        } catch {
            return AuraValidationResult(
                envelope: AuraEnvelope.fallbackAmbientThought("..."),
                issues: ["Schema decode error: \(error.localizedDescription)"]
            )
        }
    }

    func normalize(_ envelope: AuraEnvelope) -> AuraValidationResult {
        var issues: [String] = []
        var normalized = envelope

        if normalized.schemaVersion != AuraEnvelope.initialSchemaVersion {
            issues.append("Unsupported schema version \(normalized.schemaVersion); forced to v\(AuraEnvelope.initialSchemaVersion)")
            normalized.schemaVersion = AuraEnvelope.initialSchemaVersion
        }

        normalized.sceneDirective.cameraZDepth = max(0.5, min(6.0, normalized.sceneDirective.cameraZDepth))

        let normalizedBlocks: [AuraContentBlock] = normalized.contentBlocks.map { block in
            switch block.type {
            case .unknown(let raw):
                issues.append("Unknown content block type \(raw); converted to ambient_thought")
                return AuraContentBlock(type: .ambientThought, text: block.text, abortedText: nil, mediaPrompt: nil)
            default:
                return block
            }
        }

        normalized.contentBlocks = normalizedBlocks.filter { block in
            switch block.type {
            case .ambientThought, .somaticWhisper, .tactileArtifact:
                return block.text != nil || block.mediaPrompt != nil
            case .cognitiveHesitation:
                return block.text != nil || block.abortedText != nil
            case .unknown:
                return false
            }
        }

        if normalized.contentBlocks.isEmpty {
            issues.append("Payload had no valid content blocks; inserted ambient fallback")
            normalized.contentBlocks = [AuraContentBlock(type: .ambientThought, text: "...", abortedText: nil, mediaPrompt: nil)]
        }

        let normalizedShards = normalized.prefetchShards.compactMap { shard -> AuraPrefetchShard? in
            switch shard.gesture {
            case .unknown(let raw):
                issues.append("Unknown shard gesture \(raw); shard removed")
                return nil
            case .pullUp, .swipeRight:
                let trimmedLabel = shard.label
                    .split(separator: " ")
                    .prefix(4)
                    .joined(separator: " ")
                if trimmedLabel != shard.label {
                    issues.append("Shard label truncated to four words")
                }
                return AuraPrefetchShard(intent: shard.intent, label: trimmedLabel, gesture: shard.gesture)
            }
        }

        normalized.prefetchShards = Array(normalizedShards.prefix(3))

        if normalized.internalMonologue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            issues.append("Missing internal_monologue; inserted placeholder")
            normalized.internalMonologue = "private"
        }

        return AuraValidationResult(envelope: normalized, issues: issues)
    }

    private func extractJSONObjectData(from text: String) -> Data? {
        guard let start = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}") else {
            return nil
        }
        guard start <= end else { return nil }
        let candidate = String(text[start...end])
        return candidate.data(using: .utf8)
    }
}
