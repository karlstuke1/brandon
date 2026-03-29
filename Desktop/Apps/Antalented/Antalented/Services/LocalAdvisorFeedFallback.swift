import Foundation

extension LocalAdvisorFallback {
    static func interactiveOpening(for _: PsychologyProfileModel) -> AdvisorTurnEnvelope {
        AdvisorTurnEnvelope(
            transcript: "The chat is ready. Bring anything you want to think through more clearly.",
            sessionBadge: "AI ADVISOR",
            statusLine: "Ready",
            composerPlaceholder: "What do you want help with?",
            blocks: [
                AdvisorFeedBlock(
                    type: .assistantMessage,
                    eyebrow: "",
                    title: "",
                    body: "Start anywhere. I can help you think through a goal, decision, draft, habit, work problem, or something you are overthinking.",
                    accentHex: "FF4500",
                    footnote: ""
                )
            ]
        )
    }

    static func interactiveReply(
        to userText: String,
        profile _: PsychologyProfileModel
    ) -> AdvisorTurnEnvelope {
        let lower = userText.lowercased()

        if needsDraft(lower) {
            return wordingEnvelope()
        }

        if needsDecision(lower) {
            return decisionEnvelope()
        }

        if needsRegulation(lower) {
            return regulationEnvelope()
        }

        if needsPlanning(lower) {
            return planningEnvelope()
        }

        return standardEnvelope()
    }

    private static func wordingEnvelope() -> AdvisorTurnEnvelope {
        let draft = """
        I want to say this more clearly. Here is the main point: [main point]. What I need next is [request, boundary, or decision]. I want to keep this short and direct so there is less room for confusion.
        """

        return AdvisorTurnEnvelope(
            transcript: "Keep the wording short and specific. State the point once, name what you need, and stop before you start explaining the explanation.",
            sessionBadge: "AI ADVISOR",
            statusLine: "Drafting concise wording",
            composerPlaceholder: "Paste the exact text or context…",
            blocks: [
                AdvisorFeedBlock(
                    type: .assistantMessage,
                    eyebrow: "",
                    title: "",
                    body: "Aim for one point, one ask, and one clean ending. The more important the message is, the less extra framing it usually needs.",
                    accentHex: "FF4500",
                    footnote: ""
                ),
                AdvisorFeedBlock(
                    type: .draftReply,
                    eyebrow: "DRAFT",
                    title: "Short and direct",
                    body: draft,
                    accentHex: "C9A227",
                    actions: [
                        AdvisorFeedAction(
                            label: "Use draft",
                            prompt: draft,
                            style: .gold,
                            dispatch: .prefillComposer,
                            icon: "square.and.pencil"
                        ),
                        AdvisorFeedAction(
                            label: "Copy text",
                            prompt: draft,
                            style: .steel,
                            dispatch: .copyText,
                            icon: "doc.on.doc"
                        )
                    ],
                    footnote: "If you paste the exact context, I can tighten it further."
                ),
                AdvisorFeedBlock(
                    type: .replyChips,
                    eyebrow: "",
                    title: "Refine it",
                    body: "",
                    accentHex: "666666",
                    actions: [
                        AdvisorFeedAction(
                            label: "Make it warmer",
                            prompt: "Rewrite that so it feels warmer but stays clear.",
                            style: .frost,
                            dispatch: .sendMessage,
                            icon: "sun.max"
                        ),
                        AdvisorFeedAction(
                            label: "Make it firmer",
                            prompt: "Rewrite that so it is firmer and shorter.",
                            style: .ember,
                            dispatch: .sendMessage,
                            icon: "line.3.horizontal.decrease"
                        )
                    ]
                )
            ]
        )
    }

    private static func decisionEnvelope() -> AdvisorTurnEnvelope {
        AdvisorTurnEnvelope(
            transcript: "Treat this as a tradeoff, not a hunt for the perfect answer. Pick the lane whose cost you can carry most cleanly.",
            sessionBadge: "AI ADVISOR",
            statusLine: "Sorting the decision",
            composerPlaceholder: "What are the two options?",
            blocks: [
                AdvisorFeedBlock(
                    type: .assistantMessage,
                    eyebrow: "",
                    title: "",
                    body: "Hard choices usually get clearer when you stop asking which option feels ideal and start asking which option best supports the outcome you actually care about.",
                    accentHex: "C9A227",
                    footnote: ""
                ),
                AdvisorFeedBlock(
                    type: .decisionFork,
                    eyebrow: "DECISION LENS",
                    title: "Pick the most useful lens",
                    body: "Choose the lens that matches the real decision, and I’ll help you work from there.",
                    accentHex: "C9A227",
                    choices: [
                        AdvisorFeedChoice(
                            title: "Lower risk",
                            subtitle: "Protect stability and avoid avoidable downside.",
                            prompt: "Help me choose from a lower-risk, more stable point of view.",
                            style: .frost,
                            icon: "shield",
                            autoSend: true
                        ),
                        AdvisorFeedChoice(
                            title: "Move faster",
                            subtitle: "Optimize for momentum and progress, even if it is less comfortable.",
                            prompt: "Help me choose from a momentum and progress point of view.",
                            style: .ember,
                            icon: "bolt.fill",
                            autoSend: true
                        ),
                        AdvisorFeedChoice(
                            title: "Play long-term",
                            subtitle: "Optimize for what will matter more a month from now.",
                            prompt: "Help me choose from a longer-term point of view.",
                            style: .gold,
                            icon: "calendar",
                            autoSend: true
                        )
                    ],
                    footnote: ""
                )
            ]
        )
    }

    private static func regulationEnvelope() -> AdvisorTurnEnvelope {
        AdvisorTurnEnvelope(
            transcript: "The first job is to lower the noise. Once the urgency drops, the next step usually becomes much easier to see.",
            sessionBadge: "AI ADVISOR",
            statusLine: "Lowering the noise",
            composerPlaceholder: "What is happening right now?",
            blocks: [
                AdvisorFeedBlock(
                    type: .assistantMessage,
                    eyebrow: "",
                    title: "",
                    body: "Do not force a big decision from a flooded state. Get the body a little calmer first, then come back to the actual problem.",
                    accentHex: "4A90D9",
                    footnote: ""
                ),
                AdvisorFeedBlock(
                    type: .microRitual,
                    eyebrow: "RESET",
                    title: "60-second downshift",
                    body: "Use a short reset before you write, decide, or react again.",
                    accentHex: "4A90D9",
                    bullets: [
                        "Exhale longer than you inhale for five breaths.",
                        "Name the problem in one sentence, not five.",
                        "Pick the next action that reduces pressure, not the one that proves the most."
                    ],
                    actions: [
                        AdvisorFeedAction(
                            label: "Now help me think",
                            prompt: "I feel steadier now. Help me think through the actual situation clearly.",
                            style: .frost,
                            dispatch: .sendMessage,
                            icon: "waveform.path.ecg"
                        )
                    ],
                    footnote: ""
                )
            ]
        )
    }

    private static func planningEnvelope() -> AdvisorTurnEnvelope {
        AdvisorTurnEnvelope(
            transcript: "Make this smaller and more repeatable. The best plan is usually the one you can keep doing even on an imperfect day.",
            sessionBadge: "AI ADVISOR",
            statusLine: "Turning it into a plan",
            composerPlaceholder: "What are you trying to improve?",
            blocks: [
                AdvisorFeedBlock(
                    type: .assistantMessage,
                    eyebrow: "",
                    title: "",
                    body: "Treat this like a system, not a mood. Pick one outcome, one minimum action, and one schedule you can actually keep.",
                    accentHex: "FF4500",
                    footnote: ""
                ),
                AdvisorFeedBlock(
                    type: .directiveCard,
                    eyebrow: "PLAN",
                    title: "Start with the smallest useful version",
                    body: "",
                    accentHex: "4A90D9",
                    bullets: [
                        "Define one concrete outcome for the next 7 days.",
                        "Choose one action small enough to repeat even when energy is low.",
                        "Attach it to a time or trigger so it stops relying on motivation."
                    ],
                    actions: [
                        AdvisorFeedAction(
                            label: "Make it more specific",
                            prompt: "Make that plan more specific and easier to follow day to day.",
                            style: .gold,
                            dispatch: .sendMessage,
                            icon: "list.bullet"
                        ),
                        AdvisorFeedAction(
                            label: "Turn it into 7 days",
                            prompt: "Turn this into a simple 7-day plan.",
                            style: .ember,
                            dispatch: .sendMessage,
                            icon: "calendar.badge.plus"
                        )
                    ],
                    footnote: ""
                )
            ]
        )
    }

    private static func standardEnvelope() -> AdvisorTurnEnvelope {
        AdvisorTurnEnvelope(
            transcript: "Start by making the situation smaller and clearer. Name what matters, pick one next step, and let the rest wait.",
            sessionBadge: "AI ADVISOR",
            statusLine: "Clarifying the next step",
            composerPlaceholder: "Say a bit more and I’ll make it concrete…",
            blocks: [
                AdvisorFeedBlock(
                    type: .assistantMessage,
                    eyebrow: "",
                    title: "",
                    body: "A good first pass is usually enough here: decide what matters most, ignore the less urgent noise, and move one step at a time instead of solving everything at once.",
                    accentHex: "FF4500",
                    footnote: ""
                ),
                AdvisorFeedBlock(
                    type: .replyChips,
                    eyebrow: "",
                    title: "Keep going",
                    body: "",
                    accentHex: "666666",
                    actions: [
                        AdvisorFeedAction(
                            label: "Make a short plan",
                            prompt: "Turn this into a short plan with the next three steps.",
                            style: .gold,
                            dispatch: .sendMessage,
                            icon: "list.number"
                        ),
                        AdvisorFeedAction(
                            label: "Help me decide",
                            prompt: "Help me compare my options and choose the best next move.",
                            style: .frost,
                            dispatch: .sendMessage,
                            icon: "arrow.left.and.right"
                        ),
                        AdvisorFeedAction(
                            label: "Help me word it",
                            prompt: "Help me say this more clearly and briefly.",
                            style: .ember,
                            dispatch: .sendMessage,
                            icon: "text.bubble"
                        )
                    ]
                )
            ]
        )
    }

    private static func needsDraft(_ lower: String) -> Bool {
        let triggers = [
            "what do i say",
            "what should i say",
            "draft",
            "rewrite",
            "reply",
            "text back",
            "message",
            "wording",
            "email",
            "send"
        ]
        return triggers.contains { lower.contains($0) }
    }

    private static func needsRegulation(_ lower: String) -> Bool {
        let triggers = [
            "panic",
            "spiral",
            "anxious",
            "overwhelmed",
            "can't calm down",
            "angry",
            "triggered",
            "stressed",
            "stress",
            "overthinking"
        ]
        return triggers.contains { lower.contains($0) }
    }

    private static func needsDecision(_ lower: String) -> Bool {
        let triggers = [
            "should i",
            "which one",
            "choose",
            "decision",
            "torn",
            "either",
            "option"
        ]
        return triggers.contains { lower.contains($0) }
    }

    private static func needsPlanning(_ lower: String) -> Bool {
        let triggers = [
            "plan",
            "routine",
            "habit",
            "improve",
            "improvement",
            "self-improvement",
            "goal",
            "discipline",
            "productivity",
            "focus",
            "consistency",
            "procrastinating"
        ]
        return triggers.contains { lower.contains($0) }
    }
}
