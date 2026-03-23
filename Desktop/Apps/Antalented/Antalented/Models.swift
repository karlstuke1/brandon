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

struct AnswerResidue: Identifiable, Hashable, Codable {
    var id = UUID()
    let title: String
    let subtitle: String
    let symbolName: String
    let colorHex: String
    let categoryRawValue: String
    let optionIndex: Int
    let questionID: Int

    var color: Color { Color(hex: colorHex) }
    var category: QuestionCategory { QuestionCategory(rawValue: categoryRawValue) ?? .shadow }
}

struct ChoiceCardDescriptor: Hashable {
    let eyebrow: String
    let title: String
    let subtitle: String
    let residueTitle: String
    let residueSubtitle: String
    let symbolName: String
    let accentHex: String

    var accent: Color { Color(hex: accentHex) }
}

struct DecisionSignalProfile {
    let categoryScores: [QuestionCategory: Int]
    let assertiveCount: Int
    let strategicCount: Int
    let residues: [AnswerResidue]

    static func from(answers: [Int], residues: [AnswerResidue]) -> DecisionSignalProfile {
        var scores: [QuestionCategory: Int] = [:]
        for (index, answer) in answers.enumerated() {
            guard index < DataStore.shared.questions.count else { continue }
            let question = DataStore.shared.questions[index]
            scores[question.category, default: 0] += answer == 0 ? 2 : 1
        }

        return DecisionSignalProfile(
            categoryScores: scores,
            assertiveCount: answers.filter { $0 == 0 }.count,
            strategicCount: answers.filter { $0 == 1 }.count,
            residues: residues
        )
    }

    var dominantCategory: QuestionCategory {
        categoryScores.max(by: { $0.value < $1.value })?.key ?? .shadow
    }

    var dominantCategoryTitle: String {
        switch dominantCategory {
        case .machiavellian: return "Tactical leverage"
        case .resilience: return "Pressure endurance"
        case .cognition: return "Pattern cognition"
        case .shadow: return "Hidden ambition"
        }
    }

    var executionBiasTitle: String {
        if assertiveCount > strategicCount { return "Direct pressure" }
        if strategicCount > assertiveCount { return "Silent leverage" }
        return "Balanced ambiguity"
    }

    var confidenceScore: Int {
        let total = max(assertiveCount + strategicCount, 1)
        let delta = abs(assertiveCount - strategicCount)
        return min(96, 68 + Int((Double(delta) / Double(total)) * 22))
    }

    var stageReadouts: [String] {
        let recent = residues.suffix(3).map(\.title).joined(separator: " • ")
        return [
            "Captured imprints: \(max(residues.count, 1))",
            "Dominant signal: \(dominantCategoryTitle)",
            "Execution bias: \(executionBiasTitle)",
            recent.isEmpty ? "Trace field: calibrating" : "Latest traces: \(recent)",
            "Convergence confidence: \(confidenceScore)%"
        ]
    }
}

enum ChoiceMetaFactory {
    static func descriptor(for question: QuestionModel, optionIndex: Int) -> ChoiceCardDescriptor {
        switch question.id {
        case 1:
            return optionIndex == 0
            ? makeDescriptor(
                eyebrow: "OPEN RETALIATION",
                title: "Make the cost public",
                subtitle: "Hit fast, turn the room, and make deterrence visible.",
                residueTitle: "Deterrence spike",
                residueSubtitle: "public retaliation archived",
                symbolName: "bolt.fill",
                accentHex: "FF6A3D"
            )
            : makeDescriptor(
                eyebrow: "QUIET DOSSIER",
                title: "Bank leverage in silence",
                subtitle: "Let evidence gather until timing does the damage for you.",
                residueTitle: "Silent leverage",
                residueSubtitle: "timed retaliation archived",
                symbolName: "circle.hexagongrid.fill",
                accentHex: "6FA6D8"
            )
        case 2:
            return optionIndex == 0
            ? makeDescriptor(
                eyebrow: "RESULTS FIRST",
                title: "Permit the dirty tool",
                subtitle: "If the objective matters enough, execution outranks purity.",
                residueTitle: "Dirty instrument",
                residueSubtitle: "results-over-purity archived",
                symbolName: "bolt.fill",
                accentHex: "FF6A3D"
            )
            : makeDescriptor(
                eyebrow: "MASKED CONTEXT",
                title: "Use morality tactically",
                subtitle: "Principles stay in view, but context decides how rigid they are.",
                residueTitle: "Context mask",
                residueSubtitle: "contextual deception archived",
                symbolName: "circle.hexagongrid.fill",
                accentHex: "6FA6D8"
            )
        case 3:
            return optionIndex == 0
            ? makeDescriptor(
                eyebrow: "NON-NEGOTIABLE",
                title: "Protect the human line",
                subtitle: "Some thresholds stay fixed even when the math looks tempting.",
                residueTitle: "Human anchor",
                residueSubtitle: "human-priority archived",
                symbolName: "bolt.fill",
                accentHex: "FF6A3D"
            )
            : makeDescriptor(
                eyebrow: "COLD CALCULUS",
                title: "Choose scalable gain",
                subtitle: "Take the asset if it multiplies survival beyond the moment.",
                residueTitle: "Utility wager",
                residueSubtitle: "resource-first calculus archived",
                symbolName: "circle.hexagongrid.fill",
                accentHex: "6FA6D8"
            )
        case 4:
            return optionIndex == 0
            ? makeDescriptor(
                eyebrow: "TOTAL CUT",
                title: "Close the door cleanly",
                subtitle: "Once trust breaks, access breaks with it.",
                residueTitle: "Access revoked",
                residueSubtitle: "betrayal cutoff archived",
                symbolName: "bolt.fill",
                accentHex: "FF6A3D"
            )
            : makeDescriptor(
                eyebrow: "CONTROLLED DISTANCE",
                title: "Study the weakness",
                subtitle: "Keep the relationship only as adjusted leverage, not trust.",
                residueTitle: "Weakness file",
                residueSubtitle: "expectation reset archived",
                symbolName: "circle.hexagongrid.fill",
                accentHex: "6FA6D8"
            )
        case 5:
            return optionIndex == 0
            ? makeDescriptor(
                eyebrow: "INNER BUNKER",
                title: "Retreat behind the wall",
                subtitle: "Reduce noise, rebuild structure, then step back in.",
                residueTitle: "Inner bunker",
                residueSubtitle: "protective withdrawal archived",
                symbolName: "shield.lefthalf.filled",
                accentHex: "7CB2E3"
            )
            : makeDescriptor(
                eyebrow: "FORWARD SURGE",
                title: "Move while the system shakes",
                subtitle: "Stability comes from motion before fear gets organized.",
                residueTitle: "Forward surge",
                residueSubtitle: "kinetic adaptation archived",
                symbolName: "figure.run",
                accentHex: "E9A63E"
            )
        case 6:
            return optionIndex == 0
            ? makeDescriptor(
                eyebrow: "HARDENED CORE",
                title: "Harden into reserve",
                subtitle: "Pain becomes armor when you refuse to leak it outward.",
                residueTitle: "Hardened reserve",
                residueSubtitle: "pain-armoring archived",
                symbolName: "shield.lefthalf.filled",
                accentHex: "7CB2E3"
            )
            : makeDescriptor(
                eyebrow: "PAIN LENS",
                title: "Turn pain into sight",
                subtitle: "Suffering sharpens your read on illusions and weak structures.",
                residueTitle: "Pain lens",
                residueSubtitle: "illusion-sight archived",
                symbolName: "figure.run",
                accentHex: "E9A63E"
            )
        case 7:
            return optionIndex == 0
            ? makeDescriptor(
                eyebrow: "HARSH ERA",
                title: "Claim the harder age",
                subtitle: "Part of you trusts pressure more than comfort or ease.",
                residueTitle: "Harsh era claim",
                residueSubtitle: "adversity affinity archived",
                symbolName: "shield.lefthalf.filled",
                accentHex: "7CB2E3"
            )
            : makeDescriptor(
                eyebrow: "NEXT ERA",
                title: "Align with the next wave",
                subtitle: "You orient toward what is coming, not what is gone.",
                residueTitle: "Future alignment",
                residueSubtitle: "future-pressure archived",
                symbolName: "figure.run",
                accentHex: "E9A63E"
            )
        case 8:
            return optionIndex == 0
            ? makeDescriptor(
                eyebrow: "SEALED ROOM",
                title: "Seal the inner room",
                subtitle: "Isolation clears interference and restores your own signal.",
                residueTitle: "Private sanctuary",
                residueSubtitle: "solitude recovery archived",
                symbolName: "shield.lefthalf.filled",
                accentHex: "7CB2E3"
            )
            : makeDescriptor(
                eyebrow: "EXILE TRAINING",
                title: "Train inside the exile",
                subtitle: "Separation feels like preparation, not absence.",
                residueTitle: "Exile training",
                residueSubtitle: "solitude conditioning archived",
                symbolName: "figure.run",
                accentHex: "E9A63E"
            )
        case 9:
            return optionIndex == 0
            ? makeDescriptor(
                eyebrow: "PATTERN LOCK",
                title: "Trust the hidden pattern",
                subtitle: "Your mind catches structure before language fully forms.",
                residueTitle: "Pattern lock",
                residueSubtitle: "high-signal intuition archived",
                symbolName: "waveform.path.ecg",
                accentHex: "5FA9E3"
            )
            : makeDescriptor(
                eyebrow: "SILENT SIGNAL",
                title: "Conceal the pattern read",
                subtitle: "You notice it, but you save disclosure for when it matters.",
                residueTitle: "Silent signal",
                residueSubtitle: "withheld pattern read archived",
                symbolName: "cpu.fill",
                accentHex: "CFA84D"
            )
        case 10:
            return optionIndex == 0
            ? makeDescriptor(
                eyebrow: "NIGHT OVERCLOCK",
                title: "Let the mind run hot",
                subtitle: "Darkness becomes an engine for plans, problems, and expansion.",
                residueTitle: "Night overclock",
                residueSubtitle: "nocturnal processing archived",
                symbolName: "waveform.path.ecg",
                accentHex: "5FA9E3"
            )
            : makeDescriptor(
                eyebrow: "QUIET CHAMBER",
                title: "Use the still hour",
                subtitle: "Silence gives you cleaner thinking than agitation ever does.",
                residueTitle: "Quiet chamber",
                residueSubtitle: "stillness-first cognition archived",
                symbolName: "cpu.fill",
                accentHex: "CFA84D"
            )
        case 11:
            return optionIndex == 0
            ? makeDescriptor(
                eyebrow: "FELT SIGNAL",
                title: "Move on felt direction",
                subtitle: "If the pattern is clear enough, language can catch up later.",
                residueTitle: "Intuition trigger",
                residueSubtitle: "felt-sense commitment archived",
                symbolName: "waveform.path.ecg",
                accentHex: "5FA9E3"
            )
            : makeDescriptor(
                eyebrow: "LOGIC LATTICE",
                title: "Diagram it before moving",
                subtitle: "You would rather model the mechanism than trust a hunch.",
                residueTitle: "Logic lattice",
                residueSubtitle: "structured analysis archived",
                symbolName: "cpu.fill",
                accentHex: "CFA84D"
            )
        case 12:
            return optionIndex == 0
            ? makeDescriptor(
                eyebrow: "MISREAD EDGE",
                title: "Weaponize their misread",
                subtitle: "If they call it weakness, let the lesson arrive later.",
                residueTitle: "Calculated reveal",
                residueSubtitle: "delayed correction archived",
                symbolName: "waveform.path.ecg",
                accentHex: "5FA9E3"
            )
            : makeDescriptor(
                eyebrow: "ASSUMED CONSENT",
                title: "Let the room assume",
                subtitle: "Silence can be leverage when you do not rush to correct it.",
                residueTitle: "Strategic silence",
                residueSubtitle: "useful ambiguity archived",
                symbolName: "cpu.fill",
                accentHex: "CFA84D"
            )
        case 13:
            return optionIndex == 0
            ? makeDescriptor(
                eyebrow: "COLD ENGINE",
                title: "Admit the cold engine",
                subtitle: "Power sharpens when you stop pretending calculation is absent.",
                residueTitle: "Cold engine",
                residueSubtitle: "ruthless logic archived",
                symbolName: "eye.trianglebadge.exclamationmark.fill",
                accentHex: "FF704A"
            )
            : makeDescriptor(
                eyebrow: "HIGHER HUNGER",
                title: "Reveal the larger hunger",
                subtitle: "Ambition cleans up when you stop shrinking it for others.",
                residueTitle: "Higher hunger",
                residueSubtitle: "unhidden ambition archived",
                symbolName: "crown.fill",
                accentHex: "D7B14D"
            )
        case 14:
            return optionIndex == 0
            ? makeDescriptor(
                eyebrow: "FEAR THRESHOLD",
                title: "Let them fear the depth",
                subtitle: "There is force in being accurately read as capable of consequence.",
                residueTitle: "Fear threshold",
                residueSubtitle: "capability exposure archived",
                symbolName: "eye.trianglebadge.exclamationmark.fill",
                accentHex: "FF704A"
            )
            : makeDescriptor(
                eyebrow: "DISTANCE EXPOSED",
                title: "Let them see the distance",
                subtitle: "What looks cold may simply be altitude and reserve.",
                residueTitle: "Distance exposed",
                residueSubtitle: "detached self archived",
                symbolName: "crown.fill",
                accentHex: "D7B14D"
            )
        case 15:
            return optionIndex == 0
            ? makeDescriptor(
                eyebrow: "FRACTURE PROOF",
                title: "Survive the break line",
                subtitle: "Endurance is the power that stays when everything else strips away.",
                residueTitle: "Fracture proof",
                residueSubtitle: "endurance bias archived",
                symbolName: "eye.trianglebadge.exclamationmark.fill",
                accentHex: "FF704A"
            )
            : makeDescriptor(
                eyebrow: "THEATER SIGHT",
                title: "See through the theater",
                subtitle: "Your sharpest edge is reading the real structure under the story.",
                residueTitle: "Theater sight",
                residueSubtitle: "illusion-break archived",
                symbolName: "crown.fill",
                accentHex: "D7B14D"
            )
        default:
            return fallbackDescriptor(for: question.category, optionIndex: optionIndex)
        }
    }

    static func residue(for question: QuestionModel, optionIndex: Int) -> AnswerResidue {
        let descriptor = descriptor(for: question, optionIndex: optionIndex)
        return AnswerResidue(
            title: descriptor.residueTitle,
            subtitle: descriptor.residueSubtitle,
            symbolName: descriptor.symbolName,
            colorHex: descriptor.accentHex,
            categoryRawValue: question.category.rawValue,
            optionIndex: optionIndex,
            questionID: question.id
        )
    }

    private static func makeDescriptor(
        eyebrow: String,
        title: String,
        subtitle: String,
        residueTitle: String,
        residueSubtitle: String,
        symbolName: String,
        accentHex: String
    ) -> ChoiceCardDescriptor {
        ChoiceCardDescriptor(
            eyebrow: eyebrow,
            title: title,
            subtitle: subtitle,
            residueTitle: residueTitle,
            residueSubtitle: residueSubtitle,
            symbolName: symbolName,
            accentHex: accentHex
        )
    }

    private static func fallbackDescriptor(for category: QuestionCategory, optionIndex: Int) -> ChoiceCardDescriptor {
        switch category {
        case .machiavellian:
            return optionIndex == 0
            ? makeDescriptor(
                eyebrow: "DIRECT STRIKE",
                title: "Overwhelm the field",
                subtitle: "Assert power early and force the room to reorganize around you.",
                residueTitle: "Fallback deterrence",
                residueSubtitle: "public force archived",
                symbolName: "bolt.fill",
                accentHex: "FF6A3D"
            )
            : makeDescriptor(
                eyebrow: "SILENT LEVERAGE",
                title: "Let advantage compound",
                subtitle: "Hold position, collect leverage, then move when the board is yours.",
                residueTitle: "Fallback leverage",
                residueSubtitle: "latent leverage archived",
                symbolName: "circle.hexagongrid.fill",
                accentHex: "6FA6D8"
            )
        case .resilience:
            return optionIndex == 0
            ? makeDescriptor(
                eyebrow: "INNER FORTRESS",
                title: "Retreat to recalibrate",
                subtitle: "Go inward, reduce noise, and rebuild your center before re-entry.",
                residueTitle: "Fallback shelter",
                residueSubtitle: "internal recovery archived",
                symbolName: "shield.lefthalf.filled",
                accentHex: "7CB2E3"
            )
            : makeDescriptor(
                eyebrow: "ADAPTIVE SURGE",
                title: "Move before fear settles",
                subtitle: "Use momentum as medicine. Action becomes the stabilizer.",
                residueTitle: "Fallback surge",
                residueSubtitle: "forward adaptation archived",
                symbolName: "figure.run",
                accentHex: "E9A63E"
            )
        case .cognition:
            return optionIndex == 0
            ? makeDescriptor(
                eyebrow: "PATTERN INSTINCT",
                title: "Trust the latent signal",
                subtitle: "You act on shape recognition before language fully catches up.",
                residueTitle: "Fallback pattern",
                residueSubtitle: "intuition signal archived",
                symbolName: "waveform.path.ecg",
                accentHex: "5FA9E3"
            )
            : makeDescriptor(
                eyebrow: "COLD ANALYSIS",
                title: "Systematize before motion",
                subtitle: "You would rather map the mechanism than act on a hunch.",
                residueTitle: "Fallback logic",
                residueSubtitle: "analytic signal archived",
                symbolName: "cpu.fill",
                accentHex: "CFA84D"
            )
        case .shadow:
            return optionIndex == 0
            ? makeDescriptor(
                eyebrow: "HIDDEN WEAPON",
                title: "Expose the ruthless contour",
                subtitle: "Your power sharpens when you stop pretending softness is the whole truth.",
                residueTitle: "Fallback contour",
                residueSubtitle: "ruthless contour archived",
                symbolName: "eye.trianglebadge.exclamationmark.fill",
                accentHex: "FF704A"
            )
            : makeDescriptor(
                eyebrow: "ASCENDANT SELF",
                title: "Step toward the concealed self",
                subtitle: "Ambition becomes clean once you stop apologizing for magnitude.",
                residueTitle: "Fallback ambition",
                residueSubtitle: "ambition contour archived",
                symbolName: "crown.fill",
                accentHex: "D7B14D"
            )
        }
    }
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
