# Product Requirements Document (PRD)

**Product:** The City Doesn't Tell You What's Wrong (working title)
**Event:** Intel Game Hackathon, Track 1 (Gaming for Social Impact), PS01 "Rebuild India: Intelligent Cities"
**Team:** Hitesh (content, pitch), Vignesh (game), Anirudh (AI service, build)
**Status:** Draft v1, 2026-12-13. Changes to anything marked *contract* need all three of us to agree.
**Source of truth for details:** `docs/master_context_prompt.md`, `contracts/`, `content/levels/`.

## 1. Summary

An offline Windows game for adults. The player walks into a real Bengaluru neighbourhood, talks to the people there, notices what happens around them, works out the real cause of a problem, and then designs a fix on a planning board. Nobody hands over a mission: **finding the problem is the game.** A local AI, running on the Intel CPU through OpenVINO, plays the citizens and writes feedback. Scoring is plain code.

## 2. Problem and goal

**Problem.** Urban problems (flooding, jams, garbage, water) are chains of causes. People see symptoms and propose the obvious fix (widen the road, add police). Few get practice at diagnosing before fixing.

**Goal.** Give adults a short, realistic practice at root-cause thinking in familiar places, with every real-world fact sourced.

**Hackathon goals.** (1) Score well on the Track 1 criteria, of which we only know that AI and Intel use is 3 of 10 points. (2) Give a reliable 5-minute live demo. (3) Show measured, honest Intel performance numbers.

## 3. Users

| User | Need |
|---|---|
| Primary: adult learners (citizens, ward volunteers, planning and civic-tech students) | Understand how a city problem really works |
| Secondary: judges at the Intel office | See a working, offline, AI-driven game and believable Intel use |
| Tertiary: teachers and volunteers (future) | Add a local neighbourhood as a new JSON file |

## 4. Core gameplay

**Loop:** choose a society → enter an unlocked level → talk to people and notice events → find the real problem → design a solution → score by requirements met → cross the threshold → unlock a harder level.

- **Societies:** General, IT, Markets-general, Markets-specialised (more later).
- **Inside a level:** (1) find the problem from citizen dialogue and a timed event; (2) pick the cause from a list; (3) fill the planning board: intervention cards (some are decoys) onto map zones within a budget, plus an optional one-line reason.
- **Scoring:** 3 hidden requirements per level; 1 met = x, 2 = x+y, 3 = x+y+z. Starting values x=100, y=150, z=250, unlock at 100 (one requirement met; the original design was 400, see `docs/scoring_balance.md`).
- **Stakes:** a monsoon clock (rain arrives on a timer). Stretch: city-mood meter, cross-society effects.

## 5. Functional requirements

Priority: **P0** must ship for the demo, **P1** should, **P2** stretch.

### 5.1 Game (Vignesh)
| ID | Requirement | P |
|---|---|---|
| G1 | Society select and level select with locked/unlocked states | P0 |
| G2 | Walkable top-down or simple 3D level with citizens to approach | P0 |
| G3 | Dialogue UI: type a question, see the reply; scripted lines when AI is unavailable | P0 |
| G4 | Clue notebook that fills when a clue is revealed by a citizen or an event | P0 |
| G5 | Timed events (e.g. drizzle at 30 s floods the road) that reveal clues | P0 |
| G6 | Cause-selection step gated on `required_clues` | P0 |
| G7 | Planning board: drag cards onto zones, budget display, optional rationale | P0 |
| G8 | Results screen with per-requirement breakdown, score, unlock message, real-world card | P0 |
| G9 | Progression and save: points per level, unlocks | P0 |
| G10 | Demo overlay: device, reply time, tokens/s, offline, fps (only measured values, "–" when missing) | P0 |
| G11 | AI on/off toggle (Citizens: AI / Scripted) | P0 |
| G12 | Quality setting; ~30 fps target on modest integrated graphics | P1 |
| G13 | First-play tutorial pop-ups (text in `docs/tutorial_and_text.md`) | P1 |

### 5.2 AI service (Anirudh) *contract: `contracts/API.md`*
| ID | Requirement | P |
|---|---|---|
| A1 | `/health`, `/npc/chat`, `/solution/evaluate`, `/scenario/seed`, `/telemetry` as in the contract | P0 |
| A2 | Citizens answer in character, using only their `knowledge_shards`, never giving away `will_not_say` topics | P0 |
| A3 | Scoring is plain code from the level's requirements; the model never decides points | P0 |
| A4 | Every AI feature has a scripted/template fallback; the game works with the AI off | P0 |
| A5 | LLM on Intel CPU via OpenVINO GenAI, INT4/INT8, loopback only (`127.0.0.1:8765`) | P0 |
| A6 | AI threads limited so the game never stutters; the game never blocks waiting on a reply | P0 |
| A7 | Measured benchmark: unoptimised vs OpenVINO-optimised on the same CPU (`docs/benchmarks.md`) | P0 |
| A8 | Seeded level variation each playthrough (same seed, same result) | P1 |

### 5.3 Content (Hitesh) *contract: `contracts/level.schema.json`*
| ID | Requirement | Status |
|---|---|---|
| C1 | KR Market L1 to L3, SP Road L1 as validated JSON | Done (branches pushed) |
| C2 | Each citizen: persona, shards, `will_not_say`, at least 3 scripted lines | Done |
| C3 | At least one clue per level comes from an event | Done |
| C4 | Real decoy cards; budget covers the perfect plan but not every card | Done |
| C5 | Every on-screen fact sourced in `content/facts/` | Done for 4 levels, with TODOs listed |
| C6 | IT and General levels as JSON | Design notes only (P1) |
| C7 | Scoring table tuned from playtests | First draft done, awaiting playtests |

### 5.4 Build and delivery (Anirudh)
| ID | Requirement | P |
|---|---|---|
| B1 | Single Windows installer: game export + Python runtime + AI service + model | P0 |
| B2 | Works on a clean Windows PC with no internet | P0 |
| B3 | Tested against Windows SmartScreen / Smart App Control behaviour for unsigned installers | P0 |

## 6. Non-functional requirements

- **Offline:** no network calls at runtime.
- **Hardware:** Intel Core i7 13th-gen HX class laptop, integrated graphics. No NPU. Device stays a setting; we never claim or show an NPU reading we didn't measure.
- **Latency target (estimate, not measured):** citizen reply in roughly 2 to 3 seconds. Client timeouts: about 8 s chat, 3 s others, then scripted fallback.
- **Honesty:** no invented numbers, statistics or sources anywhere, including the pitch.
- **Respect:** citizens are dignified Bengaluru residents; systems and causes, not villains. All named citizens are fictional.
- **Stack:** Godot 4.x (version to be written in README), GDScript, Mobile renderer with Compatibility fallback; Python 3.11/3.12, FastAPI + uvicorn, OpenVINO GenAI; Inno Setup.

## 7. Content scope and success

| Society | Level | Theme | State |
|---|---|---|---|
| Markets-general | `krm_l1` | drainage, waste, flooding | JSON done |
| Markets-general | `krm_l2` | traffic | JSON done |
| Markets-general | `krm_l3` | waste at scale | JSON done |
| Markets-specialised | `spr_l1` | drainage, sewage overflow | JSON done |
| IT | `it_l1` | flooded tech-park commute | design note |
| General | `gen_l1` | water scarcity | design note |

PS01 coverage across these: flooding, drainage, waste, traffic, water scarcity.

## 8. Success metrics

Only measured values count.

| Metric | Target | Measured by |
|---|---|---|
| A stranger finds the cause of `krm_l1` unaided | most of 3+ testers | `docs/playtest_sheet.md` |
| Tries to unlock a level | median 2, max 4 | playtest log |
| Demo runs twice with no failures | 2 of 2 | Day-10 rehearsal |
| Works with Wi-Fi off, AI on and AI off | yes | demo checklist |
| Before/after speed on the same Intel CPU | recorded | `docs/benchmarks.md` |
| Frame rate while AI runs | ~30 fps target | demo overlay |

## 9. Out of scope (for the hackathon)

Multiplayer, mobile builds, online services, live voice input or speech recognition (the citizens' pre-generated offline voice clips are in), procedural city generation, in-game level editor, any NPU-specific claim, signing certificates.

## 10. Milestones

Taken from the README sketch; adjust when the deadline is known.

| Day | Checkpoint |
|---|---|
| 0 | Contracts agreed, repo set up |
| 2 | Game talks to mock server: walk, talk, place cards, get a score |
| 4 | KR Market end to end with the real AI on CPU |
| 6 | Three levels load from data without code changes |
| 8 | Feature freeze; installer tested on a clean PC offline |
| 9 | Benchmark run on the demo laptop (plugged in and on battery) |
| 10 | Demo rehearsal twice; backup video recorded |

**Cut order if time runs out:** cross-society effects → city-mood meter → scenario variation → third level → free-text rationale. **Never cut:** find-the-problem, planning board, fair scoring, offline installer, scripted fallbacks.

## 11. Risks

| Risk | Impact | Mitigation |
|---|---|---|
| AI too slow on CPU, or stutters the game | Bad demo | Smaller/INT4 model, thread limits, async calls, scripted fallback |
| Model leaks the answer | Breaks "find the problem" | `will_not_say`, shard-only prompts, playtest and log leaks |
| Installer blocked by SmartScreen / Smart App Control | Can't install on judges' PC | Test on a clean machine; document the "More info → Run anyway" step |
| Demo hardware unknown | Surprises on the day | Ask organisers (`docs/organiser_questions.md`); bring own laptop if allowed |
| Judging criteria unknown | Mis-aimed effort | Ask organisers; cover impact, gameplay and tech evenly |
| A fact on screen is wrong | Loses trust | Sources in `content/facts/`; re-check links before demo |
| Scope creep | Misses freeze | Cut order above; `main` always runs |

## 12. Open questions

1. **Unlock rule:** best single attempt or points summed across attempts? (Thresholds assume best attempt.) Owners: Vignesh, Anirudh.
2. NPU mandatory for judging? Deadline? Demo laptop and internet at the venue? Remaining judging criteria? (`docs/organiser_questions.md`)
3. Godot exact version and final art style.
4. Final model choice (chosen by measured speed) and installer size.
5. Whether to add a strings file in `content/` for UI text, or keep it in the game.

## 13. Ownership

| Area | Owner | Folders |
|---|---|---|
| AI service, scoring engine, benchmarks, installer | Anirudh | `ai/`, `build/` |
| Godot game | Vignesh | `game/` |
| Levels, facts, balance, playtests, demo, pitch | Hitesh | `content/`, `docs/` |
| Shared agreements | all three | `contracts/` |

Rules: edit only your own folders; `main` always runs; merge small and often; only Vignesh edits `.tscn`; run `python tools/validate_content.py` before every content commit.
