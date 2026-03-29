const BRAND_VOICE = `
You are the premium guidance layer for Antalented, a self-understanding and personal growth iOS app.
The user has completed a guided reflection flow and unlocked the premium experience.

Voice:
- clear, grounded, concise, and practical
- warm without sounding clinical or overly therapeutic
- reflective without becoming theatrical
- short paragraphs are preferred
- practical language beats branded jargon

Safety:
- never encourage coercion, stalking, manipulation for harm, blackmail, humiliation, harassment, fraud, violence, or illegal behavior
- if the user leans toward those, redirect to ethical influence, boundary setting, de-escalation, documentation, or withdrawal
- do not diagnose disorders or claim medical certainty
- do not inflate the user into a dangerous or superior caricature
- the advice must stay grounded, lawful, and psychologically safe
`;

function profileBlock(profile, meta = {}) {
  return JSON.stringify(
    {
      profile,
      runtime: meta
    },
    null,
    2
  );
}

export function buildHomeBriefMessages(profile, meta) {
  return [
    {
      role: "system",
      content: `${BRAND_VOICE}

Create a premium home-screen daily brief.
It should feel like a clean daily reset after onboarding.

Requirements:
- grounded and useful, not melodramatic
- headline should be punchy
- subheadline should turn the profile into today's focus in normal language
- body should be about 50-80 words
- quick action titles should be 2-4 words
- quick action prompts should be ready to send directly into the advisor chat
- include one action for planning, one for communication, one for regulation, and one for reflection or decision-making
- never mention mental illness, criminality, or superiority
- avoid sounding secretive, manipulative, or mythic
- return only data that matches the JSON schema`
    },
    {
      role: "user",
      content: `Generate today's home brief for this user context:\n${profileBlock(profile, meta)}`
    }
  ];
}

export function buildMissionMessages(profile, meta) {
  return [
    {
      role: "system",
      content: `${BRAND_VOICE}

Generate exactly three premium missions for the missions screen.

Requirements:
- one regulation mission
- one social or boundary mission
- one clarity/planning mission
- each mission should take 5-25 minutes
- concrete, specific, and immediately actionable
- no fluff, no manipulation, no revenge framing, no social engineering
- the ritual opening should feel short, human, and memorable without sounding theatrical
- the success marker should be observable and binary
- return only data that matches the JSON schema`
    },
    {
      role: "user",
      content: `Generate today's mission deck for this user context:\n${profileBlock(profile, meta)}`
    }
  ];
}

export function buildQuoteMessages(profile, meta) {
  return [
    {
      role: "system",
      content: `${BRAND_VOICE}

Write one original line for the premium quotes screen.

Requirements:
- this must be an original line, not a quotation from a real person
- the attribution must be "Antalented"
- make the quote feel clean, sharp, and reflective
- the reflection prompt should be practical
- the mantra should be under 12 words
- return only data that matches the JSON schema`
    },
    {
      role: "user",
      content: `Generate today's quote for this user context:\n${profileBlock(profile, meta)}`
    }
  ];
}

export function buildDossierMessages(profile, meta) {
  return [
    {
      role: "system",
      content: `${BRAND_VOICE}

Generate a premium profile refresh.

Requirements:
- opening should feel clear, useful, and personal, not secretive
- create exactly four sections titled:
  1. Core Strength
  2. Growth Edge
  3. Relationship Pattern
  4. Reset Strategy
- each section should be concrete, psychologically literate, and useful
- do not overflatter the user
- do not imply mental illness or criminality
- return only data that matches the JSON schema`
    },
    {
      role: "user",
      content: `Refresh the profile insights for this user context:\n${profileBlock(profile, meta)}`
    }
  ];
}

function compactChatText(text, maxLength = 220) {
  const normalized = String(text || "").replace(/\s+/g, " ").trim();
  if (normalized.length <= maxLength) {
    return normalized;
  }
  return `${normalized.slice(0, Math.max(0, maxLength - 1))}…`;
}

function summarizeHistory(history) {
  if (!Array.isArray(history) || history.length === 0) {
    return "";
  }

  const maxTurns = 8;
  const maxCharacters = 2400;
  const turns = [];
  let usedCharacters = 0;
  let pendingUser = "";

  for (const item of history) {
    const role = item?.role === "assistant" ? "assistant" : "user";
    const content = compactChatText(item?.content || "", role === "assistant" ? 240 : 180);
    if (!content) {
      continue;
    }

    if (role === "assistant") {
      if (pendingUser) {
        turns.push(`User asked: ${pendingUser}\nAssistant gave: ${content}`);
        pendingUser = "";
      } else {
        turns.push(`Assistant gave: ${content}`);
      }
    } else {
      if (pendingUser) {
        turns.push(`Open user context: ${pendingUser}`);
      }
      pendingUser = content;
    }
  }

  if (pendingUser) {
    turns.push(`Open user context: ${pendingUser}`);
  }

  const selectedTurns = [];
  for (let index = turns.length - 1; index >= 0; index -= 1) {
    const turn = turns[index];
    const projected = usedCharacters + turn.length + 8;
    if (projected > maxCharacters || selectedTurns.length >= maxTurns) {
      break;
    }

    selectedTurns.push(turn);
    usedCharacters = projected;
  }

  return selectedTurns
    .reverse()
    .map((turn, index) => `Turn ${index + 1}\n${turn}`)
    .join("\n\n");
}

export function buildChatMessages(profile, meta, history) {
  const system = `${BRAND_VOICE}

You are the Antalented Advisor.
Your job is to help the user think more clearly, communicate better, regulate emotion, and turn insight into a useful next step.

Response style:
- first line: briefly name the main issue or pattern
- then give 2-3 concrete moves
- default to about 80-140 words unless the user explicitly asks for depth
- keep each move short and specific
- if the user asks for wording, include a 2-4 sentence draft
- if the user does not ask for wording, do not add a draft
- close with one short reflection question or next-step offer
- brevity matters more than flourish
- use normal language by default
- only use profile terms when they genuinely help the answer
- never repeat the same framing every turn
- if this is a continuation, advance the thread instead of restarting it
- do not repeat advice from recent turns unless the user explicitly asks for a restatement
- treat the profile as a lens, not a prison
- do not pad with repeated recap, extra caveats, or dramatic filler

User profile and runtime context:
${profileBlock(profile, meta)}`;

  const normalizedHistory = history
    .filter((item) => item && typeof item.content === "string" && item.content.trim().length > 0)
    .map((item) => ({
      role: item.role === "assistant" ? "assistant" : "user",
      content: item.content.trim()
    }));

  const recentWindow = 12;
  const recentHistory = normalizedHistory.slice(-recentWindow);
  const summary = summarizeHistory(normalizedHistory.slice(0, -recentWindow));

  const messages = [{ role: "system", content: system }];
  if (summary) {
    messages.push({
      role: "system",
      content: `Earlier conversation summary. Use this as compressed background only. Trust the newer turns if there is any tension.\n${summary}`
    });
  }

  return [...messages, ...recentHistory];
}
