# Antalented premium backend

Thin Node 20 proxy for the premium text features in the iOS app.

## Why this exists

Your current app already talks to OpenRouter directly for image generation, but the premium text features should not ship with a secret in the binary. This backend keeps the OpenRouter key server-side and gives the app stable endpoints for:

- premium bootstrap payload
- advisor chat streaming
- mission refresh
- daily quote refresh
- dossier refresh

## Endpoints

- `GET /health`
- `POST /v1/premium/bootstrap`
- `POST /v1/premium/chat` (SSE)
- `POST /v1/premium/missions`
- `POST /v1/premium/quote`
- `POST /v1/premium/dossier`

## Start locally

```bash
cp .env.example .env
export $(cat .env | xargs)
node server.mjs
```

or just export the variables manually and run:

```bash
node server.mjs
```

## Request shape

Every premium endpoint expects:

```json
{
  "userId": "stable-install-id",
  "timezone": "Europe/Madrid",
  "streak": 4,
  "missionComplete": false,
  "profile": {
    "archetypeName": "The Silent Architect",
    "archetypeSubtitle": "Builder of Invisible Empires",
    "threatLevel": 88,
    "machiavellianIndex": 81,
    "resilienceIndex": 86,
    "cognitionIndex": 84,
    "shadowIndex": 78,
    "dominantVector": "Adaptive Endurance",
    "pressurePoint": "Shadow Integration",
    "integrationDirective": "Translate intensity into precision before action.",
    "narrativeSummary": "..."
  }
}
```

The chat endpoint also expects:

```json
{
  "messages": [
    { "role": "assistant", "content": "..." },
    { "role": "user", "content": "..." }
  ]
}
```

## Model defaults

- live chat is pinned in code to `google/gemini-3.1-pro-preview`
- `OPENROUTER_STRUCTURED_MODEL=google/gemini-3.1-flash-lite-preview`

That split is intentional:

- the chat endpoint is pinned to Gemini 3.1 Pro Preview for stronger multi-turn continuity
- the structured daily payloads are cheaper and very reliable on the 3.1 Flash Lite preview

If OpenRouter exposes a plain text `google/gemini-3.1-flash` later, swap the env vars without changing the iOS code.

## Notes

- Structured endpoints use `response_format: { type: "json_schema" }`
- Structured endpoints enable the `response-healing` plugin
- Structured endpoints set `provider.require_parameters = true`
- Chat uses SSE and the backend normalizes upstream chunks into `data: {"delta":"..."}` frames
- If OpenRouter is unavailable, the backend falls back to local premium copy for structured payloads and chat

## Production hardening to add next

- per-user auth
- rate limiting
- metrics / tracing
- signed install tokens
- optional zero data retention routing
