import Foundation

final class PremiumExperienceService {
    static let shared = PremiumExperienceService()

    private init() {}

    func bootstrap(userId: String, profile: PsychologyProfileModel, streak: Int, missionComplete: Bool) async -> PremiumBootstrapResponse {
        if OpenRouterService.shared.isConfigured,
           let response = try? await OpenRouterService.shared.generatePremiumBootstrap(userId: userId, profile: profile, streak: streak, missionComplete: missionComplete) {
            return response
        }

        return PremiumBootstrapResponse(
            homeBrief: LocalAdvisorFallback.homeBrief(for: profile),
            missions: LocalAdvisorFallback.missions(for: profile),
            quote: LocalAdvisorFallback.quote(for: profile),
            dossier: LocalAdvisorFallback.dossier(for: profile)
        )
    }

    func refreshMissionDeck(userId: String, profile: PsychologyProfileModel, streak: Int, missionComplete: Bool) async -> [MissionCardModel] {
        if OpenRouterService.shared.isConfigured,
           let response = try? await OpenRouterService.shared.generateMissions(userId: userId, profile: profile, streak: streak, missionComplete: missionComplete) {
            return response
        }
        return LocalAdvisorFallback.missions(for: profile)
    }

    func refreshQuote(userId: String, profile: PsychologyProfileModel, streak: Int, missionComplete: Bool) async -> DailyQuoteModel {
        if OpenRouterService.shared.isConfigured,
           let response = try? await OpenRouterService.shared.generateQuote(userId: userId, profile: profile, streak: streak, missionComplete: missionComplete) {
            return response
        }
        return LocalAdvisorFallback.quote(for: profile)
    }

    func refreshDossier(userId: String, profile: PsychologyProfileModel, streak: Int, missionComplete: Bool) async -> DossierInsightBundle {
        if OpenRouterService.shared.isConfigured,
           let response = try? await OpenRouterService.shared.generateDossier(userId: userId, profile: profile, streak: streak, missionComplete: missionComplete) {
            return response
        }
        return LocalAdvisorFallback.dossier(for: profile)
    }
}
