# Gameplay contracts (Phase 0b, updated for the Phase 1 layout)

What must keep working while the KR Market geometry changes. Level 1 (`krm_l1`) is in scope first; levels 2 and 3 are
mapped in the last section and re-verified after Level 1 is approved. Line numbers are in the current branch HEAD.

## Level 1 (`krm_l1`)

| Contract | Where | Notes |
|---|---|---|
| NPC placement: Lakshmi (`flower_seller`) at (-8, 0.12, 7.1) facing (-8, 0, 3); Suresh (`vegetable_vendor`) at (3.5, 0.12, -7.35); Ravi (`auto_driver`) at (8.4, 0, 3.3) | `game/scripts/world/layouts.gd` `_krm_l1` (starts line 141), spots in `npc_spots` | Positions are data returned to `level_scene.gd:_build_world`. Moving a stall means moving its NPC spot with it. |
| NPC spawn + collider + name tag + marker | `level_scene.gd:_spawn_npc` (line 187): 0.38 m capsule `StaticBody3D`, `Label3D` tag at y 2.02, amber marker at y 2.4 | The collider keeps the player from walking through the NPC; the marker shows unspoken NPCs. |
| Talk: nearest NPC within **3.7 m** (`TALK_RANGE`, line 27), E to open (`_unhandled_input`, line 488) | `level_scene.gd:_update_npcs` (line 448) | Needs a clear path of at least one lane to within 3.7 m of each NPC. |
| Clues from dialogue: `knowledge_shards[].reveals_clue` | `level_scene.gd:_prepare_clues` (line 220); `data/levels/krm_l1.json` | Lakshmi -> `clue_customers_gone`; Ravi (auto driver) -> `clue_traffic_corner` ("same corner, every evening"); Suresh (vegetable vendor) -> `clue_waste_near_drains`, and he says the pickup truck comes at the **main gate**, so the gate must stay a reachable, readable place. |
| Clue by event: `drizzle` at **120 s** -> `road_floods` -> `clue_road_floods` | `level_scene.gd:_check_events` (411), `_fire_event` (416), `weather.gd` `run("road_floods")`: rain, `_rise_flood`, `_bring_jam` | The rain timer, flood box (`refs["flood"]`, `street.gd:_flood`) and jam group (`refs["jam"]`, `layouts.gd:_jam` line 125) must still exist and be visible. |
| Visual evidence of the clogged drain: drain grate at (7.2, 0.125, -7.2), waste heap at (7.0, 0.12, -7.2), scatter, crates | `layouts.gd` `_krm_l1` | `clue_waste_near_drains` depends on the player being able to see this. Must stay visible and reachable. |
| Required clues for the diagnosis: `clue_customers_gone`, `clue_traffic_corner`, `clue_road_floods`, `clue_waste_near_drains` | `data/levels/krm_l1.json` `diagnosis.required_clues` | Logic only: untouched. |
| Player spawn (-20, 0, 0.5) facing +X | `layouts.gd` `_krm_l1` return value; `level_scene.gd:_build_world` -> `player.place` (line 113) | Spawn must sit on open ground. |
| Level exit: Esc/pause -> `_leave` (line 776), results -> `_play_next` (line 750) | `level_scene.gd` | UI-driven; not tied to a 3D trigger. |
| Notebook (`_open_notebook`, 659), diagnosis (`_on_diagnose_requested`, 670), fix board (`_open_board`, 705), plan submit (`_on_plan_submitted`, 715), results (`_show_results`, 735) | `level_scene.gd` | Pure UI and scoring: untouched. |
| Navigation | none | There is **no** NavigationRegion3D/NavigationAgent3D in the project. Walkers are scripted straight lines (`layouts.gd:_walkers`, `update_walkers`), crowd figures are `crowd.gd`. "Rebake nav" does not apply; instead walkers and crowd must stay inside the new walkable space. Logged. |
| Player world bounds | `street.gd:_boundaries` (invisible walls at x +-26.5, z +-7.9), `_ground` collider and pavement wedge | Replace together with any layout change. |

## Level 2 and 3 (mapped, not yet touched)

| Level | NPCs | Events | World objects the layout owns |
|---|---|---|---|
| `krm_l2` | `auto_driver`, `tempo_driver`, `student_shopper`, `flower_seller` | `lane_blocked_by_unloading` (van arrives at x 34 and stops at x 6.5, two workers, crates), `rain_drains_quickly` | painted service lane along the north kerb, jam group already visible (`layouts.gd` ~220-221), van prop (`weather.gd:_van_arrives`) |
| `krm_l3` | `pourakarmika`, `vegetable_vendor`, `flower_trader`, `truck_driver` | `waste_heap_spills_onto_road`, `water_pools_at_heap` | heap and spill group (`refs["spill"]`, `refs["heap"]`, `layouts.gd` ~252-253), pooled water |

These need a road-like lane for the van/jam/spill. The narrower KR Market street keeps one lane of 3.5 m so those
objects keep a place to be; this is re-verified after Level 1 sign-off.

## Level 1 positions after Phase 1 (see `docs/geo/changes.md` P1-2 .. P1-6)

| Contract | New position | Verified by `tools/layout_check.gd` (docs/geo/layout_check_phase1.txt) |
|---|---|---|
| Spawn | (23, 0, 0.5) facing -X | on open ground, 2 m of room |
| Lakshmi | (-4, 0, 15.5), stall (-4, 0, 14.6) under the flyover | reachable to within 3.7 m |
| Suresh | (-9, 0, -9.3), cart (-9, 0, -8.1) | reachable to within 3.7 m |
| Ravi | (0.9, 0, 3.5), autos (2.6, 4.6) and (-0.4, 6.6) | reachable to within 3.7 m |
| Drain + heap | (-12.2, -9.3) and (-12, -9.2) | reachable to within 5 m |
| Flood + jam | `refs["flood"]` over the road strip, `refs["jam"]` ends at x 7.5-16 | objects exist; rain capture shows both |
| Rain timer | unchanged (120 s, `krm_l1.json`) | untouched |
| Notebook, board, scoring | unchanged | untouched |
| Navigation | none exists | the check measures walkability with the physics engine instead |
