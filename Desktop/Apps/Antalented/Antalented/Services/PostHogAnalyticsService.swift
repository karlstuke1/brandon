import Foundation

struct OnboardingAnalyticsCheckpoint: Codable {
    let sessionId: String
    let distinctId: String
    let startedAt: Date
    var updatedAt: Date
    var lastScreen: String
    var lastQuestionIndex: Int?
    var answersCount: Int
    var reachedPaywall: Bool
    var completedPrePaywallFlow: Bool
}

final class PostHogAnalyticsService {
    static let shared = PostHogAnalyticsService()

    private let projectToken = "phc_qgHcJNhufI2ZjuVLQRpGA2Q8IE3pANMyXKGgtVskrRF"
    private let checkpointStorageKey = "antalented.analytics.onboarding.checkpoint"
    private let sessionTimeout: TimeInterval = 60 * 30
    private let trackedOnboardingScreens: Set<String> = [
        "onboarding",
        "quiz",
        "selfie_capture",
        "analysis",
        "image_reveal",
        "paywall"
    ]

    private let isoFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    private let session: URLSession = {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 30
        return URLSession(configuration: configuration)
    }()

    private var identifiedDistinctId: String?

    private init() {}

    func identify(distinctId: String, properties: [String: Any]) {
        guard identifiedDistinctId != distinctId else { return }
        identifiedDistinctId = distinctId

        guard !properties.isEmpty else { return }

        capture(
            event: "$identify",
            distinctId: distinctId,
            properties: [
                "$set": properties
            ]
        )
    }

    func resetOnboardingSession() {
        saveCheckpoint(nil)
    }

    func handleAppActivated(
        distinctId: String,
        screen: String,
        questionIndex: Int?,
        answersCount: Int,
        userProperties: [String: Any]
    ) {
        identify(distinctId: distinctId, properties: userProperties)
        resolveExpiredCheckpointIfNeeded(for: distinctId)

        guard trackedOnboardingScreens.contains(screen) else { return }
        if screen == "paywall",
           let checkpoint = loadCheckpoint(),
           checkpoint.distinctId == distinctId,
           checkpoint.completedPrePaywallFlow {
            return
        }

        trackOnboardingProgress(
            distinctId: distinctId,
            screen: screen,
            previousScreen: nil,
            questionIndex: questionIndex,
            answersCount: answersCount,
            trigger: "app_active"
        )
    }

    func trackOnboardingProgress(
        distinctId: String,
        screen: String,
        previousScreen: String?,
        questionIndex: Int?,
        answersCount: Int,
        trigger: String
    ) {
        guard trackedOnboardingScreens.contains(screen) else { return }

        resolveExpiredCheckpointIfNeeded(for: distinctId)

        let now = Date()
        var checkpoint = loadCheckpoint()

        let needsNewSession =
            checkpoint == nil ||
            checkpoint?.distinctId != distinctId ||
            checkpoint?.completedPrePaywallFlow == true

        if needsNewSession {
            let newCheckpoint = OnboardingAnalyticsCheckpoint(
                sessionId: UUID().uuidString,
                distinctId: distinctId,
                startedAt: now,
                updatedAt: now,
                lastScreen: screen,
                lastQuestionIndex: questionIndex,
                answersCount: answersCount,
                reachedPaywall: false,
                completedPrePaywallFlow: false
            )

            checkpoint = newCheckpoint

            capture(
                event: "onboarding_started",
                distinctId: distinctId,
                properties: checkpointProperties(
                    checkpoint: newCheckpoint,
                    previousScreen: previousScreen,
                    trigger: trigger,
                    timestamp: now
                )
            )
        }

        guard var currentCheckpoint = checkpoint else { return }

        currentCheckpoint.updatedAt = now
        currentCheckpoint.lastScreen = screen
        currentCheckpoint.lastQuestionIndex = questionIndex
        currentCheckpoint.answersCount = answersCount

        if screen == "paywall" {
            currentCheckpoint.reachedPaywall = true
            currentCheckpoint.completedPrePaywallFlow = true

            capture(
                event: "paywall_viewed",
                distinctId: distinctId,
                properties: checkpointProperties(
                    checkpoint: currentCheckpoint,
                    previousScreen: previousScreen,
                    trigger: trigger,
                    timestamp: now
                )
            )
        }

        saveCheckpoint(currentCheckpoint)

        capture(
            event: "onboarding_checkpoint",
            distinctId: distinctId,
            properties: checkpointProperties(
                checkpoint: currentCheckpoint,
                previousScreen: previousScreen,
                trigger: trigger,
                timestamp: now
            )
        )
    }

    func trackQuizAnswered(
        distinctId: String,
        questionIndex: Int,
        answerIndex: Int,
        answersCount: Int
    ) {
        capture(
            event: "quiz_answered",
            distinctId: distinctId,
            properties: [
                "question_index": questionIndex,
                "question_number": questionIndex + 1,
                "answer_index": answerIndex,
                "answers_count": answersCount
            ]
        )
    }

    private func resolveExpiredCheckpointIfNeeded(for distinctId: String) {
        guard let checkpoint = loadCheckpoint() else { return }
        guard checkpoint.distinctId == distinctId else {
            saveCheckpoint(nil)
            return
        }

        guard !checkpoint.completedPrePaywallFlow else { return }
        guard Date().timeIntervalSince(checkpoint.updatedAt) >= sessionTimeout else { return }

        capture(
            event: "onboarding_abandoned",
            distinctId: distinctId,
            properties: checkpointProperties(
                checkpoint: checkpoint,
                previousScreen: nil,
                trigger: "timeout",
                timestamp: checkpoint.updatedAt
            ).merging([
                "timeout_seconds": Int(sessionTimeout)
            ]) { _, new in new }
        )

        saveCheckpoint(nil)
    }

    private func checkpointProperties(
        checkpoint: OnboardingAnalyticsCheckpoint,
        previousScreen: String?,
        trigger: String,
        timestamp: Date
    ) -> [String: Any] {
        var properties: [String: Any] = [
            "session_id": checkpoint.sessionId,
            "screen": checkpoint.lastScreen,
            "answers_count": checkpoint.answersCount,
            "reached_paywall": checkpoint.reachedPaywall,
            "completed_pre_paywall_flow": checkpoint.completedPrePaywallFlow,
            "started_at": isoFormatter.string(from: checkpoint.startedAt),
            "updated_at": isoFormatter.string(from: checkpoint.updatedAt),
            "time_since_start_seconds": Int(timestamp.timeIntervalSince(checkpoint.startedAt)),
            "trigger": trigger
        ]

        if let previousScreen {
            properties["previous_screen"] = previousScreen
        }

        if let questionIndex = checkpoint.lastQuestionIndex {
            properties["question_index"] = questionIndex
            properties["question_number"] = questionIndex + 1
        }

        return properties
    }

    private func loadCheckpoint() -> OnboardingAnalyticsCheckpoint? {
        guard let data = UserDefaults.standard.data(forKey: checkpointStorageKey) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(OnboardingAnalyticsCheckpoint.self, from: data)
    }

    private func saveCheckpoint(_ checkpoint: OnboardingAnalyticsCheckpoint?) {
        guard let checkpoint else {
            UserDefaults.standard.removeObject(forKey: checkpointStorageKey)
            return
        }

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601

        if let data = try? encoder.encode(checkpoint) {
            UserDefaults.standard.set(data, forKey: checkpointStorageKey)
        }
    }

    private func capture(
        event: String,
        distinctId: String,
        properties: [String: Any],
        timestamp: Date = Date()
    ) {
        let url = ingestionHost().appendingPathComponent("i/v0/e/")

        var mergedProperties = properties
        mergedProperties["app_platform"] = "ios"
        mergedProperties["app_name"] = "Antalented"

        let payload: [String: Any] = [
            "api_key": projectToken,
            "event": event,
            "distinct_id": distinctId,
            "properties": mergedProperties,
            "timestamp": isoFormatter.string(from: timestamp)
        ]

        guard JSONSerialization.isValidJSONObject(payload),
              let body = try? JSONSerialization.data(withJSONObject: payload) else {
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = body

        let task = session.dataTask(with: request)
        task.resume()
    }

    private func ingestionHost() -> URL {
        if let configured = Bundle.main.object(forInfoDictionaryKey: "POSTHOG_HOST") as? String {
            let trimmed = configured.trimmingCharacters(in: .whitespacesAndNewlines)
            if let url = URL(string: trimmed), !trimmed.isEmpty {
                return url
            }
        }

        return URL(string: "https://us.i.posthog.com")!
    }
}
