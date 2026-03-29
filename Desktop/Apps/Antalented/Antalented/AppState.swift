import SwiftUI
import Combine
#if canImport(UIKit)
import UIKit
#endif

enum AppScreen {
    case launch
    case onboarding
    case quiz
    case selfieCapture
    case analysis
    case imageReveal
    case paywall
    case resultReveal
    case home
    case aiChat
    case tasks
    case quotes
    case dashboard
}

@MainActor
final class AppState: ObservableObject {
    let subscriptionStore: SubscriptionStore

    @Published var currentScreen: AppScreen = .launch
    @Published var quizAnswers: [Int] = []
    @Published var calculatedArchetype: ArchetypeModel?
    @Published var threatLevel: Int = 0
    @Published var isPremium: Bool = false
    @Published var dailyMissionComplete: Bool = false
    @Published var currentStreak: Int = 0
    @Published var lastOpenDate: Date?

    // Selfie / Analysis Data
    @Published var userSelfie: UIImage?
    @Published var generatedArchetypeImage: UIImage?
    @Published var facePointCloud: FacePointCloudModel?
    @Published var isGeneratingArchetypeImage: Bool = false
    @Published var answerResidues: [AnswerResidue] = []

    // Quiz Progress
    @Published var currentQuestionIndex: Int = 0

    // Premium Experience
    @Published var psychologyProfile: PsychologyProfileModel?
    @Published var homeBrief: HomeBriefModel?
    @Published var missionDeck: [MissionCardModel] = []
    @Published var dailyQuote: DailyQuoteModel?
    @Published var dossierInsights: DossierInsightBundle?
    @Published var chatMessages: [ChatMessageModel] = []
    @Published var advisorFeed: [AdvisorFeedBlock] = []
    @Published var advisorSessionBadge: String = "AI ADVISOR"
    @Published var advisorStatusLine: String = "Ready"
    @Published var advisorComposerPlaceholder: String = "What do you want help with?"
    @Published var advisorComposerPrefill: String = ""
    @Published var isGeneratingPremiumContent: Bool = false
    @Published var isSendingChat: Bool = false
    @Published var isAdvisorTyping: Bool = false
    @Published var premiumErrorMessage: String?
    @Published var lastPremiumRefresh: Date?
    @Published var lastAdvisorInteractionAt: Date?

    private let persistenceKey = "antalented.premium.persisted"
    private let stableUserIDKey = "antalented.install.id"
    private let onboardingCheckpointKey = "antalented.analytics.onboarding.checkpoint"
    private let debugSkipPaywallKey = "antalented.debug.skip_paywall"
    private let defaultAdvisorComposerPlaceholder = "What do you want help with?"
    private let advisorChatTurnLimit = 20
    private let advisorChatExpirationInterval: TimeInterval = 60 * 60 * 12
    private let onboardingSessionTimeout: TimeInterval = 60 * 30
    private var pendingChatPrompt: String?
    private var onboardingCheckpoint: OnboardingAnalyticsCheckpoint?
    private var cancellables: Set<AnyCancellable> = []

    #if DEBUG
    /// Set to `true` to skip the paywall and go directly to results during development.
    /// This flag only works in DEBUG builds and is automatically disabled in Release builds.
    @Published var skipPaywallForDevelopment: Bool = false
    #endif

    var stableUserID: String {
        if let existing = UserDefaults.standard.string(forKey: stableUserIDKey), !existing.isEmpty {
            return existing
        }

        let created = UUID().uuidString
        UserDefaults.standard.set(created, forKey: stableUserIDKey)
        return created
    }

    var decisionProfile: DecisionSignalProfile {
        DecisionSignalProfile.from(answers: quizAnswers, residues: answerResidues)
    }

    var advisorUserTurnCount: Int {
        chatMessages.reduce(into: 0) { count, message in
            if message.role == .user {
                count += 1
            }
        }
    }

    var advisorChatLimitReached: Bool {
        advisorUserTurnCount >= advisorChatTurnLimit
    }

    var advisorChatExpired: Bool {
        guard !chatMessages.isEmpty, let lastAdvisorInteractionAt else { return false }
        return Date().timeIntervalSince(lastAdvisorInteractionAt) >= advisorChatExpirationInterval
    }

    var advisorChatUnavailable: Bool {
        advisorChatLimitReached || advisorChatExpired
    }

    var advisorChatRestrictionMessage: String? {
        if advisorChatExpired {
            return "This chat expired after inactivity. Start a new chat to keep the thread coherent."
        }

        if advisorChatLimitReached {
            return "This chat reached its limit. Start a new chat to keep the answers coherent."
        }

        return nil
    }

    var advisorChatUsageLabel: String {
        if advisorChatExpired {
            return "\(advisorUserTurnCount)/\(advisorChatTurnLimit) prompts - expired"
        }

        return "\(advisorUserTurnCount)/\(advisorChatTurnLimit) prompts"
    }

    init() {
        subscriptionStore = SubscriptionStore()
        bindSubscriptionStore()
        bindLifecycleObservers()

        loadPersistedState()
        loadOnboardingCheckpoint()
        expireStaleOnboardingSessionIfNeeded(trigger: "app_launch")
        #if DEBUG
        skipPaywallForDevelopment = UserDefaults.standard.bool(forKey: debugSkipPaywallKey)
        #endif

        if psychologyProfile == nil, let archetype = calculatedArchetype {
            psychologyProfile = PsychologyProfileComposer.compose(
                archetype: archetype,
                answers: quizAnswers,
                threatLevel: threatLevel == 0 ? archetype.threatLevel : threatLevel
            )
        }

        if let lastRefresh = lastPremiumRefresh,
           !Calendar.current.isDateInToday(lastRefresh) {
            missionDeck = missionDeck.map { mission in
                var copy = mission
                copy.isCompleted = false
                return copy
            }
            dailyMissionComplete = false
        }

        currentQuestionIndex = min(
            quizAnswers.count,
            max(0, DataStore.shared.questions.count - 1)
        )

        refreshStreak()

        #if DEBUG
        if skipPaywallForDevelopment {
            currentScreen = .home
            isPremium = true
            calculatedArchetype = DataStore.shared.archetypes.first
            threatLevel = calculatedArchetype?.threatLevel ?? 85

            if let archetype = calculatedArchetype {
                psychologyProfile = PsychologyProfileComposer.compose(
                    archetype: archetype,
                    answers: quizAnswers,
                    threatLevel: threatLevel
                )
            }
        }
        #endif

        rebuildAdvisorFeedFromTranscriptIfNeeded()
        seedChatIfNeeded()
        persistState()
    }

    func advanceFromLaunch() {
        let nextScreen: AppScreen

        if isPremium || subscriptionStore.hasPremiumAccess,
           psychologyProfile != nil || calculatedArchetype != nil {
            nextScreen = .home
        } else if calculatedArchetype != nil {
            nextScreen = .paywall
        } else if !quizAnswers.isEmpty {
            nextScreen = quizAnswers.count >= DataStore.shared.questions.count ? .selfieCapture : .quiz
        } else {
            nextScreen = .onboarding
        }

        withAnimation {
            currentScreen = nextScreen
        }
        trackOnboardingScreen(nextScreen, trigger: "advance_from_launch")
    }

    func completeOnboarding() {
        quizAnswers = []
        currentQuestionIndex = 0
        answerResidues = []
        userSelfie = nil
        generatedArchetypeImage = nil
        facePointCloud = nil
        isGeneratingArchetypeImage = false
        advisorFeed = []
        advisorComposerPrefill = ""
        advisorSessionBadge = "AI ADVISOR"
        advisorStatusLine = "Ready"
        advisorComposerPlaceholder = defaultAdvisorComposerPlaceholder
        isAdvisorTyping = false

        withAnimation {
            currentScreen = .quiz
        }
        trackOnboardingScreen(.quiz, trigger: "complete_onboarding")
    }

    func residueForCurrentQuestion(optionIndex: Int) -> AnswerResidue? {
        guard currentQuestionIndex < DataStore.shared.questions.count else { return nil }
        return ChoiceMetaFactory.residue(
            for: DataStore.shared.questions[currentQuestionIndex],
            optionIndex: optionIndex
        )
    }

    func registerResidue(_ residue: AnswerResidue) {
        answerResidues.append(residue)
        persistState()
    }

    func rewindQuestion() {
        guard currentQuestionIndex > 0 else { return }

        if !quizAnswers.isEmpty {
            quizAnswers.removeLast()
        }

        if !answerResidues.isEmpty {
            answerResidues.removeLast()
        }

        currentQuestionIndex = max(0, currentQuestionIndex - 1)
        trackOnboardingScreen(.quiz, trigger: "rewind_question")
        persistState()
    }

    func answerQuestion(optionIndex: Int) {
        let answeredQuestionIndex = currentQuestionIndex
        quizAnswers.append(optionIndex)
        if currentQuestionIndex < 14 {
            withAnimation {
                currentQuestionIndex += 1
            }
            trackQuizAnswer(questionIndex: answeredQuestionIndex, optionIndex: optionIndex)
            trackOnboardingScreen(.quiz, trigger: "quiz_advanced")
        } else {
            withAnimation {
                currentScreen = .selfieCapture
            }
            trackQuizAnswer(questionIndex: answeredQuestionIndex, optionIndex: optionIndex)
            trackOnboardingScreen(.selfieCapture, trigger: "quiz_completed")
        }
        persistState()
    }

    func completeSelfieCapture() {
        calculateResults()
        withAnimation {
            currentScreen = .analysis
        }
        trackOnboardingScreen(.analysis, trigger: "selfie_completed")
    }

    func calculateResults() {
        resetPremiumExperience()

        let archetype = DataStore.shared.determineArchetype(answers: quizAnswers)
        calculatedArchetype = archetype
        threatLevel = archetype.threatLevel
        psychologyProfile = PsychologyProfileComposer.compose(
            archetype: archetype,
            answers: quizAnswers,
            threatLevel: threatLevel
        )
        seedChatIfNeeded(reset: true)
        persistState()
    }

    func completeAnalysis() {
        #if DEBUG
        if skipPaywallForDevelopment {
            activatePremiumExperience(showReveal: true, forceRefresh: true)
            return
        }
        #endif

        if isPremium || subscriptionStore.hasPremiumAccess {
            activatePremiumExperience(showReveal: true, forceRefresh: !hasPremiumBundle)
            return
        }

        withAnimation {
            currentScreen = .paywall
        }
        trackOnboardingScreen(.paywall, trigger: "analysis_completed")
    }

    func completeImageReveal() {
        #if DEBUG
        if skipPaywallForDevelopment {
            activatePremiumExperience(showReveal: true, forceRefresh: true)
            return
        }
        #endif

        if isPremium || subscriptionStore.hasPremiumAccess {
            activatePremiumExperience(showReveal: true, forceRefresh: !hasPremiumBundle)
            return
        }

        withAnimation {
            currentScreen = .paywall
        }
        trackOnboardingScreen(.paywall, trigger: "image_reveal_completed")
    }

    func completePurchase() {
        #if DEBUG
        if skipPaywallForDevelopment {
            activatePremiumExperience(showReveal: true, forceRefresh: true)
            return
        }
        #endif

        guard subscriptionStore.hasPremiumAccess else {
            return
        }

        activatePremiumExperience(showReveal: true, forceRefresh: !hasPremiumBundle)
    }

    func finishReveal() {
        withAnimation {
            currentScreen = .home
        }

        Task {
            await bootstrapPremiumContentIfNeeded()
        }
    }

    func bootstrapPremiumContentIfNeeded() async {
        guard isPremium, let profile = psychologyProfile else { return }

        let hasFreshBundle = hasPremiumBundle &&
            (lastPremiumRefresh.map { Calendar.current.isDateInToday($0) } ?? false)

        guard !hasFreshBundle else {
            seedChatIfNeeded()
            return
        }

        _ = profile
        await bootstrapPremiumContent(force: false)
    }

    func bootstrapPremiumContent(force: Bool) async {
        guard isPremium, let profile = psychologyProfile else { return }
        if isGeneratingPremiumContent && !force { return }

        isGeneratingPremiumContent = true
        premiumErrorMessage = nil

        let response = await PremiumExperienceService.shared.bootstrap(
            userId: stableUserID,
            profile: profile,
            streak: currentStreak,
            missionComplete: dailyMissionComplete
        )

        homeBrief = response.homeBrief
        missionDeck = mergeCompletionState(existing: missionDeck, fresh: response.missions)
        dailyQuote = response.quote
        dossierInsights = response.dossier
        lastPremiumRefresh = Date()
        dailyMissionComplete = missionDeck.contains(where: { $0.isCompleted })
        seedChatIfNeeded()
        isGeneratingPremiumContent = false
        persistState()
    }

    func refreshMissionDeck() async {
        guard let profile = psychologyProfile else { return }
        let refreshed = await PremiumExperienceService.shared.refreshMissionDeck(
            userId: stableUserID,
            profile: profile,
            streak: currentStreak,
            missionComplete: dailyMissionComplete
        )

        missionDeck = mergeCompletionState(existing: missionDeck, fresh: refreshed)
        dailyMissionComplete = missionDeck.contains(where: { $0.isCompleted })
        lastPremiumRefresh = Date()
        persistState()
    }

    func refreshQuoteCard() async {
        guard let profile = psychologyProfile else { return }
        dailyQuote = await PremiumExperienceService.shared.refreshQuote(
            userId: stableUserID,
            profile: profile,
            streak: currentStreak,
            missionComplete: dailyMissionComplete
        )
        lastPremiumRefresh = Date()
        persistState()
    }

    func refreshDossierCard() async {
        guard let profile = psychologyProfile else { return }
        dossierInsights = await PremiumExperienceService.shared.refreshDossier(
            userId: stableUserID,
            profile: profile,
            streak: currentStreak,
            missionComplete: dailyMissionComplete
        )
        lastPremiumRefresh = Date()
        persistState()
    }

    func seedChatIfNeeded(reset: Bool = false) {
        guard psychologyProfile != nil else { return }

        if reset {
            chatMessages = []
            advisorFeed = []
            lastAdvisorInteractionAt = nil
            advisorSessionBadge = "AI ADVISOR"
            advisorStatusLine = "Ready"
            advisorComposerPlaceholder = defaultAdvisorComposerPlaceholder
            advisorComposerPrefill = ""
            pendingChatPrompt = nil
        }

        removeLegacyAdvisorOpeningIfNeeded()
        rebuildAdvisorFeedFromTranscriptIfNeeded()

        if chatMessages.isEmpty && advisorFeed.isEmpty {
            advisorSessionBadge = "AI ADVISOR"
            advisorStatusLine = "Ready"
            advisorComposerPlaceholder = defaultAdvisorComposerPlaceholder
        } else {
            if advisorSessionBadge.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                advisorSessionBadge = "AI ADVISOR"
            }
            if advisorStatusLine.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                advisorStatusLine = "Ready"
            }
            if advisorComposerPlaceholder.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                advisorComposerPlaceholder = defaultAdvisorComposerPlaceholder
            }
        }
    }

    func queueQuickAction(_ action: QuickActionModel) {
        pendingChatPrompt = action.prompt
        withAnimation {
            currentScreen = .aiChat
        }
    }

    func consumePendingChatPrompt() -> String? {
        defer { pendingChatPrompt = nil }
        return pendingChatPrompt
    }

    func performAdvisorAction(_ action: AdvisorFeedAction) {
        Haptics.shared.play(.light)

        switch action.dispatch {
        case .sendMessage:
            Task {
                await sendChatMessage(action.prompt)
            }
        case .prefillComposer:
            advisorComposerPrefill = action.prompt
        case .copyText:
            #if canImport(UIKit)
            UIPasteboard.general.string = action.prompt
            #endif
            advisorComposerPrefill = action.prompt
        }
    }

    func performAdvisorChoice(_ choice: AdvisorFeedChoice) {
        Haptics.shared.play(.light)

        if choice.autoSend {
            Task {
                await sendChatMessage(choice.prompt)
            }
        } else {
            advisorComposerPrefill = choice.prompt
        }
    }

    func consumeAdvisorComposerPrefill() -> String? {
        let text = advisorComposerPrefill.trimmingCharacters(in: .whitespacesAndNewlines)
        advisorComposerPrefill = ""
        return text.isEmpty ? nil : text
    }

    func startNewAdvisorChat() {
        removeTrailingInteractivePrompts()
        chatMessages = []
        advisorFeed = []
        isSendingChat = false
        isAdvisorTyping = false
        premiumErrorMessage = nil
        lastAdvisorInteractionAt = nil
        advisorSessionBadge = "AI ADVISOR"
        advisorStatusLine = "Ready"
        advisorComposerPlaceholder = defaultAdvisorComposerPlaceholder
        advisorComposerPrefill = ""
        pendingChatPrompt = nil
        seedChatIfNeeded()
        persistState()
    }

    #if DEBUG
    func setSkipPaywallForDevelopment(_ enabled: Bool) {
        skipPaywallForDevelopment = enabled
        UserDefaults.standard.set(enabled, forKey: debugSkipPaywallKey)
    }

    func debugSkipPaywallNow() {
        activatePremiumExperience(showReveal: true, forceRefresh: true)
    }
    #endif

    func sendChatMessage(_ text: String) async {
        guard let profile = psychologyProfile else { return }

        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        if advisorChatExpired {
            premiumErrorMessage = advisorChatRestrictionMessage
            return
        }

        if advisorChatLimitReached {
            premiumErrorMessage = advisorChatRestrictionMessage
            return
        }

        seedChatIfNeeded()
        premiumErrorMessage = nil
        removeTrailingInteractivePrompts()

        let userMessage = ChatMessageModel(role: .user, text: trimmed, contextText: trimmed)
        chatMessages.append(userMessage)
        lastAdvisorInteractionAt = Date()

        withAnimation(.easeOut(duration: 0.18)) {
            advisorFeed.append(.userMessage(trimmed))
        }

        isSendingChat = true
        isAdvisorTyping = true
        persistState()

        let rawEnvelope: AdvisorTurnEnvelope
        do {
            if InteractiveAdvisorService.shared.isConfigured {
                rawEnvelope = try await InteractiveAdvisorService.shared.generateTurn(
                    userId: stableUserID,
                    profile: profile,
                    streak: currentStreak,
                    missionComplete: dailyMissionComplete,
                    history: chatMessages
                )
            } else {
                throw InteractiveAdvisorError.notConfigured
            }
        } catch InteractiveAdvisorError.notConfigured {
            premiumErrorMessage = nil
            rawEnvelope = LocalAdvisorFallback.interactiveReply(to: trimmed, profile: profile)
        } catch {
            premiumErrorMessage = error.localizedDescription
            rawEnvelope = LocalAdvisorFallback.interactiveReply(to: trimmed, profile: profile)
        }

        let envelope = contextualizedAdvisorEnvelope(rawEnvelope, for: trimmed)

        let assistantTranscript = envelope.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        if !assistantTranscript.isEmpty {
            chatMessages.append(
                ChatMessageModel(
                    role: .assistant,
                    text: assistantTranscript,
                    contextText: assistantContextText(from: envelope)
                )
            )
            lastAdvisorInteractionAt = Date()
        }

        await applyAdvisorEnvelope(envelope)

        isSendingChat = false
        isAdvisorTyping = false
        persistState()
    }

    func toggleMissionCompletion(_ mission: MissionCardModel) {
        guard let index = missionDeck.firstIndex(where: { $0.id == mission.id }) else { return }

        let wasComplete = dailyMissionComplete
        missionDeck[index].isCompleted.toggle()
        dailyMissionComplete = missionDeck.contains(where: { $0.isCompleted })

        if !wasComplete && dailyMissionComplete {
            currentStreak += 1
        }

        persistState()
    }

    private var hasPremiumBundle: Bool {
        homeBrief != nil && dailyQuote != nil && dossierInsights != nil && !missionDeck.isEmpty
    }

    private func resetPremiumExperience() {
        psychologyProfile = nil
        homeBrief = nil
        missionDeck = []
        dailyQuote = nil
        dossierInsights = nil
        chatMessages = []
        advisorFeed = []
        advisorSessionBadge = "AI ADVISOR"
        advisorStatusLine = "Ready"
        advisorComposerPlaceholder = defaultAdvisorComposerPlaceholder
        advisorComposerPrefill = ""
        isAdvisorTyping = false
        premiumErrorMessage = nil
        lastPremiumRefresh = nil
        lastAdvisorInteractionAt = nil
        pendingChatPrompt = nil
    }

    private func applyAdvisorEnvelope(_ envelope: AdvisorTurnEnvelope) async {
        if !envelope.sessionBadge.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            advisorSessionBadge = envelope.sessionBadge
        }

        if !envelope.statusLine.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            advisorStatusLine = envelope.statusLine
        }

        if !envelope.composerPlaceholder.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            advisorComposerPlaceholder = envelope.composerPlaceholder
        } else {
            advisorComposerPlaceholder = defaultAdvisorComposerPlaceholder
        }

        for (index, block) in envelope.blocks.enumerated() {
            let delayMS = index == 0 ? 120 : 170
            try? await Task.sleep(nanoseconds: UInt64(delayMS) * 1_000_000)
            withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                advisorFeed.append(block.replacingIDIfNeeded())
            }
            persistState()
        }
    }

    private func removeTrailingInteractivePrompts() {
        while let last = advisorFeed.last,
              last.type == .replyChips || last.type == .decisionFork {
            advisorFeed.removeLast()
        }
    }

    private func contextualizedAdvisorEnvelope(
        _ envelope: AdvisorTurnEnvelope,
        for userText: String
    ) -> AdvisorTurnEnvelope {
        envelope
    }

    private func assistantContextText(from envelope: AdvisorTurnEnvelope) -> String {
        var sections: [String] = []

        let transcript = envelope.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        if !transcript.isEmpty {
            sections.append("Summary: \(transcript)")
        }

        for block in envelope.blocks {
            let title = block.title.trimmingCharacters(in: .whitespacesAndNewlines)
            let body = block.body.trimmingCharacters(in: .whitespacesAndNewlines)
            let bullets = block.bullets
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            let actionLabels = block.actions
                .map { $0.label.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            let choiceLabels = block.choices
                .map { choice in
                    let subtitle = choice.subtitle.trimmingCharacters(in: .whitespacesAndNewlines)
                    if subtitle.isEmpty {
                        return choice.title.trimmingCharacters(in: .whitespacesAndNewlines)
                    }
                    return "\(choice.title.trimmingCharacters(in: .whitespacesAndNewlines)): \(subtitle)"
                }
                .filter { !$0.isEmpty }

            switch block.type {
            case .assistantMessage:
                if !body.isEmpty {
                    sections.append("Answer: \(body)")
                }
            case .draftReply:
                if !body.isEmpty {
                    sections.append("Draft reply:\n\(body)")
                }
            case .decisionFork:
                if !choiceLabels.isEmpty {
                    sections.append("Decision options:\n" + choiceLabels.map { "- \($0)" }.joined(separator: "\n"))
                }
            case .replyChips:
                if !actionLabels.isEmpty {
                    sections.append("Visible follow-ups:\n" + actionLabels.map { "- \($0)" }.joined(separator: "\n"))
                }
            case .directiveCard, .signalCard, .memoryFlash, .microRitual:
                var lines: [String] = []
                if !title.isEmpty {
                    lines.append(title)
                }
                if !body.isEmpty {
                    lines.append(body)
                }
                if !bullets.isEmpty {
                    lines.append(contentsOf: bullets.map { "- \($0)" })
                }
                if !lines.isEmpty {
                    sections.append(lines.joined(separator: "\n"))
                }
            case .userMessage:
                continue
            }
        }

        let combined = sections.joined(separator: "\n\n").trimmingCharacters(in: .whitespacesAndNewlines)
        return combined.isEmpty ? transcript : combined
    }

    private func shouldSkipSuggestedNextSteps(for lower: String) -> Bool {
        let simpleClosers: Set<String> = [
            "thanks",
            "thank you",
            "ok",
            "okay",
            "got it",
            "makes sense",
            "cool",
            "perfect"
        ]

        if simpleClosers.contains(lower) {
            return true
        }

        return lower.count < 6
    }

    private func isMeaningfulFollowUpBlock(_ block: AdvisorFeedBlock) -> Bool {
        switch block.type {
        case .replyChips:
            return !block.actions.isEmpty && !block.actions.allSatisfy(isGenericFollowUpAction)
        case .decisionFork:
            return !block.choices.isEmpty && !block.choices.allSatisfy(isGenericFollowUpChoice)
        default:
            return false
        }
    }

    private func isGenericFollowUpBlock(_ block: AdvisorFeedBlock) -> Bool {
        switch block.type {
        case .replyChips:
            return !block.actions.isEmpty && block.actions.allSatisfy(isGenericFollowUpAction)
        case .decisionFork:
            return !block.choices.isEmpty && block.choices.allSatisfy(isGenericFollowUpChoice)
        default:
            return false
        }
    }

    private func isGenericFollowUpAction(_ action: AdvisorFeedAction) -> Bool {
        let label = action.label.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let prompt = action.prompt.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        let genericLabels: Set<String> = [
            "make a short plan",
            "help me decide",
            "help me word it",
            "make it warmer",
            "make it firmer",
            "make it more specific",
            "turn it into 7 days",
            "now help me think"
        ]

        let genericPromptFragments = [
            "turn this into a short plan with the next three steps",
            "help me compare my options and choose the best next move",
            "help me say this more clearly and briefly",
            "rewrite that so it feels warmer but stays clear",
            "rewrite that so it is firmer and shorter",
            "make that plan more specific and easier to follow day to day",
            "turn this into a simple 7-day plan",
            "help me think through the actual situation clearly"
        ]

        return genericLabels.contains(label) || genericPromptFragments.contains { prompt.contains($0) }
    }

    private func isGenericFollowUpChoice(_ choice: AdvisorFeedChoice) -> Bool {
        let title = choice.title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let prompt = choice.prompt.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        let genericTitles: Set<String> = [
            "lower risk",
            "move faster",
            "play long-term"
        ]

        let genericPromptFragments = [
            "lower-risk, more stable point of view",
            "momentum and progress point of view",
            "longer-term point of view"
        ]

        return genericTitles.contains(title) || genericPromptFragments.contains { prompt.contains($0) }
    }

    private func suggestedFollowUpBlock(for userText: String, lower: String) -> AdvisorFeedBlock? {
        if needsDecisionFollowUp(lower) {
            return decisionFollowUpBlock(for: lower)
        }

        if needsWordingFollowUp(lower) {
            return wordingFollowUpBlock(for: lower)
        }

        if needsPlanningFollowUp(lower) {
            return planningFollowUpBlock()
        }

        if needsRegulationFollowUp(lower) {
            return regulationFollowUpBlock(for: lower)
        }

        if isWorkContext(lower) {
            return workFollowUpBlock()
        }

        if isRelationshipContext(lower) {
            return relationshipFollowUpBlock()
        }

        return generalFollowUpBlock(for: userText)
    }

    private func needsWordingFollowUp(_ lower: String) -> Bool {
        let triggers = [
            "what do i say",
            "what should i say",
            "draft",
            "rewrite",
            "reply",
            "text back",
            "message",
            "wording",
            "email",
            "send this"
        ]
        return triggers.contains { lower.contains($0) }
    }

    private func needsDecisionFollowUp(_ lower: String) -> Bool {
        let directTriggers = [
            "should i",
            "should we",
            "which one",
            "which is better",
            "choose",
            "decision",
            "torn",
            "either",
            "worth it",
            "versus",
            " vs "
        ]

        if directTriggers.contains(where: { lower.contains($0) }) {
            return true
        }

        return lower.contains("?") && lower.contains(" or ")
    }

    private func needsPlanningFollowUp(_ lower: String) -> Bool {
        let triggers = [
            "plan",
            "routine",
            "habit",
            "improve",
            "improvement",
            "schedule",
            "roadmap",
            "system",
            "workflow",
            "consistency"
        ]
        return triggers.contains { lower.contains($0) }
    }

    private func needsRegulationFollowUp(_ lower: String) -> Bool {
        let triggers = [
            "panic",
            "spiral",
            "anxious",
            "overwhelmed",
            "can't calm down",
            "angry",
            "triggered",
            "stressed",
            "stress",
            "overthinking"
        ]
        return triggers.contains { lower.contains($0) }
    }

    private func isRelationshipContext(_ lower: String) -> Bool {
        let cues = [
            "boyfriend",
            "girlfriend",
            "partner",
            "husband",
            "wife",
            "ex",
            "friend",
            "date",
            "relationship",
            "family",
            "mom",
            "dad",
            "sister",
            "brother"
        ]
        return cues.contains { lower.contains($0) }
    }

    private func isWorkContext(_ lower: String) -> Bool {
        let cues = [
            "boss",
            "manager",
            "coworker",
            "co-worker",
            "team",
            "job",
            "work",
            "career",
            "interview",
            "salary",
            "promotion",
            "client"
        ]
        return cues.contains { lower.contains($0) }
    }

    private func wordingFollowUpBlock(for lower: String) -> AdvisorFeedBlock {
        let draftLabel: String
        if lower.contains("email") {
            draftLabel = "Email draft"
        } else if lower.contains("text") || lower.contains("message") {
            draftLabel = "Text draft"
        } else {
            draftLabel = "Sendable draft"
        }

        let toneAction: AdvisorFeedAction
        if lower.contains("firm") || lower.contains("boundary") || lower.contains("direct") {
            toneAction = AdvisorFeedAction(
                label: "Warmer",
                prompt: "Using what I just shared, rewrite it so it lands warmer without getting vague.",
                style: .frost,
                dispatch: .sendMessage,
                icon: "sun.max"
            )
        } else {
            toneAction = AdvisorFeedAction(
                label: "Firmer",
                prompt: "Using what I just shared, rewrite it so it is firmer and cleaner.",
                style: .ember,
                dispatch: .sendMessage,
                icon: "line.3.horizontal.decrease"
            )
        }

        return AdvisorFeedBlock(
            type: .replyChips,
            eyebrow: "NEXT",
            title: "Refine the wording",
            accentHex: "666666",
            actions: [
                AdvisorFeedAction(
                    label: "Shorter",
                    prompt: "Using what I just shared, rewrite it so it is shorter and cleaner.",
                    style: .gold,
                    dispatch: .sendMessage,
                    icon: "scissors"
                ),
                toneAction,
                AdvisorFeedAction(
                    label: draftLabel,
                    prompt: "Using what I just shared, turn it into a fully sendable message.",
                    style: .steel,
                    dispatch: .sendMessage,
                    icon: "paperplane"
                )
            ]
        )
    }

    private func decisionFollowUpBlock(for lower: String) -> AdvisorFeedBlock {
        let firstChoice: AdvisorFeedChoice
        let secondChoice: AdvisorFeedChoice

        if lower.contains("send") && (lower.contains("wait") || lower.contains("later")) {
            firstChoice = AdvisorFeedChoice(
                title: "Send now",
                subtitle: "Test the case for acting immediately.",
                prompt: "Using what I just shared, make the strongest case for sending it now.",
                style: .ember,
                icon: "paperplane.fill",
                autoSend: true
            )
            secondChoice = AdvisorFeedChoice(
                title: "Wait",
                subtitle: "Test the case for holding off and reassessing.",
                prompt: "Using what I just shared, make the strongest case for waiting before I act.",
                style: .frost,
                icon: "hourglass",
                autoSend: true
            )
        } else if (lower.contains("stay") && lower.contains("leave")) || (lower.contains("quit") && lower.contains("stay")) {
            firstChoice = AdvisorFeedChoice(
                title: "Stay",
                subtitle: "Test the case for preserving stability.",
                prompt: "Using what I just shared, make the strongest case for staying.",
                style: .frost,
                icon: "shield",
                autoSend: true
            )
            secondChoice = AdvisorFeedChoice(
                title: "Leave",
                subtitle: "Test the case for making the clean break.",
                prompt: "Using what I just shared, make the strongest case for leaving.",
                style: .ember,
                icon: "figure.walk",
                autoSend: true
            )
        } else if lower.contains("call") && lower.contains("text") {
            firstChoice = AdvisorFeedChoice(
                title: "Call",
                subtitle: "Test the direct, higher-context option.",
                prompt: "Using what I just shared, make the strongest case for calling instead of texting.",
                style: .ember,
                icon: "phone.fill",
                autoSend: true
            )
            secondChoice = AdvisorFeedChoice(
                title: "Text",
                subtitle: "Test the lower-pressure written option.",
                prompt: "Using what I just shared, make the strongest case for texting instead of calling.",
                style: .frost,
                icon: "message.fill",
                autoSend: true
            )
        } else {
            firstChoice = AdvisorFeedChoice(
                title: "Push ahead",
                subtitle: "Test the case for acting sooner.",
                prompt: "Using what I just shared, make the strongest case for acting now.",
                style: .ember,
                icon: "bolt.fill",
                autoSend: true
            )
            secondChoice = AdvisorFeedChoice(
                title: "Hold back",
                subtitle: "Test the case for waiting or protecting downside.",
                prompt: "Using what I just shared, make the strongest case for waiting or being more cautious.",
                style: .frost,
                icon: "shield",
                autoSend: true
            )
        }

        return AdvisorFeedBlock(
            type: .decisionFork,
            eyebrow: "NEXT",
            title: "Test the branches",
            body: "Pick the lane that matches the real tradeoff and I'll work from there.",
            accentHex: "C9A227",
            choices: [
                firstChoice,
                secondChoice,
                AdvisorFeedChoice(
                    title: "Compare both",
                    subtitle: "Put the tradeoffs side by side and pick the cleaner move.",
                    prompt: "Using what I just shared, compare both paths side by side and recommend the cleaner move.",
                    style: .gold,
                    icon: "arrow.left.and.right",
                    autoSend: true
                )
            ]
        )
    }

    private func planningFollowUpBlock() -> AdvisorFeedBlock {
        AdvisorFeedBlock(
            type: .replyChips,
            eyebrow: "NEXT",
            title: "Build the plan",
            accentHex: "666666",
            actions: [
                AdvisorFeedAction(
                    label: "7-day version",
                    prompt: "Using what I just shared, turn this into a simple 7-day plan.",
                    style: .gold,
                    dispatch: .sendMessage,
                    icon: "calendar.badge.plus"
                ),
                AdvisorFeedAction(
                    label: "Daily minimum",
                    prompt: "Using what I just shared, define the minimum version I can actually repeat every day.",
                    style: .frost,
                    dispatch: .sendMessage,
                    icon: "repeat"
                ),
                AdvisorFeedAction(
                    label: "Risk check",
                    prompt: "Using what I just shared, tell me what is most likely to derail this plan and how to prevent it.",
                    style: .ember,
                    dispatch: .sendMessage,
                    icon: "exclamationmark.triangle"
                )
            ]
        )
    }

    private func regulationFollowUpBlock(for lower: String) -> AdvisorFeedBlock {
        let thirdAction: AdvisorFeedAction
        if isRelationshipContext(lower) || isWorkContext(lower) {
            thirdAction = AdvisorFeedAction(
                label: "Respond cleanly",
                prompt: "Using what I just shared, help me respond cleanly without escalating once I am calmer.",
                style: .ember,
                dispatch: .sendMessage,
                icon: "text.bubble"
            )
        } else {
            thirdAction = AdvisorFeedAction(
                label: "What matters now",
                prompt: "Using what I just shared, separate the real issue from the emotional noise.",
                style: .ember,
                dispatch: .sendMessage,
                icon: "scope"
            )
        }

        return AdvisorFeedBlock(
            type: .replyChips,
            eyebrow: "NEXT",
            title: "Lower the pressure",
            accentHex: "666666",
            actions: [
                AdvisorFeedAction(
                    label: "Ground me",
                    prompt: "Using what I just shared, help me calm down enough to think clearly in the next five minutes.",
                    style: .frost,
                    dispatch: .sendMessage,
                    icon: "waveform.path.ecg"
                ),
                AdvisorFeedAction(
                    label: "Next hour",
                    prompt: "Using what I just shared, tell me what to do in the next hour.",
                    style: .gold,
                    dispatch: .sendMessage,
                    icon: "clock"
                ),
                thirdAction
            ]
        )
    }

    private func relationshipFollowUpBlock() -> AdvisorFeedBlock {
        AdvisorFeedBlock(
            type: .replyChips,
            eyebrow: "NEXT",
            title: "Work the relationship angle",
            accentHex: "666666",
            actions: [
                AdvisorFeedAction(
                    label: "Draft reply",
                    prompt: "Using what I just shared, draft the cleanest reply I could send.",
                    style: .steel,
                    dispatch: .sendMessage,
                    icon: "paperplane"
                ),
                AdvisorFeedAction(
                    label: "Set boundary",
                    prompt: "Using what I just shared, help me set a clear boundary without overexplaining.",
                    style: .ember,
                    dispatch: .sendMessage,
                    icon: "hand.raised"
                ),
                AdvisorFeedAction(
                    label: "Read the signal",
                    prompt: "Using what I just shared, tell me what is signal here and what is just me filling in gaps.",
                    style: .gold,
                    dispatch: .sendMessage,
                    icon: "eye"
                )
            ]
        )
    }

    private func workFollowUpBlock() -> AdvisorFeedBlock {
        AdvisorFeedBlock(
            type: .replyChips,
            eyebrow: "NEXT",
            title: "Push the work problem forward",
            accentHex: "666666",
            actions: [
                AdvisorFeedAction(
                    label: "Next work move",
                    prompt: "Using what I just shared, what is the highest-leverage next move at work?",
                    style: .gold,
                    dispatch: .sendMessage,
                    icon: "briefcase"
                ),
                AdvisorFeedAction(
                    label: "Draft message",
                    prompt: "Using what I just shared, draft the message I should send.",
                    style: .steel,
                    dispatch: .sendMessage,
                    icon: "paperplane"
                ),
                AdvisorFeedAction(
                    label: "Risk check",
                    prompt: "Using what I just shared, what risk am I underestimating here?",
                    style: .ember,
                    dispatch: .sendMessage,
                    icon: "exclamationmark.triangle"
                )
            ]
        )
    }

    private func generalFollowUpBlock(for userText: String) -> AdvisorFeedBlock? {
        let trimmed = userText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 12 else { return nil }

        return AdvisorFeedBlock(
            type: .replyChips,
            eyebrow: "NEXT",
            title: "Useful next angles",
            accentHex: "666666",
            actions: [
                AdvisorFeedAction(
                    label: "Make it concrete",
                    prompt: "Using what I just shared, make the next step concrete and specific.",
                    style: .gold,
                    dispatch: .sendMessage,
                    icon: "list.number"
                ),
                AdvisorFeedAction(
                    label: "Best next move",
                    prompt: "Using what I just shared, tell me what the strongest next move is and why.",
                    style: .frost,
                    dispatch: .sendMessage,
                    icon: "arrow.right.circle"
                ),
                AdvisorFeedAction(
                    label: "What am I missing?",
                    prompt: "Using what I just shared, tell me what I might be missing or underestimating.",
                    style: .ember,
                    dispatch: .sendMessage,
                    icon: "questionmark.circle"
                )
            ]
        )
    }

    private func rebuildAdvisorFeedFromTranscriptIfNeeded() {
        guard advisorFeed.isEmpty, !chatMessages.isEmpty else { return }

        advisorFeed = chatMessages.map { message in
            AdvisorFeedBlock(
                type: message.role == .user ? .userMessage : .assistantMessage,
                eyebrow: message.role == .assistant ? "RESTORED THREAD" : "",
                title: "",
                body: message.text,
                accentHex: message.role == .assistant ? "FF4500" : "4A90D9",
                footnote: message.role == .assistant ? "Recovered from transcript" : ""
            )
        }
    }

    private func removeLegacyAdvisorOpeningIfNeeded() {
        let hasUserMessages = chatMessages.contains { $0.role == .user }
        guard !hasUserMessages else { return }

        guard !chatMessages.isEmpty || !advisorFeed.isEmpty else { return }

        chatMessages = []
        advisorFeed = []
        advisorSessionBadge = "AI ADVISOR"
        advisorStatusLine = "Ready"
        advisorComposerPlaceholder = defaultAdvisorComposerPlaceholder
    }

    private func mergeCompletionState(
        existing: [MissionCardModel],
        fresh: [MissionCardModel]
    ) -> [MissionCardModel] {
        guard lastPremiumRefresh.map({ Calendar.current.isDateInToday($0) }) ?? false else {
            return fresh
        }

        let completedTitles = Set(
            existing
                .filter { $0.isCompleted }
                .map { $0.title.lowercased() }
        )

        return fresh.map { mission in
            var copy = mission
            copy.isCompleted = completedTitles.contains(mission.title.lowercased())
            return copy
        }
    }

    private func refreshStreak() {
        let today = Date()
        defer {
            lastOpenDate = today
        }

        guard let last = lastOpenDate else {
            if currentStreak == 0 {
                currentStreak = 1
            }
            return
        }

        if Calendar.current.isDateInToday(last) { return }

        if let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: today),
           Calendar.current.isDate(last, inSameDayAs: yesterday) {
            currentStreak = max(1, currentStreak + 1)
        } else {
            currentStreak = max(1, currentStreak)
        }
    }

    private func persistState() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601

        let snapshot = PremiumPersistedState(
            quizAnswers: quizAnswers,
            calculatedArchetype: calculatedArchetype,
            threatLevel: threatLevel,
            isPremium: isPremium,
            dailyMissionComplete: dailyMissionComplete,
            currentStreak: currentStreak,
            lastOpenDate: lastOpenDate,
            psychologyProfile: psychologyProfile,
            homeBrief: homeBrief,
            missionDeck: missionDeck,
            dailyQuote: dailyQuote,
            dossierInsights: dossierInsights,
            chatMessages: chatMessages,
            lastPremiumRefresh: lastPremiumRefresh,
            answerResidues: answerResidues,
            advisorFeed: advisorFeed,
            advisorSessionBadge: advisorSessionBadge,
            advisorStatusLine: advisorStatusLine,
            advisorComposerPlaceholder: advisorComposerPlaceholder,
            lastAdvisorInteractionAt: lastAdvisorInteractionAt
        )

        if let data = try? encoder.encode(snapshot) {
            UserDefaults.standard.set(data, forKey: persistenceKey)
        }
        persistOnboardingCheckpoint()
    }

    private func loadPersistedState() {
        guard let data = UserDefaults.standard.data(forKey: persistenceKey) else { return }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        guard let snapshot = try? decoder.decode(PremiumPersistedState.self, from: data) else { return }

        quizAnswers = snapshot.quizAnswers
        calculatedArchetype = snapshot.calculatedArchetype
        threatLevel = snapshot.threatLevel
        isPremium = false
        dailyMissionComplete = snapshot.dailyMissionComplete
        currentStreak = snapshot.currentStreak
        lastOpenDate = snapshot.lastOpenDate
        psychologyProfile = snapshot.psychologyProfile
        homeBrief = snapshot.homeBrief
        missionDeck = snapshot.missionDeck
        dailyQuote = snapshot.dailyQuote
        dossierInsights = snapshot.dossierInsights
        chatMessages = snapshot.chatMessages.map { message in
            var copy = message
            copy.isStreaming = false
            return copy
        }
        lastPremiumRefresh = snapshot.lastPremiumRefresh
        answerResidues = Array((snapshot.answerResidues ?? []).prefix(snapshot.quizAnswers.count))
        advisorFeed = snapshot.advisorFeed ?? []
        advisorSessionBadge = snapshot.advisorSessionBadge ?? "AI ADVISOR"
        advisorStatusLine = snapshot.advisorStatusLine ?? "Ready"
        advisorComposerPlaceholder = snapshot.advisorComposerPlaceholder ?? defaultAdvisorComposerPlaceholder
        lastAdvisorInteractionAt = snapshot.lastAdvisorInteractionAt
    }

    private func bindSubscriptionStore() {
        subscriptionStore.$accessState
            .receive(on: RunLoop.main)
            .sink { [weak self] state in
                self?.handleSubscriptionAccessState(state)
            }
            .store(in: &cancellables)
    }

    private func handleSubscriptionAccessState(_ state: SubscriptionStore.AccessState) {
        switch state {
        case .checking:
            return
        case .inactive:
            guard isPremium else { return }

            isPremium = false
            persistState()

            if currentScreen.requiresPremiumAccess {
                withAnimation {
                    currentScreen = lockedFallbackScreen
                }
            }
        case .active:
            activatePremiumExperience(
                showReveal: currentScreen == .paywall,
                forceRefresh: !hasPremiumBundle
            )
        }
    }

    private func activatePremiumExperience(showReveal: Bool, forceRefresh: Bool) {
        isPremium = true
        clearOnboardingCheckpoint()
        persistState()

        if showReveal && currentScreen != .resultReveal && currentScreen != .home {
            withAnimation {
                currentScreen = .resultReveal
            }
        }

        Task {
            if forceRefresh {
                await bootstrapPremiumContent(force: true)
            } else {
                await bootstrapPremiumContentIfNeeded()
            }
        }
    }

    private var lockedFallbackScreen: AppScreen {
        if calculatedArchetype != nil {
            return .paywall
        }

        if !quizAnswers.isEmpty {
            return quizAnswers.count >= DataStore.shared.questions.count ? .selfieCapture : .quiz
        }

        return .onboarding
    }

    private func loadOnboardingCheckpoint() {
        guard let data = UserDefaults.standard.data(forKey: onboardingCheckpointKey) else { return }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        onboardingCheckpoint = try? decoder.decode(OnboardingAnalyticsCheckpoint.self, from: data)
    }

    private func persistOnboardingCheckpoint() {
        guard let onboardingCheckpoint else {
            UserDefaults.standard.removeObject(forKey: onboardingCheckpointKey)
            return
        }

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601

        if let data = try? encoder.encode(onboardingCheckpoint) {
            UserDefaults.standard.set(data, forKey: onboardingCheckpointKey)
        }
    }

    private func clearOnboardingCheckpoint() {
        onboardingCheckpoint = nil
        UserDefaults.standard.removeObject(forKey: onboardingCheckpointKey)
    }

    private func trackOnboardingScreen(_ screen: AppScreen, trigger: String) {
        guard let screenName = onboardingScreenName(for: screen) else { return }

        expireStaleOnboardingSessionIfNeeded(trigger: trigger)

        let now = Date()
        let shouldStartNewSession: Bool
        if let onboardingCheckpoint {
            if onboardingCheckpoint.reachedPaywall {
                shouldStartNewSession = screen == .onboarding || screen == .quiz
            } else {
                shouldStartNewSession = false
            }
        } else {
            shouldStartNewSession = true
        }

        if shouldStartNewSession {
            onboardingCheckpoint = OnboardingAnalyticsCheckpoint(
                sessionID: UUID().uuidString,
                startedAt: now,
                updatedAt: now,
                lastScreen: screenName,
                questionIndex: analyticsQuestionIndex(for: screen),
                answersCount: quizAnswers.count,
                reachedPaywall: false,
                completedPrePaywallFlow: false
            )
            captureAnalyticsEvent(
                "onboarding_started",
                properties: analyticsProperties(
                    screenName: screenName,
                    trigger: trigger,
                    checkpoint: onboardingCheckpoint,
                    previousScreen: nil
                )
            )
        }

        let previousScreen = onboardingCheckpoint?.lastScreen
        onboardingCheckpoint?.updatedAt = now
        onboardingCheckpoint?.lastScreen = screenName
        onboardingCheckpoint?.questionIndex = analyticsQuestionIndex(for: screen)
        onboardingCheckpoint?.answersCount = quizAnswers.count
        onboardingCheckpoint?.completedPrePaywallFlow = screen == .imageReveal || screen == .paywall

        captureAnalyticsEvent(
            "onboarding_checkpoint",
            properties: analyticsProperties(
                screenName: screenName,
                trigger: trigger,
                checkpoint: onboardingCheckpoint,
                previousScreen: previousScreen
            )
        )

        if screen == .paywall, onboardingCheckpoint?.reachedPaywall == false {
            onboardingCheckpoint?.reachedPaywall = true
            captureAnalyticsEvent(
                "paywall_viewed",
                properties: analyticsProperties(
                    screenName: screenName,
                    trigger: trigger,
                    checkpoint: onboardingCheckpoint,
                    previousScreen: previousScreen
                )
            )
        }

        persistOnboardingCheckpoint()
    }

    private func trackQuizAnswer(questionIndex: Int, optionIndex: Int) {
        trackOnboardingScreen(.quiz, trigger: "quiz_answered")

        guard let checkpoint = onboardingCheckpoint else { return }

        captureAnalyticsEvent(
            "quiz_answered",
            properties: analyticsProperties(
                screenName: "quiz",
                trigger: "quiz_answered",
                checkpoint: checkpoint,
                previousScreen: checkpoint.lastScreen,
                extra: [
                    "question_index": questionIndex,
                    "question_number": questionIndex + 1,
                    "selected_option_index": optionIndex,
                    "answers_count": quizAnswers.count
                ]
            )
        )
    }

    private func expireStaleOnboardingSessionIfNeeded(trigger: String) {
        guard let checkpoint = onboardingCheckpoint else { return }
        guard !checkpoint.reachedPaywall else { return }
        guard Date().timeIntervalSince(checkpoint.updatedAt) >= onboardingSessionTimeout else { return }

        captureAnalyticsEvent(
            "onboarding_abandoned",
            properties: analyticsProperties(
                screenName: checkpoint.lastScreen,
                trigger: trigger,
                checkpoint: checkpoint,
                previousScreen: checkpoint.lastScreen,
                extra: [
                    "abandoned": true
                ]
            )
        )

        clearOnboardingCheckpoint()
    }

    private func onboardingScreenName(for screen: AppScreen) -> String? {
        switch screen {
        case .onboarding:
            return "onboarding"
        case .quiz:
            return "quiz"
        case .selfieCapture:
            return "selfie_capture"
        case .analysis:
            return "analysis"
        case .imageReveal:
            return "image_reveal"
        case .paywall:
            return "paywall"
        default:
            return nil
        }
    }

    private func analyticsQuestionIndex(for screen: AppScreen) -> Int? {
        switch screen {
        case .quiz:
            return currentQuestionIndex
        default:
            return nil
        }
    }

    private func analyticsProperties(
        screenName: String,
        trigger: String,
        checkpoint: OnboardingAnalyticsCheckpoint?,
        previousScreen: String?,
        extra: [String: Any] = [:]
    ) -> [String: Any] {
        var properties: [String: Any] = [
            "screen": screenName,
            "trigger": trigger,
            "answers_count": checkpoint?.answersCount ?? quizAnswers.count
        ]

        if let previousScreen, !previousScreen.isEmpty {
            properties["previous_screen"] = previousScreen
        }

        if let checkpoint {
            properties["session_id"] = checkpoint.sessionID
            properties["started_at"] = PostHogAnalyticsClient.iso8601String(from: checkpoint.startedAt)
            properties["updated_at"] = PostHogAnalyticsClient.iso8601String(from: checkpoint.updatedAt)
            properties["time_since_start_seconds"] = Int(Date().timeIntervalSince(checkpoint.startedAt))
            properties["last_seen_screen"] = checkpoint.lastScreen
            properties["reached_paywall"] = checkpoint.reachedPaywall
            properties["completed_pre_paywall_flow"] = checkpoint.completedPrePaywallFlow

            if let questionIndex = checkpoint.questionIndex {
                properties["question_index"] = questionIndex
                properties["question_number"] = questionIndex + 1
            }
        }

        for (key, value) in extra {
            if !(value is NSNull) {
                properties[key] = value
            }
        }

        return properties
    }

    private func captureAnalyticsEvent(_ event: String, properties: [String: Any]) {
        PostHogAnalyticsClient.shared.capture(
            event: event,
            distinctID: stableUserID,
            properties: properties
        )
    }

    private func bindLifecycleObservers() {
        #if canImport(UIKit)
        NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.handleDidEnterBackground()
            }
            .store(in: &cancellables)
        #endif
    }

    private func handleDidEnterBackground() {
        trackCurrentOnboardingPresence(event: "onboarding_backgrounded", trigger: "app_backgrounded")
        persistState()
    }

    private func trackCurrentOnboardingPresence(event: String, trigger: String) {
        guard let screenName = onboardingScreenName(for: currentScreen) else { return }

        if onboardingCheckpoint == nil {
            trackOnboardingScreen(currentScreen, trigger: trigger)
        }

        let previousScreen = onboardingCheckpoint?.lastScreen
        onboardingCheckpoint?.updatedAt = Date()
        onboardingCheckpoint?.lastScreen = screenName
        onboardingCheckpoint?.questionIndex = analyticsQuestionIndex(for: currentScreen)
        onboardingCheckpoint?.answersCount = quizAnswers.count
        onboardingCheckpoint?.completedPrePaywallFlow = currentScreen == .imageReveal || currentScreen == .paywall

        guard let checkpoint = onboardingCheckpoint else { return }

        captureAnalyticsEvent(
            event,
            properties: analyticsProperties(
                screenName: screenName,
                trigger: trigger,
                checkpoint: checkpoint,
                previousScreen: previousScreen
            )
        )

        persistOnboardingCheckpoint()
    }
}

private struct OnboardingAnalyticsCheckpoint: Codable {
    let sessionID: String
    let startedAt: Date
    var updatedAt: Date
    var lastScreen: String
    var questionIndex: Int?
    var answersCount: Int
    var reachedPaywall: Bool
    var completedPrePaywallFlow: Bool
}

private final class PostHogAnalyticsClient {
    static let shared = PostHogAnalyticsClient()

    private let apiKey = "phc_qgHcJNhufI2ZjuVLQRpGA2Q8IE3pANMyXKGgtVskrRF"
    private let session: URLSession

    private init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.waitsForConnectivity = false
        configuration.timeoutIntervalForRequest = 10
        configuration.timeoutIntervalForResource = 15
        session = URLSession(configuration: configuration)
    }

    func capture(event: String, distinctID: String, properties: [String: Any]) {
        guard let url = captureURL() else { return }

        var payloadProperties = properties
        payloadProperties["distinct_id"] = distinctID
        payloadProperties["$lib"] = "antalented-ios"

        let payload: [String: Any] = [
            "api_key": apiKey,
            "event": event,
            "properties": payloadProperties
        ]

        guard JSONSerialization.isValidJSONObject(payload),
              let body = try? JSONSerialization.data(withJSONObject: payload, options: []) else {
            return
        }

        Task.detached(priority: .utility) { [session] in
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = body
            _ = try? await session.data(for: request)
        }
    }

    static func iso8601String(from date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: date)
    }

    private func captureURL() -> URL? {
        let configuredHost = (Bundle.main.object(forInfoDictionaryKey: "POSTHOG_HOST") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let host = configuredHost?.isEmpty == false ? configuredHost! : "https://us.i.posthog.com"
        return URL(string: host.hasSuffix("/") ? "\(host)capture/" : "\(host)/capture/")
    }
}

private extension AppScreen {
    var requiresPremiumAccess: Bool {
        switch self {
        case .resultReveal, .home, .aiChat, .tasks, .quotes, .dashboard:
            return true
        default:
            return false
        }
    }
}
