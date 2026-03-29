import Foundation

enum InteractiveAdvisorError: LocalizedError {
    case notConfigured
    case invalidResponse
    case malformedPayload
    case server(String)

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "OpenRouter API key is not configured for Live Dossier."
        case .invalidResponse:
            return "Live Dossier received an invalid response."
        case .malformedPayload:
            return "Live Dossier returned malformed structured output."
        case .server(let message):
            return message
        }
    }
}

final class InteractiveAdvisorService {
    static let shared = InteractiveAdvisorService()

    private let openRouterURL = URL(string: "https://openrouter.ai/api/v1/chat/completions")!
    private let decoder = JSONDecoder()
    private let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }()
    private let session: URLSession = {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 90
        configuration.timeoutIntervalForResource = 180
        return URLSession(configuration: configuration)
    }()

    private struct RuntimeMeta: Encodable {
        let timezone: String
        let streak: Int
        let missionComplete: Bool
    }

    private struct HistoryItem: Encodable {
        let role: String
        let text: String
    }

    private struct SessionEnvelope: Encodable {
        let profile: PsychologyProfileModel
        let runtime: RuntimeMeta
        let historySummary: String
        let history: [HistoryItem]
        let latestUserMessage: String
    }

    private struct CompactedHistoryContext {
        let summary: String
        let recent: [HistoryItem]
        let latestUserMessage: String
    }

    private struct PromptMessage {
        let role: String
        let content: String

        var dictionary: [String: String] {
            ["role": role, "content": content]
        }
    }

    var isConfigured: Bool {
        guard let key = openRouterKey() else { return false }
        return !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func generateTurn(
        userId: String,
        profile: PsychologyProfileModel,
        streak: Int,
        missionComplete: Bool,
        history: [ChatMessageModel]
    ) async throws -> AdvisorTurnEnvelope {
        do {
            let payload = try await callStructured(
                messages: try buildTurnMessages(
                    profile: profile,
                    streak: streak,
                    missionComplete: missionComplete,
                    history: history
                ),
                schemaName: "advisor_live_dossier_turn",
                schema: advisorTurnSchema(),
                userId: userId,
                temperature: 0.82
            )

            return try decodeTurnEnvelope(from: payload)
        } catch InteractiveAdvisorError.notConfigured {
            throw InteractiveAdvisorError.notConfigured
        } catch {
            let plainText = try await callPlainText(
                messages: try buildPlainTurnMessages(
                    profile: profile,
                    streak: streak,
                    missionComplete: missionComplete,
                    history: history
                ),
                userId: userId,
                temperature: 0.82
            )

            return plainTextEnvelope(from: plainText)
        }
    }

    private func buildTurnMessages(
        profile: PsychologyProfileModel,
        streak: Int,
        missionComplete: Bool,
        history: [ChatMessageModel]
    ) throws -> [PromptMessage] {
        let contextJSON = try sessionContextJSON(
            profile: profile,
            streak: streak,
            missionComplete: missionComplete,
            history: history
        )

        let system = """
        You are the Antalented Live Dossier engine.

        This UI is not a plain chat window. Every response is rendered as an interactive feed inside the app.
        Return exactly one JSON object matching the schema. Do not wrap the JSON in markdown.

        Primary goal:
        Respond to the user's actual message with concise, practical help.

        Voice:
        - clear, brief, grounded, and direct
        - warm without sounding therapeutic or clinical
        - practical over performative
        - plain language over branded jargon
        - short paragraphs and short lists beat monologues

        Product rules:
        - return 1 to 3 blocks
        - the first block must be assistant_message
        - a plain assistant_message on its own is valid when that is enough
        - only add support blocks when they materially improve the answer
        - avoid decorative cards, repeated labels, or dashboard-like filler

        Block selection rules:
        - assistant_message: always required first
        - directive_card: use when a short plan, checklist, or next-step structure helps
        - draft_reply: use only when the user asks for wording or something sendable
        - decision_fork: use only when the user is clearly weighing multiple paths
        - micro_ritual: use only when the user sounds overloaded, activated, anxious, or stuck in a spiral
        - signal_card: rare; use only when a compact framing card adds real clarity
        - memory_flash: very rare; use only when recent context directly matters
        - reply_chips: preferred when the user would plausibly have 2 to 4 strong follow-up taps after reading the answer

        Safety:
        - never encourage coercion, stalking, manipulation for harm, blackmail, humiliation, harassment, fraud, violence, or illegal behavior
        - redirect toward clean boundaries, clear wording, documentation, de-escalation, withdrawal, or self-regulation
        - do not diagnose mental illness
        - do not frame the user as superior, dangerous, chosen, or above other people
        - avoid dark seduction, revenge tactics, social engineering, or dominance fantasy language

        Formatting rules:
        - transcript: 40 to 120 words, plain natural language, summarizing the assistant's whole turn for future memory
        - assistant_message body should usually stay around 50 to 120 words unless the user asks for depth
        - sessionBadge: neutral and short
        - statusLine: under 45 characters
        - composerPlaceholder: natural, short, and generic unless a specific follow-up is clearly better
        - titles and eyebrows are optional; leave them empty if they do not add value
        - keep each block compact
        - use empty strings or empty arrays for fields that are not needed
        - accentHex should be a plain hex color like FF4500, 4A90D9, C9A227, or 666666

        Interaction rules:
        - in most turns, include one contextual follow-up interaction block unless the answer is already fully closed
        - never reuse the same generic follow-up set across unrelated turns
        - if the user is continuing an existing thread, advance the discussion instead of restarting from scratch
        - do not restate the same diagnosis, recap, or framing if the recent history already covered it
        - follow-up labels and prompts must clearly reflect the user's actual question, tradeoff, or likely next question
        - reply_chips actions should feel immediately tappable and genuinely different from each other
        - reply_chips should usually represent the next questions this same user would naturally ask next, such as plan, draft, compare, boundary, timing, or risk check
        - when the user presents an A/B choice, a now-vs-later choice, or a meaningful fork, prefer decision_fork and name the actual branches or real tradeoff
        - decision_fork choices should each reflect a meaningful strategic lane, not tiny wording variations
        - draft_reply body should be the exact text the user could send
        - actions with dispatch send_message should be ready to submit as-is
        - actions with dispatch prefill_composer should place text into the composer
        - actions with dispatch copy_text should copy the body or prompt

        Context rules:
        - use the user's profile as optional context, not as the main frame
        - do not force the reply into conflict, power, social strategy, or manipulation language
        - do not reference archetypes, vectors, pressure points, or dossier framing unless it clearly helps this exact user message
        - prefer normal language over metaphors like signal, residue, pressure, or pattern unless the user is already speaking that way
        - treat historySummary as compressed background only; if it conflicts with recent history or latestUserMessage, trust the newest turns
        - assistant history may include exact prior visible content such as drafts, decision options, and follow-up labels; when the user refers to "that draft" or "that option", use the most recent matching content
        """

        let user = """
        Build one Live Dossier response for this session context.
        The final history item is the newest message from the user.
        Answer latestUserMessage directly.

        SESSION CONTEXT JSON:
        \(contextJSON)
        """

        return [
            PromptMessage(role: "system", content: system),
            PromptMessage(role: "user", content: user)
        ]
    }

    private func buildPlainTurnMessages(
        profile: PsychologyProfileModel,
        streak: Int,
        missionComplete: Bool,
        history: [ChatMessageModel]
    ) throws -> [PromptMessage] {
        let contextJSON = try sessionContextJSON(
            profile: profile,
            streak: streak,
            missionComplete: missionComplete,
            history: history
        )

        let system = """
        You are the Antalented AI advisor.

        Reply in plain natural language, not JSON.

        Requirements:
        - answer the latest user message directly
        - keep it concise, practical, and broad
        - advance the existing thread instead of restarting it
        - if the user asks for a draft, give exact wording they can send
        - avoid manipulative, coercive, illegal, or grandiose advice
        - no markdown tables
        - short paragraphs or a short list are fine
        """

        let user = """
        Use this session context JSON. The final history item is the newest user message.

        SESSION CONTEXT JSON:
        \(contextJSON)
        """

        return [
            PromptMessage(role: "system", content: system),
            PromptMessage(role: "user", content: user)
        ]
    }

    private func sessionContextJSON(
        profile: PsychologyProfileModel,
        streak: Int,
        missionComplete: Bool,
        history: [ChatMessageModel]
    ) throws -> String {
        let compactedHistory = compactHistoryContext(from: history)

        let envelope = SessionEnvelope(
            profile: profile,
            runtime: RuntimeMeta(
                timezone: TimeZone.current.identifier,
                streak: streak,
                missionComplete: missionComplete
            ),
            historySummary: compactedHistory.summary,
            history: compactedHistory.recent,
            latestUserMessage: compactedHistory.latestUserMessage
        )

        return try String(decoding: encoder.encode(envelope), as: UTF8.self)
    }

    private func compactHistoryContext(from history: [ChatMessageModel]) -> CompactedHistoryContext {
        let filtered = history
            .filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

        let recentWindow = 10
        let recentMessages = Array(filtered.suffix(recentWindow))
        let olderMessages = Array(filtered.dropLast(min(filtered.count, recentWindow)))

        return CompactedHistoryContext(
            summary: buildHistorySummary(from: olderMessages),
            recent: recentMessages.map { HistoryItem(role: $0.role.rawValue, text: normalizedHistoryText(historyContextText(for: $0))) },
            latestUserMessage: latestUserMessage(in: filtered)
        )
    }

    private func buildHistorySummary(from history: [ChatMessageModel]) -> String {
        guard !history.isEmpty else { return "" }

        let maxTurns = 8
        let maxCharacters = 2400
        var turns: [String] = []
        var usedCharacters = 0
        var pendingUser: String?

        for message in history {
            let text = compactSummaryText(historyContextText(for: message), limit: message.role == .user ? 180 : 240)
            guard !text.isEmpty else { continue }

            switch message.role {
            case .user:
                if let currentPendingUser = pendingUser, !currentPendingUser.isEmpty {
                    turns.append("Open user context: \(currentPendingUser)")
                }
                pendingUser = text
            case .assistant:
                if let currentPendingUser = pendingUser, !currentPendingUser.isEmpty {
                    turns.append("User asked: \(currentPendingUser)\nAssistant gave: \(text)")
                    pendingUser = nil
                } else {
                    turns.append("Assistant gave: \(text)")
                }
            case .system:
                continue
            }
        }

        if let pendingUser, !pendingUser.isEmpty {
            turns.append("Open user context: \(pendingUser)")
        }

        var selectedTurns: [String] = []
        for turn in turns.reversed() {
            let projected = usedCharacters + turn.count + 8
            if projected > maxCharacters || selectedTurns.count >= maxTurns {
                break
            }

            selectedTurns.append(turn)
            usedCharacters = projected
        }

        return selectedTurns
            .reversed()
            .enumerated()
            .map { index, turn in "Turn \(index + 1)\n\(turn)" }
            .joined(separator: "\n\n")
    }

    private func latestUserMessage(in history: [ChatMessageModel]) -> String {
        history.last(where: { $0.role == .user })?
            .text
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    private func normalizedHistoryText(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func historyContextText(for message: ChatMessageModel) -> String {
        let candidate = message.contextText?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let candidate, !candidate.isEmpty {
            return candidate
        }
        return message.text
    }

    private func compactSummaryText(_ text: String, limit: Int) -> String {
        let normalized = normalizedHistoryText(text)
        guard normalized.count > limit else { return normalized }
        let endIndex = normalized.index(normalized.startIndex, offsetBy: max(0, limit - 1))
        return String(normalized[..<endIndex]) + "…"
    }

    private func advisorTurnSchema() -> [String: Any] {
        [
            "type": "object",
            "additionalProperties": false,
            "required": [
                "transcript",
                "sessionBadge",
                "statusLine",
                "composerPlaceholder",
                "blocks"
            ],
            "properties": [
                "transcript": [
                    "type": "string",
                    "maxLength": 900
                ],
                "sessionBadge": [
                    "type": "string",
                    "maxLength": 40
                ],
                "statusLine": [
                    "type": "string",
                    "maxLength": 55
                ],
                "composerPlaceholder": [
                    "type": "string",
                    "maxLength": 70
                ],
                "blocks": [
                    "type": "array",
                    "minItems": 1,
                    "maxItems": 3,
                    "items": [
                        "type": "object",
                        "additionalProperties": false,
                        "required": [
                            "id",
                            "type",
                            "eyebrow",
                            "title",
                            "body",
                            "accentHex",
                            "metrics",
                            "bullets",
                            "actions",
                            "choices",
                            "footnote"
                        ],
                        "properties": [
                            "id": [
                                "type": "string",
                                "maxLength": 60
                            ],
                            "type": [
                                "type": "string",
                                "enum": [
                                    "assistant_message",
                                    "signal_card",
                                    "directive_card",
                                    "draft_reply",
                                    "decision_fork",
                                    "memory_flash",
                                    "micro_ritual",
                                    "reply_chips"
                                ]
                            ],
                            "eyebrow": [
                                "type": "string",
                                "maxLength": 40
                            ],
                            "title": [
                                "type": "string",
                                "maxLength": 80
                            ],
                            "body": [
                                "type": "string",
                                "maxLength": 500
                            ],
                            "accentHex": [
                                "type": "string",
                                "maxLength": 16
                            ],
                            "footnote": [
                                "type": "string",
                                "maxLength": 140
                            ],
                            "metrics": [
                                "type": "array",
                                "maxItems": 4,
                                "items": [
                                    "type": "object",
                                    "additionalProperties": false,
                                    "required": [
                                        "id",
                                        "label",
                                        "value",
                                        "accentHex"
                                    ],
                                    "properties": [
                                        "id": [
                                            "type": "string",
                                            "maxLength": 60
                                        ],
                                        "label": [
                                            "type": "string",
                                            "maxLength": 28
                                        ],
                                        "value": [
                                            "type": "string",
                                            "maxLength": 28
                                        ],
                                        "accentHex": [
                                            "type": "string",
                                            "maxLength": 16
                                        ]
                                    ]
                                ]
                            ],
                            "bullets": [
                                "type": "array",
                                "maxItems": 4,
                                "items": [
                                    "type": "string",
                                    "maxLength": 160
                                ]
                            ],
                            "actions": [
                                "type": "array",
                                "maxItems": 4,
                                "items": [
                                    "type": "object",
                                    "additionalProperties": false,
                                    "required": [
                                        "id",
                                        "label",
                                        "prompt",
                                        "style",
                                        "dispatch",
                                        "icon"
                                    ],
                                    "properties": [
                                        "id": [
                                            "type": "string",
                                            "maxLength": 60
                                        ],
                                        "label": [
                                            "type": "string",
                                            "maxLength": 32
                                        ],
                                        "prompt": [
                                            "type": "string",
                                            "maxLength": 220
                                        ],
                                        "style": [
                                            "type": "string",
                                            "enum": [
                                                "ember",
                                                "frost",
                                                "gold",
                                                "steel"
                                            ]
                                        ],
                                        "dispatch": [
                                            "type": "string",
                                            "enum": [
                                                "send_message",
                                                "prefill_composer",
                                                "copy_text"
                                            ]
                                        ],
                                        "icon": [
                                            "type": "string",
                                            "maxLength": 40
                                        ]
                                    ]
                                ]
                            ],
                            "choices": [
                                "type": "array",
                                "maxItems": 4,
                                "items": [
                                    "type": "object",
                                    "additionalProperties": false,
                                    "required": [
                                        "id",
                                        "title",
                                        "subtitle",
                                        "prompt",
                                        "style",
                                        "icon",
                                        "autoSend"
                                    ],
                                    "properties": [
                                        "id": [
                                            "type": "string",
                                            "maxLength": 60
                                        ],
                                        "title": [
                                            "type": "string",
                                            "maxLength": 44
                                        ],
                                        "subtitle": [
                                            "type": "string",
                                            "maxLength": 100
                                        ],
                                        "prompt": [
                                            "type": "string",
                                            "maxLength": 220
                                        ],
                                        "style": [
                                            "type": "string",
                                            "enum": [
                                                "ember",
                                                "frost",
                                                "gold",
                                                "steel"
                                            ]
                                        ],
                                        "icon": [
                                            "type": "string",
                                            "maxLength": 40
                                        ],
                                        "autoSend": [
                                            "type": "boolean"
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    }

    private func decodeTurnEnvelope(from payload: Any) throws -> AdvisorTurnEnvelope {
        guard let dictionary = payload as? [String: Any] else {
            throw InteractiveAdvisorError.malformedPayload
        }

        let data = try JSONSerialization.data(withJSONObject: dictionary)
        var decoded = try decoder.decode(AdvisorTurnEnvelope.self, from: data)
        decoded = AdvisorTurnEnvelope(
            transcript: decoded.transcript.trimmingCharacters(in: .whitespacesAndNewlines),
            sessionBadge: decoded.sessionBadge.trimmingCharacters(in: .whitespacesAndNewlines),
            statusLine: decoded.statusLine.trimmingCharacters(in: .whitespacesAndNewlines),
            composerPlaceholder: decoded.composerPlaceholder.trimmingCharacters(in: .whitespacesAndNewlines),
            blocks: decoded.blocks.map { $0.replacingIDIfNeeded() }
        )
        return decoded
    }

    private func callStructured(
        messages: [PromptMessage],
        schemaName: String,
        schema: [String: Any],
        userId: String,
        temperature: Double = 0.55
    ) async throws -> Any {
        var body: [String: Any] = [
            "model": structuredModel(),
            "messages": messages.map(\.dictionary),
            "temperature": temperature,
            "user": userId,
            "provider": [
                "allow_fallbacks": true,
                "require_parameters": true
            ],
            "response_format": [
                "type": "json_schema",
                "json_schema": [
                    "name": schemaName,
                    "strict": true,
                    "schema": schema
                ]
            ],
            "plugins": [
                ["id": "response-healing"]
            ]
        ]

        if useZeroDataRetention() {
            body["zdr"] = true
        }

        let json = try await performJSONRequest(body: body)
        let text = try messageContentString(
            from: (json["choices"] as? [[String: Any]])?.first?["message"]
        )

        let cleaned = cleanedStructuredText(text)
        guard let data = cleaned.data(using: .utf8) else {
            throw InteractiveAdvisorError.malformedPayload
        }

        return try JSONSerialization.jsonObject(with: data)
    }

    private func callPlainText(
        messages: [PromptMessage],
        userId: String,
        temperature: Double = 0.82
    ) async throws -> String {
        var body: [String: Any] = [
            "model": structuredModel(),
            "messages": messages.map(\.dictionary),
            "temperature": temperature,
            "user": userId,
            "provider": [
                "allow_fallbacks": true,
                "require_parameters": true
            ]
        ]

        if useZeroDataRetention() {
            body["zdr"] = true
        }

        let json = try await performJSONRequest(body: body)
        return try messageContentString(
            from: (json["choices"] as? [[String: Any]])?.first?["message"]
        )
    }

    private func performJSONRequest(body: [String: Any]) async throws -> [String: Any] {
        let request = try makeOpenRouterRequest(body: body)
        let (data, response) = try await session.data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw InteractiveAdvisorError.invalidResponse
        }

        guard (200..<300).contains(http.statusCode) else {
            throw parseError(data, statusCode: http.statusCode)
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw InteractiveAdvisorError.invalidResponse
        }

        return json
    }

    private func makeOpenRouterRequest(body: [String: Any]) throws -> URLRequest {
        var request = URLRequest(url: openRouterURL)
        request.httpMethod = "POST"
        try openRouterHeaders().forEach { key, value in
            request.setValue(value, forHTTPHeaderField: key)
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        return request
    }

    private func openRouterHeaders() throws -> [String: String] {
        guard let key = openRouterKey() else {
            throw InteractiveAdvisorError.notConfigured
        }

        let appURL = stringConfigurationValue("ANTALENTED_APP_URL") ?? "https://antalented.app"
        let title = stringConfigurationValue("ANTALENTED_TITLE") ?? "Antalented"

        return [
            "Authorization": "Bearer \(key)",
            "Content-Type": "application/json",
            "HTTP-Referer": appURL,
            "Referer": appURL,
            "X-Title": title
        ]
    }

    private func structuredModel() -> String {
        "google/gemini-3.1-pro-preview"
    }

    private func useZeroDataRetention() -> Bool {
        guard let value = stringConfigurationValue("OPENROUTER_ZDR") else { return false }
        return ["1", "true", "yes"].contains(value.lowercased())
    }

    private func stringConfigurationValue(_ key: String) -> String? {
        if let envValue = ProcessInfo.processInfo.environment[key]?.trimmingCharacters(in: .whitespacesAndNewlines),
           !envValue.isEmpty {
            return envValue
        }

        if let keychainValue = KeychainManager.getString(forKey: key)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !keychainValue.isEmpty {
            return keychainValue
        }

        if let plistValue = Bundle.main.object(forInfoDictionaryKey: key) as? String {
            let trimmed = plistValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                return trimmed
            }
        }

        return nil
    }

    private func openRouterKey() -> String? {
        if let envValue = ProcessInfo.processInfo.environment["OPENROUTER_API_KEY"],
           !envValue.isEmpty {
            return envValue
        }

        if let stored = KeychainManager.getString(forKey: "OPENROUTER_API_KEY"),
           !stored.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return stored
        }

        if let plistValue = Bundle.main.object(forInfoDictionaryKey: "OPENROUTER_API_KEY") as? String,
           !plistValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return plistValue
        }

        return nil
    }

    private func parseError(_ data: Data, statusCode: Int) -> InteractiveAdvisorError {
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let error = json["error"] as? [String: Any],
               let message = error["message"] as? String,
               !message.isEmpty {
                return .server(message)
            }

            if let error = json["error"] as? String, !error.isEmpty {
                return .server(error)
            }

            if let message = json["message"] as? String, !message.isEmpty {
                return .server(message)
            }
        }

        if let text = String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !text.isEmpty {
            return .server(text)
        }

        return .server("OpenRouter request failed with HTTP \(statusCode).")
    }

    private func messageContentString(from message: Any?) throws -> String {
        guard let message else {
            throw InteractiveAdvisorError.invalidResponse
        }

        if let dictionary = message as? [String: Any] {
            let text = extractText(from: dictionary["content"])
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty {
                return text
            }
        }

        throw InteractiveAdvisorError.malformedPayload
    }

    private func extractText(from content: Any?) -> String {
        if let text = content as? String {
            return text
        }

        if let parts = content as? [Any] {
            return parts.compactMap { part in
                if let text = part as? String {
                    return text
                }

                if let dictionary = part as? [String: Any] {
                    if let text = dictionary["text"] as? String {
                        return text
                    }

                    if let text = dictionary["content"] as? String {
                        return text
                    }
                }

                return nil
            }.joined()
        }

        if let dictionary = content as? [String: Any] {
            if let text = dictionary["text"] as? String {
                return text
            }

            if let text = dictionary["content"] as? String {
                return text
            }
        }

        return ""
    }

    private func cleanedStructuredText(_ rawText: String) -> String {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmed.hasPrefix("```"), trimmed.hasSuffix("```") {
            let lines = trimmed.components(separatedBy: .newlines)
            guard lines.count >= 3 else { return trimmed }
            return lines.dropFirst().dropLast().joined(separator: "\n")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }

        return trimmed
    }

    private func plainTextEnvelope(from rawText: String) -> AdvisorTurnEnvelope {
        let cleaned = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        let transcript = compactSummaryText(cleaned, limit: 220)

        return AdvisorTurnEnvelope(
            transcript: transcript,
            sessionBadge: "AI ADVISOR",
            statusLine: "Live reply",
            composerPlaceholder: "Ask a follow-up",
            blocks: [
                AdvisorFeedBlock(
                    type: .assistantMessage,
                    body: cleaned,
                    accentHex: "FF4500"
                )
            ]
        )
    }
}
