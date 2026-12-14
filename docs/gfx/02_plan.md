# Phase 3 – Plan (STOPPED: waiting for "go <item>")

Priority = (Realism gain + Demo impact) / (Effort + FPS cost). Scores 1-5 per term, all **provisional** (no `docs/refs/`, no measured FPS). FPS cost is an estimate (S ~0.3-1 ms, M ~1-3 ms, L > 3 ms) mapped to 0.5 / 1 / 2 / 4 / 5 for ~0 / S / M / L / XL.

Rules applied to every item: one feature per change, small diff, a Low/Med/High behaviour, no gameplay / scoring / LLM / save changes, no real brands, CC0/MIT assets only, measure FPS + draw calls before and after at spots A/B/C (`00_baseline.md` section 3), revert if FPS drops by more than 5 or realism does not visibly improve.

## Ranked list

| Rank | ID | Item | Real. | Demo | Effort h | FPS | Score | Group |
|---|---|---|---|---|---|---|---|---|
| 0 | **P0** | Graphics toggle table (`Settings.gfx`) | 0 | 0 | 1 | ~0 | prerequisite | Day 1 |
| 1 | **A1** | Overcast monsoon grade: rain mood, sky, saturation, fog, FXAA on Low/Med, glow off on Low (layers 1+2a) | 5 | 5 | 2 | ~0 | **10 / 2.5 = 4.0** | Day 1 |
| 2 | **A2** | Procedural wet-road shader: puddle mask, ripples, sheen, replaces 9 discs (layers 3.1+8b) | 5 | 5 | 4 | S | **10 / 5 = 2.0** | Day 1 |
| 3 | **A3** | Shop-light spill streaks on wet road + 1 ReflectionProbe on Med/High (layer 2b+2c) | 4 | 5 | 4 | S | **9 / 5 = 1.8** | Day 1 |
| 4 | **B1** | Interaction focus: highlight + world prompt + dialogue camera ease (layer 6a-c) | 3 | 5 | 5 | ~0 | **8 / 5.5 = 1.45** | Day 1 |
| 5 | **B2** | Rain splashes + drizzle/downpour presets (layer 8a+8c) | 4 | 4 | 3 | S | **8 / 4 = 2.0** | Day 1 |
| 6 | **C1** | Flower sacks, tarps and flower mounds silhouettes (layer 4b; your example) | 4 | 4 | 3 | ~0 | **8 / 3.5 = 2.3** | Day 1 |
| 7 | **C2** | Positional audio: stall murmur, tarp rain, footsteps by surface (layer 7a+7b) | 4 | 4 | 5 | ~0 | **8 / 5.5 = 1.45** | Day 2 |
| 8 | **C3** | Crowd zones + density by quality + 3 idle poses (layer 5a+5b) | 4 | 4 | 7 | S-M | **8 / 8.5 = 0.94** | Day 2 |
| 9 | **D1** | Kannada + English signboards (layer 4a) | 5 | 4 | 3 | ~0 | **9 / 3.5 = 2.6, blocked** | Day 2 (needs font licence decision) |
| 10 | **D2** | Flyover landmark from primitives (layer 4c) | 4 | 4 | 3 | ~0 | 8 / 3.5 = 2.3 | Day 2 |
| 11 | **D3** | Triplanar grime on pavement + building bases (layer 3.2) | 3 | 3 | 3 | S | 6 / 4 = 1.5 | Day 2 |
| 12 | **D4** | Decals: petals near flower stalls, oil stains, posters (layer 3.4) | 3 | 3 | 3 | S | 6 / 4 = 1.5 | Day 2 |
| 13 | L1 | CC0 PBR textures for asphalt/concrete/tin | 4 | 3 | 6 | M | 7 / 7 = 1.0 | Later |
| 14 | L2 | Sun shadow, 1 split, High only | 2 | 2 | 1 | L | 4 / 5 = 0.8 | Later |
| 15 | L3 | Reverb bus under flyover, vendor-call samples | 3 | 3 | 4 | ~0 | needs D2 + CC0 voices | Later |
| 16 | L4 | Far-crowd billboards | 2 | 2 | 3 | saves | n/a | Later |
| 17 | L5 | Clue inspect mode | 3 | 4 | 8 | ~0 | **gameplay change, needs your OK** | Later |
| 18 | L6 | NavigationAgent3D avoidance | 2 | 2 | 8 | S | 4 / 8.5 = 0.5 | Later |
| 19 | L7 | In-world UI plates for name tags (layer 9) | 3 | 3 | 2 | ~0 | needs UI direction | Later |

(Ranks 4-6 are reordered from raw score by dependency and risk: B1 is the strongest demo moment for judges, C1 is your named example.)

## Day 1 (must) - about 24 h of work, realistic pacing is 2-3 working days

Order: **P0 -> A1 -> A2 -> A3 -> C1 -> B2 -> B1**

| Item | Hours | Why first |
|---|---|---|
| P0 toggle table | 1 | every later change needs it |
| A1 overcast grade | 2 | biggest change for the least cost; zero FPS |
| A2 wet-road shader | 4 | the monsoon street is the game's identity |
| A3 light spill + probe | 4 | wet shine only reads if shop light reflects |
| C1 sacks / tarps / mounds | 3 | your example element; small, safe, merged by `Batcher` |
| B2 rain splashes | 3 | completes the wet read |
| B1 interaction feel | 5 | demo-visible; no FPS cost |

## Day 2 (should) - about 22 h

C2 positional audio (5 h), C3 crowd zones + idle (7 h), D1 Kannada signs (3 h, **blocked on font licence**), D2 flyover (3 h), D3 grime (3 h), D4 decals (3 h) - pick by remaining time.

## Later

L1-L7 above. L5 changes gameplay, so I will not start it without an explicit instruction.

## The 3 changes with the biggest before/after screenshot difference

1. **A1 Overcast monsoon grade** - the whole frame changes from sunset postcard to rainy street; same camera spots A/B/C, rain state.
2. **A2 Wet-road shader** (with A3 reflections) - spot A and C: road goes from a uniform dark slab with perfect discs to puddled, sheen-streaked asphalt.
3. **C1 Flower sacks and tarps** at spot B (Lakshmi's stall) - closest, most legible "this is a market" difference. (Alternative if you prefer a wide shot: D2 flyover at spot C.)

## Budget guard

Per item before merging: FPS Low >= 30, Medium >= 60 at spots A/B/C with the 1.5B LLM running; draw calls not above baseline + 10% unless the item is L1; zero new Output-panel warnings. Anything over budget gets a lower tier or is dropped. Estimates in the scorecard are unvalidated until Phase 1 numbers exist.

## What I need from you (blocking only the starred ones)

1. \* **Reference photos** in `docs/refs/` (cannot verify "matches reference" otherwise).
2. \* **Baseline numbers**: run the capture steps in `00_baseline.md` section 4 on the demo laptop, or tell me a Godot 4.8 binary is acceptable to download here (software-rendered draw calls and screenshots only; no FPS).
3. Kannada font: allow an OFL-licensed font (deviates from "CC0 or MIT only") or skip D1?
4. Is spot C ("junction") the gate end at x=25, or somewhere else?

## How I will run each item (after "go <item>")

Thought (5 observable details from refs) -> Action 1 (current code `path:line` + camera spot) -> Action 2 (smallest change covering >= 3 of 5, FPS cost, Low/Med/High behaviour) -> **wait for your OK** -> implement -> Observation (before/after screenshot at same spot, FPS, draw calls, Output warnings) -> revert if FPS drops > 5 or realism does not improve.

**Stopped. Say `go <item>` (e.g. `go A1`, or `go C1` for the flower sacks).**
