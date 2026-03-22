import http from "node:http";
import { URL } from "node:url";
import {
  buildFallbackChatReply,
  buildFallbackDossier,
  buildFallbackHomeBrief,
  buildFallbackMissions,
  buildFallbackQuote
} from "./fallbacks.mjs";
import { callStructured, openChatStream } from "./openrouter.mjs";
import {
  buildChatMessages,
  buildDossierMessages,
  buildHomeBriefMessages,
  buildMissionMessages,
  buildQuoteMessages
} from "./prompts.mjs";
import { dossierSchema, homeBriefSchema, missionsSchema, quoteSchema } from "./schemas.mjs";

const PORT = Number(process.env.PORT || 8787);
const MAX_BODY_BYTES = 1_000_000;

function corsHeaders() {
  return {
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Methods": "GET,POST,OPTIONS",
    "Access-Control-Allow-Headers": "Content-Type, Authorization"
  };
}

function sendJson(res, statusCode, payload) {
  const body = JSON.stringify(payload);
  res.writeHead(statusCode, {
    "Content-Type": "application/json; charset=utf-8",
    "Content-Length": Buffer.byteLength(body),
    ...corsHeaders()
  });
  res.end(body);
}

function writeSSEHeaders(res) {
  res.writeHead(200, {
    "Content-Type": "text/event-stream; charset=utf-8",
    "Cache-Control": "no-cache, no-transform",
    "Connection": "keep-alive",
    ...corsHeaders()
  });
}

function safeErrorMessage(error) {
  return error instanceof Error ? error.message : "Unknown server error";
}

async function readJsonBody(req) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let total = 0;

    req.on("data", (chunk) => {
      total += chunk.length;
      if (total > MAX_BODY_BYTES) {
        reject(new Error("Request body too large"));
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });

    req.on("end", () => {
      const raw = Buffer.concat(chunks).toString("utf8").trim();
      if (!raw) {
        resolve({});
        return;
      }

      try {
        resolve(JSON.parse(raw));
      } catch (error) {
        reject(new Error(`Invalid JSON body: ${error instanceof Error ? error.message : "parse error"}`));
      }
    });

    req.on("error", reject);
  });
}

function requireProfile(body) {
  if (!body || typeof body !== "object" || !body.profile || typeof body.profile !== "object") {
    throw new Error("Missing profile payload");
  }

  const profile = body.profile;
  const requiredKeys = [
    "archetypeName",
    "archetypeSubtitle",
    "threatLevel",
    "machiavellianIndex",
    "resilienceIndex",
    "cognitionIndex",
    "shadowIndex",
    "dominantVector",
    "pressurePoint",
    "integrationDirective",
    "narrativeSummary"
  ];

  for (const key of requiredKeys) {
    if (profile[key] === undefined || profile[key] === null || profile[key] === "") {
      throw new Error(`Missing profile.${key}`);
    }
  }

  return profile;
}

function runtimeMeta(body) {
  return {
    timezone: typeof body?.timezone === "string" ? body.timezone : "UTC",
    streak: Number.isFinite(body?.streak) ? body.streak : 0,
    missionComplete: Boolean(body?.missionComplete)
  };
}

function userId(body) {
  if (typeof body?.userId === "string" && body.userId.trim().length > 0) {
    return body.userId.trim();
  }
  return "anonymous-install";
}

function withQuickActionIds(brief) {
  return {
    ...brief,
    quickActions: (brief.quickActions || []).map((action) => ({
      id: crypto.randomUUID(),
      ...action
    }))
  };
}

function withMissionIds(missions) {
  return (missions || []).map((mission) => ({
    id: crypto.randomUUID(),
    ...mission,
    isCompleted: false
  }));
}

function withSectionIds(bundle) {
  return {
    ...bundle,
    sections: (bundle.sections || []).map((section) => ({
      id: crypto.randomUUID(),
      ...section
    }))
  };
}

async function* normalizedOpenRouterEvents(stream) {
  if (!stream) {
    return;
  }

  const reader = stream.getReader();
  const decoder = new TextDecoder();
  let buffer = "";

  while (true) {
    const { value, done } = await reader.read();
    if (done) {
      break;
    }

    buffer += decoder.decode(value, { stream: true });

    while (buffer.includes("\n")) {
      const newlineIndex = buffer.indexOf("\n");
      const rawLine = buffer.slice(0, newlineIndex);
      buffer = buffer.slice(newlineIndex + 1);

      const line = rawLine.trim();
      if (!line || !line.startsWith("data:")) {
        continue;
      }

      const payload = line.slice(5).trim();
      if (payload === "[DONE]") {
        yield { done: true };
        return;
      }

      try {
        const json = JSON.parse(payload);
        const error = json?.error?.message;
        const content = json?.choices?.[0]?.delta?.content;
        let delta = "";

        if (typeof content === "string") {
          delta = content;
        } else if (Array.isArray(content)) {
          delta = content
            .map((part) => {
              if (typeof part === "string") return part;
              if (typeof part?.text === "string") return part.text;
              return "";
            })
            .join("");
        }

        if (error) {
          yield { error };
        }

        if (delta) {
          yield { delta };
        }
      } catch {
        // Ignore malformed intermediate frames.
      }
    }
  }
}

async function handleBootstrap(body, res) {
  const profile = requireProfile(body);
  const meta = runtimeMeta(body);
  const installId = userId(body);

  const [briefResult, missionsResult, quoteResult, dossierResult] = await Promise.allSettled([
    callStructured({
      messages: buildHomeBriefMessages(profile, meta),
      schemaName: "home_brief",
      schema: homeBriefSchema,
      userId: installId
    }),
    callStructured({
      messages: buildMissionMessages(profile, meta),
      schemaName: "mission_deck",
      schema: missionsSchema,
      userId: installId
    }),
    callStructured({
      messages: buildQuoteMessages(profile, meta),
      schemaName: "daily_quote",
      schema: quoteSchema,
      userId: installId
    }),
    callStructured({
      messages: buildDossierMessages(profile, meta),
      schemaName: "dossier_refresh",
      schema: dossierSchema,
      userId: installId
    })
  ]);

  const homeBrief = briefResult.status === "fulfilled"
    ? withQuickActionIds(briefResult.value)
    : buildFallbackHomeBrief(profile);

  const missions = missionsResult.status === "fulfilled"
    ? withMissionIds(missionsResult.value?.missions)
    : buildFallbackMissions(profile);

  const quote = quoteResult.status === "fulfilled"
    ? quoteResult.value
    : buildFallbackQuote(profile);

  const dossier = dossierResult.status === "fulfilled"
    ? withSectionIds(dossierResult.value)
    : buildFallbackDossier(profile);

  sendJson(res, 200, {
    homeBrief,
    missions,
    quote,
    dossier
  });
}

async function handleMissions(body, res) {
  const profile = requireProfile(body);
  const meta = runtimeMeta(body);
  const installId = userId(body);

  try {
    const payload = await callStructured({
      messages: buildMissionMessages(profile, meta),
      schemaName: "mission_deck",
      schema: missionsSchema,
      userId: installId
    });

    sendJson(res, 200, withMissionIds(payload.missions));
  } catch {
    sendJson(res, 200, buildFallbackMissions(profile));
  }
}

async function handleQuote(body, res) {
  const profile = requireProfile(body);
  const meta = runtimeMeta(body);
  const installId = userId(body);

  try {
    const payload = await callStructured({
      messages: buildQuoteMessages(profile, meta),
      schemaName: "daily_quote",
      schema: quoteSchema,
      userId: installId
    });

    sendJson(res, 200, payload);
  } catch {
    sendJson(res, 200, buildFallbackQuote(profile));
  }
}

async function handleDossier(body, res) {
  const profile = requireProfile(body);
  const meta = runtimeMeta(body);
  const installId = userId(body);

  try {
    const payload = await callStructured({
      messages: buildDossierMessages(profile, meta),
      schemaName: "dossier_refresh",
      schema: dossierSchema,
      userId: installId
    });

    sendJson(res, 200, withSectionIds(payload));
  } catch {
    sendJson(res, 200, buildFallbackDossier(profile));
  }
}

function normalizeChatHistory(body) {
  if (!Array.isArray(body?.messages)) {
    return [];
  }

  return body.messages
    .filter((item) => item && typeof item.content === "string" && item.content.trim().length > 0)
    .map((item) => ({
      role: item.role === "assistant" ? "assistant" : "user",
      content: item.content
    }));
}

function latestUserPrompt(history) {
  for (let index = history.length - 1; index >= 0; index -= 1) {
    const item = history[index];
    if (item?.role === "user" && typeof item.content === "string" && item.content.trim()) {
      return item.content.trim();
    }
  }
  return "";
}

function sendFallbackChat(res, profile, history) {
  writeSSEHeaders(res);
  res.write(`data: ${JSON.stringify({ delta: buildFallbackChatReply(profile, latestUserPrompt(history)) })}\n\n`);
  res.write("data: [DONE]\n\n");
  res.end();
}

async function handleChat(req, body, res) {
  const profile = requireProfile(body);
  const meta = runtimeMeta(body);
  const installId = userId(body);
  const history = normalizeChatHistory(body);
  const controller = new AbortController();

  req.on("close", () => {
    controller.abort();
  });

  let upstreamResponse;
  try {
    upstreamResponse = await openChatStream({
      messages: buildChatMessages(profile, meta, history),
      userId: installId,
      signal: controller.signal
    });
  } catch {
    sendFallbackChat(res, profile, history);
    return;
  }

  if (!upstreamResponse.ok) {
    sendFallbackChat(res, profile, history);
    return;
  }

  writeSSEHeaders(res);
  let sentDelta = false;

  for await (const event of normalizedOpenRouterEvents(upstreamResponse.body)) {
    if (event.error) {
      if (!sentDelta) {
        res.write(`data: ${JSON.stringify({ delta: buildFallbackChatReply(profile, latestUserPrompt(history)) })}\n\n`);
        sentDelta = true;
      }
      break;
    }

    if (event.delta) {
      sentDelta = true;
      res.write(`data: ${JSON.stringify({ delta: event.delta })}\n\n`);
    }

    if (event.done) {
      break;
    }
  }

  res.write("data: [DONE]\n\n");
  res.end();
}

const server = http.createServer(async (req, res) => {
  const parsedURL = new URL(req.url || "/", `http://${req.headers.host || "localhost"}`);

  if (req.method === "OPTIONS") {
    res.writeHead(204, corsHeaders());
    res.end();
    return;
  }

  if (req.method === "GET" && parsedURL.pathname === "/health") {
    sendJson(res, 200, {
      ok: true,
      provider: "OpenRouter",
      configured: Boolean(process.env.OPENROUTER_API_KEY)
    });
    return;
  }

  try {
    if (req.method !== "POST") {
      sendJson(res, 404, { error: "Not found" });
      return;
    }

    const body = await readJsonBody(req);

    switch (parsedURL.pathname) {
      case "/v1/premium/bootstrap":
        await handleBootstrap(body, res);
        return;
      case "/v1/premium/missions":
        await handleMissions(body, res);
        return;
      case "/v1/premium/quote":
        await handleQuote(body, res);
        return;
      case "/v1/premium/dossier":
        await handleDossier(body, res);
        return;
      case "/v1/premium/chat":
        await handleChat(req, body, res);
        return;
      default:
        sendJson(res, 404, { error: "Not found" });
        return;
    }
  } catch (error) {
    const message = safeErrorMessage(error);

    if (!res.headersSent && parsedURL.pathname === "/v1/premium/chat") {
      sendJson(res, 500, { error: message });
      return;
    }

    if (res.headersSent) {
      res.write(`data: ${JSON.stringify({ error: message })}\n\n`);
      res.write("data: [DONE]\n\n");
      res.end();
      return;
    }

    sendJson(res, 500, { error: message });
  }
});

server.listen(PORT, () => {
  console.log(`Antalented premium backend listening on http://localhost:${PORT}`);
});
