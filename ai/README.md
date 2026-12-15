# AI service (Anirudh)

The real service behind `contracts/API.md`. It replaces `ai/mock_server.py` with **no
change in the game**: same port, same requests, same responses (tests check this).
It runs a small language model on the **Intel CPU with OpenVINO GenAI**, fully offline,
and falls back to scripted lines or template text whenever the model is missing,
slow, or says something it shouldn't.

## Quick start (Windows PowerShell, from the repo folder)

```powershell
py -3.12 -m venv ai\.venv
ai\.venv\Scripts\Activate.ps1          # if blocked: Set-ExecutionPolicy -Scope CurrentUser RemoteSigned
pip install -r ai\requirements-dev.txt -r ai\requirements-bench.txt

python -m pytest ai\tests              # no model needed; the OpenVINO tests skip themselves

python ai\get_model.py ov OpenVINO/Qwen2.5-1.5B-Instruct-int4-ov
python ai\server.py --selftest         # loads levels + model once, asks Lakshmi one question
python ai\server.py                    # http://127.0.0.1:8765
```

In a second window:

```powershell
Invoke-RestMethod http://127.0.0.1:8765/health      # "scripted" while warming up, then "llm"
Invoke-RestMethod -Method Post -Uri http://127.0.0.1:8765/npc/chat -ContentType "application/json" `
  -Body '{"level_id":"krm_l1","npc_id":"flower_seller","player_text":"Why do you look worried?","history":[],"clues_found":[]}'
Invoke-RestMethod http://127.0.0.1:8765/telemetry
```

`python ai\server.py --no-llm` runs scripted-only (no model needed).

## Hitesh's open points, from the AI/scoring side

**1. Unlock rule: best single attempt, never a sum.** `rules.unlocks_next()` compares the
best single attempt with the level's `unlock_next_at`; the service never adds attempts up.
The game does the same (`game/autoload/game_state.gd`).

**2. 100 points unlocks the next level (Anirudh's call, Dec 14; Hitesh and Vignesh to confirm).** Every playable level now
has `unlock_next_at: 100`, so meeting one of the three needs is enough to move on: KR Market
L1 opens KR Market L2 and CMR IT College, and L2 opens L3. The full 500+ score is still there
to chase. This replaces Hitesh's earlier "3 of 3 to unlock" balance, so his
`docs/scoring_balance.md` needs updating. To help players reach the full score without giving
it away, the service:
- says in a requirement's `why` when the right card was placed **in the wrong zone**
  ("Part of your plan points at this, but not in the place that needs it"), matching
  tutorial line T8;
- mentions decoy cards the player used ("didn't help with the cause"), Hitesh's tuning
  knob 4;
- hints at what's still open in the feedback, without naming the card or zone.

To measure how players do, see *Playtests* below.

**3. Level 2's weak source:** Hitesh's content (`content/facts/`); not touched here.

**4. Speed numbers:** nothing filled in. `ai\bench_compare.py` writes
`docs/benchmarks.md` on the demo laptop, including a table that says which number goes
into each `[NUMBER]` blank in the demo script and pitch. The game's fps must come from
Vignesh's overlay; the script says so instead of guessing.

**5. Playtests:** start the service with a log, one tag per tester:

```powershell
python ai\server.py --playtest-log ai\logs\playtest.jsonl --playtest-tag tester1
python ai\playtest_report.py ai\logs\playtest.jsonl
```

The report gives tries-to-unlock, first-try score and decoy use next to the targets in
`docs/scoring_balance.md`, plus every citizen reply the checks rejected (leaks to fix in
the level files). The log stays on the laptop and is off by default.

## Quick start for the real AI (about 1.5B model)

```powershell
pip install -r ai\requirements.txt
python ai\get_model.py ov OpenVINO/Qwen2.5-1.5B-Instruct-int4-ov   # one time, needs internet
python ai\server.py --selftest                                     # loads the model, asks Lakshmi a question
```

Then just start the game. It now starts the AI service itself (`game/autoload/ai_client.gd`),
so no second window is needed. If your Python packages live in a virtual environment, set
`CITY_AI_PYTHON` to that environment's `python.exe` first. Set `CITY_AI_AUTOSTART=0` to turn the
auto start off. Press F3 in the game: it should say CPU, not SCRIPTED. SCRIPTED (or "Speaking from
notes" in the dialogue) means no model was found in `ai\models\`, or the service did not start;
the log is in `ai\logs\`.

## Steps 1-9: status

| Step | What | Status |
|---|---|---|
| 1 | `requirements*.txt`, `get_model.py`, `bench_llm.py` | Done. Run here only on a tiny test model. **You run it on your laptop** with 2-3 real sizes, e.g. `OpenVINO/Qwen2-0.5B-Instruct-int4-ov`, `OpenVINO/Qwen2.5-1.5B-Instruct-int4-ov`, `OpenVINO/Phi-3.5-mini-instruct-int4-ov`, then `python ai\bench_llm.py` |
| 2 | `server.py` (FastAPI) | Done. Same keys as the mock for every endpoint, with and without a model |
| 3 | `cityai/rules.py` + `tests/test_rules.py` | Done. 0/1/2/3 met, over budget, unknown card/zone, and the same scores as the mock for every plan of up to 3 cards on all 4 levels |
| 4 | Citizen dialogue (`cityai/npc.py`) | Done and unit-tested. `python ai\try_citizens.py` asks each krm_l1 citizen 10 questions (4 should reveal, 6 shouldn't) with the real model: **run it to judge quality** |
| 5 | Advisor feedback (`cityai/feedback.py`) | Done. Responds to the player's "why" line (tutorial T9) |
| 6 | Telemetry + `bench_compare.py` | Done. **Run it on the demo laptop**, plugged in and on battery |
| 7 | `/scenario/seed` + background warm-up | Done. Same seed, same result on any machine (SHA-256, not `random`) |
| 8 | `launcher.py` + `build/` installer | Launcher tested (the game exits -> service stops; launcher killed -> service stops; port clash; crash loop). The Job Object needs Windows to run; its struct layout is checked. **`build/build.ps1` has not been run on Windows yet**, see `build/README.md` |
| 9 | `tools/validate_content.py` | New checks, listed at the end of this file |

## How it behaves

- **Startup:** `/health` answers at once with `mode: "scripted"`, `device: "SCRIPTED"`.
  The model loads and warms up in the background; then `mode: "llm"`, `device: "CPU"`.
  The device is only reported after a generation on it has worked.
- **Citizens (`/npc/chat`):** the model sees one citizen's persona, their facts and
  their `will_not_say` list. It may share at most one new fact and tag it; code decides
  which clue was revealed (tag + word overlap, so a wrong tag can't hand out a clue).
  Replies are cut to 2 sentences and rejected if they touch a `will_not_say` topic,
  state the level's answer, step out of character, or aren't readable English. Then
  the citizen answers from the level file instead (`source: "scripted"`): a real
  question gets the next fact the player hasn't heard, so **the level stays finishable
  with the AI off**; small talk gets a scripted line.
- **Plans (`/solution/evaluate`):** points always come from `rules.py`. The model only
  writes the advisor's paragraph, which is rejected if it names a missing card or zone
  or contains any number (so it can't invent a score). Invalid plans never call the model.
- **Time limits:** chat replies stop at 6 s (the game gives up at 8 s); feedback at
  2.2 s (the game gives up at 3 s). Generation is stopped by the deadline, never left
  hanging. *If most feedback comes back `"template"` on the laptop, the 3 s client
  limit is too tight for the model; it's only "suggested" in the contract, so Vignesh
  could raise it and you'd raise `--feedback-timeout`.*
- **Sharing the CPU:** below-normal process priority, a thread limit (default 4), and
  one generation at a time. `bench_compare.py` finds the best thread / core setting.

## For Vignesh

- Switch from the mock by starting `ai\server.py` instead. No game code changes.
- Extras outside the contract (old clients ignore them):
  - `POST /admin/llm` with `{"enabled": false}` turns the model off at runtime, so
    the demo's AI-off switch also flips `/health` to `SCRIPTED` honestly; `{"enabled": true}` turns it back on.
  - `GET /debug/telemetry`: medians, time to first token, model state.
- Starting the service with the game (installed build), as a suggestion for your code:

```gdscript
var _ai_launcher_pid := -1

func start_ai_service() -> void:
	var app_dir := OS.get_executable_path().get_base_dir().get_base_dir()  # ...\CityGame
	var py := app_dir.path_join("python/pythonw.exe")
	var launcher := app_dir.path_join("ai/launcher.py")
	if OS.has_feature("editor") or not FileAccess.file_exists(py):
		return  # in the editor, run ai/server.py or ai/mock_server.py by hand
	_ai_launcher_pid = OS.create_process(py, [launcher, "--parent-pid", str(OS.get_process_id())])

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _ai_launcher_pid > 0:
		OS.kill(_ai_launcher_pid)  # optional: the launcher also notices the game has gone
```

  The launcher exits 0 if a service is already running and 4 if another program holds
  port 8765; either way the game just carries on (scripted lines if nothing answers).

## Things found while building this (worth knowing)

1. **OpenVINO reports usage to Google Analytics by default.** In testing, OpenVINO
   GenAI counted every pipeline run in `%USERPROFILE%\intel\stats` and connected to
   `www.google-analytics.com`, unless `OPENVINO_TELEMETRY_OPTOUT=1` was set. Every
   script here forces it on before importing OpenVINO, and `/telemetry` only reports
   `"offline": true` when it is set and no outside connection was seen. Optional, for
   OpenVINO tools you run by hand: `opt_in_out --opt_out` (installed with OpenVINO)
   switches it off for the whole PC; in testing the counter stopped afterwards. Running
   that command itself appeared to send one last message, so do it while online, or skip
   it: the service doesn't need it.
2. **`threads=1` crashed OpenVINO 2026.5's CPU plugin** (the whole process dies, no
   error message). The service never uses fewer than 2.
3. **A clean PC may lack the Microsoft C++ runtime** that OpenVINO needs; the
   installer bundles it (`build/README.md`).
4. Exporting models needs **optimum-intel 2.4+** with OpenVINO 2026.5 (older versions
   don't detect it).
5. Content warning for Hitesh (validator): in `krm_l2`, the flower seller's scripted
   line "Morning lorry comes at four, by six everything is unloaded." touches her own
   `will_not_say` topic "anything about parking or unloading". It may be deliberate;
   his call.

## Settings

Defaults < `ai\settings.json` < `CITY_AI_<NAME>` environment variables < flags.

| Flag | Default | Meaning |
|---|---|---|
| `--model DIR` | the model in `ai\models\` | OpenVINO model folder |
| `--device` | `CPU` | `CPU`, `GPU` or `NPU`: a setting, so other devices need no code change |
| `--threads N` | 4 | inference threads (0 = OpenVINO decides; 1 is raised to 2) |
| `--core-type` | `ANY_CORE` | `PCORE_ONLY` / `ECORE_ONLY` (13th-gen performance vs efficiency cores) |
| `--chat-timeout` / `--feedback-timeout` | 6 / 2.2 s | hard limits |
| `--no-llm` | | scripted lines and template feedback only |
| `--playtest-log FILE`, `--playtest-tag NAME` | off | local play log for `playtest_report.py` |
| `--parent-pid PID` | | exit when that process exits (the launcher sets it) |

## Files

| File | What |
|---|---|
| `server.py` | the service (`--selftest` checks an install) |
| `launcher.py` | started by the game; ties the service's life to the game's |
| `cityai/` | rules, llm, npc, feedback, scenario, telemetry, settings, launcher helpers |
| `bench_llm.py`, `bench_compare.py` | Step 1 model comparison, Step 6 Intel benchmark |
| `try_citizens.py` | Step 4 quality check, 10 questions per citizen |
| `playtest_report.py` | numbers from playtest logs |
| `get_model.py` | download or export models into `ai\models\` (gitignored) |
| `tests/` | `python -m pytest ai\tests`; set `CITY_AI_TEST_MODEL` to also test a real model |
| `mock_server.py` | the original mock, unchanged |

Validator checks added (`tools/validate_content.py`): duplicate zone, event and
requirement ids; two requirements with the same card+zone rule (one card would score
twice); a citizen's own fact or scripted line touching their own `will_not_say` list.


## Cross-examination (`presented_clue_id`)

`POST /npc/chat` accepts an optional `presented_clue_id`: a clue the player holds and is showing to the citizen.
The server only honours it when the id is already in `clues_found`. If the NPC has a `clue_reactions` entry for it,
the model words the reaction (it must pass `check_reply`, with the reaction's `says` as the allowed text, and keep the
fact), otherwise the written `says` is used. The `link_*` clue always comes from the level file, never from the model.
A clue with no reaction gets one of `NO_REACTION_LINES` and **no model call**. Offline, `local_rules.gd` does the same.
`rules.py` is untouched, so scores and unlocks stay fully deterministic. Tests: `ai/tests/test_cross_examination.py`.

## Counter-arguments on the planning board (`plan_reaction`)

`POST /npc/chat` also accepts `plan_reaction: {card, zone}` (see `contracts/API.md`). Whether anyone objects is decided by
`rules.counter_argument_kind` (a decoy, or a needed card in a zone that is not its own); the citizen and the written line
come from `solution.counter_arguments` in the level file. The model only rewords that one line, in ONE sentence; a reply
that names a card or place the plan still needs (`npc._forbidden_hit`), touches a `will_not_say` topic, or loses the
line's meaning is dropped for the written line. `reveals_clues` is always empty and `rules.evaluate` is never called, so
points stay deterministic. Offline (or `--no-llm`) `local_rules.gd` shows the written line word for word.
Tests: `ai/tests/test_counter_arguments.py` (including mock-server parity for every card and zone of every level).
