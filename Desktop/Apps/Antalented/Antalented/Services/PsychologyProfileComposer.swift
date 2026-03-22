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
            ("Strategic Control", mach),
            ("Adaptive Endurance", resilience),
            ("Pattern Recognition", cognition),
            ("Shadow Integration", shadow)
        ]

        let dominant = axes.max(by: { $0.1 < $1.1 })?.0 ?? "Strategic Control"
        let pressurePoint = axes.min(by: { $0.1 < $1.1 })?.0 ?? "Shadow Integration"
        let directive = integrationDirective(dominant: dominant, pressurePoint: pressurePoint)

        let summary = """
        Audit complete. \(archetype.name) profiles run strongest when \(dominant.lowercased()) is paired with restraint. The recurring pressure point is \(pressurePoint.lowercased()). The move is not to become softer; it is to become cleaner. Delay the first reaction, name the real pressure, and turn intensity into one precise visible action.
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
        case ("Strategic Control", _):
            return "Hold the first move longer. Strategy sharpens when reaction time slows."
        case ("Adaptive Endurance", _):
            return "Translate pressure into rhythm before you translate it into action."
        case ("Pattern Recognition", _):
            return "Name the pattern in one sentence, then act on one observable fact."
        case ("Shadow Integration", _):
            return "Bring hidden motives into language before they leak into behavior."
        default:
            return "Delay reaction. Clarify pressure. Choose one exact move."
        }
    }
}
