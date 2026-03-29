import Foundation

enum LocalAdvisorFallback {
    static func openingMessage(for profile: PsychologyProfileModel) -> String {
        """
        You can use this space for anything you want to think through more clearly. Bring a goal, decision, draft, habit, work problem, relationship issue, or something you are overthinking, and I will help you make it more concrete.
        """
    }

    static func quickActions(for profile: PsychologyProfileModel) -> [QuickActionModel] {
        [
            QuickActionModel(
                title: "Build A Plan",
                prompt: "Help me turn something I want to improve into a simple plan I can actually follow."
            ),
            QuickActionModel(
                title: "Think It Through",
                prompt: "Help me think through a decision and find the cleanest next step."
            ),
            QuickActionModel(
                title: "Rewrite Clearly",
                prompt: "Help me rewrite something so it is shorter, clearer, and easier to say."
            ),
            QuickActionModel(
                title: "Get Unstuck",
                prompt: "I feel stuck. Help me simplify what matters and decide what to do next."
            )
        ]
    }

    static func homeBrief(for profile: PsychologyProfileModel) -> HomeBriefModel {
        HomeBriefModel(
            headline: "\(profile.archetypeName) // Today's Focus",
            subheadline: "Lean on \(profile.dominantVector.lowercased()) today. Watch for \(profile.pressurePoint.lowercased()) when pressure rises.",
            body: "Your natural strength right now is \(profile.dominantVector.lowercased()). The easiest way to lose it is to let \(profile.pressurePoint.lowercased()) take over too early. Keep the problem small, name the next useful step, and let consistency do more of the work than intensity.",
            status: "READY FOR TODAY",
            quickActions: quickActions(for: profile)
        )
    }

    static func missions(for profile: PsychologyProfileModel) -> [MissionCardModel] {
        [
            MissionCardModel(
                title: "Lower The Internal Volume",
                whyItMatters: "Your \(profile.dominantVector.lowercased()) works best when your body is not sprinting ahead of your judgment.",
                instruction: "Set a 7-minute timer. Breathe out longer than you breathe in, then write the actual problem in one sentence. End by choosing one thing you can influence before the next hour ends.",
                ritualOpening: "Settle first. Then choose.",
                successMarker: "You finish with one sentence and one decision.",
                durationMinutes: 7,
                difficulty: "low",
                category: "regulation"
            ),
            MissionCardModel(
                title: "One Clean Boundary",
                whyItMatters: "A clear boundary prevents overexplaining, resentment, and reactive energy leaks.",
                instruction: "Choose one person or thread that feels noisy. Send one concise boundary, request, or expectation without apology padding. Keep it factual, brief, and final.",
                ritualOpening: "Say less. Mean it.",
                successMarker: "You send one clean message or say one clean sentence.",
                durationMinutes: 12,
                difficulty: "medium",
                category: "social"
            ),
            MissionCardModel(
                title: "Map The Pressure",
                whyItMatters: "Clarity drops when every decision feels equally urgent.",
                instruction: "Split your current pressure into three columns: controllable, influenceable, and noise. Choose one controllable item and turn it into a 15-minute action block.",
                ritualOpening: "Sort it before you solve it.",
                successMarker: "Your next move is scheduled, not imagined.",
                durationMinutes: 15,
                difficulty: "medium",
                category: "clarity"
            )
        ]
    }

    static func quote(for profile: PsychologyProfileModel) -> DailyQuoteModel {
        DailyQuoteModel(
            quote: "Clarity grows when you stop treating every feeling like a command.",
            attribution: "Antalented",
            reflectionPrompt: "Where does \(profile.pressurePoint.lowercased()) tend to rush you before you have the full picture?",
            mantra: "Pause first. Choose second."
        )
    }

    static func dossier(for profile: PsychologyProfileModel) -> DossierInsightBundle {
        DossierInsightBundle(
            opening: "Your results suggest that \(profile.dominantVector.lowercased()) is a real strength. The main thing to watch is \(profile.pressurePoint.lowercased()), especially when you are under pressure or trying to solve too much at once.",
            sections: [
                DossierInsightSection(
                    title: "Core Strength",
                    body: "\(profile.dominantVector) is the part of you that becomes more useful as you get calmer and more specific. It helps you notice structure and make clearer decisions."
                ),
                DossierInsightSection(
                    title: "Growth Edge",
                    body: "\(profile.pressurePoint) is the area most likely to wobble when pressure rises. That is usually the point where you start moving too fast, overexplaining, or pushing before you are ready."
                ),
                DossierInsightSection(
                    title: "Relationship Pattern",
                    body: "You may be read as more guarded or intense than you intend, especially before people understand your intent. Clearer wording and steadier pacing will usually help more than extra explanation."
                ),
                DossierInsightSection(
                    title: "Reset Strategy",
                    body: "Pause. Name the actual pressure in one sentence. Choose one visible action that reduces friction today. If the urge is to escalate, simplify your language and shrink the next step."
                )
            ]
        )
    }

    static func reply(to input: String, profile: PsychologyProfileModel) -> String {
        let text = input.lowercased()

        if text.contains("text") || text.contains("message") || text.contains("reply") || text.contains("email") {
            return """
            Live pattern: this needs controlled language, not more emotion.

            1. State the fact without heat.
            2. Name the boundary, request, or next step.
            3. End cleanly. Do not defend it twice.

            Draft:
            "Hey, I want to keep this simple. [fact]. What I need now is [boundary/request]. If that does not work, I will step back and revisit later."

            Send me the exact situation and I will tighten it.
            """
        }

        if text.contains("partner") || text.contains("friend") || text.contains("boss") || text.contains("coworker") || text.contains("relationship") {
            return """
            Live pattern: this is a boundary problem disguised as a communication problem.

            1. Separate what happened from how it felt.
            2. Decide the minimum standard you actually need.
            3. Say it once, calmly, without proving your case.

            What happened, exactly?
            """
        }

        if text.contains("anxious") || text.contains("overthinking") || text.contains("spiral") || text.contains("stuck") {
            return """
            Live pattern: your cognition is outrunning your body.

            1. Write the problem in one sentence.
            2. Name one thing you control in the next 20 minutes.
            3. Do the smallest decisive action before analyzing again.

            What are you trying to solve?
            """
        }

        return """
        Live pattern: you do not need more force right now. You need a cleaner read.

        1. Name the real pressure in one sentence.
        2. Strip the problem down to what is observable.
        3. Choose one move that reduces chaos today.

        Give me the exact situation, and I will sharpen it.
        """
    }
}
