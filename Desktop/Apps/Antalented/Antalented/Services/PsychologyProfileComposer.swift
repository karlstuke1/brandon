import Foundation

enum PsychologyProfileComposer {
    static func compose(
        archetype: ArchetypeModel,
        answers: [Int],
        threatLevel: Int
    ) -> PsychologyProfileModel {
        let mach = categoryScore(from: Array(answers.prefix(4)), baseline: 67, spread: 20, threatLevel: threatLevel)
        let resilience = categoryScore(from: Array(answers.dropFirst(4).prefix(4)), baseline: 66, spread: 22, threatLevel: threatLevel)
        let cognition = categoryScore(from: Array(answers.dropFirst(8).prefix(4)), baseline: 68, spread: 20, threatLevel: threatLevel)
        let shadow = categoryScore(from: Array(answers.dropFirst(12).prefix(3)), baseline: 70, spread: 18, threatLevel: threatLevel)

        let axes: [(String, Int)] = [
            ("Strategic Clarity", mach),
            ("Steady Resilience", resilience),
            ("Pattern Insight", cognition),
            ("Self-Awareness", shadow)
        ]

        let dominant = axes.max(by: { $0.1 < $1.1 })?.0 ?? "Strategic Clarity"
        let pressurePoint = axes.min(by: { $0.1 < $1.1 })?.0 ?? "Self-Awareness"
        let directive = integrationDirective(dominant: dominant, pressurePoint: pressurePoint)

        let summary = """
        Your results suggest that \(dominant.lowercased()) is a natural strength, while \(pressurePoint.lowercased()) is the area most likely to wobble under pressure. The goal is not to become someone else. It is to spot the pattern earlier, slow the first reaction, and choose a steadier next move.
        """

        return PsychologyProfileModel(
            archetypeId: archetype.id,
            archetypeName: archetype.name,
            archetypeSubtitle: archetype.subtitle,
            threatLevel: threatLevel,
            machiavellianIndex: mach,
            resilienceIndex: resilience,
            cognitionIndex: cognition,
            shadowIndex: shadow,
            dominantVector: dominant,
            pressurePoint: pressurePoint,
            integrationDirective: directive,
            narrativeSummary: summary,
            coldReading: archetype.coldReading
        )
    }

    private static func categoryScore(
        from answers: [Int],
        baseline: Int,
        spread: Int,
        threatLevel: Int
    ) -> Int {
        guard !answers.isEmpty else { return baseline }

        let average = Double(answers.reduce(0, +)) / Double(answers.count)
        let threatBias = max(0, min(5, (threatLevel - 80) / 3))
        let score = baseline + Int((average - 0.5) * Double(spread) * 2.0) + threatBias
        return min(95, max(60, score))
    }

    private static func integrationDirective(dominant: String, pressurePoint: String) -> String {
        switch (dominant, pressurePoint) {
        case ("Strategic Clarity", _):
            return "Pause before the first move. Your judgment improves when you give it one extra beat."
        case ("Steady Resilience", _):
            return "Turn pressure into a steady rhythm before you turn it into action."
        case ("Pattern Insight", _):
            return "Name the pattern simply, then act on one fact you can verify."
        case ("Self-Awareness", _):
            return "Notice what you are protecting before it starts steering the moment."
        default:
            return "Slow the first reaction. Clarify what matters. Choose one useful next move."
        }
    }
}
