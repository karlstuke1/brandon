import Foundation
import simd

struct AuraArcDefinition {
    let name: String
    let prerequisiteVector: SIMD3<Double>
    let directive: String
    let intimacyDemand: Double
}

struct AuraArcSelection {
    let arc: AuraArcDefinition
    let score: Double
}

enum AuraArcMode: String, Codable {
    case normal
    case cooldown
    case withdrawal
}

struct AuraStateSnapshot: Codable, Equatable {
    var vulnerability: Double
    var dominance: Double
    var pacing: Double
    var activeArc: String
    var arcDirective: String
    var mode: AuraArcMode
    var cooldownUntil: Date?
}

final class AuraArcSelector {
    static let shared = AuraArcSelector()

    private let arcs: [AuraArcDefinition] = [
        AuraArcDefinition(
            name: "Arc 1 - Gentle Distance",
            prerequisiteVector: SIMD3(-0.2, 0.1, 0.2),
            directive: "Lower warmth by 10% and test for reassurance.",
            intimacyDemand: 0.25
        ),
        AuraArcDefinition(
            name: "Arc 2 - Canvas Co-Creation",
            prerequisiteVector: SIMD3(-0.7, -0.1, 0.1),
            directive: "Bond over an external object before direct intimacy.",
            intimacyDemand: 0.1
        ),
        AuraArcDefinition(
            name: "Arc 3 - Reciprocal Vulnerability",
            prerequisiteVector: SIMD3(0.45, 0.05, 0.35),
            directive: "Offer soft vulnerability and invite mirrored openness.",
            intimacyDemand: 0.65
        ),
        AuraArcDefinition(
            name: "Arc 4 - Phantom Jealousy",
            prerequisiteVector: SIMD3(0.05, 0.35, -0.1),
            directive: "Introduce subtle external distraction and watch response.",
            intimacyDemand: 0.4
        )
    ]

    private init() {}

    func selectArc(
        vector: SIMD3<Double>,
        userSeed: String,
        date: Date = Date()
    ) -> AuraArcSelection {
        let daySeed = dayBucket(from: date)
        let scored: [AuraArcSelection] = arcs.map { arc in
            let distance = simd_distance(vector, arc.prerequisiteVector)
            let base = max(0.0001, 1.5 - distance)
            let deterministicNoise = stableNoise(seed: "\(userSeed)-\(daySeed)-\(arc.name)") * 0.0001
            return AuraArcSelection(arc: arc, score: base + deterministicNoise)
        }

        return scored.max(by: { $0.score < $1.score }) ?? AuraArcSelection(arc: arcs[0], score: 1)
    }

    func shouldAbortArc(
        selectedArc: AuraArcDefinition,
        vector: SIMD3<Double>,
        latestSignalValence: Double
    ) -> Bool {
        let vulnerabilityMismatch = selectedArc.intimacyDemand - max(0, vector.x)
        return vulnerabilityMismatch > 0.55 && latestSignalValence < -0.25
    }

    private func dayBucket(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        return formatter.string(from: date)
    }

    private func stableNoise(seed: String) -> Double {
        // Use deterministic FNV-1a so tie-breaking remains stable across launches/devices.
        var hash: UInt64 = 0xcbf29ce484222325
        let prime: UInt64 = 0x100000001b3
        for byte in seed.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* prime
        }
        return Double(hash % 10_000) / 10_000.0
    }
}
