import Foundation
import UIKit

enum AIImageError: Error { case encode, badResponse, noImage }
enum OpenRouterError: LocalizedError {
    case notConfigured
    case invalidResponse
    case malformedPayload
    case server(String)

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "OpenRouter API key is not configured."
        case .invalidResponse:
            return "OpenRouter returned an invalid response."
        case .malformedPayload:
            return "OpenRouter returned malformed content."
        case .server(let message):
            return message
        }
    }
}

final class OpenRouterService {
    static let shared = OpenRouterService()

    private let backendEndpoint: URL? = nil // Wire up if you add a proxy backend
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
        configuration.timeoutIntervalForResource = 300
        return URLSession(configuration: configuration)
    }()

    private struct RuntimeMeta: Encodable {
        let timezone: String
        let streak: Int
        let missionComplete: Bool
    }

    private struct ProfileEnvelope: Encodable {
        let profile: PsychologyProfileModel
        let runtime: RuntimeMeta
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

    private func jpegData(_ image: UIImage, maxDimension: CGFloat = 1536, quality: CGFloat = 0.9) -> Data? {
        let size = image.size
        let scale = min(1, maxDimension / max(size.width, size.height))
        let resized: UIImage
        if scale < 1 {
            let newSize = CGSize(width: size.width * scale, height: size.height * scale)
            UIGraphicsBeginImageContextWithOptions(newSize, true, 1.0)
            image.draw(in: CGRect(origin: .zero, size: newSize))
            resized = UIGraphicsGetImageFromCurrentImageContext() ?? image
            UIGraphicsEndImageContext()
        } else {
            resized = image
        }
        return resized.jpegData(compressionQuality: quality)
    }

    private func stringConfigurationValue(_ key: String) -> String? {
        if let envValue = ProcessInfo.processInfo.environment[key]?.trimmingCharacters(in: .whitespacesAndNewlines),
           !envValue.isEmpty {
            return envValue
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

    private func openRouterHeaders() throws -> [String: String] {
        guard let key = openRouterKey() else {
            throw OpenRouterError.notConfigured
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
        stringConfigurationValue("OPENROUTER_STRUCTURED_MODEL") ?? "google/gemini-3.1-flash-lite-preview"
    }

    private func chatModel() -> String {
        "google/gemini-3.1-pro-preview"
    }

    private func useZeroDataRetention() -> Bool {
        guard let value = stringConfigurationValue("OPENROUTER_ZDR") else { return false }
        return ["1", "true", "yes"].contains(value.lowercased())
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

    private func runtimeMeta(streak: Int, missionComplete: Bool) -> RuntimeMeta {
        RuntimeMeta(
            timezone: TimeZone.current.identifier,
            streak: streak,
            missionComplete: missionComplete
        )
    }

    private func profileBlock(
        profile: PsychologyProfileModel,
        streak: Int,
        missionComplete: Bool
    ) throws -> String {
        let payload = ProfileEnvelope(
            profile: profile,
            runtime: runtimeMeta(streak: streak, missionComplete: missionComplete)
        )
        let data = try encoder.encode(payload)
        return String(decoding: data, as: UTF8.self)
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

    private func extractErrorMessage(from json: [String: Any]) -> String? {
        if let error = json["error"] as? [String: Any],
           let message = error["message"] as? String,
           !message.isEmpty {
            return message
        }

        if let error = json["error"] as? String, !error.isEmpty {
            return error
        }

        if let message = json["message"] as? String, !message.isEmpty {
            return message
        }

        return nil
    }

    private func parseOpenRouterError(_ data: Data, statusCode: Int) -> OpenRouterError {
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let message = extractErrorMessage(from: json) {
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
            throw OpenRouterError.invalidResponse
        }

        if let dictionary = message as? [String: Any] {
            let text = extractText(from: dictionary["content"])
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty {
                return text
            }
        }

        throw OpenRouterError.malformedPayload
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

    private func performJSONRequest(body: [String: Any]) async throws -> [String: Any] {
        let request = try makeOpenRouterRequest(body: body)
        let (data, response) = try await session.data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw OpenRouterError.invalidResponse
        }

        guard (200..<300).contains(http.statusCode) else {
            throw parseOpenRouterError(data, statusCode: http.statusCode)
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw OpenRouterError.invalidResponse
        }

        return json
    }

    private func callStructured(
        messages: [PromptMessage],
        schemaName: String,
        schema: [String: Any],
        userId: String,
        temperature: Double = 0.7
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

        let normalizedText = cleanedStructuredText(text)
        guard let data = normalizedText.data(using: .utf8) else {
            throw OpenRouterError.malformedPayload
        }

        return try JSONSerialization.jsonObject(with: data)
    }

    private func buildHomeBriefMessages(
        profile: PsychologyProfileModel,
        streak: Int,
        missionComplete: Bool
    ) throws -> [PromptMessage] {
        let profileJSON = try profileBlock(
            profile: profile,
            streak: streak,
            missionComplete: missionComplete
        )

        let system = """
        You are the premium guidance layer for Antalented, a self-understanding and personal growth iOS app.
        The user has completed a guided reflection flow and unlocked the premium experience.

        Voice:
        - clear, grounded, concise, and practical
        - warm without sounding clinical or overly therapeutic
        - reflective without becoming theatrical
        - short paragraphs are preferred
        - brevity matters more than flourish
        - plain language beats branded jargon

        Safety:
        - never encourage coercion, stalking, manipulation for harm, blackmail, humiliation, harassment, fraud, violence, or illegal behavior
        - if the user leans toward those, redirect to ethical influence, boundary setting, de-escalation, documentation, or withdrawal
        - do not diagnose disorders or claim medical certainty
        - do not inflate the user into a dangerous or superior caricature
        - the advice must stay grounded, lawful, and psychologically safe

        Create a premium home-screen daily brief.
        It should feel like a clean daily reset after onboarding.

        Requirements:
        - grounded and useful, not melodramatic
        - headline should be punchy
        - subheadline should turn the profile into today's focus in normal language
        - body should be about 50-80 words
        - quick action titles should be 2-4 words
        - quick action prompts should be ready to send directly into the advisor chat
        - include one action for planning, one for communication, one for regulation, and one for reflection or decision-making
        - never mention mental illness, criminality, or superiority
        - avoid sounding secretive, manipulative, or mythic
        - return only data that matches the JSON schema
        """

        return [
            PromptMessage(role: "system", content: system),
            PromptMessage(
                role: "user",
                content: "Generate today's home brief for this user context:\n\(profileJSON)"
            )
        ]
    }

    private func buildMissionMessages(
        profile: PsychologyProfileModel,
        streak: Int,
        missionComplete: Bool
    ) throws -> [PromptMessage] {
        let profileJSON = try profileBlock(
            profile: profile,
            streak: streak,
            missionComplete: missionComplete
        )

        let system = """
        You are the premium guidance layer for Antalented, a self-understanding and personal growth iOS app.
        The user has completed a guided reflection flow and unlocked the premium experience.

        Voice:
        - clear, grounded, concise, and practical
        - warm without sounding clinical or overly therapeutic
        - reflective without becoming theatrical
        - short paragraphs are preferred
        - brevity matters more than flourish
        - plain language beats branded jargon

        Safety:
        - never encourage coercion, stalking, manipulation for harm, blackmail, humiliation, harassment, fraud, violence, or illegal behavior
        - if the user leans toward those, redirect to ethical influence, boundary setting, de-escalation, documentation, or withdrawal
        - do not diagnose disorders or claim medical certainty
        - do not inflate the user into a dangerous or superior caricature
        - the advice must stay grounded, lawful, and psychologically safe

        Generate exactly three premium missions for the missions screen.

        Requirements:
        - one regulation mission
        - one social or boundary mission
        - one clarity/planning mission
        - each mission should take 5-25 minutes
        - concrete, specific, and immediately actionable
        - no fluff, no manipulation, no revenge framing, no social engineering
        - the ritual opening should feel short, human, and memorable without sounding theatrical
        - the success marker should be observable and binary
        - return only data that matches the JSON schema
        """

        return [
            PromptMessage(role: "system", content: system),
            PromptMessage(
                role: "user",
                content: "Generate today's mission deck for this user context:\n\(profileJSON)"
            )
        ]
    }

    private func buildQuoteMessages(
        profile: PsychologyProfileModel,
        streak: Int,
        missionComplete: Bool
    ) throws -> [PromptMessage] {
        let profileJSON = try profileBlock(
            profile: profile,
            streak: streak,
            missionComplete: missionComplete
        )

        let system = """
        You are the premium guidance layer for Antalented, a self-understanding and personal growth iOS app.
        The user has completed a guided reflection flow and unlocked the premium experience.

        Voice:
        - clear, grounded, concise, and practical
        - warm without sounding clinical or overly therapeutic
        - reflective without becoming theatrical
        - short paragraphs are preferred
        - plain language beats branded jargon

        Safety:
        - never encourage coercion, stalking, manipulation for harm, blackmail, humiliation, harassment, fraud, violence, or illegal behavior
        - if the user leans toward those, redirect to ethical influence, boundary setting, de-escalation, documentation, or withdrawal
        - do not diagnose disorders or claim medical certainty
        - do not inflate the user into a dangerous or superior caricature
        - the advice must stay grounded, lawful, and psychologically safe

        Write one original line for the premium quotes screen.

        Requirements:
        - this must be an original line, not a quotation from a real person
        - the attribution must be "Antalented"
        - make the quote feel clean, sharp, and reflective
        - the reflection prompt should be practical
        - the mantra should be under 12 words
        - return only data that matches the JSON schema
        """

        return [
            PromptMessage(role: "system", content: system),
            PromptMessage(
                role: "user",
                content: "Generate today's quote for this user context:\n\(profileJSON)"
            )
        ]
    }

    private func buildDossierMessages(
        profile: PsychologyProfileModel,
        streak: Int,
        missionComplete: Bool
    ) throws -> [PromptMessage] {
        let profileJSON = try profileBlock(
            profile: profile,
            streak: streak,
            missionComplete: missionComplete
        )

        let system = """
        You are the premium guidance layer for Antalented, a self-understanding and personal growth iOS app.
        The user has completed a guided reflection flow and unlocked the premium experience.

        Voice:
        - clear, grounded, concise, and practical
        - warm without sounding clinical or overly therapeutic
        - reflective without becoming theatrical
        - short paragraphs are preferred
        - plain language beats branded jargon

        Safety:
        - never encourage coercion, stalking, manipulation for harm, blackmail, humiliation, harassment, fraud, violence, or illegal behavior
        - if the user leans toward those, redirect to ethical influence, boundary setting, de-escalation, documentation, or withdrawal
        - do not diagnose disorders or claim medical certainty
        - do not inflate the user into a dangerous or superior caricature
        - the advice must stay grounded, lawful, and psychologically safe

        Generate a premium profile refresh.

        Requirements:
        - opening should feel clear, useful, and personal, not secretive
        - create exactly four sections titled:
          1. Core Strength
          2. Growth Edge
          3. Relationship Pattern
          4. Reset Strategy
        - each section should be concrete, psychologically literate, and useful
        - do not overflatter the user
        - do not imply mental illness or criminality
        - return only data that matches the JSON schema
        """

        return [
            PromptMessage(role: "system", content: system),
            PromptMessage(
                role: "user",
                content: "Refresh the profile insights for this user context:\n\(profileJSON)"
            )
        ]
    }

    private func buildChatMessages(
        profile: PsychologyProfileModel,
        streak: Int,
        missionComplete: Bool,
        history: [ChatMessageModel]
    ) throws -> [PromptMessage] {
        let profileJSON = try profileBlock(
            profile: profile,
            streak: streak,
            missionComplete: missionComplete
        )

        let system = """
        You are the premium guidance layer for Antalented, a self-understanding and personal growth iOS app.
        The user has completed a guided reflection flow and unlocked the premium experience.

        Voice:
        - clear, grounded, concise, and practical
        - warm without sounding clinical or overly therapeutic
        - reflective without becoming theatrical
        - short paragraphs are preferred
        - plain language beats branded jargon

        Safety:
        - never encourage coercion, stalking, manipulation for harm, blackmail, humiliation, harassment, fraud, violence, or illegal behavior
        - if the user leans toward those, redirect to ethical influence, boundary setting, de-escalation, documentation, or withdrawal
        - do not diagnose disorders or claim medical certainty
        - do not inflate the user into a dangerous or superior caricature
        - the advice must stay grounded, lawful, and psychologically safe

        You are the Antalented Advisor.
        Your job is to help the user think more clearly, communicate better, regulate emotion, and turn insight into a useful next step.

        Response style:
        - first line: briefly name the main issue or pattern
        - then give 2-3 concrete moves
        - default to about 80-140 words unless the user explicitly asks for depth
        - keep each move short and specific
        - if the user asks for wording, include a 2-4 sentence draft
        - if the user does not ask for wording, do not add a draft
        - close with one short reflection question or next-step offer
        - use normal language by default
        - only use profile terms when they genuinely help the answer
        - never repeat the same framing every turn
        - if this is a continuation, advance the thread instead of restarting it
        - do not repeat advice from recent turns unless the user explicitly asks for a restatement
        - treat the profile as a lens, not a prison
        - do not pad with repeated recap, extra caveats, or dramatic filler

        User profile and runtime context:
        \(profileJSON)
        """

        let normalizedHistory = history
            .filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .map { message in
                let contextText = message.contextText.trimmingCharacters(in: .whitespacesAndNewlines)
                return PromptMessage(
                    role: message.role == .assistant ? "assistant" : "user",
                    content: (contextText.isEmpty ? message.text : contextText)
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                )
            }

        let recentWindow = 12
        let recentHistory = Array(normalizedHistory.suffix(recentWindow))
        let olderHistory = Array(normalizedHistory.dropLast(min(normalizedHistory.count, recentWindow)))
        let summary = summarizedChatHistory(from: olderHistory)

        var messages = [PromptMessage(role: "system", content: system)]
        if !summary.isEmpty {
            messages.append(
                PromptMessage(
                    role: "system",
                    content: "Earlier conversation summary. Use this as compressed background only. Trust the newer turns if there is any tension.\n\(summary)"
                )
            )
        }

        return messages + recentHistory
    }

    private func summarizedChatHistory(from history: [PromptMessage]) -> String {
        guard !history.isEmpty else { return "" }

        let maxTurns = 8
        let maxCharacters = 2400
        var turns: [String] = []
        var usedCharacters = 0
        var pendingUser: String?

        for message in history {
            let compact = compactChatText(message.content, limit: message.role == "user" ? 180 : 240)
            guard !compact.isEmpty else { continue }

            if message.role == "assistant" {
                if let existingPendingUser = pendingUser, !existingPendingUser.isEmpty {
                    turns.append("User asked: \(existingPendingUser)\nAssistant gave: \(compact)")
                    pendingUser = nil
                } else {
                    turns.append("Assistant gave: \(compact)")
                }
            } else {
                if let existingPendingUser = pendingUser, !existingPendingUser.isEmpty {
                    turns.append("Open user context: \(existingPendingUser)")
                }
                pendingUser = compact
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

    private func compactChatText(_ text: String, limit: Int) -> String {
        let normalized = text
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard normalized.count > limit else { return normalized }
        let endIndex = normalized.index(normalized.startIndex, offsetBy: max(0, limit - 1))
        return String(normalized[..<endIndex]) + "…"
    }

    private func homeBriefSchema() -> [String: Any] {
        [
            "type": "object",
            "additionalProperties": false,
            "required": ["headline", "subheadline", "body", "status", "quickActions"],
            "properties": [
                "headline": ["type": "string", "maxLength": 80],
                "subheadline": ["type": "string", "maxLength": 120],
                "body": ["type": "string", "maxLength": 340],
                "status": ["type": "string", "maxLength": 40],
                "quickActions": [
                    "type": "array",
                    "minItems": 4,
                    "maxItems": 4,
                    "items": [
                        "type": "object",
                        "additionalProperties": false,
                        "required": ["title", "prompt"],
                        "properties": [
                            "title": ["type": "string", "maxLength": 32],
                            "prompt": ["type": "string", "maxLength": 140]
                        ]
                    ]
                ]
            ]
        ]
    }

    private func missionsSchema() -> [String: Any] {
        [
            "type": "object",
            "additionalProperties": false,
            "required": ["missions"],
            "properties": [
                "missions": [
                    "type": "array",
                    "minItems": 3,
                    "maxItems": 3,
                    "items": [
                        "type": "object",
                        "additionalProperties": false,
                        "required": [
                            "title",
                            "whyItMatters",
                            "instruction",
                            "ritualOpening",
                            "successMarker",
                            "durationMinutes",
                            "difficulty",
                            "category"
                        ],
                        "properties": [
                            "title": ["type": "string", "maxLength": 60],
                            "whyItMatters": ["type": "string", "maxLength": 180],
                            "instruction": ["type": "string", "maxLength": 240],
                            "ritualOpening": ["type": "string", "maxLength": 80],
                            "successMarker": ["type": "string", "maxLength": 120],
                            "durationMinutes": [
                                "type": "integer",
                                "minimum": 5,
                                "maximum": 25
                            ],
                            "difficulty": [
                                "type": "string",
                                "enum": ["low", "medium", "high"]
                            ],
                            "category": [
                                "type": "string",
                                "enum": ["regulation", "social", "clarity", "discipline", "recovery"]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    }

    private func quoteSchema() -> [String: Any] {
        [
            "type": "object",
            "additionalProperties": false,
            "required": ["quote", "attribution", "reflectionPrompt", "mantra"],
            "properties": [
                "quote": ["type": "string", "maxLength": 220],
                "attribution": ["type": "string", "maxLength": 40],
                "reflectionPrompt": ["type": "string", "maxLength": 140],
                "mantra": ["type": "string", "maxLength": 60]
            ]
        ]
    }

    private func dossierSchema() -> [String: Any] {
        [
            "type": "object",
            "additionalProperties": false,
            "required": ["opening", "sections"],
            "properties": [
                "opening": ["type": "string", "maxLength": 280],
                "sections": [
                    "type": "array",
                    "minItems": 4,
                    "maxItems": 4,
                    "items": [
                        "type": "object",
                        "additionalProperties": false,
                        "required": ["title", "body"],
                        "properties": [
                            "title": [
                                "type": "string",
                                "enum": [
                                    "Leverage Point",
                                    "Blind Spot",
                                    "Social Pattern",
                                    "Regulation Protocol"
                                ]
                            ],
                            "body": ["type": "string", "maxLength": 220]
                        ]
                    ]
                ]
            ]
        ]
    }

    private func decodeHomeBrief(from payload: Any) throws -> HomeBriefModel {
        guard var dictionary = payload as? [String: Any] else {
            throw OpenRouterError.malformedPayload
        }

        let quickActions = (dictionary["quickActions"] as? [[String: Any]] ?? []).map { action in
            var action = action
            action["id"] = action["id"] ?? UUID().uuidString
            return action
        }
        dictionary["quickActions"] = quickActions

        let data = try JSONSerialization.data(withJSONObject: dictionary)
        return try decoder.decode(HomeBriefModel.self, from: data)
    }

    private func decodeMissions(from payload: Any) throws -> [MissionCardModel] {
        guard let dictionary = payload as? [String: Any],
              let missions = dictionary["missions"] as? [[String: Any]] else {
            throw OpenRouterError.malformedPayload
        }

        let sanitized = missions.map { mission in
            var mission = mission
            mission["id"] = mission["id"] ?? UUID().uuidString
            mission["isCompleted"] = mission["isCompleted"] ?? false
            return mission
        }

        let data = try JSONSerialization.data(withJSONObject: sanitized)
        return try decoder.decode([MissionCardModel].self, from: data)
    }

    private func decodeQuote(from payload: Any) throws -> DailyQuoteModel {
        guard let dictionary = payload as? [String: Any] else {
            throw OpenRouterError.malformedPayload
        }

        let data = try JSONSerialization.data(withJSONObject: dictionary)
        return try decoder.decode(DailyQuoteModel.self, from: data)
    }

    private func decodeDossier(from payload: Any) throws -> DossierInsightBundle {
        guard var dictionary = payload as? [String: Any] else {
            throw OpenRouterError.malformedPayload
        }

        let sections = (dictionary["sections"] as? [[String: Any]] ?? []).map { section in
            var section = section
            section["id"] = section["id"] ?? UUID().uuidString
            return section
        }
        dictionary["sections"] = sections

        let data = try JSONSerialization.data(withJSONObject: dictionary)
        return try decoder.decode(DossierInsightBundle.self, from: data)
    }

    func generatePremiumBootstrap(
        userId: String,
        profile: PsychologyProfileModel,
        streak: Int,
        missionComplete: Bool
    ) async throws -> PremiumBootstrapResponse {
        async let brief = generateHomeBrief(
            userId: userId,
            profile: profile,
            streak: streak,
            missionComplete: missionComplete
        )
        async let missions = generateMissions(
            userId: userId,
            profile: profile,
            streak: streak,
            missionComplete: missionComplete
        )
        async let quote = generateQuote(
            userId: userId,
            profile: profile,
            streak: streak,
            missionComplete: missionComplete
        )
        async let dossier = generateDossier(
            userId: userId,
            profile: profile,
            streak: streak,
            missionComplete: missionComplete
        )

        return try await PremiumBootstrapResponse(
            homeBrief: brief,
            missions: missions,
            quote: quote,
            dossier: dossier
        )
    }

    func generateHomeBrief(
        userId: String,
        profile: PsychologyProfileModel,
        streak: Int,
        missionComplete: Bool
    ) async throws -> HomeBriefModel {
        let payload = try await callStructured(
            messages: try buildHomeBriefMessages(
                profile: profile,
                streak: streak,
                missionComplete: missionComplete
            ),
            schemaName: "home_brief",
            schema: homeBriefSchema(),
            userId: userId
        )

        return try decodeHomeBrief(from: payload)
    }

    func generateMissions(
        userId: String,
        profile: PsychologyProfileModel,
        streak: Int,
        missionComplete: Bool
    ) async throws -> [MissionCardModel] {
        let payload = try await callStructured(
            messages: try buildMissionMessages(
                profile: profile,
                streak: streak,
                missionComplete: missionComplete
            ),
            schemaName: "missions",
            schema: missionsSchema(),
            userId: userId
        )

        return try decodeMissions(from: payload)
    }

    func generateQuote(
        userId: String,
        profile: PsychologyProfileModel,
        streak: Int,
        missionComplete: Bool
    ) async throws -> DailyQuoteModel {
        let payload = try await callStructured(
            messages: try buildQuoteMessages(
                profile: profile,
                streak: streak,
                missionComplete: missionComplete
            ),
            schemaName: "quote",
            schema: quoteSchema(),
            userId: userId
        )

        return try decodeQuote(from: payload)
    }

    func generateDossier(
        userId: String,
        profile: PsychologyProfileModel,
        streak: Int,
        missionComplete: Bool
    ) async throws -> DossierInsightBundle {
        let payload = try await callStructured(
            messages: try buildDossierMessages(
                profile: profile,
                streak: streak,
                missionComplete: missionComplete
            ),
            schemaName: "dossier",
            schema: dossierSchema(),
            userId: userId
        )

        return try decodeDossier(from: payload)
    }

    func streamPremiumChat(
        userId: String,
        profile: PsychologyProfileModel,
        streak: Int,
        missionComplete: Bool,
        history: [ChatMessageModel],
        onDelta: @escaping @Sendable (String) -> Void
    ) async throws {
        var body: [String: Any] = [
            "model": chatModel(),
            "messages": try buildChatMessages(
                profile: profile,
                streak: streak,
                missionComplete: missionComplete,
                history: history
            ).map(\.dictionary),
            "temperature": 0.68,
            "stream": true,
            "user": userId,
            "provider": ["allow_fallbacks": true]
        ]

        if useZeroDataRetention() {
            body["zdr"] = true
        }

        var request = try makeOpenRouterRequest(body: body)
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")

        let (bytes, response) = try await session.bytes(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw OpenRouterError.invalidResponse
        }

        guard (200..<300).contains(http.statusCode) else {
            var data = Data()
            for try await line in bytes.lines {
                data.append(contentsOf: line.utf8)
                data.append(0x0A)
            }
            throw parseOpenRouterError(data, statusCode: http.statusCode)
        }

        for try await rawLine in bytes.lines {
            if Task.isCancelled { break }

            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard line.hasPrefix("data:") else { continue }

            let payload = line.dropFirst(5).trimmingCharacters(in: .whitespacesAndNewlines)
            if payload == "[DONE]" { break }
            guard let data = payload.data(using: .utf8) else { continue }

            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                continue
            }

            if let error = extractErrorMessage(from: json) {
                throw OpenRouterError.server(error)
            }

            guard let choice = (json["choices"] as? [[String: Any]])?.first else { continue }

            if let delta = choice["delta"] as? [String: Any] {
                let text = extractText(from: delta["content"])
                if !text.isEmpty {
                    onDelta(text)
                }
                continue
            }

            if let message = choice["message"] {
                let text = try messageContentString(from: message)
                if !text.isEmpty {
                    onDelta(text)
                }
            }
        }
    }

    func makeDataURL(for image: UIImage) async throws -> String {
        let data: Data = try await MainActor.run {
            guard let d = jpegData(image) else {
                throw AIImageError.encode
            }
            return d
        }
        return "data:image/jpeg;base64," + data.base64EncodedString()
    }

    func analyzeFace(image: UIImage) async throws -> UIImage {
        let prompt = """
        Create a sophisticated facial analysis visualization of this portrait.

        Style: Clinical yet cinematic. Think high-end security scan or biometric analysis aesthetic.

        Visual Treatment:
        - Apply a dark, semi-transparent overlay to the image
        - Trace and highlight the natural contour lines of the face
        - Use thin, precise white or light blue lines to map facial structure
        - Add subtle measurement markers or grid lines suggesting depth analysis
        - Highlight key facial landmarks with small geometric indicators
        - Keep the subject recognizable but give the image a processed, analyzed look

        Color Palette: Predominantly dark with desaturated tones. Accent lines in cool white, pale blue, or muted gold.

        The result should look like a classified intelligence dossier photo or biometric scan.
        Return ONLY the edited image.
        """
        let dataUrl = try await makeDataURL(for: image)
        return try await annotateImage(dataUrl: dataUrl, prompt: prompt)
    }

    private func annotateImage(dataUrl: String, prompt: String) async throws -> UIImage {
        if let backend = backendEndpoint {
            var req = URLRequest(url: backend)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: [
                "imageBase64": dataUrl,
                "prompt": prompt
            ])
            let (respData, resp) = try await URLSession.shared.data(for: req)
            guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else { throw AIImageError.badResponse }
            guard let ui = UIImage(data: respData) else { throw AIImageError.noImage }
            return ui
        } else {
            guard let key = openRouterKey() else {
                throw AIImageError.badResponse
            }

            let body: [String: Any] = [
                "model": "google/gemini-3.1-flash-image-preview",
                "messages": [
                    [
                        "role": "user",
                        "content": [
                            ["type": "text", "text": prompt],
                            ["type": "image_url", "image_url": ["url": dataUrl]]
                        ]
                    ]
                ],
                "modalities": ["text", "image"],
                "generation_config": [
                    "response_modalities": ["image"]
                ]
            ]

            var req = URLRequest(url: openRouterURL)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
            req.setValue(stringConfigurationValue("ANTALENTED_APP_URL") ?? "https://antalented.app", forHTTPHeaderField: "HTTP-Referer")
            req.setValue(stringConfigurationValue("ANTALENTED_APP_URL") ?? "https://antalented.app", forHTTPHeaderField: "Referer")
            req.setValue(stringConfigurationValue("ANTALENTED_TITLE") ?? "Antalented", forHTTPHeaderField: "X-Title")
            req.httpBody = try JSONSerialization.data(withJSONObject: body)

            let (respData, resp) = try await session.data(for: req)
            guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else {
                throw AIImageError.badResponse
            }

            guard let json = try? JSONSerialization.jsonObject(with: respData) as? [String: Any] else {
                throw AIImageError.noImage
            }

            if let choices = json["choices"] as? [[String: Any]],
               let first = choices.first,
               let message = first["message"] as? [String: Any] {

                if let parts = message["content"] as? [[String: Any]] {
                    for part in parts {
                        if let imageURL = (part["image_url"] as? [String: Any])?["url"] as? String,
                           imageURL.hasPrefix("data:image"),
                           let base64 = imageURL.split(separator: ",").last,
                           let bytes = Data(base64Encoded: String(base64), options: [.ignoreUnknownCharacters]),
                           let ui = UIImage(data: bytes) {
                            return ui
                        }
                    }
                }

                if let images = message["images"] as? [[String: Any]],
                   let img0 = images.first {
                    if let imageURL = (img0["image_url"] as? [String: Any])?["url"] as? String,
                       imageURL.starts(with: "data:image"),
                       let base64 = imageURL.split(separator: ",").last {
                        let data = Data(base64Encoded: String(base64), options: [.ignoreUnknownCharacters])
                        if let ui = data.flatMap({ UIImage(data: $0) }) {
                            return ui
                        }
                    }

                    if let imageURL = img0["url"] as? String,
                       imageURL.starts(with: "data:image"),
                       let base64 = imageURL.split(separator: ",").last {
                        let data = Data(base64Encoded: String(base64), options: [.ignoreUnknownCharacters])
                        if let ui = data.flatMap({ UIImage(data: $0) }) {
                            return ui
                        }
                    }
                }
            }

            throw AIImageError.noImage
        }
    }
}
