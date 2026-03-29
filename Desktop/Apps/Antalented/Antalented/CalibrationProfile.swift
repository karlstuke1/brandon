import SwiftUI

enum CalibrationIntent: String, CaseIterable, Identifiable, Codable, Hashable {
    case decodeSelf = "decode_self"
    case socialRead = "social_read"
    case clearerMoves = "clearer_moves"
    case shadowPattern = "shadow_pattern"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .decodeSelf:
            return "Decode myself"
        case .socialRead:
            return "See how others read me"
        case .clearerMoves:
            return "Get clearer next moves"
        case .shadowPattern:
            return "Expose the shadow pattern"
        }
    }

    var subtitle: String {
        switch self {
        case .decodeSelf:
            return "A sharper internal readout."
        case .socialRead:
            return "Read the room with less noise."
        case .clearerMoves:
            return "Turn ambiguity into motion."
        case .shadowPattern:
            return "Name the part you normally hide."
        }
    }

    var symbol: String {
        switch self {
        case .decodeSelf:
            return "brain.head.profile"
        case .socialRead:
            return "person.2.wave.2"
        case .clearerMoves:
            return "scope"
        case .shadowPattern:
            return "moon.stars.fill"
        }
    }

    var compactTitle: String {
        switch self {
        case .decodeSelf:
            return "Self read"
        case .socialRead:
            return "Social read"
        case .clearerMoves:
            return "Next moves"
        case .shadowPattern:
            return "Shadow"
        }
    }

    var previewHeadline: String {
        switch self {
        case .decodeSelf:
            return "Your internal pattern is already surfacing."
        case .socialRead:
            return "Your social pattern is already surfacing."
        case .clearerMoves:
            return "Your next-move protocol is already surfacing."
        case .shadowPattern:
            return "Your shadow contour is already surfacing."
        }
    }

    var paywallPromise: String {
        switch self {
        case .decodeSelf:
            return "Unlock the full dossier, blind spots, and daily protocol."
        case .socialRead:
            return "Unlock the social readout, pressure cues, and advisor."
        case .clearerMoves:
            return "Unlock concrete next moves, missions, and advisor drafts."
        case .shadowPattern:
            return "Unlock the shadow readout, regulation protocol, and missions."
        }
    }
}

enum CalibrationTone: String, CaseIterable, Identifiable, Codable {
    case clinical
    case balanced
    case unfiltered

    var id: String { rawValue }

    var label: String {
        switch self {
        case .clinical:
            return "Clinical"
        case .balanced:
            return "Balanced"
        case .unfiltered:
            return "Unfiltered"
        }
    }

    var subtitle: String {
        switch self {
        case .clinical:
            return "Cool, restrained, precise."
        case .balanced:
            return "Sharp, calm, and useful."
        case .unfiltered:
            return "Tactile, intense, direct."
        }
    }

    var mix: Double {
        switch self {
        case .clinical:
            return 0.0
        case .balanced:
            return 0.5
        case .unfiltered:
            return 1.0
        }
    }

    static func from(mix: Double) -> CalibrationTone {
        switch mix {
        case ..<0.25:
            return .clinical
        case ..<0.75:
            return .balanced
        default:
            return .unfiltered
        }
    }
}

struct CalibrationProfileSnapshot {
    static let intentsKey = "antalented.calibration.intents"
    static let toneKey = "antalented.calibration.tone"

    let intents: [CalibrationIntent]
    let tone: CalibrationTone

    var primaryIntent: CalibrationIntent {
        intents.first ?? .decodeSelf
    }

    var toneLabel: String {
        tone.label
    }

    var onboardingTease: String {
        "\(primaryIntent.previewHeadline) The finished dossier will match a \(tone.label.lowercased()) tone."
    }

    var promiseLine: String {
        primaryIntent.paywallPromise
    }

    var primaryBadge: String {
        "\(primaryIntent.compactTitle) • \(tone.label)"
    }

    static func load(defaults: UserDefaults = .standard) -> CalibrationProfileSnapshot {
        let intentsCSV = defaults.string(forKey: intentsKey) ?? ""
        let intents = intentsCSV
            .split(separator: ",")
            .compactMap { CalibrationIntent(rawValue: String($0)) }

        let toneRaw = defaults.string(forKey: toneKey)
        let tone = CalibrationTone(rawValue: toneRaw ?? "") ?? .balanced

        return CalibrationProfileSnapshot(
            intents: intents.isEmpty ? [.decodeSelf] : intents,
            tone: tone
        )
    }

    static func save(
        intents: [CalibrationIntent],
        tone: CalibrationTone,
        defaults: UserDefaults = .standard
    ) {
        let normalized = intents.isEmpty ? [.decodeSelf] : intents
        defaults.set(
            normalized.map(\.rawValue).joined(separator: ","),
            forKey: intentsKey
        )
        defaults.set(tone.rawValue, forKey: toneKey)
    }
}
