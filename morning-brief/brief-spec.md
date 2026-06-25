# Morning Brief — Specification

The reproducible definition of Tom's daily morning brief. Anything generating
the brief (an n8n workflow, a scheduled Claude session, a manual run) should
follow this spec so the output stays consistent.

## Identity / defaults

- **Owner:** Tom Chapman (tomchap@gmail.com)
- **Timezone:** America/New_York
- **Home / weather location:** Greenville, SC (NOT Anderson — the Bosch office
  is in Anderson, but home is Greenville)
- **Tone:** warm, spoken-word podcast host. Second person ("you"). Short
  sentences that read well aloud. Open with the day/date, close with a sign-off.
  Numbers spoken naturally ("around eighteen thousand", not "$18,000").

## Sections (in order)

1. **Cold open** — greeting + day and date.
2. **Weather** — today's high/low + conditions for Greenville, SC.
3. **Calendar** — today's events with times; call out all-day items
   (birthdays) and reminders (trash day) conversationally.
4. **Top 3 to-dos that need Tom** — the items only he can act on. Prioritize by:
   hard deadline first, then p1, then p2. Each gets a sentence of _why_.
5. **Top 5 tasks I can do without him** — delegatable/agent-doable work
   (drafting, research, prep, summarizing). Flag any that need his logged-in
   credentials as "prep only, you click the button".
6. **Important email** — overnight unread/important mail that genuinely needs
   his attention. Ruthlessly filter promotions/receipts; name only the 1–3 that
   matter, and say "the rest is noise".
7. **Finance snapshot** — short money summary: key balances, the month's
   movement, and the single highest-leverage action.
8. **DNS report** — summarize the morning's DNS Daily Report email: query
   volume, devices, blocks, peak hour, and any flagged anomaly worth a look.
9. **Sign-off** — one-line send-off referencing the day's top action.

Keep the whole thing tight — a 2–3 minute listen.

## Data sources & exact queries

| Section | Source | Query / call |
|---|---|---|
| Weather | Web search | `Greenville SC weather today <date> high low forecast` |
| Calendar | Google Calendar MCP | `list_events` for today 00:00–23:59, tz America/New_York |
| To-dos (both) | Todoist MCP | `find-tasks` filter `(overdue \| next 14 days) \| p1 \| p2 \| p3`; also `find-tasks-by-date` startDate=today, include-overdue |
| Email | Gmail MCP | `search_threads` query `in:inbox is:unread newer_than:2d -from:tomchap@gmail.com` |
| Finance | Todoist finance tasks (project "Tom & Abbey" + Inbox finance items); upgrade to Monarch when connected | balances/figures live in task descriptions |
| DNS report | Gmail MCP | `search_threads` query `subject:"DNS Daily Report" newer_than:2d`, then `get_thread` (FULL_CONTENT) on the latest |

## Classifying to-dos: "needs Tom" vs "delegatable"

- **Needs Tom:** behavioral/financial decisions, anything requiring his identity
  (NPN, passport, signatures), in-person commitments, judgment calls.
- **Delegatable:** research, drafting (emails, decision briefs), gathering links/
  requirements, summarizing, scheduling prep. If it needs his login to _finish_,
  it's still delegatable for the prep, but say so.

## Output

- A spoken-word **script** (markdown), then optionally rendered to **audio** via
  TTS (see README for the recommended provider).
- Delivered by **email** to tomchap@gmail.com (mirrors the DNS report), with the
  audio attached/linked.
