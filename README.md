# The City Doesn't Tell You What's Wrong (working title)

**Intel Game Hackathon · Track 1, PS01 Rebuild India: Intelligent Cities**
Concept by Shravanth L S · Build team: **Hitesh, Vignesh, Anirudh**

A game for adults. You walk into a real Bengaluru neighbourhood (the map shows KR Market and CMR IT College), talk to the people who live and work there, **discover the real problem yourself**, then **design the fix**. A complete fix scores more. Enough points unlock a harder level.

**The loop:** choose a society → enter a level → talk to people and notice events → find the real problem → design a solution → score by requirements met → unlock a harder level.

The AI runs **on the player's own PC, offline, on the Intel CPU with OpenVINO** (none of us has an NPU). AI and Intel are worth **3 of the 10 judging points**.

---

## 1. Who owns what

| Person | Part | Folders (only edit your own) |
|---|---|---|
| **Anirudh** (heavy) | The brain: local AI service, scoring rules, model speed, installer | `ai/`, `build/` |
| **Vignesh** | The game: world, UI, planning board, progression | `game/` |
| **Hitesh** | The substance: levels, people, facts, scoring balance, playtests, pitch | `content/`, `docs/` |
| **Everyone** | The shared agreements (change only if all three agree) | `contracts/` |

Each person has their own ready-to-paste prompt for an AI coding assistant in `prompts/`:
`PROMPT_Anirudh.md`, `PROMPT_Vignesh.md`, `PROMPT_Hitesh.md`.

---

## 2. Folder structure

```
city-game/
├── README.md                  ← you are here
├── contracts/                 ← the shared agreements (all three must approve changes)
│   ├── API.md                 ← the AI service API (game ↔ AI)
│   └── level.schema.json      ← the shape of a level file
├── content/                   ← HITESH owns. The single source of truth for game content
│   ├── levels/krm_l1.json     ← example level (KR Market, from the brief)
│   └── facts/                 ← verified facts with sources
├── game/                      ← VIGNESH owns. The Godot project lives here
│   └── data/levels/           ← auto-copied from content/ (never edit by hand)
├── ai/                        ← ANIRUDH owns
│   └── mock_server.py         ← working fake AI service (use it until the real one is ready)
├── build/                     ← ANIRUDH owns. Installer scripts
├── tools/
│   ├── validate_content.py    ← checks level files (Hitesh runs it, Anirudh maintains it)
│   └── sync_content.py        ← copies content/levels into game/data/levels
├── docs/                      ← HITESH owns. Design doc, demo script, pitch, benchmarks
└── prompts/                   ← one prompt per person
```

---

## 3. How the pieces fit together

```
   Hitesh                       Vignesh                          Anirudh
 content/levels/*.json  ──┐   Godot game (game/)             AI service (ai/)
 (people, clues, rules)   │   map, level, dialogue,          citizens, scoring,
                          │   planning board, results        feedback, telemetry
                          │          │                              ▲
                          ├─ sync ──▶│  HTTP on 127.0.0.1:8765      │
                          │          └─────── contracts/API.md ─────┘
                          └───────────────────────────────────────▶ (also reads the same level files)
```

Three rules make the merge work:
1. **Contracts first.** Everyone builds to `contracts/`. Nobody changes it alone.
2. **Mock first.** Vignesh builds against `ai/mock_server.py` from Day 1. Anirudh's real service replaces it later with no code change in the game.
3. **Content is data.** Adding a puzzle level is a new JSON file, never a code change. The one exception is the KR Market boss fight (`krm_boss`), an action level with its own scene (see `docs/boss_level.md`).

---

## 4. Starting point: do this in the first hour

**One person (anyone) sets up the repository:**
1. Create a GitHub repository (private) and push this folder to it. Make `main` the default branch.
2. Add the other two as collaborators.
3. Everyone clones it.

**Everyone, to check the setup works (needs only Python 3):**
```
python tools/validate_content.py          # should print [ok] krm_l1.json (one warning is expected)
python ai/mock_server.py                  # leave this running in a terminal
curl http://127.0.0.1:8765/health         # in another terminal (on Windows PowerShell use: curl.exe ...)
```

**Together, 30 minutes (Day 0):**
1. Read `contracts/API.md` and `content/levels/krm_l1.json` out loud. Anyone who wants a field changed says so *now*.
2. Agree the **Godot version** (write it here: `__________`) and the **art style** (low-poly, flat colours, small levels).
3. Agree **branch names**: `anirudh/...`, `vignesh/...`, `hitesh/...`, and that `main` always runs.
4. Ask the organisers (one message): *Is the NPU mandatory for judging? What is the deadline? Which laptop do we present on? Is internet available at the Intel office?*

**Then each person opens their prompt in `prompts/` and starts.**

---

## 5. Working rules

- **Only edit your own folders.** Need something from another folder? Ask them, or open a pull request they approve.
- **`main` always runs.** Merge small and often, at least once a day. Pull before you push.
- **Godot scene files (`.tscn`) merge badly.** Only Vignesh edits scenes.
- **Never commit** models, installers or Godot's `.godot/` folder (the `.gitignore` handles this).
- **Run `python tools/validate_content.py` before every content commit.**
- **Don't claim anything in the pitch that you did not measure.** No NPU readings, no speed numbers from anywhere except our own machines.

---

## 6. Milestones (days are a sketch; adjust once the deadline is known)

| Day | Checkpoint | Pass condition |
|---|---|---|
| 0 | Contracts agreed, repo set up | Everyone ran the three commands above |
| 2 | Game ↔ mock server | Walk, talk, place cards, get a score |
| 4 | First real slice | KR Market end to end with the real AI service on CPU |
| 6 | Three levels | All load from data without code changes |
| 8 | Feature freeze, installer | Installs and runs on a clean PC with no internet |
| 9 | Benchmark run | Final numbers measured on the demo laptop (plugged in and on battery) |
| 10 | Demo rehearsal | The 5-minute script runs twice with no failures. Backup video recorded |

**Cut order if time runs out:** cross-society effects → city-mood meter → scenario variation → third level → free-text rationale box.
**Never cut:** the find-the-problem step, the planning board, fair scoring, the offline installer, scripted fallbacks.

---

## 7. Open design questions from the brief (defaults we chose; change on Day 0 if you disagree)

| Question | Default |
|---|---|
| How does the player design a solution? | A planning board: place intervention cards (including wrong ones) on map zones within a budget, plus an optional one-line reason |
| Where does AI come in? | Citizens who each know only part of the truth; friendly feedback on the plan; level variation each playthrough |
| What raises the stakes? | A monsoon clock. Stretch: a city-mood meter |
| Do societies affect each other? | Stretch only |
| What can we measure for the demo? | AI reply time, tokens per second, which device ran the AI, frame rate, "works with no internet", and a before/after of an unoptimised vs OpenVINO-optimised model on the same Intel CPU |

**Scoring rule from the brief:** 1 requirement met = x points, 2 = x + y, 3 = x + y + z. Points always come from plain code, never from the language model. Starting values (tune them in playtests): x = 100, y = 150, z = 250, unlock the next level at 100 (one requirement met; `unlock_next_at` in each level file, lowered from the original 400).
