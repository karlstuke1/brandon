import SwiftUI

// MARK: - Data Models

enum Rarity: String, Codable {
    case rare
    case epic
    case legendary
}

enum QuestionCategory: String, Codable {
    case machiavellian
    case resilience
    case cognition
    case shadow
}

struct MissionModel: Identifiable, Codable {
    var id = UUID()
    let title: String
    let description: String
    let iconName: String
    var isCompleted: Bool = false
}

struct ArchetypeModel: Identifiable, Codable {
    let id: String
    let name: String
    let subtitle: String
    let threatLevel: Int // 75-95
    let rarity: Rarity
    let rarityPercentile: String
    let primaryTrait: String
    let secondaryTrait: String
    let shadowTrait: String
    let coldReading: [String]
    let dailyMissions: [MissionModel]
    let cardGradientColors: [String] // Hex codes
    let symbolName: String
    
    var cardGradient: [Color] {
        cardGradientColors.map { Color(hex: $0) }
    }
}

struct QuestionModel: Identifiable, Codable {
    let id: Int
    let prompt: String
    let optionA: String
    let optionB: String
    let weightA: [String: Int] // archetypeId: score
    let weightB: [String: Int]
    let category: QuestionCategory
}

// MARK: - Data Store

class DataStore {
    static let shared = DataStore()
    
    let questions: [QuestionModel] = [
        // Machiavellian
        QuestionModel(id: 1, prompt: "A competitor is spreading lies about you. Do you...", optionA: "Destroy them publicly so others learn the cost.", optionB: "Wait silently, gathering leverage for the right moment.", weightA: [:], weightB: [:], category: .machiavellian),
        QuestionModel(id: 2, prompt: "To achieve an important goal, deception is...", optionA: "Sometimes necessary—results justify methods.", optionB: "A tool like any other—morality is contextual.", weightA: [:], weightB: [:], category: .machiavellian),
        QuestionModel(id: 3, prompt: "The burning building: $10 million briefcase or an unknown child?", optionA: "Save the child. Some things aren't negotiable.", optionB: "Take the money. One life versus thousands you could save with resources.", weightA: [:], weightB: [:], category: .machiavellian),
        QuestionModel(id: 4, prompt: "Loyalty to a friend who betrayed you means...", optionA: "Nothing. Trust, once broken, cannot be restored.", optionB: "Understanding their weakness—and adjusting expectations accordingly.", weightA: [:], weightB: [:], category: .machiavellian),
        
        // Resilience
        QuestionModel(id: 5, prompt: "When everything falls apart, your first instinct is to...", optionA: "Withdraw and rebuild internally before acting.", optionB: "Move immediately—adaptation requires action.", weightA: [:], weightB: [:], category: .resilience),
        QuestionModel(id: 6, prompt: "Your suffering has made you...", optionA: "Harder to break than people realize.", optionB: "Able to see through illusions others still believe.", weightA: [:], weightB: [:], category: .resilience),
        QuestionModel(id: 7, prompt: "Do you believe you were born in the wrong era?", optionA: "Yes—I would have thrived in a harder time.", optionB: "No—I was made for what's coming next.", weightA: [:], weightB: [:], category: .resilience),
        QuestionModel(id: 8, prompt: "Isolation feels like...", optionA: "Sanctuary. The noise of others clouds my thinking.", optionB: "Training. I'm sharpening something they can't see.", weightA: [:], weightB: [:], category: .resilience),
        
        // Cognition
        QuestionModel(id: 9, prompt: "You notice patterns that others miss...", optionA: "Constantly. It's exhausting being the only one who sees.", optionB: "Often. But I've learned to stay silent about it.", weightA: [:], weightB: [:], category: .cognition),
        QuestionModel(id: 10, prompt: "Your mind at 3am is...", optionA: "Racing through problems, plans, and possibilities.", optionB: "Quiet—the darkness is where I think clearest.", weightA: [:], weightB: [:], category: .cognition),
        QuestionModel(id: 11, prompt: "When making decisions, you trust...", optionA: "Intuition that I can't always explain.", optionB: "Analysis—emotion is data, not direction.", weightA: [:], weightB: [:], category: .cognition),
        QuestionModel(id: 12, prompt: "People often misunderstand your silence as...", optionA: "Weakness. They learn otherwise.", optionB: "Agreement. I let them believe what's useful.", weightA: [:], weightB: [:], category: .cognition),
        
        // Shadow
        QuestionModel(id: 13, prompt: "The part of yourself you hide from others is...", optionA: "The cold, calculating part that sees people as pieces.", optionB: "The ambitious part that knows you're meant for more.", weightA: [:], weightB: [:], category: .shadow),
        QuestionModel(id: 14, prompt: "If people saw your true nature, they would...", optionA: "Fear the depth of what you're capable of.", optionB: "Finally understand why you seem so distant.", weightA: [:], weightB: [:], category: .shadow),
        QuestionModel(id: 15, prompt: "Your greatest power is...", optionA: "The ability to endure what would break others.", optionB: "Seeing reality clearly while others live in comforting lies.", weightA: [:], weightB: [:], category: .shadow)
    ]
    
    let archetypes: [ArchetypeModel] = [
        ArchetypeModel(
            id: "silent_architect",
            name: "The Silent Architect",
            subtitle: "Builder of Invisible Empires",
            threatLevel: 88,
            rarity: .epic,
            rarityPercentile: "Top 0.3%",
            primaryTrait: "Strategic Foresight",
            secondaryTrait: "Emotional Armoring",
            shadowTrait: "Controlled Ruthlessness",
            coldReading: [
                "You exist in a world of blueprints that only you can see. While others are reacting to the immediate chaos, you are five moves ahead, constructing outcomes that won't manifest for years. Your silence isn't emptiness; it's calibration.",
                "People often mistake your detachment for indifference, but you care deeply—just not about the trivialities that consume the masses. You are a builder of systems, and you know that the most durable structures are often the ones that go unnoticed until it is too late to stop them.",
                "Your destiny lies in the shadows of power. You are not the figurehead screaming from the podium; you are the one who wrote the speech, built the podium, and owns the building it stands in. Embrace your invisibility. It is your greatest weapon."
            ],
            dailyMissions: [
                MissionModel(title: "Practice Strategic Silence", description: "In one conversation today, say 50% less than you want to. Observe the power dynamic shift.", iconName: "bubble.left.and.bubble.right.fill")
            ],
            cardGradientColors: ["#000000", "#2A2A2A", "#4A90D9"],
            symbolName: "building.columns.fill"
        )
        // Add more archetypes here
    ]
    
    func determineArchetype(answers: [Int]) -> ArchetypeModel {
        // Simple logic for now: just return the first one or random
        // In a real app, we'd use the weights
        return archetypes.first!
    }
}

