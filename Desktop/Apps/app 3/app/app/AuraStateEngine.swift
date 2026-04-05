import Foundation
import Supabase
import simd

enum AuraUserSignal {
    case textMessage(text: String)
    case shardSelection(intent: String)
    case whisperHold(duration: TimeInterval)
    case leanIn
    case leanOut
}

@MainActor
final class AuraStateEngine: ObservableObject {
    static let shared = AuraStateEngine()

    @Published private(set) var vulnerability: Double
    @Published private(set) var dominance: Double
    @Published private(set) var pacing: Double
    @Published private(set) var activeArc: String
    @Published private(set) var arcDirective: String
    @Published private(set) var mode: AuraArcMode
    @Published private(set) var cooldownUntil: Date?

    private let alpha = 0.85
    private let defaults = UserDefaults.standard

    private let vulnerabilityKey = "aura.state.vulnerability"
    private let dominanceKey = "aura.state.dominance"
    private let pacingKey = "aura.state.pacing"
    private let activeArcKey = "aura.state.activeArc"
    private let arcDirectiveKey = "aura.state.arcDirective"
    private let modeKey = "aura.state.mode"
    private let cooldownKey = "aura.state.cooldown"

    private init() {
        vulnerability = defaults.object(forKey: vulnerabilityKey) as? Double ?? 0.0
        dominance = defaults.object(forKey: dominanceKey) as? Double ?? 0.0
        pacing = defaults.object(forKey: pacingKey) as? Double ?? 0.0
        activeArc = defaults.string(forKey: activeArcKey) ?? "Arc 1 - Gentle Distance"
        arcDirective = defaults.string(forKey: arcDirectiveKey) ?? "Lower warmth by 10% and test for reassurance."
        mode = AuraArcMode(rawValue: defaults.string(forKey: modeKey) ?? "normal") ?? .normal
        cooldownUntil = defaults.object(forKey: cooldownKey) as? Date
    }

    var snapshot: AuraStateSnapshot {
        AuraStateSnapshot(
            vulnerability: vulnerability,
            dominance: dominance,
            pacing: pacing,
            activeArc: activeArc,
            arcDirective: arcDirective,
            mode: mode,
            cooldownUntil: cooldownUntil
        )
    }

    func record(signal: AuraUserSignal) {
        let target = targetVector(for: signal)
        vulnerability = blend(old: vulnerability, target: target.x)
        dominance = blend(old: dominance, target: target.y)
        pacing = blend(old: pacing, target: target.z)

        if let cooldownUntil, Date() >= cooldownUntil {
            mode = .normal
            self.cooldownUntil = nil
        }

        persist()
    }

    func refreshArcSelection(date: Date = Date()) {
        if let cooldownUntil, cooldownUntil > date {
            mode = .cooldown
            persist()
            return
        }

        let vector = SIMD3(vulnerability, dominance, pacing)
        let userSeed = UserTrackingService.shared.getCurrentDeviceId()
        let selection = AuraArcSelector.shared.selectArc(vector: vector, userSeed: userSeed, date: date)
        activeArc = selection.arc.name
        arcDirective = selection.arc.directive
        mode = .normal
        persist()
    }

    func applyDeviationIfNeeded(latestSignalValence: Double) {
        let vector = SIMD3(vulnerability, dominance, pacing)
        guard let selectedArc = arcDefinition(for: activeArc) else { return }
        guard AuraArcSelector.shared.shouldAbortArc(selectedArc: selectedArc, vector: vector, latestSignalValence: latestSignalValence) else {
            return
        }

        mode = .withdrawal
        cooldownUntil = Date().addingTimeInterval(12 * 60 * 60)
        arcDirective = "Abort vulnerability beat, increase distance, use cognitive hesitation, then hold boundaries."
        persist()
    }

    func syncToSupabase() async {
        guard let userId = UserTrackingService.shared.getCurrentUserId() else { return }

        struct AuraStateUpsert: Encodable {
            let user_id: UUID
            let vulnerability: Double
            let dominance: Double
            let pacing: Double
            let active_arc: String
            let arc_mode: String
            let arc_directive: String
            let cooldown_until: String?
            let updated_at: String
        }

        let payload = AuraStateUpsert(
            user_id: userId,
            vulnerability: vulnerability,
            dominance: dominance,
            pacing: pacing,
            active_arc: activeArc,
            arc_mode: mode.rawValue,
            arc_directive: arcDirective,
            cooldown_until: cooldownUntil?.ISO8601Format(),
            updated_at: Date().ISO8601Format()
        )

        do {
            try await SupabaseManager.shared.client
                .from("aura_user_state")
                .upsert(payload)
                .execute()
        } catch {
            print("AuraStateEngine: Supabase sync failed: \(error)")
        }
    }

    private func arcDefinition(for name: String) -> AuraArcDefinition? {
        let vector = SIMD3(vulnerability, dominance, pacing)
        let userSeed = UserTrackingService.shared.getCurrentDeviceId()
        let selection = AuraArcSelector.shared.selectArc(vector: vector, userSeed: userSeed)
        if selection.arc.name == name {
            return selection.arc
        }

        let fallbacks = [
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
        return fallbacks.first(where: { $0.name == name })
    }

    private func targetVector(for signal: AuraUserSignal) -> SIMD3<Double> {
        switch signal {
        case .textMessage(let text):
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            let lower = trimmed.lowercased()
            let vulnerabilitySignal: Double = {
                if lower.contains("i feel") || lower.contains("i'm scared") || lower.contains("im scared") {
                    return 0.8
                }
                if lower.contains("whatever") || lower.contains("lol") {
                    return -0.6
                }
                return 0.1
            }()
            let dominanceSignal: Double = {
                if lower.contains("do this") || lower.contains("send") {
                    return 0.7
                }
                if lower.contains("if you want") || lower.contains("maybe") {
                    return -0.2
                }
                return 0.1
            }()
            let pacingSignal: Double = Double(min(300, trimmed.count)) / 300.0
            return SIMD3(vulnerabilitySignal, dominanceSignal, pacingSignal * 2.0 - 1.0)
        case .shardSelection(let intent):
            let lower = intent.lowercased()
            let vulnerability = lower.contains("listen") || lower.contains("right here") ? 0.65 : 0.2
            return SIMD3(vulnerability, 0.2, 0.1)
        case .whisperHold(let duration):
            let engagement = max(0, min(1, duration / 8.0))
            return SIMD3(engagement, -0.05, 0.45)
        case .leanIn:
            return SIMD3(0.35, 0.1, 0.25)
        case .leanOut:
            return SIMD3(-0.25, -0.1, -0.35)
        }
    }

    private func blend(old: Double, target: Double) -> Double {
        clamp(alpha * old + (1 - alpha) * target)
    }

    private func clamp(_ value: Double) -> Double {
        max(-1.0, min(1.0, value))
    }

    private func persist() {
        defaults.set(vulnerability, forKey: vulnerabilityKey)
        defaults.set(dominance, forKey: dominanceKey)
        defaults.set(pacing, forKey: pacingKey)
        defaults.set(activeArc, forKey: activeArcKey)
        defaults.set(arcDirective, forKey: arcDirectiveKey)
        defaults.set(mode.rawValue, forKey: modeKey)
        defaults.set(cooldownUntil, forKey: cooldownKey)
    }
}
