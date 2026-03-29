import Foundation

struct PsychologyProfileModel: Codable, Hashable {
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
    let coldReading: String
}

struct QuickActionModel: Codable, Hashable, Identifiable {
    let id: String
    let title: String
    let prompt: String

    init(id: String = UUID().uuidString, title: String, prompt: String) {
        self.id = id
        self.title = title
        self.prompt = prompt
    }
}

struct HomeBriefModel: Codable, Hashable {
    let headline: String
    let subheadline: String
    let body: String
    let status: String
    let quickActions: [QuickActionModel]
}

struct MissionCardModel: Codable, Hashable, Identifiable {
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

    init(id: String = UUID().uuidString, title: String, whyItMatters: String, instruction: String, ritualOpening: String, successMarker: String, durationMinutes: Int, difficulty: String, category: String, isCompleted: Bool = false) {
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

struct DailyQuoteModel: Codable, Hashable {
    let quote: String
    let attribution: String
    let reflectionPrompt: String
    let mantra: String
}

struct DossierInsightSection: Codable, Hashable, Identifiable {
    let id: String
    let title: String
    let body: String

    init(id: String = UUID().uuidString, title: String, body: String) {
        self.id = id
        self.title = title
        self.body = body
    }
}

struct DossierInsightBundle: Codable, Hashable {
    let opening: String
    let sections: [DossierInsightSection]
}

struct PremiumBootstrapResponse: Codable, Hashable {
    let homeBrief: HomeBriefModel
    let missions: [MissionCardModel]
    let quote: DailyQuoteModel
    let dossier: DossierInsightBundle
}

enum ChatMessageRole: String, Codable, Hashable {
    case system
    case user
    case assistant
}

struct ChatMessageModel: Codable, Hashable, Identifiable {
    let id: String
    let role: ChatMessageRole
    let text: String
    let contextText: String
    var isStreaming: Bool

    init(id: String = UUID().uuidString, role: ChatMessageRole, text: String, contextText: String? = nil, isStreaming: Bool = false) {
        self.id = id
        self.role = role
        self.text = text
        self.contextText = contextText ?? text
        self.isStreaming = isStreaming
    }
}

enum AdvisorActionStyle: String, Codable, Hashable {
    case ember
    case frost
    case gold
    case steel
}

enum AdvisorActionDispatch: String, Codable, Hashable {
    case sendMessage = "send_message"
    case prefillComposer = "prefill_composer"
    case copyText = "copy_text"
}

struct AdvisorFeedAction: Codable, Hashable, Identifiable {
    let id: String
    let label: String
    let prompt: String
    let style: AdvisorActionStyle
    let dispatch: AdvisorActionDispatch
    let icon: String

    init(id: String = UUID().uuidString, label: String, prompt: String, style: AdvisorActionStyle, dispatch: AdvisorActionDispatch, icon: String = "") {
        self.id = id
        self.label = label
        self.prompt = prompt
        self.style = style
        self.dispatch = dispatch
        self.icon = icon
    }
}

struct AdvisorFeedChoice: Codable, Hashable, Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let prompt: String
    let style: AdvisorActionStyle
    let icon: String
    let autoSend: Bool

    init(id: String = UUID().uuidString, title: String, subtitle: String, prompt: String, style: AdvisorActionStyle, icon: String = "", autoSend: Bool = false) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.prompt = prompt
        self.style = style
        self.icon = icon
        self.autoSend = autoSend
    }
}

enum AdvisorFeedBlockType: String, Codable, Hashable {
    case userMessage = "user_message"
    case assistantMessage = "assistant_message"
    case directiveCard = "directive_card"
    case signalCard = "signal_card"
    case memoryFlash = "memory_flash"
    case microRitual = "micro_ritual"
    case replyChips = "reply_chips"
    case decisionFork = "decision_fork"
    case draftReply = "draft_reply"
}

struct AdvisorFeedBlock: Codable, Hashable, Identifiable {
    let id: String
    let type: AdvisorFeedBlockType
    let eyebrow: String
    let title: String
    let body: String
    let accentHex: String
    let footnote: String
    let bullets: [String]
    let actions: [AdvisorFeedAction]
    let choices: [AdvisorFeedChoice]

    init(id: String = UUID().uuidString, type: AdvisorFeedBlockType, eyebrow: String = "", title: String = "", body: String = "", accentHex: String = "666666", footnote: String = "", bullets: [String] = [], actions: [AdvisorFeedAction] = [], choices: [AdvisorFeedChoice] = []) {
        self.id = id
        self.type = type
        self.eyebrow = eyebrow
        self.title = title
        self.body = body
        self.accentHex = accentHex
        self.footnote = footnote
        self.bullets = bullets
        self.actions = actions
        self.choices = choices
    }

    static func userMessage(_ text: String) -> AdvisorFeedBlock {
        AdvisorFeedBlock(type: .userMessage, body: text, accentHex: "4A90D9")
    }

    func replacingIDIfNeeded() -> AdvisorFeedBlock {
        AdvisorFeedBlock(id: UUID().uuidString, type: type, eyebrow: eyebrow, title: title, body: body, accentHex: accentHex, footnote: footnote, bullets: bullets, actions: actions, choices: choices)
    }
}

struct AdvisorTurnEnvelope: Codable, Hashable {
    let transcript: String
    let sessionBadge: String
    let statusLine: String
    let composerPlaceholder: String
    let blocks: [AdvisorFeedBlock]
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
    let advisorFeed: [AdvisorFeedBlock]?
    let advisorSessionBadge: String?
    let advisorStatusLine: String?
    let advisorComposerPlaceholder: String?
    let lastAdvisorInteractionAt: Date?
}
