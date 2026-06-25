# 🎙️ Morning Brief

A daily, spoken-word audio brief for Tom — top to-dos, what can be delegated,
weather, calendar, important email, a finance snapshot, and the DNS report —
delivered every morning like the DNS Daily Report already is.

## What's here

- **`brief-spec.md`** — the reproducible definition: sections, tone, data
  sources, and the exact queries used to gather each piece.
- **`generate-prompt.md`** — the LLM prompt that turns the gathered data bundle
  into the spoken-word script (your Ollama step, same pattern as the DNS report).
- **`sample-2026-06-25.md`** — a full reference output (all 7 content sections),
  generated from live data on 2026-06-25.
- **`n8n-morning-brief.json`** — importable n8n workflow (the runnable version).
- **`SETUP.md`** — step-by-step: stand up Kokoro, import, wire creds, activate.

## How to run it daily — recommended: n8n (mirror the DNS report)

Your **DNS Daily Report** already runs on `n8n → Ollama (qwen3:32b) → Gmail`,
fired by a 5 AM schedule node. This brief is the same shape, so the cleanest home
is a sibling n8n workflow:

```
Schedule (e.g. 06:10 daily)
  → gather data (parallel):
      • Todoist node   → tasks      (see queries in brief-spec.md)
      • Google Calendar node → today's events
      • Gmail node     → unread/important overnight mail
      • Gmail node     → latest "DNS Daily Report" email
      • HTTP node      → Greenville, SC weather (e.g. wttr.in / a weather API)
  → assemble a data bundle (Function node)
  → Ollama node       → generate script   (paste generate-prompt.md)
  → TTS node/HTTP     → render audio       (see options below)
  → Gmail node        → email script + audio to tomchap@gmail.com
```

Why n8n and not a scheduled Claude session: this is an ephemeral cloud container.
A cron set from here dies when the container is reclaimed, and the built-in
scheduler caps at 7 days. n8n is already running on your homelab, already does
the daily schedule + Gmail send, and survives restarts.

## Text-to-speech options (pick one — this is the one decision left)

There is no TTS in this build environment, so the audio step needs a provider:

- **Self-hosted on the homelab (recommended for you):** [Piper](https://github.com/rhasspy/piper)
  or [Kokoro](https://github.com/hexgrad/kokoro) — runs locally next to Ollama,
  no per-use cost, no data leaving the network. Fits your privacy-first setup
  (Technitium filtering, local Ollama). Outputs WAV/MP3 you attach in the Gmail node.
- **Hosted, highest quality:** ElevenLabs or OpenAI TTS — best-sounding voices,
  needs an API key + a few cents per brief.

Once you pick, the n8n TTS/HTTP node takes the script text and returns the audio
file for the email.

## Status

- ✅ Format designed and validated against a live brief (`sample-2026-06-25.md`).
- ✅ Spec + generation prompt ready.
- ✅ TTS chosen: **Kokoro** (self-hosted, `kokoro-fastapi`).
- ✅ Importable n8n workflow built (`n8n-morning-brief.json`) — see `SETUP.md`.
- ⏳ Left to you: run the Kokoro container, import the workflow, map your
  existing Todoist/Calendar/Gmail creds, set the Ollama/Kokoro host URLs, Activate.
