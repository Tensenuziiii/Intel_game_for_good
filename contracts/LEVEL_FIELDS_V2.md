# New level-file fields (cross-examination, ripple preview, before/after, Civic Lens)

All of these are optional in the schema but the validator (`python tools/validate_content.py`) asks for them in
every shipped level. Everything here is **data**: the AI and the 3D scene only read it. Scores and unlock flags
still come only from `solution.requirements` and `ai/cityai/rules.py` / `game/autoload/game_state.gd`.

| Field | Where | What it does |
|---|---|---|
| `clue_reactions` | each NPC, 1–2 items | What the citizen says when the player **shows a clue** they hold. `when_presented` = clue id shown, `shown` = how the player describes it, `says` = the citizen's own words (also the offline text), `reveals_clue` = a `link_*` clue that goes into the notebook. A clue with no reaction gets a fixed non-answer. |
| `decoy_behavior` | each decoy card | `short_term`, `evening_peak`, `relief` (0–1, how much it helps at first), `relief_until` (hour it stops helping), `rebound` (0–1 how far the problem comes back). Wording stays about *what people see*, never about the three hidden needs. |
| `ripple_cut` | root-cause card, optional | How much a root-cause card cuts stress in its zone (default 0.55). |
| `solution.ripple` | level | `zone_stress` = per-zone baseline curve (`peaks: [[hour, height]]`, hours 6–22), `zone_links` = one-way links `{from, to, weight, lag_hours, why}`. Links must not form a loop. The planning board draws a 6 AM–10 PM bar per zone from this. It never shows which cards are MET. |
| `world_effects` | level, one per requirement | `{requirement, card, zone, hide_props, show_props, traffic_flow, audio, caption, focus}`. Played on submit as part of the solution cutscene: a camera stop for each MET need (the fix appears), and a stop at each MISSED need (see `Layouts.CAM_BOOKMARKS`). Prop group names must be listed for the level in `contracts/world_props.json`. `audio` is one of `horns_off`, `rain_off`, `murmur_up`, `chime_up`. |
| `diagnosis.chain_builder` | level, optional | The notebook's 3-step cause chain: Root cause (the existing 4 `causes`) → **System bottleneck** → **Visible symptom**. `{bottleneck: {prompt, options}, symptom: {prompt, options}}`, 3–4 options each `{id, label, correct, clue}`. Exactly one option is `correct`, and it cites one of `required_clues` in `clue` (shown as "Backed by your clue"). A level without it keeps the single pick. Checked in code in `game/scripts/ui/diagnosis_panel.gd`, never by the model. |
| `solution.counter_arguments` | level, optional | A citizen's one-line reaction when the player places a **decoy** (`kind: "decoy"`) or a needed card in a zone that is not its own (`kind: "wrong_zone"`). `{npc_id, kind, card, says}`. `says` is one sentence, never names a card the plan still needs or any requirement zone, and avoids that citizen's `will_not_say`. The AI service may reword it (`POST /npc/chat` with `plan_reaction`); offline the game shows it word for word (`LocalRules.counter_argument`). It never changes points. |
| `lens` | level | Civic Observation Lens (Q / right-click). `{id, event, kind (congestion\|backflow\|runoff), path [[x,z],...], label, note, reveals_tag "tag_<id>"}`. A vector wakes when its timed `event` fires. Tagging it puts `reveals_tag` in the notebook; the tag can be shown to a citizen like any other clue. |

Rules the validator enforces: reactions never say points / budget / score / card / unlock, never name a card, and never
use a raw zone id; `decoy_behavior` appears only on decoy cards; every `world_effects` caption avoids decoys and is tied
to its own requirement; `unlock_next_at` stays 100 (450 for `spr_l1`).

To add a new prop group in the 3D scene, add its name to `contracts/world_props.json` for that level, build the nodes in
`game/scripts/world/layouts.gd` with `WorldFx.group(...)`, and (for an "after" prop) in `WorldFx.build_after`.

## The solution cutscene (after "Check my plan", before the results)

`game/scripts/world/cutscene_controller.gd`, 5 to 8 seconds, built in GDScript (no `.tscn` change):

- Stops, in order: every **MET** need (camera at the effect's `focus`, the real fix appears), every **MISSED** need
  (camera at `Layouts.CAM_BOOKMARKS[level][zone]`, a red ring marks what is still open), then any zone that only holds
  a placed **decoy** (a grey, idle stand with the card's name and "(no effect)").
- Top line: "Need 2 of 3 · STILL OPEN · Vendor area". Bottom line: the effect's `caption`, or "Still open: <requirement text>".
- `[Skip (Space)]`, any key or any click finishes it at once.
- "Try again" calls `WorldFx.cleanup`: props, traffic, horns, rain, the extra props and the player's camera go back.
- Headless runs play at 1/50 speed (`WorldFx._k()`); `WorldFx.instant = true` applies the fixes with no camera at all.
- To add a zone: give it a bookmark in `layouts.gd` (`pos` and `target`, framed like `WorldFx.vantage`).
