import Foundation

enum AdvisorRole: String, Codable {
    case user
    case assistant
}

struct ChatMessageModel: Identifiable, Codable, Equatable {
    let id: String
    let role: AdvisorRole
    var text: String
    let createdAt: Date
    var isStreaming: Bool

    init(
        id: String = UUID().uuidString,
        role: AdvisorRole,
        text: String,
        createdAt: Date = Date(),
        isStreaming: Bool = false
    ) {
        self.id = id
        self.role = role
        self.text = text
        self.createdAt = createdAt
        self.isStreaming = isStreaming
    }
}

struct QuickActionModel: Identifiable, Codable, Equatable, Hashable {
    let id: String
    let title: String
    let prompt: String

    init(id: String = UUID().uuidString, title: String, prompt: String) {
        self.id = id
        self.title = title
        self.prompt = prompt
    }
}

struct PsychologyProfileModel: Codable, Equatable {
    let archetypeId: String
    let archetypeName: String
    let archetypeSubtitle: String
    let threatLevel: Int
    let machiavellianIndex: Int
    let resilienceIndex: Int
    let cognitionIndex: Int
    let shadowIndex: Int
    let dominantVector: String
    let pressurePoint: String
    let integrationDirective: String
    let narrativeSummary: String
    let coldReading: [String]
}

struct HomeBriefModel: Codable, Equatable {
    let headline: String
    let subheadline: String
    let body: String
    let status: String
    let quickActions: [QuickActionModel]
}

struct MissionCardModel: Identifiable, Codable, Equatable {
    let id: String
    let title: String
    let whyItMatters: String
    let instruction: String
    let ritualOpening: String
    let successMarker: String
    let durationMinutes: Int
    let difficulty: String
    let category: String
    var isCompleted: Bool

    init(
        id: String = UUID().uuidString,
        title: String,
        whyItMatters: String,
        instruction: String,
        ritualOpening: String,
        successMarker: String,
        durationMinutes: Int,
        difficulty: String,
        category: String,
        isCompleted: Bool = false
    ) {
        self.id = id
        self.title = title
        self.whyItMatters = whyItMatters
        self.instruction = instruction
        self.ritualOpening = ritualOpening
        self.successMarker = successMarker
        self.durationMinutes = durationMinutes
        self.difficulty = difficulty
        self.category = category
        self.isCompleted = isCompleted
    }
}

struct DailyQuoteModel: Codable, Equatable {
    let quote: String
    let attribution: String
    let reflectionPrompt: String
    let mantra: String
}

struct DossierInsightSection: Identifiable, Codable, Equatable {
    let id: String
    let title: String
    let body: String

    init(id: String = UUID().uuidString, title: String, body: String) {
        self.id = id
        self.title = title
        self.body = body
    }
}

struct DossierInsightBundle: Codable, Equatable {
    let opening: String
    let sections: [DossierInsightSection]
}

struct PremiumBootstrapResponse: Codable, Equatable {
    let homeBrief: HomeBriefModel
    let missions: [MissionCardModel]
    let quote: DailyQuoteModel
    let dossier: DossierInsightBundle
}

struct PremiumPersistedState: Codable {
    let quizAnswers: [Int]
    let calculatedArchetype: ArchetypeModel?
    let threatLevel: Int
    let isPremium: Bool
    let dailyMissionComplete: Bool
    let currentStreak: Int
    let lastOpenDate: Date?
    let psychologyProfile: PsychologyProfileModel?
    let homeBrief: HomeBriefModel?
    let missionDeck: [MissionCardModel]
    let dailyQuote: DailyQuoteModel?
    let dossierInsights: DossierInsightBundle?
    let chatMessages: [ChatMessageModel]
    let lastPremiumRefresh: Date?
    let answerResidues: [AnswerResidue]?
}

extension PsychologyProfileModel {
    var metricCards: [(label: String, value: Int)] {
        [
            ("Machiavellian", machiavellianIndex),
            ("Resilience", resilienceIndex),
            ("Cognition", cognitionIndex),
            ("Shadow", shadowIndex)
        ]
    }
}
