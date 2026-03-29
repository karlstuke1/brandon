import Foundation

enum PremiumBackendError: LocalizedError {
    case notConfigured
    case invalidResponse
    case server(String)
    case stream(String)

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "Premium backend URL is not configured."
        case .invalidResponse:
            return "The premium backend returned an invalid response."
        case .server(let message):
            return message
        case .stream(let message):
            return message
        }
    }
}

actor PremiumBackendService {
    static let shared = PremiumBackendService()

    private let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    private let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 60
        config.timeoutIntervalForResource = 300
        return URLSession(configuration: config)
    }()

    private struct PremiumContextRequest: Encodable {
        let userId: String
        let timezone: String
        let streak: Int
        let missionComplete: Bool
        let profile: PsychologyProfileModel
    }

    private struct PremiumChatRequest: Encodable {
        let userId: String
        let timezone: String
        let streak: Int
        let missionComplete: Bool
        let profile: PsychologyProfileModel
        let messages: [BackendChatMessage]
    }

    private struct BackendChatMessage: Encodable {
        let role: String
        let content: String
    }

    private struct StreamEvent: Decodable {
        let delta: String?
        let error: String?
    }

    private struct ErrorResponse: Decodable {
        let error: String?
        let message: String?
    }

    private var baseURL: URL {
        get throws {
            if let envValue = ProcessInfo.processInfo.environment["ANTALENTED_BACKEND_URL"],
               let url = URL(string: envValue),
               !envValue.isEmpty {
                return url
            }

            if let stored = KeychainManager.getString(forKey: "ANTALENTED_BACKEND_URL"),
               let url = URL(string: stored),
               !stored.isEmpty {
                return url
            }

            if let plistValue = Bundle.main.object(forInfoDictionaryKey: "ANTALENTED_BACKEND_URL") as? String,
               let url = URL(string: plistValue),
               !plistValue.isEmpty {
                return url
            }

            throw PremiumBackendError.notConfigured
        }
    }

    func isConfigured() -> Bool {
        (try? baseURL) != nil
    }

    func bootstrap(
        userId: String,
        profile: PsychologyProfileModel,
        streak: Int,
        missionComplete: Bool
    ) async throws -> PremiumBootstrapResponse {
        let request = PremiumContextRequest(
            userId: userId,
            timezone: TimeZone.current.identifier,
            streak: streak,
            missionComplete: missionComplete,
            profile: profile
        )
        return try await postJSON(path: "/v1/premium/bootstrap", body: request)
    }

    func refreshMissions(
        userId: String,
        profile: PsychologyProfileModel,
        streak: Int,
        missionComplete: Bool
    ) async throws -> [MissionCardModel] {
        let request = PremiumContextRequest(
            userId: userId,
            timezone: TimeZone.current.identifier,
            streak: streak,
            missionComplete: missionComplete,
            profile: profile
        )
        return try await postJSON(path: "/v1/premium/missions", body: request)
    }

    func refreshQuote(
        userId: String,
        profile: PsychologyProfileModel,
        streak: Int,
        missionComplete: Bool
    ) async throws -> DailyQuoteModel {
        let request = PremiumContextRequest(
            userId: userId,
            timezone: TimeZone.current.identifier,
            streak: streak,
            missionComplete: missionComplete,
            profile: profile
        )
        return try await postJSON(path: "/v1/premium/quote", body: request)
    }

    func refreshDossier(
        userId: String,
        profile: PsychologyProfileModel,
        streak: Int,
        missionComplete: Bool
    ) async throws -> DossierInsightBundle {
        let request = PremiumContextRequest(
            userId: userId,
            timezone: TimeZone.current.identifier,
            streak: streak,
            missionComplete: missionComplete,
            profile: profile
        )
        return try await postJSON(path: "/v1/premium/dossier", body: request)
    }

    func streamChat(
        userId: String,
        profile: PsychologyProfileModel,
        streak: Int,
        missionComplete: Bool,
        history: [ChatMessageModel],
        onDelta: @escaping @Sendable (String) -> Void
    ) async throws {
        let payload = PremiumChatRequest(
            userId: userId,
            timezone: TimeZone.current.identifier,
            streak: streak,
            missionComplete: missionComplete,
            profile: profile,
            messages: history
                .filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
                .map { message in
                    BackendChatMessage(
                        role: message.role == .assistant ? "assistant" : "user",
                        content: message.contextText?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
                            ? message.contextText ?? message.text
                            : message.text
                    )
                }
        )

        var request = URLRequest(url: try baseURL.appendingPathComponent("v1/premium/chat"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        request.httpBody = try encoder.encode(payload)

        let (bytes, response) = try await session.bytes(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw PremiumBackendError.invalidResponse
        }

        guard (200..<300).contains(http.statusCode) else {
            var data = Data()
            for try await line in bytes.lines {
                data.append(contentsOf: line.utf8)
                data.append(0x0A)
            }
            throw parseError(data)
        }

        for try await line in bytes.lines {
            if Task.isCancelled { break }
            guard line.hasPrefix("data: ") else { continue }

            let payload = String(line.dropFirst(6))
            if payload == "[DONE]" { break }

            guard let data = payload.data(using: .utf8) else { continue }
            let event = try decoder.decode(StreamEvent.self, from: data)

            if let error = event.error {
                throw PremiumBackendError.stream(error)
            }

            if let delta = event.delta, !delta.isEmpty {
                onDelta(delta)
            }
        }
    }

    private func postJSON<Response: Decodable, Body: Encodable>(
        path: String,
        body: Body
    ) async throws -> Response {
        var request = URLRequest(url: try baseURL.appendingPathComponent(path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try encoder.encode(body)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw PremiumBackendError.invalidResponse
        }

        guard (200..<300).contains(http.statusCode) else {
            throw parseError(data)
        }

        do {
            return try decoder.decode(Response.self, from: data)
        } catch {
            throw PremiumBackendError.server("Failed to decode backend response: \(error.localizedDescription)")
        }
    }

    private func parseError(_ data: Data) -> PremiumBackendError {
        if let decoded = try? decoder.decode(ErrorResponse.self, from: data) {
            let message = decoded.error ?? decoded.message ?? "Premium backend request failed."
            return .server(message)
        }

        if let text = String(data: data, encoding: .utf8), !text.isEmpty {
            return .server(text)
        }

        return .server("Premium backend request failed.")
    }
}
