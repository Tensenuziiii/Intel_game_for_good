# Field Days: build plan in iterations

**What this is:** the plan for rebuilding the play flow of the KR Market levels (then the CMRIT levels) as "Field Days". Design intent is in the earlier proposal; this file is how we build it, in small steps that each leave the game working.
**Status:** plan for approval. No code has been written for it.
**Assumption:** we build version **B (Core)** first (field days, trust, evidence board, stress test with stakeholder meters). The ward meeting, aftermath and carried patterns (version A extras) come after, as iterations 6 and 7. The time loop (version C) is not planned.

---

## 0. Progress

| Iteration | Status |
|---|---|
| 0 Foundations | **Done** (see the notes below) |
| 1 Field days and schedules | **Done** on krm_l1 (see the notes below) |
| 3 The evidence board | **Done** on krm_l1 (built before iteration 2, see the notes below) |
| 2 Trust and confrontation | **Done** on krm_l1 (see the notes below) |
| 4 The plan and the stress test | **Done** on krm_l1 (see the notes below) |
| 5 Scoring, results and progress | **Done** on krm_l1 (see the notes below) |
| 6 The ward meeting | **Done** on krm_l1 (see the notes below) |
| 7 Aftermath and carried patterns | **Done** on krm_l1, except equippable lenses (see the notes below) |
| 8 Port the other levels and polish | **Done** for the four levels in the menu (see the notes below); `cmr_l3` and the boss level keep their own flows |

**Validation pass (after iteration 8): failing cases found and fixed**
Checked against the design constraints with new tools: `tools/validate_field_days.py` (static rules), `game/tests/fd_level_test.gd` (a level from its own data), `game/tests/fd_bot_test.gd` (a bot that plays through real conversations under the time budget) and `game/tests/fd_monkey_test.gd` (random input), plus jsonschema validation of every level and the service tests.
- **Soft-lock: a clue that comes only from an event was lost for good** to a player who was away when it happened and missed the next slot (6 required clues on 5 levels). Fixed with a new optional shard field `after_event`: a citizen tells it second-hand once the event has happened (as "heard once", never "confirmed"). The classic flow and the AI service never say these (the service only says them when the game sends `fired_events`); the mock server follows the same rule. The static validator now errors on any event-only required clue without one.
- **Meeting replies broke the service's own rules** (9 "strong" replies had 3 sentences; one used the word "point", which the service reads as score talk). Rewritten; the validator now checks every written reply the way the service does, and the service test checks all five levels.
- **A card effect was outside the allowed range** (`ban_goods_vehicles` -15): now -12; the validator checks the range.
- **Tests were writing into a real save file**, so an earlier run's higher best score failed a later run. Tests now save to their own file (`SaveGame.save_path`).
- **The mock AI server lacked `/meeting/reply` and the Field Days fields**: added.
- Found by the bot and fixed in the test, not the game: it had never inspected the stations (the timetable board, the library terminal). With stations it finishes `cmr_l1` on day 2.
- Result on all five Field Days levels: static validator clean, schema clean, the data-driven playthrough passes, the bot finds every required clue by playing (the days it needs: krm_l1 day 3 morning, krm_l2 day 2 evening, krm_l3 day 2 morning, cmr_l1 day 2 evening, cmr_l2 day 2 evening, out of 3), 250 random inputs on krm_l1 and cmr_l1 raise no script error, classic `flow_test` passes on all seven levels, 190 service tests pass.

**Iteration 8 notes (the other levels):**
- Ported to Field Days: `krm_l2` (the jam that stayed), `krm_l3` (seventy tonnes a day), `cmr_l1` (the campus hub) and `cmr_l2` (the dry tap). Each has its own schedules, a wary citizen with a gated fact, a rumour, slot-timed events, a 3 or 4 link chain, three shocks, three stakeholder groups, a ward meeting, aftermath texts, an epilogue and four patterns, all written from that level's own story. How to do it: `docs/FIELD_DAYS_CONTENT_GUIDE.md`.
- The shock numbers were tuned with the stress test itself. On every Field Days level (krm_l1 to cmr_l2): the root-cause plan holds all three shocks and keeps every group content; a plan of decoys, and no plan, break all three; and one root-cause card alone holds at most one.
- Patterns now carry from level to level: two earned give one more check on the board (up to two). Patterns have different ids on each level.
- **Left in their own flows on purpose:** `cmr_l3` (the teammate's hands-on repair level: it has its own design and its own bench), the KR Market boss level, and `spr_l1` (not in the menu).
- New test `game/tests/fd_level_test.gd` plays any ported level from its own data (schedules, trust gate, event window, board, stress test, meeting, score, unlock, epilogue). All four pass; the classic `flow_test`, `mechanics_test` and `hint_test` still pass on every level; all 183 service tests pass.
- Not done: no one has played these levels, so schedules, positions, the wording of questions and replies, and the pace (2 units a slot) are untested by people. The cmr_l1 events sit on the street; a player inside a room when a bell rings still sees the aftermath on leaving. Fine tuning of numbers is for playtests.
- The level title "KR Market after the rain" is kept: the story really does start after the first rain.

**Iteration 7 notes (aftermath and carried patterns):**
- **Months later:** the results screen has a "Months later..." button (Field Days only). It opens an epilogue built in plain code from the level file and what the player did (`game/scripts/logic/aftermath.gd`): what became of each card placed, how each shock went (held or broke), which groups were not content, and a closing "a year later" paragraph (good, mixed or bad). Nothing is written by a model.
- **Patterns:** short lessons earned from what the player did, listed per level (`patterns`, with a condition in `earned_by`). krm_l1 has four: trace it back (chain linked), relief that fades is a symptom fix (saw a decoy plan fail in the stress test, then patched it out), prove it to the room (two strong answers in the meeting), everyone pays something (every group content). The results screen shows what was newly learned.
- **Carried forward:** learned patterns are saved (`GameState.patterns`, in `save.json`), shown in the notebook, and every two of them give one more check on the evidence board (at most two) on later Field Days levels. A learned "relief fades" pattern also changes the planning hint.
- **Not done: equippable lenses.** The Civic Lens still works as before (Q). A slot system would have meant new overlays and a loadout screen for little gain now, so it is cut from this iteration; the patterns carry the "what you learned" idea. Revisit in iteration 8 if wanted.
- Not done: the benefits of patterns only matter once krm_l2 and later levels are ported to Field Days (iteration 8).
- Tests: `logic_test.gd` (the epilogue for good, mixed and bad plans, the four patterns, the bonus checks, the hint), `fd_flow_test.gd` (three patterns learned in a run, the results panel, the epilogue open and close, the notebook, and the extra check on a new run). The test now clears learned patterns at its start so earlier runs cannot change it.

**Iteration 6 notes (the ward meeting):**
- After the player accepts the stress-tested plan, a **ward meeting** opens (`game/scripts/ui/ward_meeting.gd`): three people (the councillor, the vendors' association head, a commuter) each ask one question. The player points to up to two clues from their notebook and may type a few words.
- **Scoring is plain code** (`game/scripts/logic/meeting_rules.gd`): a confirmed clue that fits the question is a strong answer (full share); one heard only once is weak (60%); any rumour cited is hearsay (nothing, even beside good evidence); nothing relevant is no answer. The meeting is worth 100 (Defence), split evenly, and is added to the total; like Insight and Resilience it is only paid on a plan that meets at least one need.
- **The AI only words the reaction.** New endpoint `POST /meeting/reply` (documented in `contracts/API.md`, `ai/cityai/meeting.py`, 8 new tests; 183 service tests pass). The model is told the verdict, never a number; a reply with a number, a score, or an out-of-role line is replaced by the written reply in the level file (`ward_meeting.members[].replies`). With the model off, the written replies are used, so the meeting works offline.
- Level data: `ward_meeting` (intro, members with question, `expects` clue ids and written replies per verdict) in `contracts/level.schema.json`; krm_l1 has the three members.
- The results screen shows the Defence line with a one-word summary per member.
- Not done: the player's typed words do not change the score (only the evidence cited does) and the AI sees them only to colour the reaction; the cited chips look greyed after answering.
- Tests: `meeting_rules` checks in `logic_test.gd`; `fd_flow_test.gd` plays the meeting (a strong, a weak, a hearsay answer) and checks the total.

**Iteration 5 notes (scoring and results):**
- In Field Days the attempt's score is **Plan + Resilience + Insight** (`game/scripts/logic/field_score.gd`, plain arithmetic, tested):
  - **Plan**: the three hidden needs, exactly as before (100 / 250 / 500 on krm_l1).
  - **Resilience**: up to 100, in proportion to the shocks the accepted plan held (3 of 3 = 100, 2 of 3 = 67).
  - **Insight**: up to 100: the true chain linked (40) + how much of the chain is confirmed (30) + few checks on the board (20, minus 4 for each check after the first) + no hearsay drawn into the chain (10).
  - Resilience and Insight are only paid on a plan that meets at least one need, so a plan that fixes nothing scores nothing.
- The results screen shows the total and a "How the score adds up" card with the evidence lines. The saved best is the total of the best attempt.
- **Unlocking uses the Plan points of the attempt alone** (`GameState.record_score(id, total, plan_points)`), so bonuses can never open the next level. Classic levels are unchanged (the best attempt still counts).
- krm_l1 perfect run: plan 500 + resilience 100 + insight up to 100 = 700 at most. `unlock_next_at` is still 100 plan points; Hitesh may want to retune thresholds now that the total is higher.
- Not done: the saved progress keeps only the total, not the three parts; "days used" does not count in Insight yet.
- Tests: `logic_test.gd` (the score parts), `fd_flow_test.gd` (the full plan scores 500 + 100 + insight, the breakdown is on screen, the next level unlocks).

**Iteration 4 notes (the plan and the stress test):**
- In Field Days, "submit" on the planning board first opens the **stress test** (`game/scripts/ui/stress_panel.gd`, rules in `game/scripts/logic/stress_test.gd`). It runs the day with the plan (the existing `ripple.gd`), then three shocks: a heavy monsoon night, a festival-day rush, a waste-collection strike. A shock multiplies a place's stress at one hour; a place over the limit (70) breaks. The screen shows, per shock, where it held or broke, and how three groups feel (vendors, commuters, ward officials), each with a floor.
- The player can **patch** (back to the board with the cards still in place, test again as often as they like) or **accept**, which goes on to the real check, the camera sweep and the results exactly as before. The stress test never says which card would fix a break and never gives points.
- Checked on krm_l1: the root-cause plan holds all three shocks and keeps everyone content; a plan of decoys breaks under all three (the decoys backfire in the evening); one root-cause card is not enough for the hardest shocks; widening the road drops the officials below their floor.
- Level data: `solution.stress_limit`, `solution.shocks`, `solution.stakeholders` and per-card `effects` (all optional, in the schema).
- Not done (iteration 5): the stress result does not change the score yet, and the emergency-budget idea from the design was replaced by "patch and test again".
- Tests: `logic_test.gd` (7 stress checks, uses the synced krm_l1 data), `fd_flow_test.gd` (submit, stress test, patch, accept, results, score 500).

**Merge with `main` (done):** `main` had moved on by 47 commits (new people models, the KR Market boss level, the CMRIT Case A level `cmr_l3` with its repair bench, voices, campus kit and fixes). It is merged into this branch and every conflict resolved by keeping both sides (the schema's event fields, `hints.gd`, `level_scene.gd`). Field Days now uses `main`'s `missing_clues` (so "either/or" required clues work in its hints). Two test fixes were needed on our side: `mechanics_test.gd` forces the classic flow (it covers the classic timers and the lens), and `flow_test.gd` presses Space for the hands-on repair in `cmr_l3`, which used to stall it. Known on `main` and not ours: `boss_rules_test.gd` hangs, and `health_test.gd` does not compile when run as a script (it needs the autoloads).

**Iteration 0 notes (what was built and what we found):**
- Built: optional Field Days fields in `contracts/level.schema.json` (`flow`, `field_days`, npc `schedule` and `trust`, shard `min_trust`, `independent_of` and `unlocked_by`, event `day` and `slot`, `diagnosis.chain_links` and `max_checks`, `solution.shocks`, `solution.stakeholders`, card `effects`); logic scripts `flow_mode.gd`, `field_days.gd`, `evidence.gd`, `trust.gd` and a stress-test shell in `game/scripts/logic/`; a headless test `game/tests/logic_test.gd` (43 checks, all pass). No level file was changed, so every level still plays the classic flow.
- Debug switch: `FIELD_DAYS=1` in the environment forces the new flow on any level that has a `field_days` block.
- Fixed the old `flow_test` failure (it waited one second for the results screen, but the camera sweep takes several): it now waits for the screen. `flow_test` on krm_l1 is 45 passes, 0 failures.
- **Correction to the plan above:** the diagnosis step is not a plain multiple-choice list. `content/levels/*.json` already has a three-step cause chain (`chain_builder`: cause, bottleneck, symptom) and `diagnosis_panel.gd` plays it. Iteration 3 therefore *extends* that chain into the evidence board, it does not start from a bare list.
- **Gotcha for everyone:** `game/data/levels/` is a generated, git-ignored copy of `content/levels/`. If you do not run `python tools/sync_content.py`, the game plays stale data (without `chain_builder`). Always sync before running the game or the tests.
- Known, not ours: `walk_check` on krm_l1 reports one 1.2 m2 closed-off area at x -5.2..-2.4, z -9.6..-9.4. It is the same on `main`.

**Iteration 1 notes:**
- `krm_l1` now plays Field Days: 3 days, 3 slots a day, 2 time units a slot. The classic flow is unchanged for every other level.
- Time units are spent when a conversation ends (once per person per slot), when something new is inspected, or with "Pass the time" (T). Nothing is spent in the middle of a conversation.
- Lakshmi is away in the evenings; Ravi is away in the mornings and moves from the auto stand (noon) to the corner (evening); Suresh is at his stall all day. The drizzle happens on day 2 in the evening.
- A player who is far from the market when the drizzle comes does not see the clue at once, but can still walk up to the aftermath during the next slot. The hint says "something happened while you were away".
- The sun changes through the day (low and warm in the morning and evening, high at noon). The old monsoon clock is hidden in this flow.
- If the three days run out and the player has not collected the required clues, they are offered a fresh start.
- Hints in this flow say where or when to be, never who holds a clue.
- Tests: `fd_flow_test.gd` (a full Field Days run of krm_l1, 35 checks), more checks in `logic_test.gd`. `flow_test.gd` and `hint_test.gd` now force the classic flow on purpose (`FlowMode.force_classic`) so they keep covering it.
- The level title "KR Market after the rain" is kept (the story starts after the first rain).
- Not done yet (as planned): trust and "show a clue" openings (iteration 2), clue states and the evidence board (iteration 3).

**Iteration 3 notes (done before iteration 2, at the team's request):**
- In Field Days, "What's really wrong?" now opens the **evidence board** (`game/scripts/ui/evidence_board.gd`) instead of the three-step list. The player clicks a clue and then the clue it leads to to draw an arrow, and "Check my links" says only how many of the first three links are right. Completing the true chain opens the planning board, as before.
- Every clue now remembers where it came from (`evidence.gd` is wired into the scene): *Confirmed* (seen by the player, or told by two people), *Heard once*, or *Rumour*. The notebook and the board show it.
- Only the clue-source part of iteration 2 was needed and is done. **Trust and "show a clue to open a topic" are still to do in iteration 2.**
- Checks: 6 to start. A clue found after the first check gives one more; each new day gives two; if the days run out with none left the player gets three, so nobody is stuck.
- A rumour (`"rumour": true` on a shard) can sit on the board but can never be part of the true chain. krm_l1 has one: Ravi's "everyone says there are too few traffic police".
- The chain is 3 links on 4 clues in krm_l1 (`diagnosis.chain_links`). A link that uses a rumour or a clue you do not hold is never right.
- Design choice to confirm: completing the chain needs the clues to be *known* (heard or confirmed), not necessarily *confirmed*, because krm_l1 has few second sources. Confirmed clues will count for the Insight score in iteration 5.
- Tests: `fd_flow_test.gd` now also plays the board (rumour, second source, wrong guess, partial, complete, checks granted); `logic_test.gd` covers grants. `flow_test` is unchanged and passes on all six levels (classic flow).
- Not done: the correct cause is no longer separately "chosen" in Field Days; the chain's first clue is the root.

**Iteration 2 notes (trust and confrontation):**
- Each citizen has trust (0 to 100). The tone of what the player types changes it by plain keyword rules (`Trust.classify`): polite +4, pushy -8, accusing -15, neutral 0; showing a clue the citizen has a reaction to +10; coming back on a later day +3. The same rules run online and offline.
- A fact with `min_trust` is held back until trust is high enough, **or** the player has shown the clue named in `unlocked_by`. In krm_l1 Suresh starts at 25 and holds back what he does with the leftovers (needs 45, or showing him the flooded road). Asking plainly gets nothing; being rude drops trust; patience (polite questions and coming back another day) or evidence both work.
- The citizen says a short line about how it went (frowns, seems at ease, trusts you); the hint says "someone is holding something back" without naming anyone or the fact.
- **AI service:** `POST /npc/chat` accepts two optional fields, `withheld_shards` (ids the citizen must not share; the model never sees them and the scripted fallback cannot say them) and `trust` (guarded below 35, warm from 65, tone only). Documented in `contracts/API.md`; 4 new tests in `ai/tests/test_trust_gating.py`; all 165 service tests pass. Anirudh should read this change, since `ai/` is his.
- Not done: favours (a small task that raises trust) and saving trust between visits.
- Tests: `fd_flow_test.gd` plays the wrong way (asking plainly, accusing), the evidence way (showing the flooded road) and the patient way; `logic_test.gd` covers the tone rules and the hint.

## 1. What exists today that we reuse

| Piece | Where | Reuse |
|---|---|---|
| Level modes (explore, talk, notebook, diagnose, plan, results) | `game/scripts/level_scene.gd` (`enum Mode`) | Extended with new modes, old ones kept |
| Clues, saved progress | `game/autoload/game_state.gd` | Clue records gain a "source" list and a state |
| Citizens, their facts, `will_not_say`, and `clue_reactions` (what they say when shown a clue; some reveal `link_*` clues) | `content/levels/*.json`, `dialogue_panel.gd` | Becomes the confrontation mechanic and the first version of chain links |
| Timed events | `level_scene.gd` `_check_events` | Events get a day and a slot |
| Stress preview by hour and zone, with links between zones | `game/scripts/logic/ripple.gd` | Core of the stress test |
| Civic Lens | `game/scripts/world/civic_lens.gd` | Becomes one of the "lenses" the player can equip |
| Camera sweep and the "after" scene | `game/scripts/world/world_fx.gd` | Plays back the stress test visually |
| Scoring rules in code | `game/scripts/logic/local_rules.gd` and `ai/cityai/rules.py` | See decision D4 |
| Fade and place the player | `level_scene.gd` `use_door` | Reused for changing slots and days |
| Hints | `game/scripts/logic/hints.gd` | Rewritten: tells where and when to be, never who to talk to |

## 2. Principles for the build

1. **Always shippable.** Every iteration ends with a game that runs, passes the tests, and can be demoed.
2. **Old flow stays.** A level opts in with `"flow": "field_days"` in its JSON. Levels without it play exactly as today. We port one level at a time.
3. **Logic apart from screens.** Rules live in plain `RefCounted` scripts under `game/scripts/logic/` (like `ripple.gd`), so they can be tested without a screen. Panels only draw and send input.
4. **Plain code scores. The AI never does.** AI writes dialogue and feedback only, and every AI feature has a scripted fallback.
5. **Deterministic.** Same choices give the same result (important for tests and for the demo).
6. **Data, not code, for content.** New ideas (schedules, chains, shocks, effects) are new optional fields in the level JSON, validated by `contracts/level.schema.json`.

## 3. Decisions we need to make (my recommendation first)

| # | Decision | Recommendation | Why |
|---|---|---|---|
| D1 | How does time pass? | **By actions, not a timer.** Each conversation, inspection or observation uses 1 time unit; a day has 3 slots (morning, noon, evening) of 2 units each; 3 days. | Deterministic, testable, and never rushes a player who is reading. |
| D2 | What is a "clue" now? | A clue keeps its id but gains `sources` (who or what said or showed it) and a state: *heard* (one source), *confirmed* (two independent sources, or seen with your own eyes), *rumour* (a source that was wrong). | Needed for the evidence board. |
| D3 | How are chains checked? | The level lists the true chain as links (`from` clue, `to` clue, optional `why`). The player draws links. The game checks them **three at a time** and says only how many are right. | Prevents guessing one link at a time. |
| D4 | Where does the new scoring live? | **In the game only** (`local_rules.gd` plus new logic scripts) for the new flow. The Python service keeps the old rules for old levels. | Two copies of scoring drift apart. Needs Anirudh's agreement, since `ai/cityai/rules.py` is his. |
| D5 | Where are people during a slot? | Each citizen has a schedule in the level JSON (slot to zone and position). They are moved there with a short fade when the slot changes. | Keeps the 3D world simple (no pathfinding). |
| D6 | How many days? | 3 days for KR Market level 1 (shorter for the tutorial level). | Enough to make choices matter. |

## 4. The iterations

Sizes: **S** small, **M** medium, **L** large. Owner suggestion in brackets, from the team split in the PRD (Hitesh: content, Vignesh: game, Anirudh: AI and build).

### Iteration 0: foundations (S) [Vignesh]
**Goal:** prepare without changing what players see.
- Add the optional `flow` field, and the optional new fields to `level.schema.json` (all optional, so old levels still validate).
- Create the logic scripts as empty shells with tests: `field_days.gd` (day and slot clock), `evidence.gd` (clue states, chains), `trust.gd`, `stress_test.gd`.
- Add a test runner script that plays a level through the game's own methods (like `flow_test.gd`) for the new flow.
- Add a debug switch to start any level in Field Days mode.

**Done when:** all current tests still pass, and the new tests run (even if they test almost nothing yet).

### Iteration 1: field days and schedules (M) [Vignesh, Hitesh]
**Goal:** the player lives through days and slots, and has to choose where to be.
- A small day panel: day number, slot, time units left. A "pass the time" action and a "go home for the day" action.
- When a slot changes: fade, move citizens to their scheduled places, set light and weather for that slot.
- Events fire in the right (day, slot); if the player is not there, the clue is missed (but a later day can repeat or hint at it).
- New hints: "Someone is at the market early. Mornings are when stalls open." Never names who to talk to.
- Port **krm_l1** with a schedule (see section 5).

**Done when:** you can play three days of krm_l1, see different people at different times, and the old notebook and board still work at the end.

### Iteration 2: trust and confrontation (M) [Vignesh, Anirudh, Hitesh]
**Goal:** conversation becomes a decision.
- Each citizen has trust (0 to 100) and something at stake. Pushy or accusing questions lower it. Helping (a short favour or showing you saw something) raises it.
- `will_not_say` topics open only with enough trust **or** when the player shows a clue they hold (`clue_reactions`, which exist).
- The AI is told the trust level and the day and slot, so replies match the mood. Scripted fallback gives the same facts at the same trust.
- The notebook now shows clue state: *heard*, *confirmed*, *rumour*.

**Done when:** a citizen who refuses on day 1 opens up on day 2 after the right evidence, and this works with the AI off.

### Iteration 3: the evidence board (L) [Vignesh, Hitesh]
**Goal:** replace "pick the cause from a list" with building the chain.
- A corkboard panel: clue cards on a board; the player draws links between them.
- "Check my links" verifies the links **three at a time** and says only "2 of 3 are right". A limit on checks per level, so guessing does not pay.
- Rumours can be placed on the board but fail the check.
- Gate to planning: the core chain must be confirmed.
- Port the existing `hidden_problem.chain` and `link_*` clues into the data.

**Done when:** a player can reach the planning stage only by building the true chain, and a player who guesses runs out of checks.

### Iteration 4: the plan and the live stress test (L) [Vignesh, Hitesh]
**Goal:** replace "drag, submit, score" with "drag, watch it run, patch it".
- Cards keep zones and budget. Cards gain side effects on stakeholders (vendors, commuters, officials).
- After placing: play the day with the plan (reusing `ripple.gd` and the sweep), then three shocks in a row (heavy monsoon night, festival rush, a strike), defined in the level JSON.
- The player sees where the plan breaks, and can spend a small emergency budget to patch.
- Three stakeholder meters: each must stay above its floor. Winning one metric by sacrificing another fails.

**Done when:** a plan that only treats symptoms visibly fails a shock, and a root-cause plan survives all three.

### Iteration 5: scoring, results and progress (M) [Vignesh, Hitesh]
**Goal:** one honest score from the whole run.
- **Insight score** (evidence quality: confirmed clues, chain correct, few checks used) and **Plan score** (the three hidden requirements, as today, plus surviving the shocks). Points in plain code.
- New results screen showing both, with the real-world card.
- Unlock rule uses the combined score. Save the new fields.

**Done when:** the whole krm_l1 run, from briefing to results, works end to end and passes automated tests.

### Iteration 6: the ward meeting (M) [Anirudh, Vignesh]
**Goal:** the finale. An AI panel questions the player's plan.
- Panel members (a councillor, a vendor leader, a commuter) ask questions; the player answers by pointing to board evidence.
- Points come from which evidence was cited (code). The AI writes the questions' wording and the feedback only.
- Scripted fallback questions for the AI-off case.

### Iteration 7: aftermath and carried patterns (S to M) [Hitesh, Vignesh]
- An epilogue "months later" showing side effects.
- What you learned becomes pattern cards (for example "relief that rebounds") that show up as hints and options in later levels.
- Equippable lenses (the Civic Lens is the first). Slots are limited.

### Iteration 8: port and polish (L) [all]
- Port krm_l2, krm_l3, then cmr_l1 and cmr_l2 (and the CMRIT interiors fit naturally as field-day places).
- Playtests with people who have not seen the game. Tune days, budgets and shocks.
- Check AI reply times, load, and fallback. Update docs, the pitch and the demo script.

## 5. A worked example: how krm_l1 would look

(This is a draft for Hitesh to improve, built only from facts already in `krm_l1.json`.)

**Citizens and where they are:**

| Slot | Flower seller (Lakshmi) | Auto driver (Ravi) | Vegetable vendor (Suresh) |
|---|---|---|---|
| Day 1 morning | at her stall | not here | setting up |
| Day 1 noon | at her stall | resting at the stand | at his stall |
| Day 1 evening | packing up | stuck at the corner | clearing leftovers near the wall |

**Events:** the drizzle is placed on **day 2 evening**. A player who is at the market that evening sees the road flood. A player who was elsewhere hears about it second-hand (a *heard* clue, not *confirmed*), which is the point of choosing where to be.

**Chain on the board** (from the file's `hidden_problem.chain`): no bins, so leftovers go by the drain; drain blocks with waste; light rain floods the street; autos and vans lock up at the corner; customers stop coming.

**Shocks:** monsoon night (tests drains and the corner), festival rush (tests the vendor area and bins), strike (tests the collection plan). A "widen the road" card does nothing in any of them.

**Stakeholders:** vendors, commuters, officials. For example, "clear drains" helps commuters and vendors, costs officials some budget; "more police" helps nobody's real problem and costs budget.

## 6. Testing and quality gates

- Every logic script has headless tests (clock, trust, evidence checks, stress test).
- `flow_test` gets a Field Days mode that plays a full level through the game's own methods.
- Old tests (`walk_check`, `hint_test`, old flow) must keep passing for old levels every time.
- Screenshots of each new screen at 1280x720 and 1920x1080 before an iteration is called done.
- **Known problem:** `flow_test` on `main` already fails 6 results-screen checks (the camera sweep takes about 7 to 8 seconds, but the test waits 1 second). Fix that first, in iteration 0, so the new tests are not buried under old failures.

## 7. Risks

| Risk | What we do |
|---|---|
| Too much at once | Iterations are small, the old flow stays, and each one can ship alone. |
| Boring or confusing time system | Keep days to 3, slots to 3, and show clearly what is left. Playtest after iteration 1. |
| Evidence board too hard | The check says how many are right, and the hint system explains the board. Tune after playtest. |
| AI too slow with the extra context | Calls stay asynchronous; the scripted fallback covers every line; measure reply time on the Intel laptop. |
| Scoring written in two languages drifts | Decision D4: new flow scored in the game only. |
| Content takes longer than code | Port krm_l1 first and polish it before touching the others. |

## 8. What I need from you

1. Approve this order, or move things (for example, put the ward meeting before the stress test).
2. Confirm D1 (time by actions) and D4 (new scoring in the game only; Anirudh to agree).
3. Say when to start. I would begin with iteration 0 on a new branch off `claude/sharp-fermat-xo8mxm`, and not touch `main`.
