# How a level file becomes what the player experiences

Plain-English guide to `content/levels/<id>.json`, using `krm_l1` as the example. The exact rules are in `contracts/level.schema.json`; this is the "why".

| Part of the file | What the player experiences |
|---|---|
| `id`, `society`, `title` | The level appears under its society (KR Market is `markets_general`) with this title on the level-select screen. The `id` must match the file name. |
| `intro_text` | The 2-3 sentences shown when the level opens. It sets the scene and **never hints at the cause**. |
| `hidden_problem` | The player never sees this directly. `root_cause` and `chain[]` are the "answer key": the AI service uses them to keep citizens consistent and to write feedback, and we use them in the end-of-level reveal. |
| `npcs[]` | The people the player can walk up to and talk to. |
| `npcs[].persona` | How the person talks (age, job, mood, speaking style). The AI uses this as the character description. |
| `npcs[].knowledge_shards[]` | The **only facts this person knows**. Each shard is one piece of the truth. If a shard has `reveals_clue`, saying it adds that clue to the player's notebook. Shards without a clue are colour: they make the person feel real and can point the player somewhere. |
| `npcs[].will_not_say[]` | Topics the AI must not give away (for example "why the road floods"). This stops a chatty model from handing over the answer. |
| `npcs[].scripted_lines[]` | Fallback lines used when the AI is switched off or slow. With the AI off, the game still reveals the shards through scripted dialogue; these lines are the small talk around them. At least 3, ideally 5, so they don't repeat too fast. |
| `events[]` | Things that **happen** in the world on a timer, such as the drizzle at 120 seconds that floods the road. An event can reveal a clue too, so at least one clue comes from *watching*, not talking. |
| `diagnosis.required_clues[]` | The clues the player must have in the notebook before they can name the cause. |
| `diagnosis.causes[]` | The multiple-choice list "What's really wrong here?". Exactly one is correct; the rest are believable wrong answers. |
| `solution.zones[]` | The areas on the planning-board map where cards can be dropped. |
| `solution.cards[]` | The hand of intervention cards, each with a cost. Cards with `"decoy": true` sound sensible but don't fix the cause. |
| `solution.budget` | How much the player can spend. It must cover the perfect plan but not every card, so choosing is a real decision. |
| `solution.requirements[]` | Exactly 3 hidden checks, each "this card in this zone". The player doesn't see them until results. |
| `scoring` | 1 requirement met = `x` points, 2 = `x + y`, 3 = `x + y + z`. Reaching `unlock_next_at` unlocks the next level. Points come from plain code, never the AI. |
| `real_world_card` | The "what really happened in Bengaluru" card at the end, with a real source. Every fact on it must be in `content/facts/<id>_facts.md`. |

## The `krm_l1` run in one paragraph

Meera opens KR Market and reads the intro. Lakshmi says customers vanish after rain (clue: customers gone). Ravi says he loses an hour at the same corner every evening (clue: traffic corner). Suresh, once he trusts her, says leftovers get pushed near the drain because there's no bin (clue: waste near drains). At 120 seconds it drizzles and the street floods (clue: road floods, seen, not told). With all four clues she picks "Drains blocked by market waste". On the planning board she has a budget of 6. Clearing the drains on the market street meets 1 requirement (100 points). Adding bins and an evening pickup in the vendor area meets 2 (250). Adding the monsoon plan meets all 3 (500), which passes 400 and unlocks Level 2. Spending on "widen the road" or "more police" uses up budget and meets nothing.

## Before every commit

```
python tools/validate_content.py
```
It must print `[ok]` for every level. Install `jsonschema` (`pip install jsonschema`) so the schema is checked too; without it the validator skips the schema check silently.
