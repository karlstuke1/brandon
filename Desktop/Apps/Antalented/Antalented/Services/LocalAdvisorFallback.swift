import Foundation

enum LocalAdvisorFallback {
    static func openingMessage(for profile: PsychologyProfileModel) -> String {
        """
        Dossier synced. You read as \(profile.archetypeName): strong in \(profile.dominantVector.lowercased()), vulnerable when \(profile.pressurePoint.lowercased()) gets to speak before your judgment does. Bring me a conflict, decision, draft message, or pressure loop, and I’ll help you turn it into a cleaner next move.
        """
    }

    static func quickActions(for profile: PsychologyProfileModel) -> [QuickActionModel] {
        [
            QuickActionModel(
                title: "Decode Tension",
                prompt: "Help me decode a tense situation using my \(profile.archetypeName) profile."
            ),
            QuickActionModel(
                title: "Write The Reply",
                prompt: "Draft a calm but precise reply for a difficult conversation."
            ),
            QuickActionModel(
                title: "Regulate First",
                prompt: "Give me a 3-step regulation protocol when my \(profile.pressurePoint.lowercased()) starts taking over."
            ),
            QuickActionModel(
                title: "Pick The Move",
                prompt: "I have too many options. Help me choose the cleanest next move."
            )
        ]
    }

    static func homeBrief(for profile: PsychologyProfileModel) -> HomeBriefModel {
        HomeBriefModel(
            headline: "\(profile.archetypeName) // Daily Brief",
            subheadline: "\(profile.dominantVector) is strong today. \(profile.pressurePoint) needs restraint.",
            body: "Your clearest edge is \(profile.dominantVector.lowercased()), but the pressure point is \(profile.pressurePoint.lowercased()). Keep the first reaction quiet, choose one exact move, and let consistency do the work. This should feel controlled, not theatrical.",
            status: "DOSSIER SYNCED",
            quickActions: quickActions(for: profile)
        )
    }

    static func missions(for profile: PsychologyProfileModel) -> [MissionCardModel] {
        [
            MissionCardModel(
                title: "Lower The Internal Volume",
                whyItMatters: "Your \(profile.dominantVector.lowercased()) works best when your nervous system is not sprinting ahead of your judgment.",
                instruction: "Set a 7-minute timer. Breathe out longer than you breathe in, then write the actual problem in one sentence. End by choosing one thing you can influence before the next hour ends.",
                ritualOpening: "Silence first. Precision second.",
                successMarker: "You finish with one sentence and one decision.",
                durationMinutes: 7,
                difficulty: "low",
                category: "regulation"
            ),
            MissionCardModel(
                title: "One Clean Boundary",
                whyItMatters: "A clear social signal prevents overexplaining, resentment, and reactive energy leaks.",
                instruction: "Choose one person or thread that feels noisy. Send one concise boundary, request, or expectation without apology padding. Keep it factual, brief, and final.",
                ritualOpening: "State less. Mean more.",
                successMarker: "You send one clean message or say one clean sentence.",
                durationMinutes: 12,
                difficulty: "medium",
                category: "social"
            ),
            MissionCardModel(
                title: "Map The Pressure",
                whyItMatters: "Clarity drops when every decision feels equally urgent.",
                instruction: "Split your current pressure into three columns: controllable, influenceable, and noise. Choose one controllable item and turn it into a 15-minute action block.",
                ritualOpening: "Sort the field before you step into it.",
                successMarker: "Your next move is scheduled, not imagined.",
                durationMinutes: 15,
                difficulty: "medium",
                category: "clarity"
            )
        ]
    }

    static func quote(for profile: PsychologyProfileModel) -> DailyQuoteModel {
        DailyQuoteModel(
            quote: "Power is not in the first impulse. It is in the pause that chooses what survives it.",
            attribution: "Antalented Protocol",
            reflectionPrompt: "Where does \(profile.pressurePoint.lowercased()) try to take over before your better judgment arrives?",
            mantra: "Delay reaction. Keep the edge."
        )
    }

    static func dossier(for profile: PsychologyProfileModel) -> DossierInsightBundle {
        DossierInsightBundle(
            opening: "Audit complete. \(profile.archetypeName) profiles run strongest when \(profile.dominantVector.lowercased()) is paired with restraint. The risk is not weakness. It is overextension, speed, or unnecessary intensity when \(profile.pressurePoint.lowercased()) takes the wheel.",
            sections: [
                DossierInsightSection(
                    title: "Leverage Point",
                    body: "\(profile.dominantVector) is your cleanest advantage. When you slow the initial reaction, you see structure faster than most people and act with more precision."
                ),
                DossierInsightSection(
                    title: "Blind Spot",
                    body: "\(profile.pressurePoint) can turn signal into noise. The moment you start proving, defending, or performing your strength, your read of the room gets weaker."
                ),
                DossierInsightSection(
                    title: "Social Pattern",
                    body: "You are likely read as controlled, distant, or hard to access before you are understood as thoughtful. Fewer words with clearer intent will usually work better than longer explanations."
                ),
                DossierInsightSection(
                    title: "Regulation Protocol",
                    body: "Pause. Name the actual pressure in one sentence. Choose one visible action that reduces chaos today. If the urge is to escalate, tighten your language instead."
                )
            ]
        )
    }

    static func reply(to input: String, profile: PsychologyProfileModel) -> String {
        let text = input.lowercased()

        if text.contains("text") || text.contains("message") || text.contains("reply") || text.contains("email") {
            return """
            Pattern first: this needs controlled language, not more emotion.

            1. State the fact without heat.
            2. Name the boundary, request, or next step.
            3. End cleanly and stop over-explaining.

            Draft:
            “Hey — I want to keep this simple. [fact]. What I need now is [boundary/request]. If that doesn’t work, I’ll step back and revisit later.”

            Bring me the exact situation and I’ll tailor it.
            """
        }

        if text.contains("partner") || text.contains("friend") || text.contains("boss") || text.contains("coworker") || text.contains("relationship") {
            return """
            Pattern first: this looks like a boundary problem disguised as a communication problem.

            1. Separate what happened from how it felt.
            2. Decide the minimum standard you actually need.
            3. Say it once, calmly, without proving your case.
            4. Watch behavior, not promises.

            What happened, exactly?
            """
        }

        if text.contains("anxious") || text.contains("overthinking") || text.contains("spiral") || text.contains("stuck") {
            return """
            Pattern first: your cognition is outrunning your body.

            1. Write the problem in one sentence.
            2. Name one thing you control in the next 20 minutes.
            3. Do the smallest decisive action before analyzing again.
            4. Return to reflection only after movement.

            What are you trying to solve?
            """
        }

        return """
        Pattern first: you do not need more force right now. You need a cleaner read.

        1. Name the real pressure in one sentence.
        2. Strip the problem down to what is observable.
        3. Choose one move that reduces chaos today.
        4. Let the next decision wait until after that move is complete.

        Give me the exact situation, and I’ll sharpen it.
        """
    }
}
