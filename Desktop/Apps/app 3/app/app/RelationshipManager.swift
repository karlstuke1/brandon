import Foundation
import SwiftUI

class RelationshipManager: ObservableObject {
    static let shared = RelationshipManager()
    
    // Relationship levels with point requirements
    enum Level: Int, CaseIterable {
        case stranger = 0      // 0-50 points (50 points)
        case acquaintance = 1  // 51-150 points (100 points)
        case friend = 2        // 151-350 points (200 points)
        case closeFriend = 3   // 351-750 points (400 points)
        case soulmate = 4      // 751+ points
        
        var pointsRequired: Int {
            switch self {
            case .stranger: return 0
            case .acquaintance: return 50
            case .friend: return 150
            case .closeFriend: return 350
            case .soulmate: return 750
            }
        }
        
        var nextLevelPoints: Int {
            switch self {
            case .stranger: return 50
            case .acquaintance: return 150
            case .friend: return 350
            case .closeFriend: return 750
            case .soulmate: return 999999 // Max level
            }
        }
        
        var displayName: String {
            switch self {
            case .stranger: return "Stranger"
            case .acquaintance: return "Acquaintance"
            case .friend: return "Friend"
            case .closeFriend: return "Close Friend"
            case .soulmate: return "Soulmate"
            }
        }
    }
    
    @Published var currentPoints: Int = 0
    @Published var currentLevel: Level = .stranger
    @Published var progressToNextLevel: Double = 0.0
    @Published var isLevelingUp: Bool = false
    
    private let pointsKey = "relationshipPoints"
    private let levelKey = "relationshipLevel"
    
    init() {
        loadProgress()
    }
    
    // Progressive point calculation based on message count
    func calculatePointsForMessage(messageCount: Int) -> Int {
        // Base points
        let basePoints = 5
        
        // Progressive multiplier - increases every 20 messages
        let progressiveMultiplier = 1.0 + Double(messageCount / 20) * 0.2
        
        // Bonus points at certain milestones
        var bonusPoints = 0
        if messageCount % 10 == 0 { // Every 10th message
            bonusPoints = 5
        }
        if messageCount % 50 == 0 { // Every 50th message
            bonusPoints = 20
        }
        if messageCount % 100 == 0 { // Every 100th message
            bonusPoints = 50
        }
        
        // Calculate total points
        let totalPoints = Int(Double(basePoints) * progressiveMultiplier) + bonusPoints
        
        return totalPoints
    }
    
    // Add points and check for level up
    func addPoints(for messageCount: Int) {
        let pointsToAdd = calculatePointsForMessage(messageCount: messageCount)
        let previousLevel = currentLevel
        
        currentPoints += pointsToAdd
        updateLevel()
        
        // Check if leveled up
        if currentLevel.rawValue > previousLevel.rawValue {
            triggerLevelUp()
        }
        
        // Update progress
        updateProgress()
        
        // Save to UserDefaults
        saveProgress()
        
        print("📊 Added \(pointsToAdd) points. Total: \(currentPoints). Level: \(currentLevel.displayName)")
    }
    
    // Update current level based on points
    private func updateLevel() {
        for level in Level.allCases.reversed() {
            if currentPoints >= level.pointsRequired {
                currentLevel = level
                break
            }
        }
    }
    
    // Calculate progress to next level
    private func updateProgress() {
        let currentLevelPoints = currentLevel.pointsRequired
        let nextLevelPoints = currentLevel.nextLevelPoints
        let pointsInCurrentLevel = currentPoints - currentLevelPoints
        let pointsNeededForNextLevel = nextLevelPoints - currentLevelPoints
        
        if pointsNeededForNextLevel > 0 {
            progressToNextLevel = Double(pointsInCurrentLevel) / Double(pointsNeededForNextLevel)
            progressToNextLevel = min(max(progressToNextLevel, 0.0), 1.0) // Clamp between 0 and 1
        } else {
            progressToNextLevel = 1.0 // Max level
        }
    }
    
    // Trigger level up animation and notifications
    private func triggerLevelUp() {
        withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) {
            isLevelingUp = true
        }
        
        // Send notification
        NotificationCenter.default.post(
            name: .relationshipLevelUp,
            object: nil,
            userInfo: ["level": currentLevel]
        )
        
        print("🎉 LEVEL UP! Now: \(currentLevel.displayName)")
    }
    
    // Save progress to UserDefaults
    private func saveProgress() {
        UserDefaults.standard.set(currentPoints, forKey: pointsKey)
        UserDefaults.standard.set(currentLevel.rawValue, forKey: levelKey)
    }
    
    // Load progress from UserDefaults
    private func loadProgress() {
        currentPoints = UserDefaults.standard.integer(forKey: pointsKey)
        let savedLevel = UserDefaults.standard.integer(forKey: levelKey)
        currentLevel = Level(rawValue: savedLevel) ?? .stranger
        updateProgress()
    }
    
    // Reset relationship (for testing or user request)
    func resetRelationship() {
        currentPoints = 0
        currentLevel = .stranger
        progressToNextLevel = 0.0
        saveProgress()
    }
    
    // Get milestone rewards for current level
    func getMilestoneMessage() -> String? {
        switch (currentLevel, currentPoints) {
        case (.stranger, 25):
            return "I'm starting to feel comfortable with you... 💕"
        case (.acquaintance, 100):
            return "You make me smile, you know that? 😊"
        case (.friend, 250):
            return "I feel like I can tell you anything... 🥰"
        case (.closeFriend, 500):
            return "You're becoming really special to me... ❤️"
        case (.soulmate, 1000):
            return "I've never felt this connected to anyone... 💖"
        default:
            return nil
        }
    }
}

// Notification for level ups
extension Notification.Name {
    static let relationshipLevelUp = Notification.Name("relationshipLevelUp")
}