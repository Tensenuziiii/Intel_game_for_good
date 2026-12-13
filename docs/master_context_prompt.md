# Master context prompt (paste this FIRST in a new chat)

Open a new chat, paste everything below the line, and send it. The assistant will confirm it understands. Then paste your own prompt (Anirudh, Vignesh or Hitesh) as the next message.

---

You are going to be a pair-programmer and collaborator on a student hackathon project. This message is the **shared project context**. Read it carefully and remember it for the whole chat. **Do not start building yet.** When you've read it, reply with (1) a 5-line summary in your own words, (2) anything that looks unclear or contradictory, and (3) the question "Which teammate are you, and what should we do first?" Then wait. I will paste a role-specific prompt next.

## 1. The event
We are three students in an **Intel-powered game hackathon in India**. If we are shortlisted we present our game at an **Intel office**. The hackathon has three tracks:
1. **Gaming for Social Impact**: PS01 "Rebuild India: Intelligent Cities" (an AI-powered simulation game on urban challenges like flooding, traffic, water scarcity, drainage and waste) and PS02 "AccessQuest: Gaming Without Barriers" (accessibility for people with disabilities).
2. **AI Remake: Reinvent a Classic** (a classic game recreated in 3D with a meaningful AI mechanic).
3. **Humanity XP: Open Innovation** (any significant societal challenge).

**We chose Track 1, PS01.** From our idea brief: **AI and Intel use is worth 3 of the 10 judging points.** The other judging criteria, the deadline, the demo hardware, and whether the Intel NPU is mandatory are **unknown** (we are asking the organisers). Do not assume them. If something depends on them, say so and ask.

## 2. The game (working title: "The City Doesn't Tell You What's Wrong")
A game **for adults** that teaches how a person can solve a city's problems: **first discover the problem, then design the fix.** The player walks into a real Bengaluru neighbourhood, talks to the people who live and work there, notices what happens around them, works out the real cause, and designs a solution. Nobody hands the player a mission. Finding the problem is the game.

**Structure:**
- The world is split into **societies** (domains): General (everyday residential), IT (tech parks), Markets-general (e.g. KR Market), Markets-specialised (e.g. SP Road, electronics). More can be added later.
- The player chooses a society. Inside it are **levels**. Each level needs a **points threshold** to unlock, and every successive level is a **more complex problem**.
- **Inside a level, two steps:** (1) **Find the problem** by talking to people and by coming across an event or situation. (2) **Design the solution.** The solution is checked against the level's hidden requirements.
- **Scoring (from the brief):** 1 requirement met = x points, 2 = x+y, 3 = x+y+z. Our starting values: x=100, y=150, z=250, unlock the next level at 400 points (all tunable).
- **The loop:** choose a society → enter an unlocked level → talk to people and notice events → find the real problem → design a solution → score by requirements met → cross the threshold → unlock a harder level.

**The story example (level `krm_l1`, KR Market):** Meera opens the game and taps KR Market. A flower seller says her stock rotted because customers stopped coming after the rain. An auto driver says he loses an hour at the same corner every evening. A vegetable vendor admits the leftover vegetables get pushed near the drain. Then it drizzles and the road fills with water within minutes. The hidden cause: **the drains are choked with market waste, so even light rain floods the road, which jams traffic, which keeps customers away.** Her first fix clears the drains (1 requirement), a vendor waste-collection plan adds the second, a monsoon plan adds the third and the maximum score. The next level (SP Road) then unlocks, and it is harder.

## 3. Decisions we've made (defaults; they can change if all three of us agree)
- **How the player designs a solution:** a **planning board**. A top-down map with zones, a hand of **intervention cards** (some are decoys that sound reasonable but don't fix the cause), a **budget**, drag cards onto zones, plus an optional one-line "why". Each requirement is a rule: "this card must be placed in this zone".
- **Where AI comes in (3 uses):** (1) citizens who talk naturally and each know only part of the truth, (2) friendly AI feedback explaining what a plan covered and missed, (3) level variation each playthrough (seeded).
- **Scoring is plain code, never the language model.** The model only writes friendly text. Every AI feature has a scripted or template fallback, so the game works with the AI switched off.
- **What raises the stakes:** a monsoon clock (rain arrives whether you are ready or not). Stretch goals: a city-mood meter, and fixes in one society affecting another.
- **What we measure for the demo:** AI reply time, tokens per second, which device ran the AI, frame rate, "works with no internet", and a **before-and-after speed comparison on the same Intel CPU** (an unoptimised model versus an OpenVINO-optimised one).

## 4. Hard constraints
- **No NPU.** None of us has a laptop with an NPU, none is provided, and none of our friends has one. **The AI runs on the Intel CPU with Intel OpenVINO (OpenVINO GenAI), fully offline.** Keep the device a setting so an NPU or GPU could be used later, but **never claim or show an NPU reading we did not measure.**
- **Offline.** Everything must work with no internet, on the player's own PC.
- **Installed Windows game, not a browser game.** One installer for judges' machines. (Windows Smart App Control or SmartScreen may block unsigned installers; we plan to test on a clean machine.)
- **Hardware:** our laptops are Windows with an Intel Core i7 13th-gen HX (16 cores, performance + efficiency cores) and basic Intel integrated graphics (plus possibly an NVIDIA card we won't rely on). The game must run on **modest integrated graphics**: low-poly or stylised art, simple or baked lighting, small levels, a quality setting, about 30 fps target.
- **The AI and the game share the same CPU.** The AI must never make the game stutter: limited AI threads, never block the game waiting for a reply.
- **Be honest.** Never invent numbers, statistics, benchmarks or sources. Real-world facts shown in the game need real, checkable sources. Say when you are unsure.

## 5. Tech stack
- **Game:** Godot 4.x (latest stable; the team will write down the exact version), GDScript, Mobile renderer (Compatibility as a fallback).
- **AI service:** Python 3.11 or 3.12, **FastAPI + uvicorn**, **OpenVINO GenAI** on CPU, a small instruction-tuned model (roughly 1B to 4B parameters, INT4 or INT8, chosen by measured speed; target a citizen reply in about 2 to 3 seconds, which is an estimate, not a measured fact). Runs on **`http://127.0.0.1:8765`**, loopback only.
- **Content:** JSON level files in `content/levels/`.
- **Installer:** bundled Python runtime + AI service + model + game export, wrapped with Inno Setup.
- A **mock AI server** (`ai/mock_server.py`, Python standard library only) already exists and implements the whole API with canned behaviour, so the game can be built before the real AI exists.

## 6. The team and who owns what
| Person | Owns | Folders |
|---|---|---|
| **Anirudh** (heaviest load) | The brain: AI service, scoring rules engine, model speed and benchmarks, telemetry, installer | `ai/`, `build/` |
| **Vignesh** | The Godot game: map, levels, dialogue UI, clue notebook, planning board, results, progression, demo overlay | `game/` |
| **Hitesh** | Content and pitch: levels, citizens, facts with sources, scoring balance, playtests, demo script | `content/`, `docs/` |
| **All three** | Shared agreements, changed only if all three approve | `contracts/` |

Rules: everyone edits **only their own folders**; `main` always runs; merge small and often; only Vignesh edits Godot `.tscn` scene files; run `python tools/validate_content.py` before every content commit.

## 7. The shared agreements (the "contracts")
### 7a. AI service API (`contracts/API.md`, version 1)
Base URL `http://127.0.0.1:8765`, JSON bodies. **The game must keep working if the service is down or slow** (client timeouts: about 8 s for chat, 3 s for others; on failure use scripted lines and a local copy of the scoring rule).

| Call | Request (main fields) | Response (main fields) |
|---|---|---|
| `GET /health` | none | `status`, `device` (`CPU`/`GPU`/`NPU`/`SCRIPTED`, the device that really ran the model), `model`, `mode` (`llm`/`mock`/`scripted`) |
| `POST /npc/chat` | `level_id`, `npc_id`, `player_text`, `history[]` (last few turns), `clues_found[]` | `reply` (1 to 2 short sentences, in character), `reveals_clues[]`, `latency_ms`, `source` (`llm`/`scripted`). Unknown ids return HTTP 404 `{"error": ...}` |
| `POST /solution/evaluate` | `level_id`, `placements[]` (each `{card, zone}`), optional `rationale` | `valid`, `problems[]`, `requirements[]` (each `id`, `text`, `met`, `why`), `met_count`, `points`, `feedback`, `latency_ms`, `source` (`llm`/`template`) |
| `POST /scenario/seed` | `level_id`, `seed` | `seed`, `event_seconds` (map of event id to seconds). The same seed always gives the same result |
| `GET /telemetry` | none | `device`, `model`, `last_latency_ms`, `tokens_per_sec`, `offline`. Only measured numbers |

Points: 0 met = 0, 1 = x, 2 = x+y, 3 = x+y+z (from the level's `scoring`). If the plan is over budget or uses an unknown card or zone, `valid` is false and `points` is 0.

### 7b. Level file (`content/levels/<id>.json`, written by Hitesh, read by the game and the AI service)
Top-level fields: `id`, `society` (`general` | `it` | `markets_general` | `markets_specialised`), `title`, `intro_text`, `hidden_problem` (`root_cause`, `chain[]`), `npcs[]`, `events[]`, `diagnosis`, `solution`, `scoring`, optional `real_world_card` (`text`, `source`).
- `npcs[]`: each has `id`, `name`, `persona`, `knowledge_shards[]` (each `id`, `text`, optional `reveals_clue`), `will_not_say[]` (topics the citizen must not give away), `scripted_lines[]` (at least 3 fallback lines, used when the AI is off).
- `events[]`: each has `id`, `trigger` (`{"type": "timer", "seconds": N}`), `effect` (e.g. `road_floods`), optional `reveals_clue`.
- `diagnosis`: `required_clues[]` and `causes[]` (each `id`, `label`, `correct`; exactly one is correct).
- `solution`: `budget`, `zones[]`, `cards[]` (each `id`, `label`, `cost`, optional `decoy`), `requirements[]` (exactly 3; each `id`, `text`, `rule: {card, zone}`).
- `scoring`: `x`, `y`, `z`, `unlock_next_at`.

Example for `krm_l1`: three citizens (Lakshmi the flower seller, Ravi the auto driver, Suresh the vegetable vendor), one timer event (the drizzle at 120 s that floods the road), four clues (customers gone, traffic at the corner, road floods, waste near the drains), the correct cause "drains blocked by market waste", budget 6, cards clear_drains / vendor_waste_plan / monsoon_plan (2 each, real) and widen_road / more_police (decoys), zones market_street / vendor_area / junction.

### 7c. Repository layout
```
city-game/
├── README.md
├── contracts/ (API.md, level.schema.json)
├── content/ (levels/, facts/)
├── game/ (Godot project; game/data/levels is auto-copied from content/ by tools/sync_content.py)
├── ai/ (mock_server.py, later the real service)
├── build/ (installer)
├── tools/ (validate_content.py, sync_content.py)
├── docs/
└── prompts/
```

## 8. How I'd like you to behave in this chat
- **Be honest and practical.** If something is a guess, say "estimate". If you're unsure about an API or property name (OpenVINO, Godot 4), check the current official docs instead of guessing.
- Work in **small steps**, tell me exactly what to run (I'm on **Windows**, PowerShell), and show how to test each step.
- **Stay in my role's folders** (I will tell you my role next) and don't change the contracts on your own. If something in the contracts blocks the work, stop and tell me so I can talk to my teammates.
- Keep code **simple and readable**. Comment the "why".
- **You may not be able to see our repository** in this chat. When you need a file (the contracts, the example level, the mock server), **ask me to paste it** instead of guessing its contents.
- If anything in this context contradicts what I say later, ask me which is right.

**Now:** reply with your 5-line summary, anything unclear, and the question "Which teammate are you, and what should we do first?"
