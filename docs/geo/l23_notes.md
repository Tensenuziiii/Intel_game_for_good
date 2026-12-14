# Levels 2 and 3 on the new KR Market world

Level 2 (`krm_l2`, "the jam that stayed") and level 3 (`krm_l3`, "seventy tonnes a day") now use `KrmWorld.build_street` like level 1: the same approach street, plaza, gate, hall and flower
market, the same daylight grade, tiers and rain look. Only the gameplay objects differ. Contracts check: `layout_check.gd -- <label> krm_l2` and `krm_l3`, ALL PASS (spawn, every NPC within
talk range, level evidence, a 2 m wide route, a sealed world, event objects). Captures: `docs/shots/l2/` and `docs/shots/l3/` (medium, dry and with every event fired).

## Level 2 contracts
| Contract | Where now |
|---|---|
| Spawn | (3, 0, 0.5) facing +X, at the west end of the street, looking at the queue (was the west end of the old street) |
| Painted service lane + label | hatches z -2.55 and an edge line z -1.75, x 6 to 22; label "SERVICE LANE" |
| Manjunath (`tempo_driver`) + tempo | tempo (17.5, 0, -2.4) in the service lane; Manjunath (20.5, 0, -2.0) |
| Kavya (`student_shopper`) at the bus stop | bus stop (0.5, 0, 6.9); Kavya (0.5, 0, 5.6) |
| Ravi (`auto_driver`), caught in the queue | (13.0, 0, 1.5), beside the standing queue (autos and scooters, solid, visible from the start, x 14 to 25) |
| Lakshmi (`flower_seller`) | (-4, 0, 15.5) under the flyover, as in level 1 |
| Shut basement parking + scooters on the pavement | door (13, 1.5, 5.38) with a sign; five scooters at (10.4..14.8, 4.5) |
| Event `lane_blocked_by_unloading` at 75 s | the van drives in (`weather.gd:_van_arrives`), stops at x 7.5 in the service lane (z -2.2), two workers and a crate stack appear behind it, the queue re-forms behind it. New refs `van_z`, `van_stop` (defaults keep the old values for other levels) |
| Event `rain_drains_quickly` at 160 s | unchanged (rain 26 s, then 8 s fade out) |

## Level 3 contracts
| Contract | Where now |
|---|---|
| Spawn | (23, 0, 0.5) facing -X |
| The heap, its barrow, the bins, the drain | heap (9, 0, -4.5) r 1.7, 260 pieces; barrow (6.2, -3.9); green and blue bins (12.6 and 13.6, -4.9); clogged drain (10.9, -3.0) |
| Shanthamma (`pourakarmika`) | (6.9, 0, -2.2) facing the heap |
| Prakash (`truck_driver`) + the truck | truck (18.5, 0, -2.0) parked in the lane (the lane keeps 4 m); Prakash (13.4, 0, -1.6) |
| Suresh (`vegetable_vendor`) | south vegetable stall (23, 3.9), Suresh (23, 0, 4.8) |
| Fathima (`flower_trader`) | the flower stall under the flyover (-4, 14.6), Fathima (-4, 0, 15.5) |
| Event `waste_heap_spills_onto_road` at 90 s | the hidden spill group (9, 0, -2.4) grows over 3 s (unchanged code) |
| Event `water_pools_at_heap` at 200 s | the flood box is a 7.5 x 3 m pool around the heap and drain (centre (9, -2.7)), rising to 10 cm of water: new refs `pool_offset` (default keeps -0.12) |

## Performance (Medium, Forward+, software Vulkan)
| Level | Street view, dry (draw calls / primitives) | with every event fired (rain) | video MB dry / rain |
|---|---|---|---|
| Level 2 | 246 / 152 k | 277 / 172 k | 190 / 243 |
| Level 3 | 464 / 264 k | 500 / 281 k | 173 / 224 |
All below the level-1 peak (602 / 365 k), so well inside the budget. Laptop FPS: UNVERIFIED.

## Look
Same grade as level 1: dry street median 40.5 (level 2, a darker street) and 57.3 (level 3, the white truck and bright stalls), saturation 0.32 and 0.43. Level 3's sat is 0.43 (+23%)
because of the red-orange waste, sacks and heap colours in frame.

## Tier matrix for levels 2 and 3 (Low, Medium, High; dry and with every event fired)

Full tables: `docs/l23_tables.md`; captures `docs/shots/final_l2/` and `final_l3/`. Peaks over every tier, weather and camera (software Vulkan, Forward+):

| Level | Peak draw calls | Peak primitives | Budget |
|---|---|---|---|
| 2 | 323 (CAM_GATE, High, dry) | 234 k | 1,500 and 1.5 M |
| 3 | 580 (CAM_TOP, High, rain) | 329 k | same |

Both stay below level 1's peak (602 draw calls, 365 k primitives). The grade is the same on every tier, as on level 1 (see the look tables in `docs/l23_tables.md`). Laptop FPS: UNVERIFIED.
