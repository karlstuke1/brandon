function makeId() {
  return crypto.randomUUID();
}

function baseQuickActions(profile) {
  return [
    {
      id: makeId(),
      title: "Build A Plan",
      prompt: "Help me turn something I want to improve into a simple plan I can actually follow."
    },
    {
      id: makeId(),
      title: "Think It Through",
      prompt: "Help me think through a decision and find the cleanest next step."
    },
    {
      id: makeId(),
      title: "Rewrite Clearly",
      prompt: "Help me rewrite something so it is shorter, clearer, and easier to say."
    },
    {
      id: makeId(),
      title: "Get Unstuck",
      prompt: "I feel stuck. Help me simplify what matters and decide what to do next."
    }
  ];
}

export function buildFallbackHomeBrief(profile) {
  return {
    headline: `${profile.archetypeName} // Today's Focus`,
    subheadline: `Lean on ${profile.dominantVector.toLowerCase()} today. Watch for ${profile.pressurePoint.toLowerCase()} when pressure rises.`,
    body: `Your natural strength right now is ${profile.dominantVector.toLowerCase()}. The easiest way to lose it is to let ${profile.pressurePoint.toLowerCase()} take over too early. Keep the problem small, name the next useful step, and let consistency do more of the work than intensity.`,
    status: "READY FOR TODAY",
    quickActions: baseQuickActions(profile)
  };
}

export function buildFallbackMissions(profile) {
  return [
    {
      id: makeId(),
      title: "Lower The Internal Volume",
      whyItMatters: `Your ${profile.dominantVector.toLowerCase()} works best when your body is not sprinting ahead of your judgment.`,
      instruction: "Set a 7-minute timer. Breathe out longer than you breathe in, then write the actual problem in one sentence. End by choosing one thing you can influence before the next hour ends.",
      ritualOpening: "Settle first. Then choose.",
      successMarker: "You finish with one sentence and one decision.",
      durationMinutes: 7,
      difficulty: "low",
      category: "regulation",
      isCompleted: false
    },
    {
      id: makeId(),
      title: "One Clean Boundary",
      whyItMatters: "A clear boundary prevents overexplaining, resentment, and reactive energy leaks.",
      instruction: "Choose one person or thread that feels noisy. Send one concise boundary, request, or expectation without apology padding. Keep it factual, brief, and final.",
      ritualOpening: "Say less. Mean it.",
      successMarker: "You send one clean message or say one clean sentence.",
      durationMinutes: 12,
      difficulty: "medium",
      category: "social",
      isCompleted: false
    },
    {
      id: makeId(),
      title: "Map The Pressure",
      whyItMatters: "Clarity drops when every decision feels equally urgent.",
      instruction: "Split your current pressure into three columns: controllable, influenceable, and noise. Choose one controllable item and turn it into a 15-minute action block.",
      ritualOpening: "Sort it before you solve it.",
      successMarker: "Your next move is scheduled, not imagined.",
      durationMinutes: 15,
      difficulty: "medium",
      category: "clarity",
      isCompleted: false
    }
  ];
}

export function buildFallbackQuote(profile) {
  return {
    quote: "Clarity grows when you stop treating every feeling like a command.",
    attribution: "Antalented",
    reflectionPrompt: `Where does ${profile.pressurePoint.toLowerCase()} tend to rush you before you have the full picture?`,
    mantra: "Pause first. Choose second."
  };
}

export function buildFallbackDossier(profile) {
  return {
    opening: `Your results suggest that ${profile.dominantVector.toLowerCase()} is a real strength. The main thing to watch is ${profile.pressurePoint.toLowerCase()}, especially when you are under pressure or trying to solve too much at once.`,
    sections: [
      {
        id: makeId(),
        title: "Core Strength",
        body: `${profile.dominantVector} is the part of you that becomes more useful as you get calmer and more specific. It helps you notice structure and make clearer decisions.`
      },
      {
        id: makeId(),
        title: "Growth Edge",
        body: `${profile.pressurePoint} is the area most likely to wobble when pressure rises. That is usually the point where you start moving too fast, overexplaining, or pushing before you are ready.`
      },
      {
        id: makeId(),
        title: "Relationship Pattern",
        body: "You may be read as more guarded or intense than you intend, especially before people understand your intent. Clearer wording and steadier pacing will usually help more than extra explanation."
      },
      {
        id: makeId(),
        title: "Reset Strategy",
        body: "Pause. Name the actual pressure in one sentence. Choose one visible action that reduces friction today. If the urge is to escalate, simplify your language and shrink the next step."
      }
    ]
  };
}

export function buildFallbackChatReply(profile, input = "") {
  const text = String(input || "").toLowerCase();

  if (text.includes("text") || text.includes("message") || text.includes("reply") || text.includes("email")) {
    return `Pattern first: this needs controlled language, not more emotion.

1. State the fact without heat.
2. Name the boundary, request, or next step.
3. End cleanly and stop over-explaining.

Draft:
"Hey. I want to keep this simple. [fact]. What I need now is [boundary/request]. If that does not work, I will step back and revisit later."

Bring me the exact situation and I will tailor it.`;
  }

  if (text.includes("partner") || text.includes("friend") || text.includes("boss") || text.includes("coworker") || text.includes("relationship")) {
    return `Pattern first: this looks like a boundary problem disguised as a communication problem.

1. Separate what happened from how it felt.
2. Decide the minimum standard you actually need.
3. Say it once, calmly, without proving your case.
4. Watch behavior, not promises.

What happened, exactly?`;
  }

  if (text.includes("anxious") || text.includes("overthinking") || text.includes("spiral") || text.includes("stuck")) {
    return `Pattern first: your cognition is outrunning your body.

1. Write the problem in one sentence.
2. Name one thing you control in the next 20 minutes.
3. Do the smallest decisive action before analyzing again.
4. Return to reflection only after movement.

What are you trying to solve?`;
  }

  return `Pattern first: you do not need more force right now. You need a clearer read.

1. Name the real pressure in one sentence.
2. Strip the problem down to what is observable.
3. Choose one move that reduces chaos today.
4. Let the next decision wait until after that move is complete.

Your current strength is ${profile?.dominantVector?.toLowerCase?.() || "clarity"}. The growth edge is ${profile?.pressurePoint?.toLowerCase?.() || "speed"}.

Give me the exact situation, and I will sharpen it.`;
}
