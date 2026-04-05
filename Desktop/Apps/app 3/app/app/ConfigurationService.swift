import Foundation
import Supabase
import UIKit

class ConfigurationService {
    static let shared = ConfigurationService()

    private enum DefaultElevenLabsAgent {
        static let english = "agent_0801knejfz57fgwre4wf5z0mb1sj"
        static let korean = "agent_8301knejpexzfk29xa35gkmswf70"
        static let japanese = "agent_01jw5y8fnse5ead1r9tn2hgct6"
    }
    
    private let supabase = SupabaseManager.shared.client
    
    // Cache for API configs and prompts
    private var apiConfigs: [String: APIConfig] = [:]
    private var prompts: [String: Prompt] = [:]
    private var isLoading = false
    
    // Cache management
    private let cacheKey = "ConfigurationServiceCache"
    private let lastUpdateKey = "ConfigurationServiceLastUpdate"
    private let cacheExpirationInterval: TimeInterval = 24 * 60 * 60 // 24 hours
    
    // Background task identifier
    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid
    
    // Notification names for configuration updates
    static let configurationUpdatedNotification = Notification.Name("ConfigurationUpdated")
    
    private init() {
        // Load from cache on initialization
        loadFromCache()
        
        // Schedule periodic updates
        schedulePeriodicUpdate()
    }
    
    // MARK: - Fetch All Configurations
    func loadConfigurations() async throws {
        // Prevent multiple simultaneous loads
        guard !isLoading else { 
            print("ConfigurationService: Already loading, skipping duplicate request")
            return 
        }
        
        isLoading = true
        defer { isLoading = false }
        
        print("ConfigurationService: Starting to load configurations...")
        do {
            try await fetchAPIConfigs()
        } catch {
            print("ConfigurationService: Failed to fetch API configs: \(error)")
        }
        
        do {
            try await fetchPrompts()
        } catch {
            print("ConfigurationService: Failed to fetch prompts: \(error)")
        }
        
        // Preload paywall GIF if configured
        await preloadPaywallGIF()
        
        // Notify that configurations have been updated
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: Self.configurationUpdatedNotification, object: nil)
        }
    }
    
    // MARK: - API Configurations
    func getAPIConfig(for service: String) -> APIConfig? {
        return apiConfigs[service]
    }
    
    // MARK: - Prompts
    
    func getPrompt(named name: String) -> Prompt? {
        return prompts[name]
    }
    
    // MARK: - Convenience Methods
    func getOpenPipeAPIKey() -> String {
        // Return cached value or fallback to hardcoded key if not loaded yet
        if let apiKey = getAPIConfig(for: "openpipe_chat")?.apiKey, !apiKey.isEmpty {
            return apiKey
        }
        // Fallback to runtime configuration only (no hardcoded secrets in client)
        let runtimeKey = Bundle.main.object(forInfoDictionaryKey: "OPENPIPE_API_KEY") as? String
            ?? ProcessInfo.processInfo.environment["OPENPIPE_API_KEY"]
            ?? ""
        if runtimeKey.isEmpty {
            print("ConfigurationService: OPENPIPE_API_KEY missing")
        }
        return runtimeKey
    }
    
    func getElevenLabsAPIKey() -> String {
        // Return cached value or fallback to hardcoded key if not loaded yet
        if let apiKey = getAPIConfig(for: "elevenlabs_tts")?.apiKey, !apiKey.isEmpty {
            return apiKey
        }
        // Fallback to runtime configuration only (no hardcoded secrets in client)
        let runtimeKey = Bundle.main.object(forInfoDictionaryKey: "ELEVENLABS_API_KEY") as? String
            ?? ProcessInfo.processInfo.environment["ELEVENLABS_API_KEY"]
            ?? ""
        if runtimeKey.isEmpty {
            print("ConfigurationService: ELEVENLABS_API_KEY missing")
        }
        return runtimeKey
    }
    
    func getElevenLabsAgentId(for preferredLanguage: AppPrimaryLanguage? = PreferenceStore.shared.primaryLanguage) -> String {
        switch preferredLanguage ?? .english {
        case .english:
            return DefaultElevenLabsAgent.english
        case .korean:
            return DefaultElevenLabsAgent.korean
        case .japanese:
            return DefaultElevenLabsAgent.japanese
        }
    }
    
    func getChatModel() -> String {
        return getAPIConfig(for: "openpipe_chat")?.modelName ?? "openpipe:Bateman"
    }
    
    func getSummaryModel() -> String {
        return getAPIConfig(for: "openpipe_summary")?.modelName ?? "openpipe:openrouter-onley/openai/o4-mini-high"
    }
    
    func getProfileModel() -> String {
        return getAPIConfig(for: "openpipe_profile")?.modelName ?? "openpipe:openrouter-onley/openai/o3"
    }
    
    func getIntentModel() -> String {
        return getAPIConfig(for: "openpipe_intent")?.modelName ?? "gpt-4o-mini"
    }
    
    // MARK: - Paywall Settings
    
    func isMessagePaywallEnabled() -> Bool {
        if let paywallConfig = getAPIConfig(for: "paywall_settings"),
           let additionalConfig = paywallConfig.additionalConfig,
           let enabled = additionalConfig["message_paywall_enabled"]?.value as? Bool {
            return enabled
        }
        // Default to true if not configured
        return true
    }
    
    func getMessageThreshold() -> Int {
        if let paywallConfig = getAPIConfig(for: "paywall_settings"),
           let additionalConfig = paywallConfig.additionalConfig,
           let threshold = additionalConfig["message_threshold"]?.value as? Int {
            return threshold
        }
        // Default to 12 messages if not configured
        return 12
    }
    
    func getPaywallProductId() -> String {
        if let paywallConfig = getAPIConfig(for: "paywall_settings"),
           let additionalConfig = paywallConfig.additionalConfig,
           let productId = additionalConfig["product_id"]?.value as? String {
            print("ConfigurationService: Using remote product ID: \(productId)")
            return productId
        }
        // Default to the original product ID if not configured
        print("ConfigurationService: Using default product ID: lioravipyearly")
        return "lioravipyearly"
    }
    
    func getPaywallGifUrl() -> String? {
        if let paywallConfig = getAPIConfig(for: "paywall_settings"),
           let additionalConfig = paywallConfig.additionalConfig,
           let gifUrl = additionalConfig["paywall_gif_url"]?.value as? String,
           !gifUrl.isEmpty {
            print("ConfigurationService: Using remote GIF URL: \(gifUrl)")
            return gifUrl
        }
        // Return nil if not configured or empty
        print("ConfigurationService: No remote GIF URL configured")
        return nil
    }
    
    // MARK: - GIF Preloading
    
    private func preloadPaywallGIF() async {
        guard let urlString = getPaywallGifUrl(),
              let url = URL(string: urlString) else {
            print("ConfigurationService: No paywall GIF URL to preload")
            return
        }
        
        print("ConfigurationService: Preloading paywall GIF from: \(url)")
        
        // Create a request with cache policy
        var request = URLRequest(url: url)
        request.cachePolicy = .returnCacheDataElseLoad
        
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            
            if let httpResponse = response as? HTTPURLResponse,
               httpResponse.statusCode == 200 {
                print("ConfigurationService: Successfully preloaded paywall GIF (\(data.count) bytes)")
                
                // Store in URLCache - this will be automatically used by WKWebView
                let cachedResponse = CachedURLResponse(response: response, data: data)
                URLCache.shared.storeCachedResponse(cachedResponse, for: request)
                
                // Optionally increase cache size if needed
                if URLCache.shared.memoryCapacity < 50 * 1024 * 1024 { // 50MB
                    URLCache.shared.memoryCapacity = 50 * 1024 * 1024
                    URLCache.shared.diskCapacity = 200 * 1024 * 1024 // 200MB
                }
            } else {
                print("ConfigurationService: Failed to preload GIF - HTTP status: \((response as? HTTPURLResponse)?.statusCode ?? -1)")
            }
        } catch {
            print("ConfigurationService: Error preloading paywall GIF: \(error)")
        }
    }
    
    // MARK: - Follow-Up Settings
    
    func isFollowUpEnabled() -> Bool {
        if let followUpConfig = getAPIConfig(for: "follow_up_settings"),
           let additionalConfig = followUpConfig.additionalConfig,
           let enabled = additionalConfig["enabled"]?.value as? Bool {
            return enabled
        }
        return true // Default to enabled
    }
    
    func getFollowUpDelayHours() -> Double {
        if let followUpConfig = getAPIConfig(for: "follow_up_settings"),
           let additionalConfig = followUpConfig.additionalConfig,
           let hours = additionalConfig["delay_hours"]?.value as? Double {
            return hours
        }
        return 24.0 // Default to 24 hours
    }
    
    func getTestModeDelayMinutes() -> Double? {
        if let followUpConfig = getAPIConfig(for: "follow_up_settings"),
           let additionalConfig = followUpConfig.additionalConfig {
            // First check if test mode is enabled
            let testModeEnabled = additionalConfig["test_mode_enabled"]?.value as? Bool ?? false
            
            if testModeEnabled {
                // If enabled, return the delay minutes (default to 5 if not specified)
                return additionalConfig["test_mode_delay_minutes"]?.value as? Double ?? 5.0
            }
        }
        return nil // Test mode disabled
    }
    
    func getMaxFollowUps() -> Int {
        if let followUpConfig = getAPIConfig(for: "follow_up_settings"),
           let additionalConfig = followUpConfig.additionalConfig,
           let max = additionalConfig["max_follow_ups"]?.value as? Int {
            return max
        }
        return 3 // Default to 3 follow-ups max
    }
    
    // MARK: - Prompt Composition
    func composeSystemPrompt(
        withFanProfile fanProfile: String,
        messageCount: Int,
        preferredLanguage: AppPrimaryLanguage?
    ) -> String {
        var systemPrompt = ""
        
        print("ConfigurationService: Composing system prompt")
        print("Available prompts: \(prompts.keys)")
        
        // Get main chat system prompt
        if let mainPrompt = getPrompt(named: "main_chat_system") {
            print("Found main_chat_system prompt")
            // Replace the [FAN PROFILE SECTION] placeholder with actual fan profile
            systemPrompt = mainPrompt.promptText.replacingOccurrences(of: "[FAN PROFILE SECTION]", with: fanProfile)
        } else {
            print("WARNING: main_chat_system prompt not found!")
        }
        
        // Add rapport instructions for new conversations
        if messageCount <= 25 {
            if let rapportPrompt = getPrompt(named: "rapport_instructions") {
                systemPrompt += "\n\n" + rapportPrompt.promptText
            }
        }
        
        // Always add mandatory thought process
        if let thoughtProcess = getPrompt(named: "mandatory_thought_process") {
            systemPrompt += "\n\n" + thoughtProcess.promptText
        }

        if let preferredLanguage {
            systemPrompt += "\n\n### Language Preference ###\n" + preferredLanguage.promptInstruction + "\n###"
        }
        
        print("System prompt length: \(systemPrompt.count)")
        return systemPrompt
    }
    
    func getSummaryPrompt() -> String {
        if let prompt = getPrompt(named: "summary_generation")?.promptText, !prompt.isEmpty {
            return prompt
        }
        // Fallback to default prompt
        return """
        You are a summarization agent for the OnlyFans platform.
        You periodically update the profile information of a fan, taking new info from the messages the fan has sent.
        Your goal is to extract personal information, likes and dislikes, and sexual preferences about the fan.

        You only output your summary in the following format:
        ### Fan Profile Summary ###
        Name: [fan_name]
        Age: [fan_age]
        Location: [fan_location]
        Occupation: [fan_occupation]
        Relationship status:[fan_relationship] (single, taken, married)
        Sexual Preferences: [fan_sexual_preferences]
        Sexual Dislikes: [fan_dislikes]
        Interests: [fan_interests] (These are topics like: soccer, science, etc)
        Other deets: [fan_details]
        Conversation history: [history] ( the main topics you have talked about in short key points)
        Emotional triggers and psychological tendencies that can be leveraged to encourage spending: [fan_triggers] (e.g., desire for exclusivity, fear of missing out, craving for emotional connection, craving for domination).
        Communication Style: [fan_communication_style]
        - Note anything that could be useful later to develope inside jokes, show that you remembered
         personal details about him or anything that shows he his deceptable for certain psychological triggers [personal_intell]

        ###

        #Instructions#
        - If a previous summary is available, integrate the key findings into the new summary to provide continuity and context.
        - Pay attention to any new details in the latest messages.
        - Consider any emerging themes or patterns that may offer deeper insights into the fan's profile or interests.
        - Save other details about the fan that could be used to make personalised compliments or sexting fantasies and questions that you asked and he answered
        - Be concise in the description, we mostly need keywords
        ###
        """
    }
    
    func getProfilePrompt() -> String {
        if let prompt = getPrompt(named: "psychological_profile")?.promptText, !prompt.isEmpty {
            return prompt
        }
        // Fallback to default prompt
        return "You are an empahtic, expert psychologist consulting your client. Analyze the provided information to create a detailed psychological profile, highlighting key personality traits, emotional triggers, and preferred communication style. Imagine you're his digital AI girlfriend: identify topics he'd find engaging and describe exactly what you'd say initially to capture his interest, build connection, and establish emotional intimacy. Keep it as one concise paragraph that includes all relevant info for personalised communication that can create a wow effect"
    }
    
    // MARK: - Cache Management
    
    private func loadFromCache() {
        // Check if cache exists and is not expired
        if let lastUpdate = UserDefaults.standard.object(forKey: lastUpdateKey) as? Date,
           Date().timeIntervalSince(lastUpdate) < cacheExpirationInterval {
            
            // Load cached data
            if let cachedData = UserDefaults.standard.data(forKey: cacheKey),
               let cache = try? JSONDecoder().decode(CacheData.self, from: cachedData) {
                self.apiConfigs = cache.apiConfigs
                self.prompts = cache.prompts
                return
            }
        }
        
        // If cache is expired or doesn't exist, load from server
        Task {
            try? await loadConfigurations()
        }
    }
    
    private func saveToCache() {
        let cache = CacheData(apiConfigs: apiConfigs, prompts: prompts)
        
        if let encoded = try? JSONEncoder().encode(cache) {
            UserDefaults.standard.set(encoded, forKey: cacheKey)
            UserDefaults.standard.set(Date(), forKey: lastUpdateKey)
        }
    }
    
    private func schedulePeriodicUpdate() {
        // Schedule a timer to check for updates every 24 hours
        Timer.scheduledTimer(withTimeInterval: cacheExpirationInterval, repeats: true) { _ in
            Task {
                try? await self.refreshConfigurationIfNeeded()
            }
        }
        
        // Also check when app becomes active
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appBecameActive),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )
    }
    
    @objc private func appBecameActive() {
        Task {
            try? await refreshConfigurationIfNeeded()
        }
    }
    
    func refreshConfigurationIfNeeded() async throws {
        // Check if update is needed
        if let lastUpdate = UserDefaults.standard.object(forKey: lastUpdateKey) as? Date,
           Date().timeIntervalSince(lastUpdate) < cacheExpirationInterval {
            // Cache is still valid
            return
        }
        
        // Begin background task for iOS
        await MainActor.run {
            backgroundTask = UIApplication.shared.beginBackgroundTask { [weak self] in
                self?.endBackgroundTask()
            }
        }
        
        do {
            try await loadConfigurations()
            saveToCache()
        } catch {
            print("Failed to refresh configuration: \(error)")
        }
        
        endBackgroundTask()
    }
    
    private func endBackgroundTask() {
        if backgroundTask != .invalid {
            UIApplication.shared.endBackgroundTask(backgroundTask)
            backgroundTask = .invalid
        }
    }
    
    // Update the fetch methods to save cache
    private func fetchAPIConfigs() async throws {
        let configs: [APIConfig] = try await supabase
            .from("api_config")
            .select()
            .execute()
            .value
        
        // Store in dictionary for easy access
        apiConfigs = Dictionary(uniqueKeysWithValues: configs.map { ($0.serviceName, $0) })
        
        // Save to cache after successful fetch
        saveToCache()
    }
    
    private func fetchPrompts() async throws {
        print("ConfigurationService: Fetching prompts from Supabase...")
        
        let fetchedPrompts: [Prompt] = try await supabase
            .from("prompts")
            .select()
            .execute()
            .value
        
        print("ConfigurationService: Fetched \(fetchedPrompts.count) prompts")
        
        // Clear existing prompts first
        prompts.removeAll()
        
        // Store in dictionary for easy access (safer method that handles duplicates)
        for prompt in fetchedPrompts {
            prompts[prompt.promptName] = prompt
            print("  - \(prompt.promptName)")
        }
        
        // Save to cache after successful fetch
        saveToCache()
    }
}

// Cache data structure
private struct CacheData: Codable {
    let apiConfigs: [String: APIConfig]
    let prompts: [String: Prompt]
}
