import SwiftUI

enum QuestionMotionFamily: String, CaseIterable, Equatable {
    case machiavellian
    case resilience
    case cognition
    case shadow

    var title: String {
        switch self {
        case .machiavellian: return "TACTICAL READOUT"
        case .resilience: return "PRESSURE TEST"
        case .cognition: return "NEURAL TRACE"
        case .shadow: return "SHADOW PROFILE"
        }
    }

    var subtitle: String {
        switch self {
        case .machiavellian: return "Measured for strategy, restraint, and leverage."
        case .resilience: return "Measured for endurance, repair, and momentum."
        case .cognition: return "Measured for pattern-sight, analysis, and silence."
        case .shadow: return "Measured for concealment, ambition, and anomaly."
        }
    }
}

enum QuestionScenePhase: Equatable {
    case intro
    case idle
    case answerSelected
    case transition
}

enum PointCloudRenderMode: Equatable {
    case idle
    case observe
    case loading
    case answerSelected
    case anomaly
    case dissolve
    case reveal
}

struct QuestionSceneDescriptor {
    enum PointCloudPreference: Equatable {
        case none
        case procedural
        case selfiePreferred
    }

    let family: QuestionMotionFamily
    let questionIndex: Int
    let seed: Int
    let accent: Color
    let secondary: Color
    let tertiary: Color
    let meshColors: [Color]
    let particleCount: Int
    let orbitCount: Int
    let connectionOpacity: Double
    let heroLabel: String
    let pointCloudPreference: PointCloudPreference
    let cardDepth: CGFloat
    let cardSpread: CGFloat
    let scanlineStrength: Double

    static func forQuestion(_ question: QuestionModel, index: Int) -> QuestionSceneDescriptor {
        switch question.category {
        case .machiavellian:
            return QuestionSceneDescriptor(
                family: .machiavellian,
                questionIndex: index,
                seed: 400 + question.id,
                accent: .theme.frost,
                secondary: .theme.ember,
                tertiary: .white,
                meshColors: [
                    Color.theme.void,
                    Color.theme.obsidian,
                    Color.theme.graphite,
                    Color.theme.obsidian,
                    Color.theme.frost.opacity(0.70),
                    Color.theme.graphite,
                    Color.theme.void,
                    Color.theme.obsidian,
                    Color.theme.ember.opacity(0.40)
                ],
                particleCount: 24,
                orbitCount: 4,
                connectionOpacity: 0.22,
                heroLabel: "Cold leverage. Precise intent.",
                pointCloudPreference: .none,
                cardDepth: 18,
                cardSpread: 42,
                scanlineStrength: 0.42
            )
        case .resilience:
            return QuestionSceneDescriptor(
                family: .resilience,
                questionIndex: index,
                seed: 800 + question.id,
                accent: .theme.ember,
                secondary: .theme.gold,
                tertiary: .theme.blood,
                meshColors: [
                    Color.theme.void,
                    Color.theme.obsidian,
                    Color.theme.graphite,
                    Color.theme.obsidian,
                    Color.theme.ember.opacity(0.85),
                    Color.theme.graphite,
                    Color.theme.blood.opacity(0.55),
                    Color.theme.obsidian,
                    Color.theme.gold.opacity(0.35)
                ],
                particleCount: 28,
                orbitCount: 3,
                connectionOpacity: 0.18,
                heroLabel: "Hold pressure. Break, then recover.",
                pointCloudPreference: .none,
                cardDepth: 16,
                cardSpread: 34,
                scanlineStrength: 0.26
            )
        case .cognition:
            return QuestionSceneDescriptor(
                family: .cognition,
                questionIndex: index,
                seed: 1200 + question.id,
                accent: .theme.frost,
                secondary: .white,
                tertiary: .theme.gold,
                meshColors: [
                    Color.theme.void,
                    Color.theme.obsidian,
                    Color.theme.graphite,
                    Color.theme.frost.opacity(0.28),
                    Color(hex: "1D3557"),
                    Color.theme.graphite,
                    Color.theme.void,
                    Color.theme.obsidian,
                    Color.theme.gold.opacity(0.22)
                ],
                particleCount: 32,
                orbitCount: 2,
                connectionOpacity: 0.26,
                heroLabel: "Pattern density rising.",
                pointCloudPreference: .none,
                cardDepth: 14,
                cardSpread: 36,
                scanlineStrength: 0.18
            )
        case .shadow:
            return QuestionSceneDescriptor(
                family: .shadow,
                questionIndex: index,
                seed: 1600 + question.id,
                accent: .theme.gold,
                secondary: .theme.blood,
                tertiary: .theme.frost,
                meshColors: [
                    Color.theme.void,
                    Color.theme.obsidian,
                    Color.theme.graphite,
                    Color.theme.obsidian,
                    Color.theme.gold.opacity(0.50),
                    Color.theme.graphite,
                    Color.theme.blood.opacity(0.35),
                    Color.theme.obsidian,
                    Color.theme.frost.opacity(0.20)
                ],
                particleCount: 20,
                orbitCount: 1,
                connectionOpacity: 0.34,
                heroLabel: "The hidden structure is surfacing.",
                pointCloudPreference: .selfiePreferred,
                cardDepth: 22,
                cardSpread: 48,
                scanlineStrength: 0.12
            )
        }
    }

    static func onboarding(page: Int) -> QuestionSceneDescriptor {
        switch page {
        case 0:
            return QuestionSceneDescriptor(
                family: .shadow,
                questionIndex: page,
                seed: 2100,
                accent: .theme.frost,
                secondary: .theme.gold,
                tertiary: .theme.white,
                meshColors: [
                    Color.theme.void,
                    Color.theme.obsidian,
                    Color.theme.graphite,
                    Color.theme.obsidian,
                    Color.theme.frost.opacity(0.38),
                    Color.theme.graphite,
                    Color.theme.void,
                    Color.theme.obsidian,
                    Color.theme.gold.opacity(0.18)
                ],
                particleCount: 16,
                orbitCount: 1,
                connectionOpacity: 0.28,
                heroLabel: "A different way of seeing you.",
                pointCloudPreference: .procedural,
                cardDepth: 12,
                cardSpread: 32,
                scanlineStrength: 0.12
            )
        case 1:
            return QuestionSceneDescriptor(
                family: .machiavellian,
                questionIndex: page,
                seed: 2200,
                accent: .theme.frost,
                secondary: .theme.ember,
                tertiary: .theme.gold,
                meshColors: [
                    Color.theme.void,
                    Color.theme.obsidian,
                    Color.theme.graphite,
                    Color.theme.obsidian,
                    Color.theme.frost.opacity(0.60),
                    Color.theme.graphite,
                    Color.theme.void,
                    Color.theme.obsidian,
                    Color.theme.ember.opacity(0.24)
                ],
                particleCount: 18,
                orbitCount: 4,
                connectionOpacity: 0.18,
                heroLabel: "We don't score comfort.",
                pointCloudPreference: .none,
                cardDepth: 12,
                cardSpread: 28,
                scanlineStrength: 0.36
            )
        case 2:
            return QuestionSceneDescriptor(
                family: .cognition,
                questionIndex: page,
                seed: 2300,
                accent: .theme.frost,
                secondary: .theme.white,
                tertiary: .theme.gold,
                meshColors: [
                    Color.theme.void,
                    Color.theme.obsidian,
                    Color.theme.graphite,
                    Color.theme.obsidian,
                    Color(hex: "133A59"),
                    Color.theme.graphite,
                    Color.theme.void,
                    Color.theme.obsidian,
                    Color.theme.gold.opacity(0.18)
                ],
                particleCount: 22,
                orbitCount: 2,
                connectionOpacity: 0.22,
                heroLabel: "What awaits inside the protocol.",
                pointCloudPreference: .none,
                cardDepth: 12,
                cardSpread: 28,
                scanlineStrength: 0.12
            )
        default:
            return QuestionSceneDescriptor(
                family: .shadow,
                questionIndex: page,
                seed: 2400,
                accent: .theme.gold,
                secondary: .theme.ember,
                tertiary: .theme.frost,
                meshColors: [
                    Color.theme.void,
                    Color.theme.obsidian,
                    Color.theme.graphite,
                    Color.theme.obsidian,
                    Color.theme.gold.opacity(0.44),
                    Color.theme.graphite,
                    Color.theme.void,
                    Color.theme.obsidian,
                    Color.theme.ember.opacity(0.20)
                ],
                particleCount: 18,
                orbitCount: 1,
                connectionOpacity: 0.30,
                heroLabel: "Not everyone is common.",
                pointCloudPreference: .procedural,
                cardDepth: 14,
                cardSpread: 30,
                scanlineStrength: 0.10
            )
        }
    }

    static var analysisSequence: QuestionSceneDescriptor {
        QuestionSceneDescriptor(
            family: .cognition,
            questionIndex: 0,
            seed: 3000,
            accent: .theme.frost,
            secondary: .theme.ember,
            tertiary: .theme.gold,
            meshColors: [
                Color.theme.void,
                Color.theme.obsidian,
                Color.theme.graphite,
                Color.theme.obsidian,
                Color.theme.frost.opacity(0.65),
                Color.theme.graphite,
                Color.theme.blood.opacity(0.16),
                Color.theme.obsidian,
                Color.theme.ember.opacity(0.28)
            ],
            particleCount: 30,
            orbitCount: 4,
            connectionOpacity: 0.20,
            heroLabel: "Compiling latent pattern geometry.",
            pointCloudPreference: .selfiePreferred,
            cardDepth: 20,
            cardSpread: 44,
            scanlineStrength: 0.30
        )
    }

    static var resultRevealBackdrop: QuestionSceneDescriptor {
        QuestionSceneDescriptor(
            family: .shadow,
            questionIndex: 0,
            seed: 3200,
            accent: .theme.gold,
            secondary: .theme.ember,
            tertiary: .theme.frost,
            meshColors: [
                Color.theme.void,
                Color.theme.obsidian,
                Color.theme.graphite,
                Color.theme.obsidian,
                Color.theme.gold.opacity(0.55),
                Color.theme.graphite,
                Color.theme.blood.opacity(0.24),
                Color.theme.obsidian,
                Color.theme.frost.opacity(0.18)
            ],
            particleCount: 22,
            orbitCount: 1,
            connectionOpacity: 0.34,
            heroLabel: "The dossier is now visible.",
            pointCloudPreference: .selfiePreferred,
            cardDepth: 24,
            cardSpread: 48,
            scanlineStrength: 0.14
        )
    }

    func pointCloudMode(for phase: QuestionScenePhase) -> PointCloudRenderMode {
        switch phase {
        case .intro:
            return pointCloudPreference == .none ? .idle : .observe
        case .idle:
            switch family {
            case .shadow: return .observe
            case .cognition: return .loading
            default: return .idle
            }
        case .answerSelected:
            return family == .shadow ? .anomaly : .answerSelected
        case .transition:
            return .dissolve
        }
    }

    func emphasisTokens(for prompt: String) -> [String] {
        let stopWords: Set<String> = [
            "about", "above", "after", "again", "against", "because", "before", "being", "their", "there",
            "where", "which", "while", "would", "could", "should", "still", "through", "other", "people",
            "learn", "quiet", "trust", "means", "first", "greatest", "everything", "someone", "sometimes"
        ]
        let tokens = prompt
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { $0.count >= 6 }
            .map { $0.lowercased() }
            .filter { !stopWords.contains($0) }

        var seen = Set<String>()
        return tokens.filter { seen.insert($0).inserted }
    }
}

struct SeededValues {
    let seed: Int

    func unit(_ index: Int) -> Double {
        let value = sin(Double(seed * 97 + index * 57) * 0.7123) * 43758.5453123
        return value - floor(value)
    }

    func range(_ index: Int, _ lower: Double, _ upper: Double) -> Double {
        lower + unit(index) * (upper - lower)
    }

    func cgRange(_ index: Int, _ lower: CGFloat, _ upper: CGFloat) -> CGFloat {
        CGFloat(range(index, Double(lower), Double(upper)))
    }
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}

extension CGFloat {
    static func lerp(_ from: CGFloat, _ to: CGFloat, _ progress: CGFloat) -> CGFloat {
        from + (to - from) * progress
    }
}

extension Double {
    static func lerp(_ from: Double, _ to: Double, _ progress: Double) -> Double {
        from + (to - from) * progress
    }
}
