# Setup — Morning Brief on n8n + Ollama + Kokoro

End-to-end, no Claude required. Same stack as your DNS Daily Report.

## 1. Stand up Kokoro TTS (one container)

```bash
# CPU image (use the :latest-gpu tag if you have a GPU on the homelab)
docker run -d --name kokoro -p 8880:8880 \
  ghcr.io/remsky/kokoro-fastapi-cpu:latest
```

It exposes an OpenAI-compatible endpoint at `http://<host>:8880/v1/audio/speech`.
Quick test:

```bash
curl -s http://localhost:8880/v1/audio/speech \
  -H "Content-Type: application/json" \
  -d '{"model":"kokoro","voice":"af_heart","input":"Good morning, Tom.","response_format":"mp3"}' \
  --output test.mp3
```

Voices to try: `af_heart`, `af_bella`, `am_michael`. Browse `/v1/audio/voices`.

## 2. Import the workflow

1. n8n → **Workflows → Import from File** → `n8n-morning-brief.json`.
2. Open each node with a red credential badge and pick your existing creds:
   - **Todoist - tasks** → your Todoist API cred
   - **Calendar - today** → your Google Calendar OAuth2 cred
   - **Gmail** nodes (×3) → your Gmail OAuth2 cred
   (The JSON ships with `REPLACE_*` placeholder credential IDs on purpose.)
3. Replace the two host placeholders:
   - **Ollama - write script** → `http://OLLAMA_HOST:11434/api/generate`
   - **Kokoro - render audio** → `http://KOKORO_HOST:8880/v1/audio/speech`
4. (Optional) In **Ollama - write script**, swap `qwen3:32b` for whatever model
   you run at work.

## 3. Run it

Hit **Execute Workflow** once to test, then **Activate** the toggle. The Schedule
node fires daily at 06:10 — edit the cron in **Every morning 06:10** to taste.

## How it flows

```
Schedule ─┬─ Todoist (tasks)            ┐
          ├─ Google Calendar (today)    │
          ├─ Gmail (overnight unread)   ├─> Assemble bundle + prompt
          ├─ Gmail (DNS report)         │      (one Code node pulls every
          └─ Weather (wttr.in)          ┘       source by name, splits to-dos
                                                into needs-you vs delegatable,
                                                builds the LLM prompt)
   -> Ollama (writes the spoken script)
   -> Extract script (strips qwen <think> blocks)
   -> Kokoro (script -> MP3)
   -> Gmail (emails script + audio to you)
```

## Notes / gotchas

- **The to-do split** (needs-you vs. delegatable) is a keyword heuristic in the
  Assemble Code node — tune the `needsTomRe` regex to your taste.
- **Weather** uses free `wttr.in` (no key). Swap for any weather API if you want
  hourly detail; just adjust the parsing in the Code node.
- **Attachment property:** the audio rides on the binary property `audio` from
  the Kokoro node into the Gmail send. If your n8n version names the Gmail
  attachment field differently, re-point it to that same `audio` property.
- This is hand-authored JSON targeting recent n8n node versions. If a node shows
  a parameter warning on import, the logic/connections are correct — just
  re-confirm that node's fields in the UI.

## Reproducing at work (no Claude, no Gmail)

Everything here is provider-agnostic:
- **Writer:** any Ollama model (or any OpenAI-compatible LLM endpoint).
- **Voice:** Kokoro is self-hosted, nothing leaves your network.
- **Data:** swap the Gmail/Calendar/Todoist nodes for whatever your work stack
  exposes (Outlook/Exchange, work calendar, Jira/Asana, etc.). The contract is
  just the text bundle the Code node builds — keep that shape and the rest is
  unchanged.
- **Delivery:** swap the Gmail-send node for Outlook, Slack, a file drop, etc.

The portable spec lives in `brief-spec.md`; the model-agnostic writer prompt
lives in `generate-prompt.md`.
