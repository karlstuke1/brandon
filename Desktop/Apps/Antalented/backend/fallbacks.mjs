function makeId() {
  return crypto.randomUUID();
}

function baseQuickActions(profile) {
  return [
    {
      id: makeId(),
      title: "Decode Tension",
      prompt: `Help me decode a tense situation using my ${profile.archetypeName} profile.`
    },
    {
      id: makeId(),
      title: "Write The Reply",
      prompt: "Draft a calm but precise reply for a difficult conversation."
    },
    {
      id: makeId(),
      title: "Regulate First",
      prompt: `Give me a 3-step regulation protocol when my ${profile.pressurePoint.toLowerCase()} starts running the room.`
    },
    {
      id: makeId(),
      title: "Pick The Move",
      prompt: "I have too many options. Help me choose the cleanest next move."
    }
  ];
}

export function buildFallbackHomeBrief(profile) {
  return {
    headline: `${profile.archetypeName} // Daily Brief`,
    subheadline: `${profile.dominantVector} is strong today. ${profile.pressurePoint} needs restraint.`,
    body: `Your clearest edge is ${profile.dominantVector.toLowerCase()}, but the pressure point is ${profile.pressurePoint.toLowerCase()}. Keep the first reaction quiet, choose one precise move, and let consistency do the work. This should feel controlled, not theatrical.`,
    status: "DOSSIER SYNCED",
    quickActions: baseQuickActions(profile)
  };
}

export function buildFallbackMissions(profile) {
  return [
    {
      id: makeId(),
      title: "Lower The Internal Volume",
      whyItMatters: `Your ${profile.dominantVector.toLowerCase()} works best when your nervous system is not sprinting ahead of your judgment.`,
      instruction: "Set a 7-minute timer. Breathe out longer than you breathe in, then write the actual problem in one sentence. End by choosing one thing you can influence before the next hour ends.",
      ritualOpening: "Silence first. Precision second.",
      successMarker: "You finish with one sentence and one decision.",
      durationMinutes: 7,
      difficulty: "low",
      category: "regulation",
      isCompleted: false
    },
    {
      id: makeId(),
      title: "One Clean Boundary",
      whyItMatters: "A clear social signal prevents overexplaining, resentment, and reactive energy leaks.",
      instruction: "Choose one person or thread that feels noisy. Send one concise boundary, request, or expectation without apology padding. Keep it factual, brief, and final.",
      ritualOpening: "State less. Mean more.",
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
      ritualOpening: "Sort the field before you step into it.",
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
    quote: "Power is not in the first impulse. It is in the pause that chooses what survives it.",
    attribution: "Antalented Protocol",
    reflectionPrompt: `Where does ${profile.pressurePoint.toLowerCase()} try to take over before your better judgment arrives?`,
    mantra: "Delay reaction. Keep the edge."
  };
}

export function buildFallbackDossier(profile) {
  return {
    opening: `Audit complete. ${profile.archetypeName} profiles run strongest when ${profile.dominantVector.toLowerCase()} is paired with restraint. The risk is not weakness. It is overextension, speed, or unnecessary intensity when ${profile.pressurePoint.toLowerCase()} takes the wheel.`,
    sections: [
      {
        id: makeId(),
        title: "Leverage Point",
        body: `${profile.dominantVector} is your cleanest advantage. When you slow the initial reaction, you see structure faster than most people and act with more precision.`
      },
      {
        id: makeId(),
        title: "Blind Spot",
        body: `${profile.pressurePoint} can turn signal into noise. The moment you start proving, defending, or performing your strength, your read of the room gets weaker.`
      },
      {
        id: makeId(),
        title: "Social Pattern",
        body: "You are likely read as controlled, distant, or hard to access before you are understood as thoughtful. Fewer words with clearer intent will usually work better than longer explanations."
      },
      {
        id: makeId(),
        title: "Regulation Protocol",
        body: "Pause. Name the actual pressure in one sentence. Choose one visible action that reduces chaos today. If the urge is to escalate, tighten your language instead."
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

  return `Pattern first: you do not need more force right now. You need a cleaner read.

1. Name the real pressure in one sentence.
2. Strip the problem down to what is observable.
3. Choose one move that reduces chaos today.
4. Let the next decision wait until after that move is complete.

Your cleanest edge is ${profile?.dominantVector?.toLowerCase?.() || "clarity"}. The pressure point is ${profile?.pressurePoint?.toLowerCase?.() || "speed"}.

Give me the exact situation, and I will sharpen it.`;
}
