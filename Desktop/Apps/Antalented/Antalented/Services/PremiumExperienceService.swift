import Foundation

final class PremiumExperienceService {
    static let shared = PremiumExperienceService()

    private init() {}

    private func loadPremiumValue<T>(
        backend: @escaping () async throws -> T,
        openRouter: @escaping () async throws -> T,
        fallback: () -> T
    ) async -> T {
        if OpenRouterService.shared.isConfigured {
            do {
                return try await openRouter()
            } catch {
                // Fall through to backend or local fallback.
            }
        }

        if await PremiumBackendService.shared.isConfigured() {
            do {
                return try await backend()
            } catch {
                // Fall through to the deterministic local fallback.
            }
        }

        return fallback()
    }

    func bootstrap(
        userId: String,
        profile: PsychologyProfileModel,
        streak: Int,
        missionComplete: Bool
    ) async -> PremiumBootstrapResponse {
        await loadPremiumValue(
            backend: {
                try await PremiumBackendService.shared.bootstrap(
                    userId: userId,
                    profile: profile,
                    streak: streak,
                    missionComplete: missionComplete
                )
            },
            openRouter: {
                try await OpenRouterService.shared.generatePremiumBootstrap(
                    userId: userId,
                    profile: profile,
                    streak: streak,
                    missionComplete: missionComplete
                )
            },
            fallback: {
                PremiumBootstrapResponse(
                    homeBrief: LocalAdvisorFallback.homeBrief(for: profile),
                    missions: LocalAdvisorFallback.missions(for: profile),
                    quote: LocalAdvisorFallback.quote(for: profile),
                    dossier: LocalAdvisorFallback.dossier(for: profile)
                )
            }
        )
    }

    func refreshMissionDeck(
        userId: String,
        profile: PsychologyProfileModel,
        streak: Int,
        missionComplete: Bool
    ) async -> [MissionCardModel] {
        await loadPremiumValue(
            backend: {
                try await PremiumBackendService.shared.refreshMissions(
                    userId: userId,
                    profile: profile,
                    streak: streak,
                    missionComplete: missionComplete
                )
            },
            openRouter: {
                try await OpenRouterService.shared.generateMissions(
                    userId: userId,
                    profile: profile,
                    streak: streak,
                    missionComplete: missionComplete
                )
            },
            fallback: {
                LocalAdvisorFallback.missions(for: profile)
            }
        )
    }

    func refreshQuote(
        userId: String,
        profile: PsychologyProfileModel,
        streak: Int,
        missionComplete: Bool
    ) async -> DailyQuoteModel {
        await loadPremiumValue(
            backend: {
                try await PremiumBackendService.shared.refreshQuote(
                    userId: userId,
                    profile: profile,
                    streak: streak,
                    missionComplete: missionComplete
                )
            },
            openRouter: {
                try await OpenRouterService.shared.generateQuote(
                    userId: userId,
                    profile: profile,
                    streak: streak,
                    missionComplete: missionComplete
                )
            },
            fallback: {
                LocalAdvisorFallback.quote(for: profile)
            }
        )
    }

    func refreshDossier(
        userId: String,
        profile: PsychologyProfileModel,
        streak: Int,
        missionComplete: Bool
    ) async -> DossierInsightBundle {
        await loadPremiumValue(
            backend: {
                try await PremiumBackendService.shared.refreshDossier(
                    userId: userId,
                    profile: profile,
                    streak: streak,
                    missionComplete: missionComplete
                )
            },
            openRouter: {
                try await OpenRouterService.shared.generateDossier(
                    userId: userId,
                    profile: profile,
                    streak: streak,
                    missionComplete: missionComplete
                )
            },
            fallback: {
                LocalAdvisorFallback.dossier(for: profile)
            }
        )
    }

    func streamChat(
        userId: String,
        profile: PsychologyProfileModel,
        streak: Int,
        missionComplete: Bool,
        history: [ChatMessageModel],
        onDelta: @escaping @Sendable (String) -> Void
    ) async throws {
        var lastError: Error?

        if OpenRouterService.shared.isConfigured {
            do {
                try await OpenRouterService.shared.streamPremiumChat(
                    userId: userId,
                    profile: profile,
                    streak: streak,
                    missionComplete: missionComplete,
                    history: history,
                    onDelta: onDelta
                )
                return
            } catch {
                lastError = error
            }
        }

        if await PremiumBackendService.shared.isConfigured() {
            do {
                try await PremiumBackendService.shared.streamChat(
                    userId: userId,
                    profile: profile,
                    streak: streak,
                    missionComplete: missionComplete,
                    history: history,
                    onDelta: onDelta
                )
                return
            } catch {
                lastError = error
            }
        }

        throw lastError ?? OpenRouterError.notConfigured
    }
}
