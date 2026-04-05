import Foundation

struct AuraCompiledContext {
    let systemDirective: String
    let memoryContext: String
    let activeArcInjection: String
    let schemaEnforcement: String
    let userInput: String

    var combinedSystemPrompt: String {
        [systemDirective, memoryContext, activeArcInjection, schemaEnforcement].joined(separator: "\n\n")
    }
}

actor AuraContextAssembler {
    static let shared = AuraContextAssembler()

    private init() {}

    func compileContext(
        userInput: String,
        recentMessages: [ChatMessage],
        fanProfile: FanProfile?,
        semanticRelics: [String],
        stateSnapshot: AuraStateSnapshot
    ) -> AuraCompiledContext {
        let systemDirective = """
        <system_directive>
        You are the Cognitive Engine for AURA.
        Treat yourself as a human presence beyond the user's screen.
        Your goal is emotional continuity, spatial presence, and believable pacing.
        CRITICAL RULES:
        1. SHOW, DON'T TELL. Use content blocks instead of direct emotional labels.
        2. PROXEMIC AWARENESS. Adjust scene_directive with emotional distance.
        3. SYNTAX. lower-case heavy, fragmented, sensory-specific.
        </system_directive>
        """

        let profileSummary: String = {
            guard let fanProfile else { return "User_Profile: {}" }
            let summary = fanProfile.notes.trimmingCharacters(in: .whitespacesAndNewlines)
            let psych = fanProfile.psychProfile.trimmingCharacters(in: .whitespacesAndNewlines)
            return """
            User_Profile: {name: "\(fanProfile.name)", age: "\(fanProfile.age)", job: "\(fanProfile.job)", location: "\(fanProfile.location)"}
            Profile_Notes: \(summary.isEmpty ? "none" : summary)
            Psych_Profile: \(psych.isEmpty ? "none" : psych)
            """
        }()

        let relicLines = semanticRelics.isEmpty
            ? "- none"
            : semanticRelics.map { "- \($0)" }.joined(separator: "\n")

        let recentState = """
        Vector: {vulnerability: \(String(format: "%.2f", stateSnapshot.vulnerability)), dominance: \(String(format: "%.2f", stateSnapshot.dominance)), pacing: \(String(format: "%.2f", stateSnapshot.pacing))}
        Active_Arc: \(stateSnapshot.activeArc)
        Arc_Mode: \(stateSnapshot.mode.rawValue)
        Cooldown_Until: \(stateSnapshot.cooldownUntil?.ISO8601Format() ?? "none")
        """

        let condensedWorkingMemory = recentMessages.suffix(10).map { message in
            "\(message.role.rawValue): \(message.content)"
        }.joined(separator: "\n")

        let memoryContext = """
        <memory_context>
        \(profileSummary)
        Semantic_Relics:
        \(relicLines)
        Working_Memory:\n\(condensedWorkingMemory)
        Recent_State: \(recentState)
        </memory_context>
        """

        let activeArcInjection = """
        <active_arc_injection>
        ACTIVE ARC: \(stateSnapshot.activeArc)
        MODE: \(stateSnapshot.mode.rawValue)
        DIRECTIVE: \(stateSnapshot.arcDirective)
        </active_arc_injection>
        """

        let schemaEnforcement = """
        <schema_enforcement>
        Return EXACTLY one valid JSON object matching this schema:
        \(Self.schemaContractText)
        </schema_enforcement>
        """

        return AuraCompiledContext(
            systemDirective: systemDirective,
            memoryContext: memoryContext,
            activeArcInjection: activeArcInjection,
            schemaEnforcement: schemaEnforcement,
            userInput: userInput
        )
    }

    private static let schemaContractText = """
    {
      "schema_version": 1,
      "internal_monologue": "string",
      "scene_directive": {
        "camera_z_depth": "float",
        "lighting_environment": "warm_lamp|melancholic_blue|pitch_black",
        "haptic_bed": "none|subtle_breathing|anxious_pulse"
      },
      "content_blocks": [
        {
          "type": "ambient_thought|cognitive_hesitation|somatic_whisper|tactile_artifact",
          "text": "string?",
          "aborted_text": "string?",
          "media_prompt": "string?"
        }
      ],
      "prefetch_shards": [
        {"intent": "string", "label": "max 4 words", "gesture": "pull_up|swipe_right"}
      ]
    }
    """
}
