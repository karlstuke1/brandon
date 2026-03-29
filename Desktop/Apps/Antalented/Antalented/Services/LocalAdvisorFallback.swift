import Foundation

enum LocalAdvisorFallback {
    static func openingMessage(for profile: PsychologyProfileModel) -> String {
        "Bring a real situation, draft, decision, or habit problem. I will help you make it clearer and more actionable."
    }

    static func quickActions(for profile: PsychologyProfileModel) -> [QuickActionModel] {
        [
            QuickActionModel(title: "Build A Plan", prompt: "Help me turn what I want into a simple plan I can follow."),
            QuickActionModel(title: "Think It Through", prompt: "Help me think through this decision and choose the cleanest next step."),
            QuickActionModel(title: "Rewrite Clearly", prompt: "Help me rewrite this so it is shorter and clearer."),
            QuickActionModel(title: "Get Unstuck", prompt: "I feel stuck. Help me simplify what matters and decide what to do next.")
        ]
    }

    static func homeBrief(for profile: PsychologyProfileModel) -> HomeBriefModel {
        HomeBriefModel(
            headline: "\(profile.archetypeName) // Today",
            subheadline: "Lean on \(profile.dominantVector.lowercased()). Watch for \(profile.pressurePoint.lowercased()).",
            body: "Your natural edge today is \(profile.dominantVector.lowercased()). Keep the next move small, visible, and deliberate.",
            status: "READY",
            quickActions: quickActions(for: profile)
        )
    }

    static func missions(for profile: PsychologyProfileModel) -> [MissionCardModel] {
        [
            MissionCardModel(title: "Lower The Internal Volume", whyItMatters: "Your best judgment appears when your body stops sprinting ahead of it.", instruction: "Write the actual problem in one sentence and pick one action for the next hour.", ritualOpening: "Settle first. Then choose.", successMarker: "One sentence. One move.", durationMinutes: 7, difficulty: "low", category: "regulation"),
            MissionCardModel(title: "One Clean Boundary", whyItMatters: "A clear line reduces reactive energy leaks.", instruction: "Send one short boundary, request, or expectation without apology padding.", ritualOpening: "Say less. Mean it.", successMarker: "One clean message sent.", durationMinutes: 12, difficulty: "medium", category: "social"),
            MissionCardModel(title: "Map The Pressure", whyItMatters: "Clarity drops when everything feels equally urgent.", instruction: "Split the pressure into controllable, influenceable, and noise. Schedule one controllable action.", ritualOpening: "Sort it before you solve it.", successMarker: "A real next move is scheduled.", durationMinutes: 15, difficulty: "medium", category: "clarity")
        ]
    }

    static func quote(for profile: PsychologyProfileModel) -> DailyQuoteModel {
        DailyQuoteModel(
            quote: "Clarity grows when you stop treating every feeling like a command.",
            attribution: "Antalented",
            reflectionPrompt: "Where does \(profile.pressurePoint.lowercased()) rush you before you have the full picture?",
            mantra: "Pause first. Choose second."
        )
    }

    static func dossier(for profile: PsychologyProfileModel) -> DossierInsightBundle {
        DossierInsightBundle(
            opening: "\(profile.dominantVector) is a real strength. The watchpoint is \(profile.pressurePoint), especially when pressure rises.",
            sections: [
                DossierInsightSection(title: "Core Strength", body: "\(profile.dominantVector) is strongest when you stay calm enough to notice structure before acting."),
                DossierInsightSection(title: "Growth Edge", body: "\(profile.pressurePoint) is where urgency, overexplaining, or premature force can take over."),
                DossierInsightSection(title: "Reset Strategy", body: "Pause. Name the actual pressure in one sentence. Choose one visible action that reduces friction today.")
            ]
        )
    }

    static func reply(to input: String, profile: PsychologyProfileModel) -> String {
        let text = input.lowercased()
        if text.contains("text") || text.contains("message") || text.contains("email") {
            return "State the fact, name the boundary or request, and end cleanly. If you want, paste the exact situation and I will draft it."
        }
        if text.contains("anxious") || text.contains("overthinking") || text.contains("stuck") {
            return "Write the real problem in one sentence, choose one thing you control in the next 20 minutes, and do that before analyzing again."
        }
        return "Name the real pressure in one sentence, strip the problem down to what is observable, and choose one move that reduces chaos today."
    }

    static func interactiveReply(to input: String, profile: PsychologyProfileModel) -> AdvisorTurnEnvelope {
        let response = reply(to: input, profile: profile)
        return AdvisorTurnEnvelope(
            transcript: response,
            sessionBadge: "AI ADVISOR",
            statusLine: "Local fallback",
            composerPlaceholder: "Ask a follow-up or paste the exact situation",
            blocks: [
                AdvisorFeedBlock(type: .assistantMessage, body: response, accentHex: "F97316"),
                AdvisorFeedBlock(
                    type: .replyChips,
                    eyebrow: "NEXT",
                    title: "Useful next angles",
                    actions: [
                        AdvisorFeedAction(label: "Make it concrete", prompt: "Using what I just shared, make the next step concrete and specific.", style: .gold, dispatch: .sendMessage, icon: "list.number"),
                        AdvisorFeedAction(label: "Draft it", prompt: "Using what I just shared, draft the cleanest message or wording.", style: .steel, dispatch: .sendMessage, icon: "paperplane"),
                        AdvisorFeedAction(label: "Risk check", prompt: "Using what I just shared, tell me what I might be missing.", style: .ember, dispatch: .sendMessage, icon: "exclamationmark.triangle")
                    ]
                )
            ]
        )
    }
}
