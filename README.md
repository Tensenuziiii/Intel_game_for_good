# The City Doesn't Tell You What's Wrong

**Intel Game Hackathon · Track 1, PS01 Rebuild India: Intelligent Cities**
Concept by Shravanth L S · Build team: **Hitesh, Vignesh, Anirudh**

An offline 3D game for adults. You walk into a real Bengaluru place, talk to the people who live and work there, **find the real problem yourself**, then **design the fix**. Nobody gives you a mission. A complete fix scores more, and enough points open the next level.

**The loop:** pick a map → enter a level → talk to people and watch what happens → collect clues → name the real problem → plan a fix on a budget → see a 24-hour preview → submit → score → watch the fix play out in the street → unlock the next level.

The AI runs **on the player's own PC, offline, on the Intel CPU with OpenVINO** (none of us has an NPU). AI and Intel are worth **3 of the 10 judging points**.

---

## 1. What is in the game now

Two maps on the start screen: **KR Market** and **CMR IT College**. 100 points (one need met) opens the next level.

| Level | Map | What the player finds out |
|---|---|---|
| `krm_l1` | KR Market | **After the rain.** Storm drains choked with market waste, so even a light drizzle floods the street (the drizzle starts at 30 s). |
| `krm_l2` | KR Market | **The jam that stayed.** No loading bay or unloading hours, and the market parking is shut, so vehicles eat the lane at rush hour. |
| `krm_l3` | KR Market | **Seventy tonnes a day.** Waste is mixed at the stall, so it can only be dumped, not composted. |
| `krm_boss` | KR Market | **The Gunda Showdown.** An action level (cutscene, 1v1 fight, police ending). Open from the start. See `docs/boss_level.md`. |
| `cmr_l1` | CMR IT College | **Period change at the campus hub.** One bell schedule sends everyone to the same stairs, Wi-Fi and cafeteria at once. |
| `cmr_l2` | CMR IT College | **The dry tap.** A borewell running dry, tankers topping it up, rain and waste water never put back. |
| `cmr_l3` | CMR IT College | **The screen that gets hot** (Case A). Diagnose a failing classroom PC, repair it with your own hands, and see why a modern Intel Core Ultra machine is the replacement. See `docs/CMRIT_CASE_A_DESIGN.md`. |
| `spr_l1` | SP Road | **Black water.** Hidden from the map, file kept. |

Unlock chain (in `game/autoload/game_state.gd`): `krm_l1` → `krm_l2` → `krm_l3`; `krm_l1` → `cmr_l1` → `cmr_l2` → `cmr_l3`.

All named citizens are fictional. The CMR levels are a composite of reported campus problems, **not** a report about the real college.

### What the player can do

- **Walk and talk.** Type any question to a citizen in your own words. Each person knows only part of the story.
- **Watch the street.** A clock counts down to events (rain, a van in the lane, the bell, a water tanker). Some clues are seen, not told.
- **Show a clue to a citizen** (cross-examination) to get their reaction.
- **Civic Observation Lens.** Wakes up with an event; tag what you see into the notebook.
- **Notebook, then "What is the real problem?"** Four choices; a wrong one sends you back to your clues.
- **Planning board.** Drag cards onto map zones within a budget. Some cards are decoys that only treat the symptom. A **24-hour preview** shows how the zones would behave, without ever showing which needs are met.
- **Solution cutscene.** After you submit, the camera visits the zones and the street changes with your plan. Skip with Space. "Try again" resets it.
- **Hint (H).** Says the next step, never the answer.

Controls: **WASD** walk · **Shift** run · **mouse** look · **E** talk · **N** or **Tab** notebook · **H** hint · **V** first or third person · **Esc** menu · **F3** demo overlay (AI device, reply time, tokens/s, offline, fps).

---

## 2. What makes it different (the technical points)

- **A local AI that plays the citizens.** A small INT4 language model runs on the Intel CPU through OpenVINO GenAI. It talks only to `127.0.0.1`, telemetry is forced off, and the service never uses fewer than 2 threads (1 thread crashes the CPU plugin).
- **The AI never decides the score.** Points, unlocks and which clue you found are plain code. The same scoring rule is in `ai/cityai/rules.py` and in `game/autoload/game_state.gd`.
- **Every AI reply is checked.** A reply that leaks the answer, says a "must not say" topic, breaks character or is not readable English is thrown away and replaced by a scripted line. Advisor feedback is also rejected if it contains numbers or names a missing card or zone.
- **It works with the AI off.** If the service is slow (6 s for a citizen, 2.2 s for the advisor) or not running, scripted lines and local scoring take over. Every level can be finished.
- **Levels are data.** A level is a JSON file checked against a schema. A new level is a new file plus a layout, not new game logic.
- **A 3D city built by code for weak Intel graphics.** Static scenery is merged into a few big meshes (about 2,400 → about 300 draw calls per frame, measured with software rendering, so not a speed test). No real-time shadows, SSAO or SSR.
- **A living street.** Rain, vans, tankers and the bell rush bring people and vehicles into the scene. People walk round vehicles, stalls and props, never through them (`game/scripts/world/walk_clear.gd`).
- **Bot-tested without a GPU.** A bot plays every level from start to finish, and other tests check reachability, hints, vehicles, characters, the campus and the boss rules (section 5).
- **Honest by design.** Every on-screen fact has a source in `content/facts/`. Missing numbers show "–", never a guess. We never claim an NPU, and the live Intel panel only shows numbers measured on the laptop running the game.

---

## 3. Run it

**Needs:** Windows 10/11 (or Linux), Python 3.12, Godot **4.8-stable**.

```powershell
git clone https://github.com/Tensenuziiii/Intel_game_for_good.git
cd Intel_game_for_good
python tools\sync_content.py          # copies content/levels into game/data/levels (run again after any level change)
```

**AI service** (optional; the game also works without it). Pick one, in its own window:

```powershell
# real AI, first time only
py -3.12 -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r ai\requirements-dev.txt -r ai\requirements-bench.txt
python ai\get_model.py ov OpenVINO/Qwen2.5-1.5B-Instruct-int4-ov
# real AI, every time
python ai\server.py
# no model, scripted lines only
python ai\server.py --no-llm
# canned answers, for testing only
python ai\mock_server.py
```

**The game:** open the `game` folder in Godot 4.8 and press **F5** (or `godot --path game`). On a fresh clone run `godot --headless --path game --import` twice first.

Options (graphics quality Low / Medium / High, volume, Citizens AI / Scripted, fullscreen) are on the title screen and the pause menu. If the frame rate is under about 30 fps on Intel graphics, choose Low.

---

## 4. Folder structure

```
├── README.md                  ← you are here
├── contracts/                 ← the shared agreements (all three must approve changes)
│   ├── API.md                 ← the AI service API (game ↔ AI)
│   └── level.schema.json      ← the shape of a level file
├── content/                   ← HITESH owns. The single source of truth for game content
│   ├── levels/*.json          ← one file per puzzle level
│   └── facts/*_facts.md       ← verified facts with sources
├── game/                      ← VIGNESH owns. The Godot project (see game/README.md)
│   ├── autoload/              ← settings, save, game state, AI client, sound, UI
│   ├── scenes/                ← level scene, map, title, boss level
│   ├── scripts/world/         ← streets, campus, props, people, weather and events, cutscenes
│   ├── scripts/ui/            ← dialogue, notebook, planning board, results, repair bench
│   ├── scripts/logic/         ← hints, local scoring, the 24-hour preview
│   ├── scripts/boss/          ← the boss fight
│   ├── assets/                ← characters (Quaternius, CC0), models, fonts, voice clips
│   ├── data/levels/           ← auto-copied from content/ (never edit by hand)
│   └── tests/                 ← headless tests (section 5)
├── ai/                        ← ANIRUDH owns. The AI service, benchmarks, mock server
├── build/                     ← ANIRUDH owns. Offline installer scripts
├── tools/                     ← validate_content.py, sync_content.py, make_voices.py, blender/ model scripts
├── docs/                      ← HITESH owns. PRD, level design, demo script, pitch, audio, asset licences, logs
└── prompts/                   ← one starting prompt per person
```

How the pieces fit:

```
   Hitesh                       Vignesh                          Anirudh
 content/levels/*.json  ──┐   Godot game (game/)             AI service (ai/)
 (people, clues, rules)   │   map, level, dialogue,          citizens, scoring,
                          │   planning board, results        feedback, telemetry
                          ├─ sync ──▶│  HTTP on 127.0.0.1:8765      ▲
                          │          └─────── contracts/API.md ─────┘
                          └───────────────────────────────────────▶ (also reads the same level files)
```

Three rules make the merge work:
1. **Contracts first.** Everyone builds to `contracts/`. Nobody changes it alone.
2. **The game works without the AI.** It runs against the mock server or with no service at all.
3. **Content is data.** A puzzle level is a JSON file. The exception is action levels such as `krm_boss`, which have their own scene.

---

## 5. Tests

All run headless, with no GPU (use `xvfb-run -a` on a machine without a display). `$G` is the Godot 4.8 executable.

```powershell
python tools\validate_content.py                 # level files against the schema
python -m pytest ai\tests                         # AI service and scoring
& $G --headless --path game --import
& $G --path game --rendering-method gl_compatibility -s res://tests/<test>.gd -- <level_id>
```

| Test | What it checks |
|---|---|
| `flow_test` (`perfect` or `partial`) | A bot plays a whole level: talks to everyone, waits for events, names the cause, places cards, checks score and unlock |
| `walk_check` | The player can reach every part of the street and every citizen |
| `hint_test` | Hint order, hints never give the answer away, the 3-second thinking pause |
| `mechanics_test` | Cross-examination, the Observation Lens, before/after street changes |
| `cutscene_test` | The solution cutscene, its skip and its reset |
| `ripple_test` | The 24-hour preview is deterministic and never shows which needs are met |
| `vehicle_test` | Nobody walks through a vehicle, a stall or a prop |
| `portrait_test` | The conversation screen shows the same 3D character as the street; the player is the Male Adventurer |
| `campus_check` | Doors, walks onto the field, people inside furniture, the camera in tight spots (CMR levels) |
| `boss_rules_test` | Boss fight fairness rules (no hits while down, recovery after every attack) |
| `title_test` | The title panel opens and PLAY leads to the map |

`flow_test` takes `-- <level_id> shots <perfect|partial>`. `boss_rules_test` and `title_test` take no level. The details of each test are in the comment at the top of its file.

---

## 6. Art, sound and licences

- **Characters:** Quaternius modern-outfit models (CC0), used unchanged. The player is the Male Adventurer.
- **Streets, campus, classrooms, vehicles, props:** built by code and by our own Blender scripts in `tools/blender/` (no third-party content).
- **Voices:** 254 clips made offline with Kokoro (open model, Apache 2.0) by `tools/make_voices.py`. Voice is an optional layer; rain, footsteps, speech blips and the auto stand radio are made by code (`docs/audio.md`).
- **Title screen:** MIT-licensed godot-liquid-ui widgets and the Bungee font (SIL OFL).
- Every asset is listed in `docs/ASSET_LICENSES.md`.

---

## 7. Scoring

Each level has three hidden needs. **1 met = x points, 2 = x + y, 3 = x + y + z.** Points always come from plain code, never from the language model. Only the best single attempt counts, never a sum. **100 points (one need met) unlocks the next level** (`unlock_next_at` in each level file). An over-budget plan, or one with an unknown card or zone, scores 0.

---

## 8. Status

**Done and merged:** the AI service, all levels above, the boss level, the CMRIT campus with interiors, the planning board with preview and solution cutscene, the new characters, voices and sound, and the tests in section 5.

**Not tested yet (needs the Intel demo laptop or a clean PC):**
- Frame rate on Intel integrated graphics (set Windows graphics to "Power saving", then F3).
- Reply time and tokens/s of the real model, and the OpenVINO vs unoptimised comparison (`python ai\bench_compare.py`, results go to `docs/benchmarks.md`).
- The Windows `.exe` export and the offline installer (`build\build.ps1`) on a clean PC, including the SmartScreen warning.
- Sound and voices on real speakers, and the tuning of the boss fight.

---

## 9. Working rules

- **Only edit your own folders.** Need something from another folder? Ask the owner, or open a pull request they approve.

| Person | Part | Folders |
|---|---|---|
| **Anirudh** | Local AI service, scoring rules, model speed, installer | `ai/`, `build/` |
| **Vignesh** | The game: world, UI, planning board, progression | `game/` |
| **Hitesh** | Levels, people, facts, scoring balance, playtests, pitch | `content/`, `docs/` |
| **Everyone** | The shared agreements | `contracts/` |

- **`main` always runs.** Merge small and often. Pull before you push.
- **Godot scene files (`.tscn`) merge badly.** Only Vignesh edits scenes. New world art is built in GDScript.
- **Commit the `.uid` files** Godot makes for new scripts. **Never commit** models, installers or the `.godot/` folder.
- **Run `python tools/validate_content.py` before every content commit,** and `python tools/sync_content.py` after every level change.
- **Do not claim anything in the pitch that you did not measure.** No NPU readings, and no speed numbers from anywhere except our own machines.
