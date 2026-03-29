import SwiftUI

enum QuestionInteractionStyle: String, Codable, Hashable {
    case duelSwipe
    case spectrum
    case holdChoice
    case timeline
    case mirrorReveal
}

struct QuestionExperienceBlueprint: Hashable {
    let eyebrow: String
    let prompt: String
    let hint: String
    let ambientLabel: String
    let style: QuestionInteractionStyle

    static func blueprint(for question: QuestionModel, index: Int) -> QuestionExperienceBlueprint {
        let style: QuestionInteractionStyle
        switch question.category {
        case .machiavellian: style = .duelSwipe
        case .resilience: style = .holdChoice
        case .cognition: style = .spectrum
        case .shadow: style = .mirrorReveal
        }

        return QuestionExperienceBlueprint(
            eyebrow: "Question \(index + 1)",
            prompt: question.prompt,
            hint: "Choose the option that feels more automatic under pressure.",
            ambientLabel: question.category.rawValue.capitalized,
            style: style
        )
    }
}

enum QuizChapter: String, Hashable {
    case strategy
    case resilience
    case cognition
    case shadow

    static func forQuestionIndex(_ index: Int) -> QuizChapter {
        switch index {
        case 0..<4: return .strategy
        case 4..<8: return .resilience
        case 8..<12: return .cognition
        default: return .shadow
        }
    }

    var title: String {
        switch self {
        case .strategy: return "Strategy"
        case .resilience: return "Resilience"
        case .cognition: return "Cognition"
        case .shadow: return "Shadow"
        }
    }
}

struct ChapterInsightPayload: Identifiable, Hashable {
    let id = UUID()
    let title: String
    let body: String
}

struct ChoiceCardDescriptor: Hashable {
    let eyebrow: String
    let title: String
    let subtitle: String
    let accentHex: String
    let symbolName: String

    var accent: Color { Color(hex: accentHex) }

    static func make(for question: QuestionModel, optionIndex: Int, descriptor: QuestionSceneDescriptor) -> ChoiceCardDescriptor {
        ChoiceCardDescriptor(
            eyebrow: optionIndex == 0 ? "Option A" : "Option B",
            title: optionIndex == 0 ? "Keep it measured" : "Push the edge",
            subtitle: optionIndex == 0 ? question.optionA : question.optionB,
            accentHex: optionIndex == 0 ? "8BD3F7" : descriptor.accent.description.replacingOccurrences(of: "#", with: ""),
            symbolName: optionIndex == 0 ? "circle.lefthalf.filled" : "circle.righthalf.filled"
        )
    }
}
