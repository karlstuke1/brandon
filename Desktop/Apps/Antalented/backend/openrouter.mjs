const OPENROUTER_URL = "https://openrouter.ai/api/v1/chat/completions";

function requireApiKey() {
  const key = process.env.OPENROUTER_API_KEY;
  if (!key) {
    throw new Error("Missing OPENROUTER_API_KEY");
  }
  return key;
}

function baseHeaders() {
  return {
    "Authorization": `Bearer ${requireApiKey()}`,
    "Content-Type": "application/json",
    "HTTP-Referer": process.env.ANTALENTED_APP_URL || "https://antalented.app",
    "X-Title": process.env.ANTALENTED_TITLE || "Antalented"
  };
}

function parseMessageContent(message) {
  if (!message) {
    throw new Error("Missing message payload from OpenRouter");
  }

  if (typeof message.content === "string") {
    return message.content.trim();
  }

  if (Array.isArray(message.content)) {
    return message.content
      .map((part) => {
        if (typeof part === "string") return part;
        if (typeof part?.text === "string") return part.text;
        if (typeof part?.content === "string") return part.content;
        return "";
      })
      .join("")
      .trim();
  }

  throw new Error("Unsupported OpenRouter message content format");
}

async function parseError(response) {
  const text = await response.text();
  try {
    const json = JSON.parse(text);
    return json?.error?.message || json?.message || text || `HTTP ${response.status}`;
  } catch {
    return text || `HTTP ${response.status}`;
  }
}

export async function callStructured({ messages, schemaName, schema, userId, temperature = 0.7 }) {
  const body = {
    model: process.env.OPENROUTER_STRUCTURED_MODEL || "google/gemini-3.1-flash-lite-preview",
    messages,
    temperature,
    user: userId,
    provider: {
      allow_fallbacks: true,
      require_parameters: true
    },
    response_format: {
      type: "json_schema",
      json_schema: {
        name: schemaName,
        strict: true,
        schema
      }
    },
    plugins: [{ id: "response-healing" }]
  };

  if ((process.env.OPENROUTER_ZDR || "").toLowerCase() === "true") {
    body.zdr = true;
  }

  const response = await fetch(OPENROUTER_URL, {
    method: "POST",
    headers: baseHeaders(),
    body: JSON.stringify(body)
  });

  if (!response.ok) {
    throw new Error(await parseError(response));
  }

  const json = await response.json();
  const text = parseMessageContent(json?.choices?.[0]?.message);

  try {
    return JSON.parse(text);
  } catch (error) {
    throw new Error(`Failed to parse structured JSON: ${error instanceof Error ? error.message : "unknown error"}`);
  }
}

export async function openChatStream({ messages, userId, temperature = 0.75, signal }) {
  const body = {
    model: process.env.OPENROUTER_CHAT_MODEL || "google/gemini-3-flash-preview",
    messages,
    temperature,
    stream: true,
    user: userId,
    provider: {
      allow_fallbacks: true
    }
  };

  if ((process.env.OPENROUTER_ZDR || "").toLowerCase() === "true") {
    body.zdr = true;
  }

  return fetch(OPENROUTER_URL, {
    method: "POST",
    headers: baseHeaders(),
    body: JSON.stringify(body),
    signal
  });
}

export async function parseOpenRouterFailure(response) {
  return parseError(response);
}
