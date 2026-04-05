import Foundation
import SwiftUI

enum VisualEffectLevel: String, CaseIterable, Codable {
    case full
    case balanced
    case minimal

    var blurMultiplier: CGFloat {
        switch self {
        case .full: return 1.0
        case .balanced: return 0.75
        case .minimal: return 0.4
        }
    }

    var allowsMotionParallax: Bool {
        switch self {
        case .full, .balanced: return true
        case .minimal: return false
        }
    }

    var maxBackgroundParticles: Int {
        switch self {
        case .full: return 12
        case .balanced: return 8
        case .minimal: return 4
        }
    }
}

enum AvatarPresentationMode: String, CaseIterable, Codable {
    case liveBackground
    case immersiveOnly
}

@MainActor
final class FeatureFlags: ObservableObject {
    static let shared = FeatureFlags()

    @AppStorage("visualEffectLevel") private var storedVisualEffectLevel = VisualEffectLevel.balanced.rawValue
    @AppStorage("auraEnabled") private var storedAuraEnabled = true
    @AppStorage("auraTelemetryEnabled") private var storedAuraTelemetryEnabled = true
    @AppStorage("auraAutoOptEnabled") private var storedAuraAutoOptEnabled = true
    @AppStorage("auraVisualTierOverride") private var storedAuraVisualTierOverride = AuraVisualTierOverride.automatic.rawValue
    @AppStorage("avatarPresentationMode") private var storedAvatarPresentationMode = AvatarPresentationMode.liveBackground.rawValue

    var visualEffectLevel: VisualEffectLevel {
        get { VisualEffectLevel(rawValue: storedVisualEffectLevel) ?? .balanced }
        set {
            storedVisualEffectLevel = newValue.rawValue
            objectWillChange.send()
        }
    }

    var auraEnabled: Bool {
        get { storedAuraEnabled }
        set {
            storedAuraEnabled = newValue
            objectWillChange.send()
        }
    }

    var auraTelemetryEnabled: Bool {
        get { storedAuraTelemetryEnabled }
        set {
            storedAuraTelemetryEnabled = newValue
            objectWillChange.send()
        }
    }

    var auraAutoOptEnabled: Bool {
        get { storedAuraAutoOptEnabled }
        set {
            storedAuraAutoOptEnabled = newValue
            objectWillChange.send()
        }
    }

    var auraVisualTierOverride: AuraVisualTierOverride {
        get { AuraVisualTierOverride(rawValue: storedAuraVisualTierOverride) ?? .automatic }
        set {
            storedAuraVisualTierOverride = newValue.rawValue
            objectWillChange.send()
        }
    }

    var avatarPresentationMode: AvatarPresentationMode {
        get { AvatarPresentationMode(rawValue: storedAvatarPresentationMode) ?? .liveBackground }
        set {
            storedAvatarPresentationMode = newValue.rawValue
            objectWillChange.send()
        }
    }

    private init() {}
}
