import Foundation
import SwiftUI

struct ArchetypeModel: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let subtitle: String
    let threatLevel: Int
    let rarityPercentile: String
    let coldReading: String
    let gradientHex: [String]

    var cardGradient: [Color] {
        gradientHex.map { Color(hex: $0) }
    }
}

enum QuestionCategory: String, Codable, CaseIterable, Hashable {
    case machiavellian
    case resilience
    case cognition
    case shadow
}

struct QuestionModel: Codable, Identifiable, Hashable {
    let id: Int
    let prompt: String
    let optionA: String
    let optionB: String
    let category: QuestionCategory
}

struct AnswerResidue: Codable, Identifiable, Hashable {
    let id: String
    let questionID: Int
    let optionIndex: Int
    let title: String
    let subtitle: String
    let symbolName: String
    let colorHex: String

    var color: Color {
        Color(hex: colorHex)
    }
}

struct DecisionSignalProfile: Codable, Hashable {
    let machiavellianScore: Int
    let resilienceScore: Int
    let cognitionScore: Int
    let shadowScore: Int
    let dominantCategoryTitle: String
    let executionBiasTitle: String
    let confidenceScore: Int

    static func from(answers: [Int], residues: [AnswerResidue]) -> DecisionSignalProfile {
        func bucketScore(start: Int, count: Int) -> Int {
            let slice = Array(answers.dropFirst(start).prefix(count))
            guard !slice.isEmpty else { return 68 }
            let mean = Double(slice.reduce(0, +)) / Double(slice.count)
            return max(60, min(92, Int(64 + mean * 24)))
        }

        let mach = bucketScore(start: 0, count: 4)
        let res = bucketScore(start: 4, count: 4)
        let cog = bucketScore(start: 8, count: 4)
        let shd = bucketScore(start: 12, count: 3)

        let ranked = [
            ("Strategic Clarity", mach),
            ("Steady Resilience", res),
            ("Pattern Insight", cog),
            ("Self-Awareness", shd)
        ].sorted { $0.1 > $1.1 }

        let dominant = ranked.first?.0 ?? "Strategic Clarity"
        let bias: String
        switch dominant {
        case "Strategic Clarity": bias = "Decisive under pressure"
        case "Steady Resilience": bias = "Grounded and durable"
        case "Pattern Insight": bias = "Analytical and observant"
        default: bias = "Protective and self-monitoring"
        }

        let residueBonus = min(8, residues.count)
        return DecisionSignalProfile(
            machiavellianScore: mach,
            resilienceScore: res,
            cognitionScore: cog,
            shadowScore: shd,
            dominantCategoryTitle: dominant,
            executionBiasTitle: bias,
            confidenceScore: min(96, 70 + answers.count + residueBonus)
        )
    }
}

enum ChoiceMetaFactory {
    static func residue(for question: QuestionModel, optionIndex: Int) -> AnswerResidue? {
        let positive = optionIndex == 0
        let title: String
        let subtitle: String
        let symbol: String
        let hex: String

        switch question.category {
        case .machiavellian:
            title = positive ? "Strategic restraint" : "Direct leverage"
            subtitle = positive ? "You preferred control over speed." : "You preferred force over pacing."
            symbol = positive ? "scope" : "bolt.horizontal"
            hex = positive ? "8BD3F7" : "F97316"
        case .resilience:
            title = positive ? "Steady endurance" : "Pressure spike"
            subtitle = positive ? "You chose recovery and sustainability." : "You leaned toward intensity."
            symbol = positive ? "waveform.path.ecg" : "flame"
            hex = positive ? "8BD3F7" : "EAB308"
        case .cognition:
            title = positive ? "Pattern sight" : "Fast closure"
            subtitle = positive ? "You slowed down to read the structure." : "You optimized for certainty."
            symbol = positive ? "eye" : "brain"
            hex = positive ? "8BD3F7" : "B91C1C"
        case .shadow:
            title = positive ? "Self-awareness" : "Defensive cover"
            subtitle = positive ? "You noticed the hidden motive." : "You protected the surface first."
            symbol = positive ? "moon.stars" : "shield.lefthalf.filled"
            hex = positive ? "EAB308" : "B91C1C"
        }

        return AnswerResidue(
            id: "q\(question.id)-o\(optionIndex)",
            questionID: question.id,
            optionIndex: optionIndex,
            title: title,
            subtitle: subtitle,
            symbolName: symbol,
            colorHex: hex
        )
    }
}

final class DataStore {
    static let shared = DataStore()

    let questions: [QuestionModel]
    let archetypes: [ArchetypeModel]

    private init() {
        questions = [
            QuestionModel(id: 1, prompt: "When tension rises in a room, what do you do first?", optionA: "Read the room before moving", optionB: "Take control of the tone", category: .machiavellian),
            QuestionModel(id: 2, prompt: "If someone underestimates you, what feels more natural?", optionA: "Stay quiet and gather signal", optionB: "Correct them immediately", category: .machiavellian),
            QuestionModel(id: 3, prompt: "When leverage appears, what matters more?", optionA: "Timing", optionB: "Decisive action", category: .machiavellian),
            QuestionModel(id: 4, prompt: "In a negotiation, what keeps you strongest?", optionA: "Restraint", optionB: "Pressure", category: .machiavellian),
            QuestionModel(id: 5, prompt: "When a plan starts failing, what is your instinct?", optionA: "Stabilize and continue", optionB: "Push harder", category: .resilience),
            QuestionModel(id: 6, prompt: "What proves discipline more?", optionA: "Consistency", optionB: "Intensity", category: .resilience),
            QuestionModel(id: 7, prompt: "After a setback, what matters most?", optionA: "Recovery speed", optionB: "Not showing weakness", category: .resilience),
            QuestionModel(id: 8, prompt: "How do you treat long pressure?", optionA: "As a pacing problem", optionB: "As a test of force", category: .resilience),
            QuestionModel(id: 9, prompt: "When details do not fit, what do you trust first?", optionA: "The pattern", optionB: "The loudest evidence", category: .cognition),
            QuestionModel(id: 10, prompt: "What is more useful in conflict?", optionA: "Seeing motive", optionB: "Winning the point", category: .cognition),
            QuestionModel(id: 11, prompt: "How do you solve ambiguity?", optionA: "Stay curious longer", optionB: "Close the loop fast", category: .cognition),
            QuestionModel(id: 12, prompt: "What gives you the edge?", optionA: "Insight", optionB: "Certainty", category: .cognition),
            QuestionModel(id: 13, prompt: "When you feel threatened, what shows up first?", optionA: "Self-observation", optionB: "Armor", category: .shadow),
            QuestionModel(id: 14, prompt: "What is harder under stress?", optionA: "Being honest with yourself", optionB: "Showing softness", category: .shadow),
            QuestionModel(id: 15, prompt: "What do you protect most?", optionA: "The truth", optionB: "The image", category: .shadow)
        ]

        archetypes = [
            ArchetypeModel(id: "strategist", name: "The Strategist", subtitle: "Calm leverage, precise timing", threatLevel: 84, rarityPercentile: "1.2%", coldReading: "You stay strongest when you slow down enough to see the whole board.", gradientHex: ["0D1117", "1A2230", "8BD3F7"]),
            ArchetypeModel(id: "sentinel", name: "The Sentinel", subtitle: "Endurance under pressure", threatLevel: 80, rarityPercentile: "2.8%", coldReading: "You hold shape under pressure, but your edge drops when intensity outruns recovery.", gradientHex: ["05070B", "334155", "EAB308"]),
            ArchetypeModel(id: "observer", name: "The Observer", subtitle: "Pattern insight, quiet control", threatLevel: 82, rarityPercentile: "0.9%", coldReading: "You notice patterns quickly, but clarity weakens when you force an answer too early.", gradientHex: ["05070B", "1D3557", "F4F1EA"]),
            ArchetypeModel(id: "shade", name: "The Shade", subtitle: "Protective, guarded, adaptive", threatLevel: 88, rarityPercentile: "0.6%", coldReading: "Your strength is concealment and selective exposure. Your risk is mistaking protection for truth.", gradientHex: ["05070B", "1A2230", "B91C1C"])
        ]
    }

    func determineArchetype(answers: [Int]) -> ArchetypeModel {
        let mach = Array(answers.prefix(4)).reduce(0, +)
        let res = Array(answers.dropFirst(4).prefix(4)).reduce(0, +)
        let cog = Array(answers.dropFirst(8).prefix(4)).reduce(0, +)
        let shd = Array(answers.dropFirst(12).prefix(3)).reduce(0, +)
        let ranked = [mach, res, cog, shd]
        let maxIndex = ranked.enumerated().max(by: { $0.element < $1.element })?.offset ?? 0
        return archetypes[max(0, min(maxIndex, archetypes.count - 1))]
    }
}
