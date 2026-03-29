import Foundation

enum AdvisorRole: String, Codable, Hashable {
    case assistant
    case user
    case system
}

struct ChatMessageModel: Identifiable, Codable, Hashable {
    let id: String
    let role: AdvisorRole
    var text: String
    var contextText: String?
    let createdAt: Date
    var isStreaming: Bool

    init(
        id: String = UUID().uuidString,
        role: AdvisorRole,
        text: String,
        contextText: String? = nil,
        createdAt: Date = Date(),
        isStreaming: Bool = false
    ) {
        self.id = id
        self.role = role
        self.text = text
        self.contextText = contextText
        self.createdAt = createdAt
        self.isStreaming = isStreaming
    }
}

struct QuickActionModel: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let prompt: String

    init(id: String = UUID().uuidString, title: String, prompt: String) {
        self.id = id
        self.title = title
        self.prompt = prompt
    }
}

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
    let coldReading: [String]
}

struct HomeBriefModel: Codable, Hashable {
    let headline: String
    let subheadline: String
    let body: String
    let status: String
    let quickActions: [QuickActionModel]
}

struct MissionCardModel: Identifiable, Codable, Hashable {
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

struct DailyQuoteModel: Codable, Hashable {
    let quote: String
    let attribution: String
    let reflectionPrompt: String
    let mantra: String
}

struct DossierInsightSection: Identifiable, Codable, Hashable {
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

enum AdvisorFeedBlockType: String, Codable, CaseIterable, Hashable {
    case userMessage = "user_message"
    case assistantMessage = "assistant_message"
    case signalCard = "signal_card"
    case directiveCard = "directive_card"
    case draftReply = "draft_reply"
    case decisionFork = "decision_fork"
    case memoryFlash = "memory_flash"
    case microRitual = "micro_ritual"
    case replyChips = "reply_chips"
}

enum AdvisorFeedToneStyle: String, Codable, CaseIterable, Hashable {
    case ember
    case frost
    case gold
    case steel
}

enum AdvisorFeedDispatch: String, Codable, CaseIterable, Hashable {
    case sendMessage = "send_message"
    case prefillComposer = "prefill_composer"
    case copyText = "copy_text"
}

struct AdvisorFeedMetric: Identifiable, Codable, Hashable {
    let id: String
    let label: String
    let value: String
    let accentHex: String

    init(
        id: String = UUID().uuidString,
        label: String,
        value: String,
        accentHex: String = ""
    ) {
        self.id = id
        self.label = label
        self.value = value
        self.accentHex = accentHex
    }
}

struct AdvisorFeedAction: Identifiable, Codable, Hashable {
    let id: String
    let label: String
    let prompt: String
    let style: AdvisorFeedToneStyle
    let dispatch: AdvisorFeedDispatch
    let icon: String

    init(
        id: String = UUID().uuidString,
        label: String,
        prompt: String,
        style: AdvisorFeedToneStyle = .steel,
        dispatch: AdvisorFeedDispatch = .sendMessage,
        icon: String = ""
    ) {
        self.id = id
        self.label = label
        self.prompt = prompt
        self.style = style
        self.dispatch = dispatch
        self.icon = icon
    }
}

struct AdvisorFeedChoice: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let prompt: String
    let style: AdvisorFeedToneStyle
    let icon: String
    let autoSend: Bool

    init(
        id: String = UUID().uuidString,
        title: String,
        subtitle: String = "",
        prompt: String,
        style: AdvisorFeedToneStyle = .steel,
        icon: String = "",
        autoSend: Bool = true
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.prompt = prompt
        self.style = style
        self.icon = icon
        self.autoSend = autoSend
    }
}

struct AdvisorFeedBlock: Identifiable, Codable, Hashable {
    let id: String
    let type: AdvisorFeedBlockType
    let eyebrow: String
    let title: String
    let body: String
    let accentHex: String
    let metrics: [AdvisorFeedMetric]
    let bullets: [String]
    let actions: [AdvisorFeedAction]
    let choices: [AdvisorFeedChoice]
    let footnote: String

    init(
        id: String = UUID().uuidString,
        type: AdvisorFeedBlockType,
        eyebrow: String = "",
        title: String = "",
        body: String = "",
        accentHex: String = "",
        metrics: [AdvisorFeedMetric] = [],
        bullets: [String] = [],
        actions: [AdvisorFeedAction] = [],
        choices: [AdvisorFeedChoice] = [],
        footnote: String = ""
    ) {
        self.id = id
        self.type = type
        self.eyebrow = eyebrow
        self.title = title
        self.body = body
        self.accentHex = accentHex
        self.metrics = metrics
        self.bullets = bullets
        self.actions = actions
        self.choices = choices
        self.footnote = footnote
    }

    static func userMessage(_ text: String) -> AdvisorFeedBlock {
        AdvisorFeedBlock(
            type: .userMessage,
            body: text,
            accentHex: "FF4500"
        )
    }

    func replacingIDIfNeeded() -> AdvisorFeedBlock {
        guard !id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return AdvisorFeedBlock(
                id: UUID().uuidString,
                type: type,
                eyebrow: eyebrow,
                title: title,
                body: body,
                accentHex: accentHex,
                metrics: metrics,
                bullets: bullets,
                actions: actions,
                choices: choices,
                footnote: footnote
            )
        }
        return self
    }
}

struct AdvisorTurnEnvelope: Codable, Hashable {
    let transcript: String
    let sessionBadge: String
    let statusLine: String
    let composerPlaceholder: String
    let blocks: [AdvisorFeedBlock]

    init(
        transcript: String,
        sessionBadge: String,
        statusLine: String,
        composerPlaceholder: String,
        blocks: [AdvisorFeedBlock]
    ) {
        self.transcript = transcript
        self.sessionBadge = sessionBadge
        self.statusLine = statusLine
        self.composerPlaceholder = composerPlaceholder
        self.blocks = blocks
    }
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

extension PsychologyProfileModel {
    var metricCards: [(label: String, value: Int)] {
        [
            ("Intensity", threatLevel),
            ("Strategic Clarity", machiavellianIndex),
            ("Resilience", resilienceIndex),
            ("Pattern Insight", cognitionIndex)
        ]
    }
}
