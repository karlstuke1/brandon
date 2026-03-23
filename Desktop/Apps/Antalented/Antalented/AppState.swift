import SwiftUI
import Combine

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
    @Published var isGeneratingPremiumContent: Bool = false
    @Published var isSendingChat: Bool = false
    @Published var premiumErrorMessage: String?
    @Published var lastPremiumRefresh: Date?

    private let persistenceKey = "antalented.premium.persisted"
    private let stableUserIDKey = "antalented.install.id"
    private var pendingChatPrompt: String?

    #if DEBUG
    /// Set to `true` to skip the paywall and go directly to results during development.
    /// This flag only works in DEBUG builds and is automatically disabled in Release builds.
    var skipPaywallForDevelopment: Bool = false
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

    init() {
        loadPersistedState()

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

        seedChatIfNeeded()
        persistState()
    }

    func advanceFromLaunch() {
        let nextScreen: AppScreen

        if isPremium, psychologyProfile != nil || calculatedArchetype != nil {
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
    }

    func completeOnboarding() {
        quizAnswers = []
        currentQuestionIndex = 0
        answerResidues = []
        userSelfie = nil
        generatedArchetypeImage = nil
        facePointCloud = nil

        withAnimation {
            currentScreen = .quiz
        }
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
        persistState()
    }

    func answerQuestion(optionIndex: Int) {
        quizAnswers.append(optionIndex)
        if currentQuestionIndex < 14 {
            withAnimation {
                currentQuestionIndex += 1
            }
        } else {
            withAnimation {
                currentScreen = .selfieCapture
            }
        }
        persistState()
    }

    func completeSelfieCapture() {
        calculateResults()
        withAnimation {
            currentScreen = .analysis
        }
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
        withAnimation {
            currentScreen = .imageReveal
        }
    }

    func completeImageReveal() {
        #if DEBUG
        if skipPaywallForDevelopment {
            isPremium = true
            persistState()
            withAnimation {
                currentScreen = .resultReveal
            }
            Task {
                await bootstrapPremiumContent(force: true)
            }
            return
        }
        #endif

        withAnimation {
            currentScreen = .paywall
        }
    }

    func completePurchase() {
        isPremium = true
        persistState()

        withAnimation {
            currentScreen = .resultReveal
        }

        Task {
            await bootstrapPremiumContent(force: true)
        }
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
        guard let profile = psychologyProfile else { return }
        if reset || chatMessages.isEmpty {
            chatMessages = [
                ChatMessageModel(
                    role: .assistant,
                    text: LocalAdvisorFallback.openingMessage(for: profile)
                )
            ]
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

    func sendChatMessage(_ text: String) async {
        guard let profile = psychologyProfile else { return }

        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        seedChatIfNeeded()
        premiumErrorMessage = nil

        let userMessage = ChatMessageModel(role: .user, text: trimmed)
        chatMessages.append(userMessage)

        let placeholder = ChatMessageModel(role: .assistant, text: "", isStreaming: true)
        chatMessages.append(placeholder)
        isSendingChat = true
        persistState()

        do {
            try await PremiumExperienceService.shared.streamChat(
                userId: stableUserID,
                profile: profile,
                streak: currentStreak,
                missionComplete: dailyMissionComplete,
                history: chatMessages
            ) { [weak self] delta in
                Task { @MainActor [weak self] in
                    guard let self = self,
                          let index = self.chatMessages.firstIndex(where: { $0.id == placeholder.id }) else { return }
                    self.chatMessages[index].text += delta
                }
            }

            if let index = chatMessages.firstIndex(where: { $0.id == placeholder.id }) {
                chatMessages[index].isStreaming = false

                if chatMessages[index].text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    chatMessages[index].text = LocalAdvisorFallback.reply(to: trimmed, profile: profile)
                }
            }
        } catch {
            if let index = chatMessages.firstIndex(where: { $0.id == placeholder.id }) {
                chatMessages[index].text = LocalAdvisorFallback.reply(to: trimmed, profile: profile)
                chatMessages[index].isStreaming = false
            }
            premiumErrorMessage = error.localizedDescription
        }

        isSendingChat = false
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
        premiumErrorMessage = nil
        lastPremiumRefresh = nil
        pendingChatPrompt = nil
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
            answerResidues: answerResidues
        )

        if let data = try? encoder.encode(snapshot) {
            UserDefaults.standard.set(data, forKey: persistenceKey)
        }
    }

    private func loadPersistedState() {
        guard let data = UserDefaults.standard.data(forKey: persistenceKey) else { return }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        guard let snapshot = try? decoder.decode(PremiumPersistedState.self, from: data) else { return }

        quizAnswers = snapshot.quizAnswers
        calculatedArchetype = snapshot.calculatedArchetype
        threatLevel = snapshot.threatLevel
        isPremium = snapshot.isPremium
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
    }
}
