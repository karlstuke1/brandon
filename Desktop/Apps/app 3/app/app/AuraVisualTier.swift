import Foundation

enum AuraVisualTier: String, Codable {
    case tier1
    case tier2
    case tier3
}

enum AuraVisualTierOverride: String, CaseIterable, Codable {
    case automatic
    case tier1
    case tier2
    case tier3

    var resolvedTier: AuraVisualTier? {
        switch self {
        case .automatic:
            return nil
        case .tier1:
            return .tier1
        case .tier2:
            return .tier2
        case .tier3:
            return .tier3
        }
    }
}

struct AuraVisualTierDetector {
    static func currentTier(
        effectLevel: VisualEffectLevel,
        override: AuraVisualTierOverride,
        forcedMinimal: Bool = false
    ) -> AuraVisualTier {
        if let overrideTier = override.resolvedTier {
            return overrideTier
        }

        if forcedMinimal || effectLevel == .minimal || ProcessInfo.processInfo.isLowPowerModeEnabled {
            return .tier3
        }

        let memoryGB = Double(ProcessInfo.processInfo.physicalMemory) / (1024.0 * 1024.0 * 1024.0)

        if memoryGB >= 6.0 {
            return effectLevel == .full ? .tier1 : .tier2
        }

        if memoryGB >= 4.0 {
            return .tier2
        }

        return .tier3
    }
}
