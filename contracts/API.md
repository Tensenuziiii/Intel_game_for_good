# AI service API (contract v1)

Owned by **Anirudh** (builds it) and **Vignesh** (calls it). Changing this file needs **all three people** to agree.

- Base URL: `http://127.0.0.1:8765` (loopback only, never exposed to the network)
- All bodies are JSON (`Content-Type: application/json`).
- **The game must keep working if this service is down or slow.** The client treats any timeout (suggested: 8 s for chat, 3 s for the others) or connection error as "use scripted lines and the local rules".
- IDs (`level_id`, `npc_id`, card ids, zone ids, clue ids) are the strings used in `content/levels/<level_id>.json`.
- `mock_server.py` (standard library only) implements everything below with canned behaviour. Anirudh's real service replaces it without changing any field.

## GET /health

```json
{"status": "ok", "device": "CPU", "model": "name-of-model-or-mock", "mode": "llm"}
```
`device` is one of `CPU`, `GPU`, `NPU`, `SCRIPTED`. It must be **the device that really ran the model**. `mode` is `llm` or `mock` or `scripted`.

## POST /npc/chat

Request:
```json
{
  "level_id": "krm_l1",
  "npc_id": "flower_seller",
  "player_text": "Why are you not selling much today?",
  "history": [{"role": "player", "text": "Hello"}, {"role": "npc", "text": "Buy some jasmine."}],
  "clues_found": ["clue_road_floods"],
  "presented_clue_id": "clue_waste_near_drains"
}
```
`history` is the last few turns only (the client sends at most 6). `clues_found` is every clue the player already has.

`presented_clue_id` is **optional**. It is the id of a clue from the player's notebook that they are showing to this citizen (cross-examination). Rules:
- It must be a string. If it is not in `clues_found` the service ignores it (you cannot show what you have not found) and answers as a normal chat.
- If the citizen has a `clue_reactions` entry in the level file whose `when_presented` is that id, the reply puts that entry's `says` fact in the citizen's own words (in character, same guardrails as any reply), and `reveals_clues` holds the entry's `reveals_clue` link clue if the player does not have it yet. The link clue is decided by the level file, never by the model.
- If the citizen has no reaction to that clue, the reply is a fixed in-character non-answer, `reveals_clues` is empty and no model is called.
- `player_text` is still sent (the game fills in a short line such as "What do you make of this?").
- Offline, the game does the same thing itself (`scripts/logic/local_rules.gd`), using the entry's `says` word for word.

Response:
```json
{
  "reply": "My flowers rotted. After the rain, customers just stopped coming.",
  "reveals_clues": ["clue_customers_gone"],
  "latency_ms": 1800,
  "source": "llm"
}
```
- `reply` is 1 to 2 short sentences, in character.
- `reveals_clues` lists clue ids the reply gave away (can be empty).
- `source` is `llm` or `scripted`.
- `presented_matched` (boolean) is only present when the request had a valid `presented_clue_id`: `true` if the citizen had a reaction to it, `false` if not.
- An unknown `level_id` or `npc_id` returns HTTP 404 `{"error": "..."}`.

### Field Days fields (optional)
`POST /npc/chat` also accepts, for levels that use the Field Days flow:
- `withheld_shards`: a list of shard ids the citizen does not trust the visitor with yet. The service treats the citizen as not knowing those facts: they never reach the model and the scripted fallback cannot say them. The game decides which shards are withheld (`min_trust` in the level file, minus anything unlocked by showing a clue). A wrong type gets HTTP 400.
- `trust`: a number, the visitor's trust with this citizen (0 to 100). Below 35 the citizen is guarded, from 65 up warm and open; in between nothing changes. It only changes tone, never which facts are available.
Both are ignored when absent, so older clients work unchanged.

## POST /meeting/reply (Field Days)

A ward-meeting member reacts to the player's answer. The game decides the verdict from the evidence the player cited (plain code in `game/scripts/logic/meeting_rules.gd`); the service only words the reaction.

Request:
```json
{
  "level_id": "krm_l1",
  "member_id": "councillor",
  "verdict": "strong",
  "cited": ["Road floods"],
  "player_text": "I saw the road flood myself."
}
```
- `verdict` is `strong`, `weak`, `hearsay` or `none`. Anything else gets HTTP 400. `cited` is a list of strings (the labels of the clues the player pointed to); `player_text` is optional.
- An unknown `level_id` or `member_id` returns HTTP 404. A level's members are in its `ward_meeting.members` (see `contracts/level.schema.json`).

Response: `{"reply": "...", "source": "llm" | "scripted", "latency_ms": ...}`.
- The model is told the verdict and never a number. A reply that mentions a number or a score, steps out of role, or is not readable English is rejected, and the written reply for that verdict in the level file is used (`source` is `scripted`). With the model off, the written reply is always used.

### Plan reaction (planning board counter-argument)

`POST /npc/chat` also accepts `{"level_id": "krm_l1", "plan_reaction": {"card": "widen_road", "zone": "junction"}}`
(no `npc_id`, `player_text` or `clues_found`). The service decides from the level file whether anyone objects:
`kind` is `"decoy"` (the card is a decoy), `"wrong_zone"` (a card a requirement needs, in a zone that is not its own),
or none. The citizen is the one named in `solution.counter_arguments`.

Response: `{"reply": "...", "reveals_clues": [], "source": "llm"|"scripted"|"none", "kind": "decoy"|"wrong_zone"|null,
"npc_id": "...", "npc_name": "..."}`. `source: "none"` with an empty `reply` means nobody objects. `reveals_clues` is
always empty and points are untouched. One sentence; a model reply that names a card or place the plan still needs
is thrown away and the written line is used. A `plan_reaction` that is not `{card: str, zone: str}` is HTTP 400.

## POST /solution/evaluate

Request:
```json
{
  "level_id": "krm_l1",
  "placements": [
    {"card": "clear_drains", "zone": "market_street"},
    {"card": "vendor_waste_plan", "zone": "vendor_area"}
  ],
  "rationale": "Clear the drains first, then stop the dumping."
}
```
`rationale` is optional free text.

Response:
```json
{
  "valid": true,
  "problems": [],
  "requirements": [
    {"id": "r1", "text": "The storm drains are cleared", "met": true,  "why": "Drains are cleared in the market street."},
    {"id": "r2", "text": "Vendors have a waste collection plan", "met": true, "why": "..."},
    {"id": "r3", "text": "The area is ready for the monsoon", "met": false, "why": "..."}
  ],
  "met_count": 2,
  "points": 250,
  "feedback": "You cleared the drains and gave vendors a plan, but nothing prepares the street for heavy rain.",
  "latency_ms": 40,
  "source": "template"
}
```
- **Points come from plain code, never from a language model.** 0 met = 0, 1 met = `x`, 2 met = `x + y`, 3 met = `x + y + z` (values from the level's `scoring`).
- `valid` is false (and `points` is 0) if the plan is over budget or uses an unknown card or zone. `problems` says why.
- `feedback` is friendly text. It is written by the model when available, or a template. It must not reveal which exact card/zone is missing beyond a gentle hint.
- `source` is `llm` or `template`.

## POST /scenario/seed

Request: `{"level_id": "krm_l1", "seed": 12345}`

Response:
```json
{"seed": 12345, "event_seconds": {"drizzle": 105}}
```
The same seed always gives the same result. `event_seconds` overrides a timer event's seconds.

## GET /telemetry

```json
{"device": "CPU", "model": "name", "last_latency_ms": 1800, "tokens_per_sec": 12.4, "offline": true}
```
`offline` is true when the service made no network calls. Numbers are 0 when nothing has been measured yet. Only report numbers that were measured.

## Rules for everyone
1. Don't add or rename a field without all three people agreeing, and update this file in the same pull request.
2. New optional fields are fine as long as old clients ignore them.
3. Keep the response shape the same for `llm`, `template` and `scripted`, so the game never has to care.
