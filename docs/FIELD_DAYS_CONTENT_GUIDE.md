# How to put a level into Field Days

Field Days is opt-in per level. A level that does not say `"flow": "field_days"` plays the original flow. This is the checklist for
porting a level (it is how `krm_l1` to `cmr_l2` were done). All fields are optional in `contracts/level.schema.json`; run
`python tools/validate_content.py` and `python tools/sync_content.py` after every edit.

## 1. What to add to the level file

| Part | Field | What to write |
|---|---|---|
| Opt in | `flow: "field_days"`, `field_days: {days: 3, units_per_slot: 2, briefing}` | The briefing is what the ward volunteer says on day 1. It never names the cause. |
| Who is where | each npc: `schedule` | Keys `morning`, `noon`, `evening`, `d2_evening`... or `default`. Value `{x, z, face_x, face_z}` (the spot from `layouts.gd`) or `{"absent": true}`. Everyone must be around at some part of the day. |
| Trust | each npc: `trust: {start, stake}` | Start 25 to 50. One wary citizen should hold back a key fact: on that shard set `min_trust` (about 45) and `unlocked_by` (a clue id the player can find, usually from an event). Patience (up to 8 polite questions) must also open it. |
| Hearsay | one shard with `"rumour": true` | A claim people make that is not the cause, giving a clue id that is not in `required_clues`. |
| Events | each event: `day`, `slot`, `near: {x, z, radius}` | The place the player must be to see it. A player who is away can still see the aftermath during the next slot. |
| The chain | `diagnosis.chain_links` and `max_checks` | The true cause-and-effect links between required clues (3 or 4 links), each with a `why`. |
| Shocks | `solution.stress_limit`, `solution.shocks` | Three shocks, each with `hour`, `zone_mult` (which places it hits and how hard), `tests`, `held_text`, `broke_text`. |
| People | `solution.stakeholders`, and `effects` on every card | Three groups with a `floor` and a `low_text`; each card's effect on each group (-12 to 8). |
| The meeting | `ward_meeting: {intro, members[]}` | Three members: `question`, `expects` (clue ids that answer it) and a written `replies` for each verdict (`strong`, `weak`, `hearsay`, `none`). Replies: 1 or 2 short sentences, no numbers. |
| Aftermath | each card: `aftermath`; `epilogue: {good, mixed, bad}` | What became of the card; the closing paragraph. |
| Lessons | `patterns[]` | Four lessons with `earned_by`: `chain_complete`, `decoy_patched`, `strong_answers` (min 2), `stakeholders_ok`. |

**Event clues:** if a required clue comes only from an event, add a shard on a citizen who is around after the event, with `"after_event": "<event id>"` and `reveals_clue` set to that clue (a second-hand telling). Without it, a player who was away is stuck. The citizen must not also have a `clue_reaction` to that same clue.

## 2. Tuning the shocks (so the numbers are fair)

Run the plan in `scripts/logic/ripple.gd` and check, for each level:
- the **perfect plan holds all three shocks** and keeps every group above its floor;
- a plan of **decoys only breaks all three**; no plan breaks all three;
- each **single root-cause card is not enough**.
`stress_limit` is the highest stress the perfect plan reaches anywhere plus about 12. A shock's `zone_mult` for a place is about
(limit minus 6) divided by what the perfect plan leaves there at the shock's hour, never below 1 and at most 2.5.

## 3. Test it

```bash
python tools/validate_content.py          # the repo's rules and the schema (install jsonschema to check the schema)
python tools/validate_field_days.py       # the Field Days rules: soft-locks, time budget, trust gate, chain, texts, numbers
python tools/sync_content.py
godot --path game --headless -s res://tests/logic_test.gd
xvfb-run -a godot --path game -s res://tests/fd_level_test.gd -- <level_id>
```
`fd_bot_test.gd` plays the level like a player (real conversations, the time budget, stations, events) and checks every required clue can be had; `fd_monkey_test.gd` sends random input and fails on any script error. `fd_level_test.gd` plays any ported level from its own data (schedules, the trust gate, an event, the board, the stress test, the
meeting, the score, the unlock). `flow_test.gd`, `hint_test.gd` and `mechanics_test.gd` force the classic flow on purpose.
