import Foundation
import SwiftUI

/// Manages the AI assistant's mood based on user interaction
@MainActor
class MoodManager: ObservableObject {
    static let shared = MoodManager()
    
    // MARK: - Mood States
    enum Mood {
        case happy
        case missingYou
        case thinkingOfYou
        
        var text: String {
            switch self {
            case .happy:
                return AppPrimaryLanguage.currentResolved.moodHappyText
            case .missingYou:
                return AppPrimaryLanguage.currentResolved.moodMissingText
            case .thinkingOfYou:
                return AppPrimaryLanguage.currentResolved.moodThinkingText
            }
        }
        
        var color: Color {
            switch self {
            case .happy:
                return .green
            case .missingYou:
                return Color.orange
            case .thinkingOfYou:
                return Color.blue
            }
        }
        
        var gradient: [Color] {
            switch self {
            case .happy:
                return [.green, .green.opacity(0.6)]
            case .missingYou:
                return [Color.orange, Color.orange.opacity(0.6)]
            case .thinkingOfYou:
                return [Color.blue, Color.blue.opacity(0.6)]
            }
        }
    }
    
    // MARK: - Published Properties
    @Published var currentMood: Mood = .happy
    
    // MARK: - Private Properties
    private let lastMessageKey = "LastUserMessageTimestamp"
    private let messageCountForResetKey = "MessageCountForMoodReset"
    private var moodUpdateTimer: Timer?
    
    // MARK: - Initialization
    private init() {
        // Check mood on initialization
        updateMoodBasedOnLastMessage()
        
        // Set up timer to check mood periodically (every hour)
        setupMoodUpdateTimer()
    }
    
    // MARK: - Public Methods
    
    /// Records that a user message was sent
    func recordUserMessage() {
        // Save current timestamp
        UserDefaults.standard.set(Date(), forKey: lastMessageKey)
        
        // Check if we need to reset mood to happy
        let messageCount = UserDefaults.standard.integer(forKey: messageCountForResetKey)
        
        if currentMood != .happy {
            if messageCount >= 2 {
                // Reset to happy after 3 messages
                currentMood = .happy
                UserDefaults.standard.set(0, forKey: messageCountForResetKey)
            } else {
                // Increment message count
                UserDefaults.standard.set(messageCount + 1, forKey: messageCountForResetKey)
            }
        } else {
            // Reset counter if already happy
            UserDefaults.standard.set(0, forKey: messageCountForResetKey)
        }
    }
    
    /// Updates mood based on the last message timestamp
    func updateMoodBasedOnLastMessage() {
        guard let lastMessageDate = UserDefaults.standard.object(forKey: lastMessageKey) as? Date else {
            // No previous messages, stay happy
            currentMood = .happy
            return
        }
        
        let timeSinceLastMessage = Date().timeIntervalSince(lastMessageDate)
        let hoursSinceLastMessage = timeSinceLastMessage / 3600
        
        // Determine mood based on time elapsed
        if hoursSinceLastMessage >= 48 {
            // 2+ days: missing you
            currentMood = .missingYou
        } else if hoursSinceLastMessage >= 24 {
            // 1+ day: thinking of you
            currentMood = .thinkingOfYou
        } else {
            // Less than 1 day: happy
            currentMood = .happy
        }
    }
    
    // MARK: - Private Methods
    
    private func setupMoodUpdateTimer() {
        // Update mood every hour
        moodUpdateTimer = Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { _ in
            Task { @MainActor in
                self.updateMoodBasedOnLastMessage()
            }
        }
    }
}
