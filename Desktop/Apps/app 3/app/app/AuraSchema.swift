import Foundation

enum AuraLightingEnvironment: String, Codable, CaseIterable {
    case warmLamp = "warm_lamp"
    case melancholicBlue = "melancholic_blue"
    case pitchBlack = "pitch_black"
}

enum AuraHapticBed: String, Codable, CaseIterable {
    case none
    case subtleBreathing = "subtle_breathing"
    case anxiousPulse = "anxious_pulse"
}

enum AuraContentBlockType: Equatable, Codable {
    case ambientThought
    case cognitiveHesitation
    case somaticWhisper
    case tactileArtifact
    case unknown(String)

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        switch raw {
        case "ambient_thought":
            self = .ambientThought
        case "cognitive_hesitation":
            self = .cognitiveHesitation
        case "somatic_whisper":
            self = .somaticWhisper
        case "tactile_artifact":
            self = .tactileArtifact
        default:
            self = .unknown(raw)
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .ambientThought:
            try container.encode("ambient_thought")
        case .cognitiveHesitation:
            try container.encode("cognitive_hesitation")
        case .somaticWhisper:
            try container.encode("somatic_whisper")
        case .tactileArtifact:
            try container.encode("tactile_artifact")
        case .unknown(let raw):
            try container.encode(raw)
        }
    }
}

enum AuraShardGesture: Equatable, Codable {
    case pullUp
    case swipeRight
    case unknown(String)

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        switch raw {
        case "pull_up":
            self = .pullUp
        case "swipe_right":
            self = .swipeRight
        default:
            self = .unknown(raw)
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .pullUp:
            try container.encode("pull_up")
        case .swipeRight:
            try container.encode("swipe_right")
        case .unknown(let raw):
            try container.encode(raw)
        }
    }
}

struct AuraSceneDirective: Codable, Equatable {
    var cameraZDepth: Double
    var lightingEnvironment: AuraLightingEnvironment
    var hapticBed: AuraHapticBed

    enum CodingKeys: String, CodingKey {
        case cameraZDepth = "camera_z_depth"
        case lightingEnvironment = "lighting_environment"
        case hapticBed = "haptic_bed"
    }
}

struct AuraContentBlock: Codable, Equatable {
    var type: AuraContentBlockType
    var text: String?
    var abortedText: String?
    var mediaPrompt: String?

    enum CodingKeys: String, CodingKey {
        case type
        case text
        case abortedText = "aborted_text"
        case mediaPrompt = "media_prompt"
    }
}

struct AuraPrefetchShard: Codable, Equatable {
    var intent: String
    var label: String
    var gesture: AuraShardGesture
}

struct AuraEnvelope: Codable, Equatable {
    var schemaVersion: Int
    var internalMonologue: String
    var sceneDirective: AuraSceneDirective
    var contentBlocks: [AuraContentBlock]
    var prefetchShards: [AuraPrefetchShard]

    enum CodingKeys: String, CodingKey {
        case schemaVersion = "schema_version"
        case internalMonologue = "internal_monologue"
        case sceneDirective = "scene_directive"
        case contentBlocks = "content_blocks"
        case prefetchShards = "prefetch_shards"
    }

    static let initialSchemaVersion = 1

    static let jsonSchema: [String: Any] = [
        "type": "object",
        "required": ["schema_version", "internal_monologue", "scene_directive", "content_blocks", "prefetch_shards"],
        "additionalProperties": false,
        "properties": [
            "schema_version": [
                "type": "integer",
                "enum": [1]
            ],
            "internal_monologue": ["type": "string"],
            "scene_directive": [
                "type": "object",
                "required": ["camera_z_depth", "lighting_environment", "haptic_bed"],
                "additionalProperties": false,
                "properties": [
                    "camera_z_depth": ["type": "number"],
                    "lighting_environment": [
                        "type": "string",
                        "enum": ["warm_lamp", "melancholic_blue", "pitch_black"]
                    ],
                    "haptic_bed": [
                        "type": "string",
                        "enum": ["none", "subtle_breathing", "anxious_pulse"]
                    ]
                ]
            ],
            "content_blocks": [
                "type": "array",
                "items": [
                    "type": "object",
                    "required": ["type"],
                    "properties": [
                        "type": [
                            "type": "string",
                            "enum": ["ambient_thought", "cognitive_hesitation", "somatic_whisper", "tactile_artifact"]
                        ],
                        "text": ["type": "string"],
                        "aborted_text": ["type": "string"],
                        "media_prompt": ["type": "string"]
                    ]
                ]
            ],
            "prefetch_shards": [
                "type": "array",
                "items": [
                    "type": "object",
                    "required": ["intent", "label", "gesture"],
                    "properties": [
                        "intent": ["type": "string"],
                        "label": ["type": "string"],
                        "gesture": [
                            "type": "string",
                            "enum": ["pull_up", "swipe_right"]
                        ]
                    ]
                ]
            ]
        ]
    ]

    static func fallbackAmbientThought(_ text: String) -> AuraEnvelope {
        AuraEnvelope(
            schemaVersion: initialSchemaVersion,
            internalMonologue: "fallback",
            sceneDirective: AuraSceneDirective(
                cameraZDepth: 2.8,
                lightingEnvironment: .melancholicBlue,
                hapticBed: .none
            ),
            contentBlocks: [AuraContentBlock(type: .ambientThought, text: text, abortedText: nil, mediaPrompt: nil)],
            prefetchShards: []
        )
    }

    func fallbackDisplayText() -> String {
        for block in contentBlocks {
            switch block.type {
            case .cognitiveHesitation:
                if let text = block.text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    return text
                }
                if let aborted = block.abortedText, !aborted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    return aborted
                }
            case .ambientThought, .somaticWhisper, .tactileArtifact, .unknown:
                if let text = block.text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    return text
                }
            }
        }
        return "..."
    }
}

struct AuraValidationResult {
    var envelope: AuraEnvelope?
    var issues: [String]

    var isValid: Bool {
        envelope != nil && issues.isEmpty
    }
}

struct AuraSceneTimelineItem: Identifiable, Equatable {
    let id: UUID
    let messageID: UUID
    let envelope: AuraEnvelope
    let createdAt: Date
}

enum ChatTimelineItem: Identifiable, Equatable {
    case message(ChatMessage)
    case scene(AuraSceneTimelineItem)

    var id: UUID {
        switch self {
        case .message(let message):
            return message.id
        case .scene(let scene):
            return scene.id
        }
    }

    var createdAt: Date {
        switch self {
        case .message(let message):
            return message.createdAt
        case .scene(let scene):
            return scene.createdAt
        }
    }
}
