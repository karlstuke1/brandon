import SwiftUI

enum QuizInteractionStyle: String, CaseIterable {
    case duelSwipe
    case spectrum
    case holdChoice
    case timeline
    case mirrorReveal
}

enum QuizChapter: Int, CaseIterable, Identifiable {
    case leverage
    case pressure
    case pattern
    case shadow

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .leverage:
            return "Leverage"
        case .pressure:
            return "Pressure"
        case .pattern:
            return "Pattern"
        case .shadow:
            return "Shadow"
        }
    }

    var subtitle: String {
        switch self {
        case .leverage:
            return "How power moves through you."
        case .pressure:
            return "What your system does under strain."
        case .pattern:
            return "How your mind arranges the field."
        case .shadow:
            return "What sharpens when you stop softening it."
        }
    }

    var symbol: String {
        switch self {
        case .leverage:
            return "scope"
        case .pressure:
            return "shield.lefthalf.filled"
        case .pattern:
            return "waveform.path.ecg"
        case .shadow:
            return "moon.stars.fill"
        }
    }

    var accent: Color {
        switch self {
        case .leverage:
            return .theme.ember
        case .pressure:
            return .theme.frost
        case .pattern:
            return .theme.gold
        case .shadow:
            return .theme.blood
        }
    }

    var questionRange: ClosedRange<Int> {
        switch self {
        case .leverage:
            return 0...3
        case .pressure:
            return 4...7
        case .pattern:
            return 8...11
        case .shadow:
            return 12...14
        }
    }

    var questionCount: Int {
        questionRange.upperBound - questionRange.lowerBound + 1
    }

    static func forQuestionIndex(_ index: Int) -> QuizChapter {
        switch index {
        case 0...3:
            return .leverage
        case 4...7:
            return .pressure
        case 8...11:
            return .pattern
        default:
            return .shadow
        }
    }

    static func isEnd(questionIndex: Int) -> Bool {
        for chapter in QuizChapter.allCases where chapter.questionRange.contains(questionIndex) {
            return questionIndex == chapter.questionRange.upperBound
        }
        return false
    }
}

struct QuestionExperienceBlueprint {
    let style: QuizInteractionStyle
    let eyebrow: String
    let prompt: String
    let hint: String
    let commitLabel: String
    let leftTitle: String
    let leftBody: String
    let leftSymbol: String
    let rightTitle: String
    let rightBody: String
    let rightSymbol: String
    let ambientLabel: String

    static func blueprint(for question: QuestionModel, index: Int) -> QuestionExperienceBlueprint {
        switch question.id {
        case 1:
            return QuestionExperienceBlueprint(
                style: .duelSwipe,
                eyebrow: "LEVERAGE TEST",
                prompt: "When your name gets attacked, what lands first?",
                hint: "Drag the center card toward the instinct that fires first.",
                commitLabel: "Seal vector",
                leftTitle: "Public ruin",
                leftBody: "Make the cost visible so the room recalibrates around you.",
                leftSymbol: "bolt.fill",
                rightTitle: "Silent leverage",
                rightBody: "Collect receipts and wait until the frame belongs to you.",
                rightSymbol: "circle.hexagongrid.fill",
                ambientLabel: "Drag to decide"
            )
        case 2:
            return QuestionExperienceBlueprint(
                style: .spectrum,
                eyebrow: "MORAL FLEX",
                prompt: "Deception, at its core, is…",
                hint: "Slide toward the edge that feels truer, then seal it.",
                commitLabel: "Archive stance",
                leftTitle: "Necessary breach",
                leftBody: "Sometimes force is cleaner than full disclosure.",
                leftSymbol: "sparkles.rectangle.stack.fill",
                rightTitle: "Neutral tool",
                rightBody: "Its meaning depends on context, consequence, and timing.",
                rightSymbol: "slider.horizontal.3",
                ambientLabel: "Slide the signal"
            )
        case 3:
            return QuestionExperienceBlueprint(
                style: .holdChoice,
                eyebrow: "SPLIT SECOND",
                prompt: "One grab only. What do you save from the fire?",
                hint: "Press and hold the answer you would actually reach for.",
                commitLabel: "Commit instinct",
                leftTitle: "The child",
                leftBody: "Some lines stay sacred even under extreme pressure.",
                leftSymbol: "figure.2.and.child.holdinghands",
                rightTitle: "The briefcase",
                rightBody: "Resources amplify impact far beyond one immediate rescue.",
                rightSymbol: "briefcase.fill",
                ambientLabel: "Hold to commit"
            )
        case 4:
            return QuestionExperienceBlueprint(
                style: .mirrorReveal,
                eyebrow: "LOYALTY BOUNDARY",
                prompt: "After betrayal, loyalty becomes…",
                hint: "Tap to inspect. Tap again to seal the read.",
                commitLabel: "Seal read",
                leftTitle: "Irrecoverable",
                leftBody: "Broken trust closes the gate for good.",
                leftSymbol: "lock.slash.fill",
                rightTitle: "Recalibrated",
                rightBody: "You keep the person, but not the old access.",
                rightSymbol: "dial.low.fill",
                ambientLabel: "Inspect both faces"
            )
        case 5:
            return QuestionExperienceBlueprint(
                style: .timeline,
                eyebrow: "PRESSURE ENTRY",
                prompt: "When the floor drops, your nervous system moves…",
                hint: "Scrub the line toward the first motion your body trusts.",
                commitLabel: "Seal response",
                leftTitle: "Inward first",
                leftBody: "Stabilize privately, then re-enter with control.",
                leftSymbol: "shield.fill",
                rightTitle: "Into motion",
                rightBody: "Action keeps fear from hardening into paralysis.",
                rightSymbol: "figure.run",
                ambientLabel: "Scrub the line"
            )
        case 6:
            return QuestionExperienceBlueprint(
                style: .holdChoice,
                eyebrow: "PRESSURE AFTERMATH",
                prompt: "What has your suffering really sharpened?",
                hint: "Hold the statement that feels least performative and most true.",
                commitLabel: "Lock contour",
                leftTitle: "Hard to break",
                leftBody: "Impact lands, but you do not shatter in public.",
                leftSymbol: "shield.lefthalf.filled",
                rightTitle: "Sees through illusion",
                rightBody: "Pain trained your eye to spot weak stories fast.",
                rightSymbol: "eye.fill",
                ambientLabel: "Hold to lock"
            )
        case 7:
            return QuestionExperienceBlueprint(
                style: .timeline,
                eyebrow: "TEMPORAL BIAS",
                prompt: "Where does your mind believe you belong?",
                hint: "Drag toward the era your body votes for without apology.",
                commitLabel: "Freeze position",
                leftTitle: "Harder era",
                leftBody: "You imagine yourself sharpened by older stakes.",
                leftSymbol: "hourglass.bottomhalf.filled",
                rightTitle: "What comes next",
                rightBody: "You feel built for the systems still arriving.",
                rightSymbol: "sparkles",
                ambientLabel: "Past ↔ future"
            )
        case 8:
            return QuestionExperienceBlueprint(
                style: .mirrorReveal,
                eyebrow: "ISOLATION READ",
                prompt: "Isolation feels most like…",
                hint: "Inspect the environment that feels like home under load.",
                commitLabel: "Archive chamber",
                leftTitle: "Sanctuary",
                leftBody: "Silence protects signal quality and internal range.",
                leftSymbol: "house.fill",
                rightTitle: "Training",
                rightBody: "Solitude is where your edge becomes measurable.",
                rightSymbol: "bolt.heart.fill",
                ambientLabel: "Inspect both chambers"
            )
        case 9:
            return QuestionExperienceBlueprint(
                style: .spectrum,
                eyebrow: "PATTERN LOAD",
                prompt: "How often do you catch structures others miss?",
                hint: "Move the marker toward the way your attention actually behaves.",
                commitLabel: "Store frequency",
                leftTitle: "Constantly",
                leftBody: "The room throws off signals faster than language can keep up.",
                leftSymbol: "waveform.path",
                rightTitle: "Quietly often",
                rightBody: "You notice a lot, but learned to keep the read private.",
                rightSymbol: "ear.badge.waveform",
                ambientLabel: "Tune the frequency"
            )
        case 10:
            return QuestionExperienceBlueprint(
                style: .timeline,
                eyebrow: "NOCTURNAL STATE",
                prompt: "At 3am, your mind trends toward…",
                hint: "Scrub toward the texture that feels familiar after midnight.",
                commitLabel: "Store state",
                leftTitle: "Racing lattice",
                leftBody: "Problems, contingencies, possibilities, loops.",
                leftSymbol: "network",
                rightTitle: "Silent depth",
                rightBody: "Darkness strips noise and leaves cleaner cognition.",
                rightSymbol: "moon.zzz.fill",
                ambientLabel: "Racing ↔ still"
            )
        case 11:
            return QuestionExperienceBlueprint(
                style: .spectrum,
                eyebrow: "DECISION ENGINE",
                prompt: "In uncertainty, what do you trust first?",
                hint: "Slide toward the engine that leads before language catches up.",
                commitLabel: "Fix the engine",
                leftTitle: "Intuition",
                leftBody: "You move on felt pattern before the proof is finished.",
                leftSymbol: "sparkle.magnifyingglass",
                rightTitle: "Analysis",
                rightBody: "You map the mechanism before allowing motion.",
                rightSymbol: "cpu.fill",
                ambientLabel: "Balance the engine"
            )
        case 12:
            return QuestionExperienceBlueprint(
                style: .mirrorReveal,
                eyebrow: "SOCIAL MISREAD",
                prompt: "People usually misread your silence as…",
                hint: "Inspect the misread that gets projected onto you most often.",
                commitLabel: "Seal projection",
                leftTitle: "Weakness",
                leftBody: "They misread stillness as softness until the correction arrives.",
                leftSymbol: "tortoise.fill",
                rightTitle: "Agreement",
                rightBody: "They mistake your quiet for consent because it is convenient.",
                rightSymbol: "checkmark.bubble.fill",
                ambientLabel: "Inspect the projection"
            )
        case 13:
            return QuestionExperienceBlueprint(
                style: .mirrorReveal,
                eyebrow: "SHADOW ENTRY",
                prompt: "Which part of yourself stays most hidden?",
                hint: "Reveal the contour you usually leave in the dark.",
                commitLabel: "Expose contour",
                leftTitle: "Cold operator",
                leftBody: "You can reduce people to position, timing, and leverage.",
                leftSymbol: "snowflake",
                rightTitle: "Ascending ambition",
                rightBody: "Part of you knows the room is smaller than your reach.",
                rightSymbol: "crown.fill",
                ambientLabel: "Lift the veil"
            )
        case 14:
            return QuestionExperienceBlueprint(
                style: .holdChoice,
                eyebrow: "VISIBILITY FEAR",
                prompt: "If they saw your full nature, they would…",
                hint: "Hold the answer that feels uncomfortably accurate.",
                commitLabel: "Freeze read",
                leftTitle: "Fear the depth",
                leftBody: "Your capacity would feel larger than the role they assigned you.",
                leftSymbol: "eye.trianglebadge.exclamationmark.fill",
                rightTitle: "Finally understand",
                rightBody: "Distance would make sense once your inner scale was visible.",
                rightSymbol: "person.crop.circle.badge.checkmark",
                ambientLabel: "Hold the truth"
            )
        case 15:
            return QuestionExperienceBlueprint(
                style: .duelSwipe,
                eyebrow: "CORE ADVANTAGE",
                prompt: "Which strength has carried you the farthest?",
                hint: "Drag toward the advantage you trust when everything narrows.",
                commitLabel: "Lock advantage",
                leftTitle: "Endurance",
                leftBody: "You survive strains that should have folded you.",
                leftSymbol: "shield.checkered",
                rightTitle: "Clear sight",
                rightBody: "You see through comforting stories faster than most people can.",
                rightSymbol: "eye.circle.fill",
                ambientLabel: "Drag the advantage"
            )
        default:
            return QuestionExperienceBlueprint(
                style: .duelSwipe,
                eyebrow: question.category.rawValue.uppercased(),
                prompt: question.prompt,
                hint: "Choose the edge that feels more native.",
                commitLabel: "Seal choice",
                leftTitle: question.optionA,
                leftBody: "Option A",
                leftSymbol: "a.circle.fill",
                rightTitle: question.optionB,
                rightBody: "Option B",
                rightSymbol: "b.circle.fill",
                ambientLabel: "Drag to decide"
            )
        }
    }
}

struct ChapterInsightPayload {
    let eyebrow: String
    let title: String
    let body: String
    let symbol: String
    let accent: Color
}

extension QuestionExperienceBlueprint {
    static func chapterInsight(
        for chapter: QuizChapter,
        profile: DecisionSignalProfile,
        recentResidues: [AnswerResidue]
    ) -> ChapterInsightPayload {
        let lastRead = recentResidues.last?.title ?? "Signal logged"

        switch chapter {
        case .leverage:
            let title: String
            if profile.strategicCount > profile.assertiveCount {
                title = "Silent leverage archived"
            } else if profile.assertiveCount > profile.strategicCount {
                title = "Pressure-first posture archived"
            } else {
                title = "Balanced leverage field archived"
            }

            return ChapterInsightPayload(
                eyebrow: "CHAPTER SEALED",
                title: title,
                body: "Your power read is stabilizing. Latest trace: \(lastRead.lowercased()).",
                symbol: chapter.symbol,
                accent: chapter.accent
            )

        case .pressure:
            return ChapterInsightPayload(
                eyebrow: "PRESSURE STYLE",
                title: "Stress response mapped",
                body: "The system is learning whether you regulate by containment or motion. Current bias: \(profile.executionBiasTitle.lowercased()).",
                symbol: chapter.symbol,
                accent: chapter.accent
            )

        case .pattern:
            return ChapterInsightPayload(
                eyebrow: "PATTERN BIAS",
                title: "Cognitive signal sharpened",
                body: "Your dominant read is leaning toward \(profile.dominantCategoryTitle.lowercased()). The dossier has enough texture to forecast behavior.",
                symbol: chapter.symbol,
                accent: chapter.accent
            )

        case .shadow:
            return ChapterInsightPayload(
                eyebrow: "PROFILE LOCK",
                title: "Profile 83% locked",
                body: "The psychological read is stable. Face geometry will finish the portrait and finalize the dossier.",
                symbol: chapter.symbol,
                accent: chapter.accent
            )
        }
    }
}
