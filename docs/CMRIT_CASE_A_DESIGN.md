# Case A design: "The screen that gets hot" (`cmr_l3`)

**Status:** built (see section 11). This was the design; section 11 says what is done and what is not. This replaces section 3 of `docs/CMRIT_CASES.md` (the story and the cast stay; the way the player works through it, and how Intel is shown, change).
**Goal of the level:** the player diagnoses a failing classroom PC from evidence, repairs it with their own hands, and sees *why* a modern Intel Core Ultra machine is the right replacement, without the game ever claiming more than Intel's own pages (or our own measurements) support.

---

## 1. Decisions (locked unless you say otherwise)

| # | Question | Decision |
|---|---|---|
| 1 | Where does the player start? | On the street. The event waits for the player (see 5.3). |
| 2 | Either/or clue rule | Add `any_of` support to the level contract (schema, validator, hints, notebook). Old levels are unchanged. |
| 3 | What unlocks the next level? | 400 points (all three needs), as the design doc says. The results screen tells the player why a lower score does not unlock it. |
| 4 | Purchase office | A desk in the classroom block's corridor. |
| 5 | Hands-on repair | Yes: a 3-step repair at the PC (clean, repaste, swap). Skipped steps for needs that were not met. |
| 6 | Intel name in cards | Yes. The board and the Purchase desk say "Intel Core Ultra" and show the real spec sheet. |
| 7 | Live Intel panel | Yes, but only real numbers measured on the laptop that is running the game, labelled "measured on this laptop". Hidden when no telemetry is available. |
| 8 | NPU | Shown on the spec sheet (it is on the chip) and explained as "not the fix here". **No NPU reading is shown** unless someone measures on a Core Ultra machine first (open item O1). |
| 9 | The video cause | "A video format or setting the old graphics cannot decode in hardware." No format is named until Intel's own page confirms it (open item O2). |

## 2. The story, with the one correction

Prof. Anita's lecture video freezes after about fifteen minutes, every afternoon. Slides are fine.

**Correction to the earlier story.** It said the old PC has "no dedicated video hardware". Most seven-year-old PCs can decode common video formats in hardware, so that claim would be wrong and would weaken the Intel message. The machine is now a **fictional "Office PC, 7 years old"** (we never name a real old chip). Three things are true of it:
1. Dust and dried thermal paste mean it overheats and slows itself down (throttling).
2. Hardware video decoding is switched off in its settings, so the processor does all the work.
3. Even with 1 and 2 fixed, the newest video files used in lectures are in a form its graphics cannot decode in hardware, so the processor still runs flat out and the problem returns.

So there are three layers, and each is fixed by a different card: **maintenance, a setting, then a hardware limit.**

## 3. Cast (4 people)

| id | Name | Knows (`knowledge_shards`, each can reveal a clue) | Will not say yet |
|---|---|---|---|
| `prof_anita` | Prof. Anita | Only video freezes, never slides; worse after lunch. | Why |
| `raghu_tech` | Raghu, lab technician | The fan is loud, vents full of dust, he cleaned them last term; the PC is seven years old. | What the log shows before the player finds the log |
| `divya_student` | Divya, student | The side of the PC was hot to touch; the same video plays fine on her phone. | The technical cause |
| `prakash_purchase` | Mr. Prakash, purchase officer | Budget is limited; the PC is out of warranty and out of this year's replacement plan. | Prices of other machines |

Each also needs: persona, 3 or more scripted lines, greetings, barks, and 1 or 2 `clue_reactions` (a citizen's answer when the player shows them a clue they hold). No citizen says "points", "budget", "card", "score" or "unlock".

## 4. Clues

| id | From | Seen or told |
|---|---|---|
| `clue_video_only` | Prof. Anita | told |
| `clue_dusty_loud_fan` | Raghu | told |
| `clue_phone_fine` | Divya | told |
| `clue_log_throttle` | Performance-log station on the teacher's desk | read |
| `clue_clean_then_back` | The clean-and-retry event | **seen** |
| `clue_old_out_of_plan` | Mr. Prakash | told |
| `clue_spec_sheets` | Quotes station at the Purchase desk (optional, not required) | read |

**Required to name the cause:** `clue_log_throttle`, `clue_clean_then_back`, and **either** `clue_video_only` **or** `clue_phone_fine`.

## 5. The things the player does

### 5.1 Performance log (a real chart, not text)
A desk station opens a small chart panel with three lines over 25 minutes: processor temperature, clock speed, frame rate. Scripted game data, labelled "game data", shown in three states:
- **As found:** temperature climbs to its limit, the clock falls, frames drop.
- **After cleaning (replayed by the event):** the climb is slower, then the same collapse.
- **After the plan:** all three stay flat.
The chart is the main piece of evidence. It needs a small new UI panel (also reused by Level C).

### 5.2 The quotes at the Purchase desk
Mr. Prakash has three quotes, shown as spec sheets. The player reads them (a station), and the **cards on the planning board carry the choice**:
- **Intel Core Ultra PC** (real spec sheet: core layout, Arc graphics, NPU, cache, power; every figure from Intel's page).
- **Gaming tower with a big graphics card** (fictional sheet: high power draw, big heat output, high cost).
- **Cheapest office PC** (fictional sheet: same kind of limits as the old one).
Because the choice lives in the cards, scoring stays plain card-and-zone code and nothing in the contract changes.

### 5.3 The event (needs the player present)
Timer 180 s starts the "armed" state. The event runs when the player is in the classroom:
1. Raghu walks to the PC, opens the case, blows out the dust (dust particles).
2. He plays the video. It runs smoothly (a time-lapse caption, "7 minutes later").
3. The stutter returns, the fan sound rises, the chart shows throttling again. `clue_clean_then_back` is added.
If the player is elsewhere, the event waits, the hint system nudges them to the classroom, and the PC station offers "Ask Raghu to try the video again" so a missed event is never a dead end. Only this level uses the presence rule (an optional flag).

### 5.4 Diagnosis and chain
- **Question:** "What is really wrong?" Correct answer: an old PC overheats and has to do all the video work itself; dust makes it worse. Wrong: the projector or its bulb; the Wi-Fi; corrupted video files.
- **Chain builder:** root cause, bottleneck ("the processor is flat out and cannot shed heat"), symptom ("video freezes after about fifteen minutes"). Each correct option cites a required clue.

### 5.5 The planning board
Zones: **Teacher's PC**, **Classroom**, **Purchase office**. Budget **6**.

| Card | Cost | Role |
|---|---|---|
| Clean the vents and renew the thermal paste | 1 | Right (r1, Teacher's PC) |
| Update the drivers and turn on hardware video decoding | 1 | Right (r2, Teacher's PC) |
| Replace this PC with an Intel Core Ultra PC | 4 | Right (r3, Purchase office) |
| Buy a brighter projector | 3 | Decoy |
| Add an air-conditioner to the room | 3 | Decoy (cools the room, not the chip) |
| Buy a gaming tower with a big graphics card | 6 | Decoy (over budget, hot, wrong tool) |
| Buy the cheapest office PC | 2 | Decoy (fits the budget but keeps the same limits) |

Perfect plan 1 + 1 + 4 = 6. Scoring 100 / 150 / 250, unlock at 400. Each decoy needs `decoy_behavior` and a citizen counter-argument; the ripple data needs a one-way link (Purchase office to Teacher's PC to Classroom).

### 5.6 The repair (hands-on)
After "Check my plan", the camera goes to the PC and the player does up to three timed actions, only for the needs that were met:
1. **Clean:** hold E over the vents, dust clears.
2. **Repaste:** hold E over the processor, old dry paste replaced.
3. **Swap:** hold E on the new machine, the old one is carried away.
Each step shows a labelled teardown view of the real parts. For the new machine the labels are Intel's real part names and what each does here (see 6). Then the usual solution cutscene shows the video playing cleanly and the chart flat. Scoring is not affected by the repair; it is the reveal.

## 6. How Intel is represented

**A "what this does here" card per part.** Every part of the new machine is named from Intel's own page and tied to the evidence the player found:

| Part (source: Intel's spec page for the Core Ultra 7 155H) | In this classroom |
|---|---|
| Performance, efficiency and low-power cores (6 + 8 + 2) | Background work can leave the fast cores free (source to confirm for this chip, see O3) |
| Intel Arc graphics (8 Xe-cores) | Built-in graphics: no separate card, less heat than a gaming tower |
| Dedicated media hardware for video decode | The reason video no longer loads the processor (source needed, O2) |
| Intel AI Boost NPU (11 TOPS Int8) | On the chip, **not the fix here** (teaches that not every part is the answer) |
| Thermal limits and throttling | Why the old PC slowed itself down (Intel's support article on junction temperature) |

**The player's own laptop as proof.** A small panel (when telemetry is available) shows what is measured right now on the machine running the game: which device runs the characters' AI, reply speed, frame rate. This is the real "Intel in the game" and stays honest because it is measured.

**Guardrails (every one is checkable):**
- No "N times faster" and no benchmark numbers from the web.
- Specs come from Intel's pages; game numbers (PC age, temperatures, frame rates in the chart) are labelled as game numbers.
- Decoys are about wrong *kinds* of fix, not about other companies. No competitor is named.
- Nothing about AV1 or any named format until confirmed.

## 7. Situations: what happens when the player does something else

| Situation | The game does |
|---|---|
| Skips Raghu or the log | Hints name the missing kind of evidence; the diagnosis stays locked until the required clues are held. |
| Misses the event | It waits in the room; the PC station can replay it. |
| Picks the gaming tower | Counter-argument from Mr. Prakash; cost is over budget; the spec sheet shows why. |
| Picks the cheap office PC | It fits the budget but the plan misses the replacement need; the replay shows the same stutter. |
| Buys the projector or the air-conditioner | Less budget for the real fixes; the replay shows no change. |
| AI is off | Scripted lines carry every clue. |
| Low quality setting | Fewer people in the room; dust and chart still shown. |
| Gets 250 points | The result explains the next level needs all three needs, and shows which one is open. |

## 8. Work to do (files and size: S small, M medium, L large)

| Piece | Where | Size |
|---|---|---|
| Sources and `content/facts/cmr_l3_facts.md` | docs | M |
| Level data `content/levels/cmr_l3.json` | content | L |
| `any_of` clues | `contracts/level.schema.json`, `tools/validate_content.py`, `game/scripts/level_scene.gd`, `game/scripts/logic/hints.gd`, notebook UI | M |
| "Player present" event flag and the new event effect | `weather.gd`, `level_scene.gd` (also the clock wording) | M |
| Performance-log chart panel | new UI under `game/scripts/ui/` | M |
| Spec-sheet panel at the Purchase desk | new UI | M |
| Teardown models: open PC, dusty heatsink, fan, new machine | `tools/blender/` and a `.glb` | M |
| Repair interaction (3 hold-E steps) | `level_scene.gd`, `world_fx.gd` | M |
| Room set-up: teacher's PC, projector, video screen, Purchase desk, NPC spots, camera spots | `layouts.gd`, `cmr_interiors.gd` | M |
| Telemetry panel | new UI, reads the AI service's `/telemetry` | S |
| After-scene props and world effects, results text, unlock chain, prop group names | `world_fx.gd`, `results_screen.gd`, `game_state.gd`, `contracts/world_props.json` | M |
| Tests: validator, ai rules, ripple, walk, hint, flow, a before/after check on the market levels | tests | M |
| Offline voice clips | `tools/make_voices.py` | S (last) |

**Phases:** 0 sources and facts, 1 level data and validator, 2 engine changes (own commit each, tested against the market levels first), 3 room and props, 4 chart, spec sheet and telemetry panels, 5 repair interaction and cutscene, 6 tests and polish, 7 voices.

## 9. Open items (nothing ships until closed)
- **O1.** Is there a Core Ultra 7 155H laptop to measure on? If yes, an NPU reading can be added to the telemetry panel. If not, the NPU stays on the spec sheet only.
- **O2.** Intel's own statement of video decode support (and which formats) for this chip's graphics and media hardware. Until found, no format is named and the decode claim is worded generally.
- **O3.** Confirm Intel's hybrid-design article applies to the Core Ultra 7 155H (it was written for 12th-gen chips) and confirm the 22-thread figure on Intel's page.
- **O4.** A current Intel source for "dedicated video hardware is more power-efficient than decoding on the CPU". Old test data exists, but it is from 2011 and we do not quote percentages.
- **O5.** Confirm the NPU line for the telemetry panel with the OpenVINO team notes (the device must be requested explicitly in current docs).

## 10. Why this is not an advert
The new machine is right only because the evidence says so (the log, the retry, the spec sheets). The same level shows the NPU as present but not the fix, rejects the "bigger and hotter" gaming tower, and teaches that two free fixes come first. Every Intel statement links to Intel's own page, and every number we show is either from that page or measured on the player's own laptop.

---

## 11. What is built, and what is not (2026-12-15)

**Built and checked** (`walk_check`, `hint_test`, `campus_check` 0 problems; `flow_test` fails only the three results-screen checks that `main` also fails in this environment; `ripple_test` and the AI rules tests pass; the market and SP levels still match `main`):
- `content/levels/cmr_l3.json` (4 people, 7 clues, retry event, diagnosis with cause chain, 7 cards, 3 requirements, ripple, counter-arguments, world effects, repair steps) and `content/facts/cmr_l3_facts.md`.
- Engine: `diagnosis.required_any_of`; room-bound events with `clue_delay`; the `vents_cleaned_retry` effect; the unlock chain entry; the results-screen text.
- World: the teacher's PC with dusty vents, the video screen (jerky and smooth states, labelled game data), the Purchase desk in the corridor, NPC and station spots, cutscene camera spots.
- UI: the performance chart, the spec-sheet panel with a measured-on-this-laptop footer, the hands-on repair bench (hold E).

**Added after the first build (2026-12-15, "a class full of students"):**
- **A full class, drawn with the same characters as Raghu and Anita.** Ten students sit at their desks in the middle classroom (six on Low, ten on Medium, eleven on High, plus up to two chatting at the back), with notebooks and bottles on the desks. They use the same rigged models as the named citizens (four of them, recoloured per student: skin, hair, shirt and trousers). A first attempt with the game's simple modelled people was rejected; these replace it. A rigged model is about 6,000 triangles with a 62-bone skeleton and background rigged people are capped per level (4, 8 or 12), which is why the room was empty. So each student is posed once at a desk (`scripts/world/seated_student.gd`), skinned on the CPU into a static mesh, and the class is merged into two meshes: no skeleton, no per-frame cost. Measured on the builder: about 37k, 66k and 79k student triangles on Low, Medium and High, built in about a quarter of a second.
- **A class that reacts.** Four students exist in two baked poses, writing and hand up. While the video stutters their hands are up; when it plays well, or after the new machine, the room shows them writing (`Weather.video_mode`). They do not animate between the two poses.
- **Raghu works at the PC.** During the retry he walks to the PC, works at it while the dust leaves the vents, and walks back.
- **Sound.** A class murmur in the room and the PC's fan (a new generated sound, quiet when the PC is cool, a roar when it is hot).
- **Replay.** Once the retry has played, the log chart has a "Watch Raghu's retry again" button.

**Not built, or open:**
- **Facts gate (O1, O3, O4).** The Intel product page and the Intel temperature article blocked automated reading. The spec sheet figures (core counts, cache, power, Arc graphics, NPU) and the throttling sentence on the real-world card are **unconfirmed until a person opens those pages** (`content/facts/cmr_l3_facts.md`, F3 and F4). Video decode (F1) and Thread Director (F2) were read from Intel's datasheet.
- **No NPU reading.** The panel shows the AI device and speed the AI service reports, and says nothing about the NPU.
- **Unlock threshold.** `cmr_l3` unlocks at 400 (decision 3). The repo has a team rule test (100 points opens the next level) that now exempts `cmr_l3`; settle this before Case B is built.
- Offline voice clips are not made (the tool needs a downloaded text-to-speech model; the game falls back to text with speech blips). The teardown is the labelled callouts over the real room, not a separate modelled teardown. Seated students are static poses (they do not blink, breathe or fidget).
- Prop models are primitives, not Blender models.
- Cases B and C are not started.
