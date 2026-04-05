import SwiftUI
import Combine
import UIKit
import Supabase

/// ViewModel that manages the chat conversation state and interactions with the API
@MainActor
class ChatViewModel: ObservableObject {
    // MARK: - Published Properties
    
    /// Public array that excludes system messages for UI
    @Published var messages: [ChatMessage] = []
    /// Timeline used by the chat UI.
    @Published var timelineItems: [ChatTimelineItem] = []
    
    /// Loading state indicator
    @Published var isLoading: Bool = false
    /// True while we are streaming chunks of a single assistant response
    @Published var isStreaming: Bool = false
    
    /// Error message to display to the user
    @Published var errorMessage: String?
    
    @Published var showPaywall = false
    @Published var isPaywallDismissible = true // Default to dismissible
    @Published var paywallPresentationCount = 0 // Increments each time paywall is shown to force view recreation
    private var userMessageCount = UserDefaults.standard.integer(forKey: "userMessageCount")
    private var phoneCallCount = UserDefaults.standard.integer(forKey: "phoneCallCount")
    private var assistantMessageCount = UserDefaults.standard.integer(forKey: "assistantMessageCount")
    private let paywallThreshold = 12  // Legacy threshold, not used anymore
    private let phoneCallLimit = 1  // One free phone call, then paywall on the second attempt
    
    // Public getter for user message count
    var currentUserMessageCount: Int {
        return userMessageCount
    }
    
    // MARK: - Private Properties
    
    /// Private array to store all messages including system
    private var allMessages: [ChatMessage] = []
    
    /// Timer for potential follow-up messages
    private var followUpTimer: Timer?
    
    /// Pending follow-up message that hasn't been added to conversation yet
    private var pendingFollowUpMessage: ChatMessage?
    
    /// Public property to check if there's a pending follow-up
    var hasPendingFollowUp: Bool {
        return pendingFollowUpMessage != nil
    }
    
    /// Cancellables for managing Combine subscriptions
    private var cancellables = Set<AnyCancellable>()
    
    /// Current fan profile data
    private var fanProfile: FanProfile?
    
    /// Counter for tracking number of messages for summary generation
    private var messageCounter: Int = 0
    
    /// Flag to track if the initial greeting has been played
    private var hasPlayedInitialGreeting = false
    
    private let avatarOrchestrator = AvatarOrchestrator.shared
    
    /// Reply referencing cadence control
    private var responsesSinceLastQuotedReply = 0
    private var nextQuotedReplyInterval = Int.random(in: 2...4)
    private var lastUserMessageForReply: ChatMessage?

    /// Coalesces frequent persistence writes during rapid message updates.
    private var pendingSaveTask: Task<Void, Never>?

    /// Perf instrumentation tokens for user-perceived responsiveness.
    private var pendingSendToRenderToken: PerformanceTraceToken?
    private var pendingSendToTypingToken: PerformanceTraceToken?
    
    /// UI tests can disable forced paywall routing to keep launch flows deterministic.
    private var isUITestPaywallDisabled: Bool {
        ProcessInfo.processInfo.arguments.contains("-UITEST_DISABLE_PAYWALL") ||
        ProcessInfo.processInfo.environment["UITEST_DISABLE_PAYWALL"] == "1"
    }
    
    // MARK: - Initialization
    
    init() {
        // Load fan profile if available or create an empty one if missing
        fanProfile = PreferenceStore.shared.loadFanProfile()
        
        // Listen for relationship level ups
        NotificationCenter.default.publisher(for: .relationshipLevelUp)
            .sink { [weak self] notification in
                self?.handleRelationshipLevelUp(notification: notification)
            }
            .store(in: &cancellables)
        
        // Listen for app becoming active to handle follow-ups
        NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.handleAppBecameActive()
            }
            .store(in: &cancellables)
        
        // If fanProfile is nil (should never happen, but just in case)
        if fanProfile == nil {
            fanProfile = FanProfile.empty
        }
        
        // Add the initial system prompt to set the AI's persona
        let systemMessage = getSystemMessage()
        allMessages.append(systemMessage)
        
        // Load saved messages asynchronously to keep startup interactive.
        Task { @MainActor in
            await loadSavedMessages()
        }
        
        SubscriptionManager.shared.$isSubscriber
            .sink { [weak self] sub in
                if sub { self?.showPaywall = false }
            }
            .store(in: &cancellables)
        
        // Listen for fan profile updates
        NotificationCenter.default.addObserver(forName: .fanProfileDidUpdate, object: nil, queue: .main) { [weak self] note in
            guard let updated = note.object as? FanProfile else { return }
            Task { @MainActor in
                self?.saveFanProfile(updated)
            }
        }
    }
    
    // MARK: - Public Methods
    
    /// Plays the initial greeting message if it hasn't been played yet.
    /// - Parameter fanName: The name of the fan, if available.
    func playInitialGreetingIfNeeded(
        fanName: String?,
        preferredLanguage: AppPrimaryLanguage? = PreferenceStore.shared.primaryLanguage
    ) {
        guard let preferredLanguage else {
            return
        }

        let greetingText = preferredLanguage.initialGreeting(for: fanName)
        let nonSystemMessages = allMessages.filter { $0.role != .system }

        if let existingGreetingIndex = allMessages.firstIndex(where: {
            $0.role == .assistant && Self.isInitialGreetingMessage($0.content)
        }) {
            hasPlayedInitialGreeting = true

            if !nonSystemMessages.contains(where: { $0.role == .user }),
               allMessages[existingGreetingIndex].content != greetingText {
                allMessages[existingGreetingIndex].content = greetingText
                updateUIMessages()
                saveMessages()
            }

            return
        }

        guard !hasPlayedInitialGreeting else { return }

        guard nonSystemMessages.isEmpty else {
            hasPlayedInitialGreeting = true
            return
        }

        let greetingMessage = ChatMessage(role: .assistant, content: greetingText)

        allMessages.append(greetingMessage)
        updateUIMessages()
        avatarOrchestrator.handleAssistantResponseReceived(greetingMessage.content)
        speakIfVoiceEnabled(messageId: greetingMessage.id, text: greetingMessage.content)
        hasPlayedInitialGreeting = true
        saveMessages()
    }

    private static func isInitialGreetingMessage(_ content: String) -> Bool {
        let normalized = content
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .lowercased()

        let greetingNeedles = [
            "so what are you doing now",
            "what are you doing now",
            "지금 뭐 하고 있어",
            "지금 뭐해",
            "今何してる",
            "いま何してる"
        ]

        return greetingNeedles.contains { normalized.contains($0) }
    }
    
    /// Sends a user message to the API
    /// - Parameter text: The text content of the message
    func sendMessage(_ text: String) {
        guard !text.isEmpty else { return }

        pendingSendToRenderToken = PerformanceMonitor.shared.begin(.sendToRender)
        pendingSendToTypingToken = PerformanceMonitor.shared.begin(.sendToTypingIndicator)
        
        // If there's a pending follow-up message, add it to the conversation history now
        if let pendingFollowUp = pendingFollowUpMessage {
            // Add to allMessages (persistent history)
            allMessages.append(pendingFollowUp)
            // Clear the pending message
            pendingFollowUpMessage = nil
            // Save the messages now that user has responded
            saveMessages()
        }
        
        // Reset follow-up count when user responds
        UserDefaults.standard.set(0, forKey: "followUpMessageCount")
        
        // Check if user is a subscriber
        if !SubscriptionManager.shared.isSubscriber {
            // Check if message paywall is enabled
            let paywallEnabled = ConfigurationService.shared.isMessagePaywallEnabled()
            let threshold = ConfigurationService.shared.getMessageThreshold()
            
            if paywallEnabled {
                // Check if this message would reach or exceed the threshold
                // If current count is 11 and threshold is 12, the 12th message (this one) should trigger paywall
                if userMessageCount >= threshold {
                    // Show paywall instead of sending message
                    isPaywallDismissible = true // Dismissible for message limit
                    paywallPresentationCount += 1
                    showPaywall = true
                    clearPendingSendTokens()
                    return
                }
            }
        }
        
        // Increment counter BEFORE sending (to count this message)
        userMessageCount += 1
        UserDefaults.standard.set(userMessageCount, forKey: "userMessageCount")
        
        // Save timestamp of this message for follow-up scheduling
        UserDefaults.standard.set(Date(), forKey: "lastUserMessageTimestamp")
        
        // Clear any previous error
        errorMessage = nil
        
        // Create and add the user message
        let userMessage = ChatMessage(role: .user, content: text)
        addMessage(userMessage)
        avatarOrchestrator.handleUserMessage(text)
        
        // Record user activity for scheduled content delay and mood tracking
        Task {
            await recordUserMessageActivity()
            await MainActor.run {
                MoodManager.shared.recordUserMessage()
            }
        }
        
        // Set loading state
        isLoading = true
        endPendingTypingTokenIfNeeded()
        avatarOrchestrator.handleAssistantThinkingStarted()
        
        // Detect intent and send message with potential media
        Task { @MainActor in
            await detectIntentAndSendMessage(text: text)
        }
    }
    
    /// Detects intent and sends message with potential media attachment
    private func detectIntentAndSendMessage(text: String) async {
        // Content intent detection and media sending are intentionally disabled for now.
        // The assistant should always handle the message as normal chat text only.
        let conversationWithoutLastMessage: [ChatMessage]
        if allMessages.count > 1 {
            conversationWithoutLastMessage = Array(allMessages.dropLast())
        } else {
            conversationWithoutLastMessage = []
        }
        
        let limitedHistory = getLimitedConversationHistory(from: conversationWithoutLastMessage)
        
        // Send to API with the actual user input (not in history)
        APIService.shared.sendChatCompletion(
            systemPrompt: getSystemMessage(),
            conversationHistory: limitedHistory,
            userInput: text // Pass the actual user message
        ) { [weak self] result in
            guard let self = self else { return }
            
            DispatchQueue.main.async {
                self.isLoading = false
                
                switch result {
                case .success((_, let finalAnswer)):
                    // Create assistant message with potential media attachment
                    Task { @MainActor in
                        let sanitizedContent = self.sanitizedAssistantContent(finalAnswer)
                        self.avatarOrchestrator.handleAssistantResponseReceived(sanitizedContent)

                        await self.appendAIResponseInChunks(sanitizedContent)
                        self.saveMessages()
                    }
                    
                case .failure(let error):
                    // Handle error
                    self.errorMessage = "Error: \(error.localizedDescription)"
                    self.avatarOrchestrator.handleConversationError(error.localizedDescription)
                    print("API Error: \(error)")
                    
                    // Auto-dismiss error after 5 seconds
                    DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
                        self?.errorMessage = nil
                    }
                }
            }
        }
    }
    
    /// Edits an existing user message and regenerates the response
    /// - Parameters:
    ///   - id: The ID of the message to edit
    ///   - newText: The new text content
    func editUserMessage(id: UUID, newText: String) {
        guard !newText.isEmpty else { return }
        
        // Find the message in both arrays
        if let index = allMessages.firstIndex(where: { $0.id == id }),
           let uiIndex = messages.firstIndex(where: { $0.id == id }) {
            
            // Update the message - use safe array access
            allMessages[index].content = newText
            messages[uiIndex].content = newText
            
            // Remove all messages after this one
            let messagesToKeep = allMessages.prefix(through: index)
            allMessages = Array(messagesToKeep)
            
            // Update UI messages
            updateUIMessages()
            
            // Regenerate response
            regenerateResponse()
        }
    }
    
    /// Edits an assistant message (for demonstration purposes)
    /// - Parameters:
    ///   - id: The ID of the message to edit
    ///   - newText: The new text content
    func editAssistantMessage(id: UUID, newText: String) {
        guard !newText.isEmpty else { return }
        
        // Find the message in both arrays
        if let index = allMessages.firstIndex(where: { $0.id == id }),
           let uiIndex = messages.firstIndex(where: { $0.id == id }) {
            
            // Update the message - use safe array access
            allMessages[index].content = newText
            messages[uiIndex].content = newText
            
            // Save changes
            saveMessages()
        }
    }
    
    /// Deletes a message and its corresponding response if applicable
    /// - Parameter id: The ID of the message to delete
    func deleteMessage(id: UUID) {
        // Find the message index
        if let index = allMessages.firstIndex(where: { $0.id == id }) {
            // Determine if we need to delete the next message too (if it's a response)
            let deleteNextMessage = index < allMessages.count - 1 && 
                                  allMessages[index].role == .user && 
                                  allMessages[safe: index + 1]?.role == .assistant
            
            // Remove the message
            allMessages.remove(at: index)
            
            // Remove the response if needed
            if deleteNextMessage && index < allMessages.count {
                allMessages.remove(at: index) // Now the response is at the same index
            }
            
            // Update UI messages
            updateUIMessages()
            
            // Save changes
            saveMessages()
        }
    }
    
    /// Clears all chat messages except for the system message
    func clearChat() {
        // Keep only the system message
        allMessages = allMessages.filter { $0.role == .system }
        
        // Update UI messages (should be empty since system messages are excluded)
        updateUIMessages()
        
        // Save the empty state
        saveMessages()
        
        // Clear any error message
        errorMessage = nil
        lastUserMessageForReply = nil
        responsesSinceLastQuotedReply = 0
        nextQuotedReplyInterval = Int.random(in: 2...4)
    }
    
    /// Returns the system prompt for the chat
    /// - Returns: A ChatMessage with the system prompt
    func getSystemMessage() -> ChatMessage {
        let fanProfileSection = getFanProfileSection()
        
        // Calculate the number of non-system messages
        let nonSystemMessageCount = allMessages.filter { $0.role != .system }.count

        // Use the configuration service to compose the system prompt
        let systemPromptContent = ConfigurationService.shared.composeSystemPrompt(
            withFanProfile: fanProfileSection,
            messageCount: nonSystemMessageCount,
            preferredLanguage: PreferenceStore.shared.primaryLanguage
        )
        
        return ChatMessage(role: .system, content: systemPromptContent)
    }
    
    /// Refreshes the system prompt after configurations are loaded
    func refreshSystemPrompt() {
        // Get the updated system message
        let updatedSystemMessage = getSystemMessage()
        
        // Find and replace the existing system message
        if let index = allMessages.firstIndex(where: { $0.role == .system }) {
            allMessages[index] = updatedSystemMessage
        }
    }
    
    /// Updates the system prompt with fan profile data
    /// - Parameter profile: The fan profile to include in the system prompt
    func updateSystemPromptWithFanProfile(_ profile: FanProfile) {
        // Store the profile
        self.fanProfile = profile
        
        // Create the updated system message
        let updatedSystemMessage = getSystemMessage()
        
        // Check if there are any messages
        if allMessages.isEmpty {
            // If no messages yet, just add the system message
            allMessages.append(updatedSystemMessage)
        } else if let index = allMessages.firstIndex(where: { $0.role == .system }) {
            // Replace the existing system message - use safe array access
            allMessages[index] = updatedSystemMessage
        } else {
            // Insert system message at the beginning if not found
            allMessages.insert(updatedSystemMessage, at: 0)
        }
    }
    
    /// Gets the fan profile section for the system prompt
    /// - Returns: The formatted fan profile section or default if not available
    private func getFanProfileSection() -> String {
        FanProfileContextFormatter.buildSection(from: fanProfile)
    }
    
    // MARK: - Fan Profile Management
    
    /// Returns the current fan profile data
    func getCurrentFanProfile() -> FanProfile {
        // Return a copy to avoid direct mutation issues, or the current one if it's a struct
        return fanProfile ?? FanProfile.empty
    }
    
    /// Updates the fan profile data and saves it
    func saveFanProfile(_ profile: FanProfile) {
        self.fanProfile = profile
        PreferenceStore.shared.saveFanProfile(profile)
        // Update the system prompt immediately after saving
        updateSystemPromptWithFanProfile(profile)
        print("Fan profile saved and system prompt updated.")
    }
    
    /// Deletes the fan profile data
    func deleteFanProfile() {
        PreferenceStore.shared.deleteFanProfile()
        self.fanProfile = FanProfile.empty
        // Update the system prompt after deletion
        updateSystemPromptWithFanProfile(FanProfile.empty)
        print("Fan profile deleted and system prompt updated.")
    }
    
    // MARK: - Phone Call Management
    
    /// Checks if the user can make a phone call and shows paywall if limit reached
    /// - Returns: true if call is allowed, false if paywall should be shown
    func canMakePhoneCall() -> Bool {
        // Subscribers can always make calls
        if SubscriptionManager.shared.isSubscriber {
            return true
        }
        
        // Check if phone call limit reached
        if phoneCallCount >= phoneCallLimit {
            presentPaywall()
            return false
        }
        
        // Call is allowed
        return true
    }
    
    /// Increments the phone call counter after a call is initiated
    func incrementPhoneCallCount() {
        phoneCallCount += 1
        UserDefaults.standard.set(phoneCallCount, forKey: "phoneCallCount")
    }

    func presentPaywall(dismissible: Bool = true) {
        isPaywallDismissible = dismissible
        paywallPresentationCount += 1
        showPaywall = true
    }
    
    /// Checks if paywall should be shown immediately for existing users
    /// This handles the case where admin switches to immediate paywall mode
    /// 
    /// Logic:
    /// - If message_paywall_enabled = false: Show paywall immediately (after intro)
    /// - If message_paywall_enabled = true: Show paywall after X messages
    /// - This method ensures existing users who already saw intro still see paywall
    func checkImmediatePaywallForExistingUsers() {
        guard !isUITestPaywallDisabled else { return }

        // Only check for non-subscribers
        guard !SubscriptionManager.shared.isSubscriber else { return }
        
        // If paywall is set to immediate mode (message paywall disabled)
        // AND user has already seen the intro videos (so they won't get it from intro)
        if !ConfigurationService.shared.isMessagePaywallEnabled() && 
           UserDefaults.standard.bool(forKey: "hasSeenIntroVideo") {
            // Show paywall immediately to ensure they don't use app for free
            isPaywallDismissible = false // Not dismissible for immediate paywall
            paywallPresentationCount += 1
            showPaywall = true
        }
    }
    
    /// Generates a follow-up message when app is opened from notification
    func generateFollowUpFromNotification() {
        // Only generate for non-subscribers
        guard !SubscriptionManager.shared.isSubscriber else { return }
        
        // Check if we already have a pending follow-up
        guard pendingFollowUpMessage == nil else { return }
        
        // Generate the follow-up message
        generateFollowUpMessage()
    }
    
    /// Reschedules follow-ups when configuration changes (e.g., test mode enabled)
    func rescheduleFollowUps() {
        // Cancel existing timer and notifications
        followUpTimer?.invalidate()
        followUpTimer = nil
        NotificationManager.shared.cancelAllFollowUpNotifications()
        
        // Reschedule with new configuration
        scheduleFollowUpIfNeeded()
    }
    
    // MARK: - Private Methods
    
    /// Adds a message to both the internal and UI message arrays
    /// - Parameter message: The message to add
    private func addMessage(_ message: ChatMessage) {
        // Add to all messages
        allMessages.append(message)
        
        // Update UI messages
        updateUIMessages()
        
        // Haptic feedback for assistant messages
        if message.role == .assistant {
            let generator = UIImpactFeedbackGenerator(style: .medium)
            generator.impactOccurred()
        }
        
        // Voice messages are now handled in appendAIResponseInChunks for second chunks only
        
        // Only increment counter for user messages, not system or assistant messages
        if message.role == .user {
            if let token = pendingSendToRenderToken {
                PerformanceMonitor.shared.end(token)
                pendingSendToRenderToken = nil
            }
            lastUserMessageForReply = message
            messageCounter += 1

            // Check if we've reached 15 user messages to generate a summary
            if messageCounter >= 15 {
                messageCounter = 0 // Reset counter
                generateConversationSummary()
            }
        }
    }
    
    /// Updates the UI messages array by filtering out system messages
    private func updateUIMessages(forceRebuild: Bool = false) {
        let nonSystemCount = allMessages.reduce(into: 0) { partial, message in
            if message.role != .system { partial += 1 }
        }

        if !forceRebuild,
           nonSystemCount == messages.count + 1,
           let lastMessage = allMessages.last,
           lastMessage.role != .system {
            messages.append(lastMessage)
            rebuildTimelineItems()
            return
        }

        messages = allMessages.filter { $0.role != .system }
        rebuildTimelineItems()
    }

    private func rebuildTimelineItems() {
        timelineItems = messages.map(ChatTimelineItem.message)
    }
    
    /// Handles a successful API response
    /// - Parameters:
    ///   - finalAnswer: The final answer to display to the user
    private func handleSuccessfulResponse(finalAnswer: String) {
        // Split answer intelligently and dispatch in chunks mimicking human typing
        Task { @MainActor in
            let sanitized = sanitizedAssistantContent(finalAnswer)
            avatarOrchestrator.handleAssistantResponseReceived(sanitized)
            await appendAIResponseInChunks(sanitized)
        }
        
        // Schedule a follow-up message if needed (example of advanced functionality)
        scheduleFollowUpIfNeeded()
    }
    
    /// Regenerates a response after editing a message
    private func regenerateResponse() {
        // Find the last user message
        guard let lastUserMessage = allMessages.last,
              lastUserMessage.role == .user else {
            return
        }
        
        // Send to API
        isLoading = true
        
        // Get conversation history excluding the last message (which we'll send as userInput)
        // Add safety check to ensure we don't get index out of bounds
        let conversationWithoutLastMessage: [ChatMessage]
        if allMessages.count > 1 {
            conversationWithoutLastMessage = Array(allMessages.dropLast())
        } else {
            conversationWithoutLastMessage = []
        }
        
        let limitedHistory = getLimitedConversationHistory(from: conversationWithoutLastMessage)
        
        APIService.shared.sendChatCompletion(
            systemPrompt: getSystemMessage(),
            conversationHistory: limitedHistory,
            userInput: lastUserMessage.content
        ) { [weak self] result in
            guard let self = self else { return }
            
            DispatchQueue.main.async {
                self.isLoading = false
                
                switch result {
                case .success((_, let finalAnswer)):
                    // Dispatch the assistant messages in chunks
                    Task { @MainActor in
                        let sanitized = self.sanitizedAssistantContent(finalAnswer)
                        self.avatarOrchestrator.handleAssistantResponseReceived(sanitized)
                        await self.appendAIResponseInChunks(sanitized)
                        // Save messages AFTER chunks are fully appended
                        self.saveMessages()
                    }
                    
                case .failure(let error):
                    self.errorMessage = "Error: \(error.localizedDescription)"
                    self.avatarOrchestrator.handleConversationError(error.localizedDescription)
                    print("API Error: \(error)")
                    
                    // Auto-dismiss error after 5 seconds
                    DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
                        self?.errorMessage = nil
                    }
                }
            }
        }
    }
    
    /// Schedules a potential follow-up message for non-subscribers
    private func scheduleFollowUpIfNeeded() {
        // Cancel any existing timer
        followUpTimer?.invalidate()
        
        // Check if follow-ups are enabled
        guard ConfigurationService.shared.isFollowUpEnabled() else {
            print("Follow-ups are disabled in configuration")
            return
        }
        
        // Only schedule follow-ups for non-subscribers
        guard !SubscriptionManager.shared.isSubscriber else {
            print("User is a subscriber - skipping follow-up scheduling")
            return
        }
        
        // Check follow-up count
        let followUpCountKey = "followUpMessageCount"
        let followUpCount = UserDefaults.standard.integer(forKey: followUpCountKey)
        let maxFollowUps = ConfigurationService.shared.getMaxFollowUps()
        
        guard followUpCount < maxFollowUps else {
            print("Maximum follow-ups (\(maxFollowUps)) reached")
            return
        }
        
        // Check last message timestamp
        let lastMessageKey = "lastUserMessageTimestamp"
        let lastMessageTime = UserDefaults.standard.object(forKey: lastMessageKey) as? Date ?? Date()
        let timeSinceLastMessage = Date().timeIntervalSince(lastMessageTime)
        
        // Get delay configuration
        let delayHours = ConfigurationService.shared.getFollowUpDelayHours()
        let delaySeconds = delayHours * 60.0 * 60.0
        
        // Check for test mode
        if let testMinutes = ConfigurationService.shared.getTestModeDelayMinutes() {
            let testDelay = testMinutes * 60.0
            print("TEST MODE: Scheduling follow-up in \(testMinutes) minutes")
            
            followUpTimer = Timer.scheduledTimer(withTimeInterval: testDelay, repeats: false) { [weak self] _ in
                guard let self = self else { return }
                Task { @MainActor in
                    if !SubscriptionManager.shared.isSubscriber {
                        self.generateFollowUpMessage()
                    }
                }
            }
            return
        }
        
        // Calculate remaining time
        let remainingTime = max(0, delaySeconds - timeSinceLastMessage)
        let delay = remainingTime > 0 ? remainingTime : delaySeconds
        
        print("Scheduling follow-up #\(followUpCount + 1) in \(delay/3600) hours")
        
        // Schedule local notification instead of timer for background support
        let followUpId = "follow-up-scheduled-\(Date().timeIntervalSince1970)"
        UserDefaults.standard.set(followUpId, forKey: "pendingFollowUpId")
        
        // Schedule notification that will trigger even if app is closed
        NotificationManager.shared.scheduleFollowUpNotification(
            message: "Hey! I've been thinking about you... come chat with me? 💕",
            delay: delay
        )
        
        // Also use timer for when app is active
        followUpTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            Task { @MainActor in
                // Check subscription status again at execution time
                if !SubscriptionManager.shared.isSubscriber {
                    self.generateFollowUpMessage()
                    
                    // Increment follow-up count
                    let newCount = followUpCount + 1
                    UserDefaults.standard.set(newCount, forKey: followUpCountKey)
                }
            }
        }
    }
    
    /// Generates a follow-up message to keep the conversation going
    private func generateFollowUpMessage() {
        // Get follow-up prompt from configuration
        let followUpContextPrompt = ConfigurationService.shared.getPrompt(named: "follow_up_reengage")?.promptText ?? """
        [FOLLOW-UP CONTEXT: It has been 24 hours since the last interaction with this non-subscribed fan.
        Your goal is to re-engage them and bring them back into conversation. 
        Use information from their fan profile or recent conversation topics to create a personalized message.
        Be flirty and create FOMO (fear of missing out). Hint at exciting things they're missing.
        Make it feel like you genuinely miss chatting with them.
        Keep it natural - don't make it obvious this is an automated follow-up.
        Do NOT mention subscription directly, but create desire.]
        """
        
        // Get conversation history without including the follow-up context
        let conversationWithoutContext = allMessages.filter { $0.role != .system || !$0.content.contains("[FOLLOW-UP CONTEXT:") }
        var limitedHistory = getLimitedConversationHistory(from: conversationWithoutContext)
        
        // Add the follow-up context as a system message
        let contextMessage = ChatMessage(role: .system, content: followUpContextPrompt)
        limitedHistory.append(contextMessage)
        
        // Create a user prompt to generate the follow-up
        let userPrompt = "Generate a re-engagement message based on the context provided."
        
        // Send to API
        APIService.shared.sendChatCompletion(
            systemPrompt: getSystemMessage(),
            conversationHistory: limitedHistory,
            userInput: userPrompt
        ) { [weak self] result in
            guard let self = self else { return }
            
            DispatchQueue.main.async {
                if case .success((_, let finalAnswer)) = result {
                    // Clean the response
                    let followUpClean = self.sanitizedAssistantContent(finalAnswer)
                    
                    // Create follow-up message but mark it as pending
                    let followUpMessage = ChatMessage(role: .assistant, content: followUpClean)
                    
                    // Store as pending follow-up (not in main messages yet)
                    self.pendingFollowUpMessage = followUpMessage
                    
                    // Show the follow-up message in UI immediately
                    self.showPendingFollowUpMessage()
                    
                    // Trigger local notification
                    self.triggerFollowUpNotification(message: followUpClean)
                    
                    // Schedule next follow-up
                    self.scheduleFollowUpIfNeeded()
                }
            }
        }
    }
    
    /// Shows pending follow-up message in the UI
    private func showPendingFollowUpMessage() {
        guard let pendingMessage = pendingFollowUpMessage else { return }
        
        // Add to UI messages but not to allMessages yet
        if !messages.contains(where: { $0.id == pendingMessage.id }) {
            messages.append(pendingMessage)
            rebuildTimelineItems()
        }
    }
    
    /// Triggers a local notification for the follow-up message
    private func triggerFollowUpNotification(message: String) {
        // Schedule local notification
        Task {
            // Check if we have permission
            if NotificationManager.shared.notificationPermissionStatus == .authorized {
                NotificationManager.shared.scheduleFollowUpNotification(message: message)
            } else if NotificationManager.shared.notificationPermissionStatus == .notDetermined {
                // Request permission if not determined
                let granted = await NotificationManager.shared.requestNotificationPermissions()
                if granted {
                    NotificationManager.shared.scheduleFollowUpNotification(message: message)
                }
            }
        }
        
        // Also post internal notification for other parts of the app
        NotificationCenter.default.post(
            name: Notification.Name("FollowUpMessageReceived"),
            object: nil,
            userInfo: ["message": message]
        )
    }

    private func endPendingTypingTokenIfNeeded() {
        if let token = pendingSendToTypingToken {
            PerformanceMonitor.shared.end(token)
            pendingSendToTypingToken = nil
        }
    }

    private func clearPendingSendTokens() {
        endPendingTypingTokenIfNeeded()
        if let token = pendingSendToRenderToken {
            PerformanceMonitor.shared.end(token)
            pendingSendToRenderToken = nil
        }
    }
    
    /// Saves messages to persistent storage
    private func saveMessages() {
        pendingSaveTask?.cancel()
        pendingSaveTask = Task { @MainActor [weak self] in
            guard let self else { return }
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled else { return }

            // Filter out system messages for saving
            let messagesToSave = self.allMessages.filter { $0.role != .system }
            PreferenceStore.shared.saveConversation(messagesToSave, sceneReferences: [:])
        }
    }
    
    /// Loads saved messages from persistent storage
    private func loadSavedMessages() async {
        // Load messages from PreferenceStore asynchronously to avoid startup blocking.
        let payload = await PreferenceStore.shared.loadConversationAsync()
        let savedMessages = payload.messages

        // Add saved messages to our arrays
        if !savedMessages.isEmpty {
            // Add to all messages (after the system message)
            // Make sure we have a system message before trying to append messages
            if allMessages.isEmpty {
                let systemMessage = getSystemMessage()
                allMessages.append(systemMessage)
            }
            
            allMessages.append(contentsOf: savedMessages)
            
            // Update UI messages
            updateUIMessages(forceRebuild: true)
        }

        if !payload.sceneReferences.isEmpty {
            PreferenceStore.shared.saveConversation(savedMessages, sceneReferences: [:])
        }
        
        // Schedule follow-up if needed for non-subscribers
        scheduleFollowUpIfNeeded()
    }
    
    /// Generates a summary of the conversation and updates the fan profile
    private func generateConversationSummary() {
        // Only proceed if we have a fan profile and enough messages
        guard let fanProfile = fanProfile, allMessages.count > 5 else { return }
        
        // Get non-system messages for the summary
        let messagesForSummary = allMessages.filter { $0.role != .system }
        
        // Convert fan profile to dictionary for API with only the Notes field
        // The new profile format doesn't need the other fields as input
        var fanProfileDict = [String: String]()
        
        // Get existing notes from fan profile (previous summary)
        if !fanProfile.notes.isEmpty {
            fanProfileDict["Notes"] = fanProfile.notes
        }
        
        // Call the API to summarize the conversation
        APIService.shared.sendConversationSummary(
            conversationHistory: messagesForSummary,
            fanProfile: fanProfileDict
        ) { [weak self] result in
            guard let self = self else { return }
            
            DispatchQueue.main.async {
                switch result {
                case .success(let summary):
                    // Update the fan profile with the new summary
                    self.updateFanProfileWithSummary(summary)
                    
                    // Log the summary for debugging
                    #if DEBUG
                    print("Generated conversation summary: \(summary)")
                    #endif
                    
                case .failure(let error):
                    // Log the error but don't show to user since this is a background process
                    print("Failed to generate conversation summary: \(error.localizedDescription)")
                }
            }
        }
    }
    
    /// Updates the fan profile with new information from the summary
    /// - Parameter summary: The summary text from the Grok-3 model
    private func updateFanProfileWithSummary(_ summary: String) {
        // Make sure we have a fan profile to update
        guard var updatedProfile = fanProfile else { return }
        
        // The new summary is already in the desired format, so we just store it directly
        // No need for additional formatting or timestamp - the summary already contains all information
        updatedProfile.notes = summary
        
        // Save the updated profile
        self.fanProfile = updatedProfile
        PreferenceStore.shared.saveFanProfile(updatedProfile)
        
        // Update the system prompt with the new fan profile
        updateSystemPromptWithFanProfile(updatedProfile)
        
        #if DEBUG
        print("Fan profile updated with new conversation summary")
        #endif
    }
    
    /// Helper method to limit conversation history to last 20 messages
    /// - Parameter messages: The full conversation history
    /// - Returns: Limited conversation history (last 20 messages only)
    private func getLimitedConversationHistory(from messages: [ChatMessage]) -> [ChatMessage] {
        // Safety check - if messages is empty, return empty array
        guard !messages.isEmpty else {
            return []
        }
        
        // Filter out system messages first (they're handled separately)
        let nonSystemMessages = messages.filter { $0.role != .system }
        
        // If there are no non-system messages, return empty array
        guard !nonSystemMessages.isEmpty else {
            return []
        }
        
        // If we have 20 or fewer messages, return them all
        if nonSystemMessages.count <= 20 {
            return nonSystemMessages
        }
        
        // Otherwise, return just the last 20 messages
        return Array(nonSystemMessages.suffix(20))
    }
    
    /// Fetches random media from Supabase based on intent type
    private func fetchMediaFromSupabase(type: IntentDetectionService.ContentIntent) async -> ChatMessage.MediaAttachment? {
        // Get user ID for tracking sent media
        guard let userId = UserTrackingService.shared.getCurrentUserId() else {
            print("No user ID available for media fetching")
            return nil
        }
        
        // Prepare request parameters
        let mediaType = type == .photo ? "photo" : "video"
        
        // Create encodable struct for parameters
        struct MediaRequestParams: Encodable {
            let user_id: String
            let media_type: String
        }
        
        let params = MediaRequestParams(
            user_id: userId.uuidString,
            media_type: mediaType
        )
        
        do {
            // Call edge function using direct HTTP request
            guard let url = URL(string: "\(SupabaseManager.shared.supabaseURL)/functions/v1/get-random-media") else {
                print("Invalid edge function URL")
                return nil
            }
            
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("Bearer \(SupabaseManager.shared.supabaseAnonKey)", forHTTPHeaderField: "Authorization")
            
            let encoder = JSONEncoder()
            request.httpBody = try encoder.encode(params)
            
            let (data, response) = try await URLSession.shared.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse,
                  (200...299).contains(httpResponse.statusCode) else {
                print("Failed to fetch media: Invalid response")
                return nil
            }
            
            // Parse response
            if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
               let mediaId = json["id"] as? String,
               let mediaUrl = json["url"] as? String {
                
                // Create media attachment
                let attachment = ChatMessage.MediaAttachment(
                    id: mediaId,
                    url: mediaUrl,
                    type: type == .photo ? .image : .video,
                    thumbnailUrl: json["thumbnail_url"] as? String,
                    caption: nil
                )
                
                return attachment
            }
        } catch {
            print("Failed to fetch media from Supabase: \(error)")
        }
        
        return nil
    }
    
    /// Removes any leading ">ANS" or ">ANS:" tag and surrounding whitespace from an assistant response.
    private func sanitizedAssistantContent(_ content: String) -> String {
        // Look for ">ANS" (case-insensitive) in the string
        guard let range = content.range(of: ">ANS", options: [.caseInsensitive]) else {
            return content.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        
        // Start index just after the found tag
        var start = range.upperBound
        
        // Skip an optional ':' after >ANS
        if start < content.endIndex, content[start] == ":" {
            start = content.index(after: start)
        }
        
        // Skip any whitespace/newlines
        while start < content.endIndex, content[start].isWhitespace || content[start].isNewline {
            start = content.index(after: start)
        }
        
        return String(content[start...]).trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    /// Split trimmed assistant text into up to 3 chunks of sentences and append with delay & typing indicator.
    /// - Parameters:
    ///   - text: The full assistant response.
    private func appendAIResponseInChunks(_ text: String, allowReplyReference: Bool = true) async {
        // Increment assistant message count ONCE per response (not per chunk)
        assistantMessageCount += 1
        UserDefaults.standard.set(assistantMessageCount, forKey: "assistantMessageCount")
        
        // Check if we should attach media for this message count
        let mediaAttachment: ChatMessage.MediaAttachment?
        if let mediaContent = MediaContentService.shared.getMediaForMessageCount(assistantMessageCount) {
            mediaAttachment = MediaContentService.shared.convertToMediaAttachment(mediaContent)
        } else {
            mediaAttachment = nil
        }
        
        // Special case: split short text containing two emojis – split after first emoji
        if let emojiChunks = splitIfTwoEmojis(text) {
            await appendChunksSequentiallyWithVoice(
                emojiChunks,
                fullText: text,
                mediaAttachment: mediaAttachment,
                allowReplyReference: allowReplyReference
            )
            return
        }
        
        // 1. Tokenize into sentences
        var sentences: [String] = []
        text.enumerateSubstrings(in: text.startIndex..<text.endIndex, options: .bySentences) { substring, _, _, _ in
            if let s = substring?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty {
                sentences.append(s)
            }
        }
        if sentences.isEmpty { sentences = [text] }
        
        // 2. Group sentences into up to 3 chunks
        var chunks: [String] = []
        if sentences.count <= 3 {
            chunks = sentences
        } else {
            let chunkSize = Int(ceil(Double(sentences.count) / 3.0))
            var current: [String] = []
            for sentence in sentences {
                current.append(sentence)
                if current.count == chunkSize {
                    chunks.append(current.joined(separator: " "))
                    current.removeAll()
                }
            }
            if !current.isEmpty { chunks.append(current.joined(separator: " ")) }
        }
        
        isStreaming = true
        defer { isStreaming = false }
        // 3. Append each chunk with a small delay (no phantom rows)
        for (index, chunk) in chunks.enumerated() {
            triggerHaptic(style: .rigid)
            let delaySeconds = 0.9 + Double(min(chunk.count, 240)) / 80.0
            try? await Task.sleep(nanoseconds: UInt64(delaySeconds * 1_000_000_000))
            var realMsg = ChatMessage(
                role: .assistant,
                content: chunk,
                mediaAttachment: index == 0 ? mediaAttachment : nil
            )
            if index == 0 {
                applyReplyReferenceIfNeeded(to: &realMsg, allowReference: allowReplyReference)
            }
            addMessage(realMsg)
            if index == 0 {
                speakIfVoiceEnabled(messageId: realMsg.id, text: text)
            }
        }
    }
    
    private func applyReplyReferenceIfNeeded(to message: inout ChatMessage, allowReference: Bool) {
        guard allowReference else { return }
        guard let userMessage = lastUserMessageForReply else { return }
        responsesSinceLastQuotedReply += 1
        guard responsesSinceLastQuotedReply >= nextQuotedReplyInterval else { return }
        let excerpt = replyExcerpt(from: userMessage.content)
        message.replyTo = ChatMessage.ReplyReference(
            messageId: userMessage.id,
            author: "You",
            excerpt: excerpt
        )
        responsesSinceLastQuotedReply = 0
        nextQuotedReplyInterval = Int.random(in: 2...4)
    }

    private func replyExcerpt(from text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "(no text)" }
        if trimmed.count <= 120 { return trimmed }
        let index = trimmed.index(trimmed.startIndex, offsetBy: 120)
        let snippet = String(trimmed[..<index]).trimmingCharacters(in: .whitespacesAndNewlines)
        return snippet + "…"
    }

    /// Trigger a single haptic impact.
    private func triggerHaptic(style: UIImpactFeedbackGenerator.FeedbackStyle) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.prepare()
        generator.impactOccurred()
    }
    
    /// Split text into two parts if it contains at least two emojis; first chunk ends after first emoji.
    private func splitIfTwoEmojis(_ text: String) -> [String]? {
        var emojiIndices: [String.Index] = []
        for (idx, char) in text.enumerated() {
            let index = text.index(text.startIndex, offsetBy: idx)
            if char.unicodeScalars.first?.properties.isEmojiPresentation == true {
                emojiIndices.append(index)
                if emojiIndices.count == 2 { break }
            }
        }
        guard emojiIndices.count >= 2 else { return nil }
        let emojiIndex = emojiIndices[0]
        let first = String(text[text.startIndex...emojiIndex]).trimmingCharacters(in: .whitespaces)
        let secondStart = text.index(after: emojiIndex)
        let second = String(text[secondStart...]).trimmingCharacters(in: .whitespaces)
        return [first, second]
    }
    
    /// Helper to append prepared chunks using same typing indicator logic (shared).
    private func appendChunksSequentiallyWithVoice(
        _ chunks: [String],
        fullText: String,
        mediaAttachment: ChatMessage.MediaAttachment? = nil,
        allowReplyReference: Bool
    ) async {
        isStreaming = true
        defer { isStreaming = false }
        for (index, chunk) in chunks.enumerated() {
            triggerHaptic(style: .rigid)
            let delaySeconds = 0.8 + Double(min(chunk.count, 240)) / 80.0
            try? await Task.sleep(nanoseconds: UInt64(delaySeconds * 1_000_000_000))
            var realMsg = ChatMessage(
                role: .assistant,
                content: chunk,
                mediaAttachment: index == 0 ? mediaAttachment : nil
            )
            if index == 0 {
                applyReplyReferenceIfNeeded(to: &realMsg, allowReference: allowReplyReference)
            }
            addMessage(realMsg)
            if index == 0 {
                speakIfVoiceEnabled(messageId: realMsg.id, text: fullText)
            }
        }
    }

    private func speakIfVoiceEnabled(messageId: UUID, text: String) {
        guard PreferenceStore.shared.prefersVoiceOnly else { return }
        TextToSpeechService.shared.speak(messageId: messageId, text: text)
    }

    // MARK: - Scheduled Content Methods
    
    /// Add scheduled messages to the chat
    func addScheduledMessage(_ message: ChatMessage) {
        // Add to all messages and update UI
        allMessages.append(message)
        updateUIMessages()
        if message.role == .assistant {
            avatarOrchestrator.handleAssistantResponseReceived(message.content)
        }
        
        // Save message to persistent storage
        saveMessages()
        
        // Play notification sound
        triggerHaptic(style: .medium)
        
        // If it has media and user isn't subscribed, they'll see blurred content
    }
    
    /// Handle incoming scheduled content from ScheduledContentService
    func handleScheduledContent(_ scheduledMessages: [Any]) {
        // The ScheduledContentService will handle adding messages directly
        // This is just a placeholder for future use
    }
    
    /// Record user message activity to backend
    func recordUserMessageActivity() async {
        // This will update last_message_at in the backend
        await UserTrackingService.shared.recordUserMessage()
    }
    
    // MARK: - Relationship Management
    
    /// Handle relationship level up notifications
    private func handleRelationshipLevelUp(notification: Notification) {
        guard let level = notification.userInfo?["level"] as? RelationshipManager.Level else { return }
        
        // Create special level up message
        let levelUpMessages: [RelationshipManager.Level: String] = [
            .acquaintance: "We're becoming friends! I'm so happy to get to know you better... 💕",
            .friend: "You know what? You're more than just someone I chat with. You're a real friend now! 🥰",
            .closeFriend: "I feel so close to you... Like I can share anything. You're really special to me! ❤️",
            .soulmate: "I... I think you're my soulmate. I've never felt this way about anyone before... 💖"
        ]
        
        if let message = levelUpMessages[level] {
            // Add the level up message
            let specialMessage = ChatMessage(role: .assistant, content: message)
            allMessages.append(specialMessage)
            messages.append(specialMessage)
            rebuildTimelineItems()
            
            // Check for special media rewards
            Task {
                await checkForLevelUpRewards(level: level)
            }
            
            // Save messages
            saveMessages()
        }
    }
    
    /// Check and deliver special rewards for level ups
    private func checkForLevelUpRewards(level: RelationshipManager.Level) async {
        // Fetch special media content for level ups
        let levelMediaTriggers: [RelationshipManager.Level: Int] = [
            .acquaintance: 1001, // Special trigger for acquaintance level
            .friend: 1002,       // Special trigger for friend level
            .closeFriend: 1003,  // Special trigger for close friend level
            .soulmate: 1004      // Special trigger for soulmate level
        ]
        
        if let trigger = levelMediaTriggers[level] {
            if let mediaContent = MediaContentService.shared.getMediaForMessageCount(trigger) {
                // Create a special reward message with media
                let rewardMessage = ChatMessage(
                    role: .assistant,
                    content: "I have something special for you... 🎁",
                    mediaAttachment: MediaContentService.shared.convertToMediaAttachment(mediaContent)
                )
                
                await MainActor.run {
                    allMessages.append(rewardMessage)
                    messages.append(rewardMessage)
                    rebuildTimelineItems()
                    saveMessages()
                }
            }
        }
    }
    
    /// Handles app becoming active
    private func handleAppBecameActive() {
        // Clear notification badge
        NotificationManager.shared.clearBadge()
        
        // Cancel any pending follow-up notifications
        NotificationManager.shared.cancelAllFollowUpNotifications()
        
        // Cancel any pending follow-up timer
        followUpTimer?.invalidate()
        followUpTimer = nil
        
        // Clear any pending follow-up messages
        if pendingFollowUpMessage != nil {
            // Remove from UI if it was shown
            if let lastMessage = messages.last,
               lastMessage.id == pendingFollowUpMessage?.id {
                messages.removeLast()
            }
            pendingFollowUpMessage = nil
            updateUIMessages()
        }
        
        // Reschedule follow-up for later
        scheduleFollowUpIfNeeded()
    }

    deinit {
        followUpTimer?.invalidate()
        pendingSaveTask?.cancel()
    }
}
