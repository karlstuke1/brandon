import Foundation
import Combine

/// Service responsible for detecting user intent for photo/video requests
@MainActor
class IntentDetectionService: ObservableObject {
    static let shared = IntentDetectionService()
    
    private let apiService = APIService.shared
    private let configService = ConfigurationService.shared
    private var cancellables = Set<AnyCancellable>()
    
    /// Possible intents that can be detected
    enum ContentIntent: String {
        case photo = "photo"
        case video = "video"
        case none = "none"
    }
    
    /// Get the intent detection prompt from configuration service
    private var intentSystemPrompt: String {
        // Fetch from Supabase via ConfigurationService
        if let prompt = configService.getPrompt(named: "intent_detection")?.promptText {
            return prompt
        }
        
        // Fallback to default if not found
        return """
        You are an intent classifier for a social media personality's chat app. 
        Analyze the user's message and determine if they are requesting visual content.

        Respond with ONLY one of these three words:
        - "photo" if the user wants to see a picture/photo/selfie/pic
        - "video" if the user wants to see a video/clip/recording/vid
        - "none" if they are not requesting visual content
        """
    }
    
    private init() {}
    
    /// Detects the intent from a user message
    /// - Parameters:
    ///   - message: The user's message to analyze
    ///   - completion: Callback with the detected intent
    func detectIntent(from message: String, completion: @escaping (ContentIntent) -> Void) {
        // Create a simple conversation for intent detection
        let systemMessage = ChatMessage(role: .system, content: intentSystemPrompt)
        
        apiService.sendIntentDetection(
            systemPrompt: systemMessage,
            userInput: message
        ) { result in
            switch result {
            case .success(let response):
                // Parse the response to determine intent
                let lowercased = response.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
                
                if lowercased.contains("photo") {
                    completion(.photo)
                } else if lowercased.contains("video") {
                    completion(.video)
                } else {
                    completion(.none)
                }
                
            case .failure(let error):
                print("Intent detection failed: \(error)")
                // Default to no intent on error
                completion(.none)
            }
        }
    }
    
    /// Detects intent with async/await
    func detectIntent(from message: String) async -> ContentIntent {
        await withCheckedContinuation { continuation in
            detectIntent(from: message) { intent in
                continuation.resume(returning: intent)
            }
        }
    }
}