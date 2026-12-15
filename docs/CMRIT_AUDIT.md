# CMRIT campus audit (cmr_l1, cmr_l2)

Scope: `cmr_world.gd`, `cmr_interiors.gd`, the CMR parts of `layouts.gd`, and the shared Kit / Surface / Batcher / Player code they use.
Method: free-camera screenshots (Godot 4.8, Mobile renderer on software Vulkan) of the street from the spawn both ways, every
block entrance, the garden gap, the car park, the gate and public road, the sports field, and all five rooms from several angles;
then the code for the same areas. Shots live outside the repo; the before/after pairs that matter are described under each item.
Screenshots from software Vulkan say nothing about speed, so no FPS is reported anywhere.

Status column: **fixed** (changed, and I looked at the result), **partly** (improved, not finished), **open** (not done), **dismissed** (checked, not a defect).

## Your suspicions, one by one

| # | Suspicion | Verdict |
|---|-----------|---------|
| S1 | Interior furniture has no colliders | **Confirmed.** Only tables, shelves, lockers, the stage, counters and a few machines had colliders. Student desks, all chairs, stools, benches, sofas, plants, the lab chairs and the library chairs had none. |
| S2 | Walkers and students clip furniture, odd standing people | **Confirmed.** With colliders added, `campus_check` found two standing people inside solids: one in a lab chair (labs, -7, -2) and one inside the seminar stage (0, -6). The stage person now stands on the stage (y 0.3) and the lab person moved 0.6 m. The classroom-corridor walkers keep to z 5.5..6.5 and clear the benches (z 4.1). Walkers use `keep_walkers_clear`; I did not otherwise change walker code. |
| S3 | Spring-arm camera clips or squeezes near the exit door | **Confirmed.** The spring is 4.4 m long in every room. Facing north near the south wall leaves under 1 m of arm, so the camera sits on the player's back; in the 5 m corridor it is squeezed all the time. |
| S4 | Cafeteria menu text overlaps dark panels | **Confirmed.** Cream text on cream panels with a dark outline, hanging in front of a dark rail. Hard to read. |
| S5 | Door canopy posts, planters, props in walker lanes | **Partly.** Canopy posts stand at z = +-(8 - 1.9) = 6.1, which is inside the lane the walkers use (|z| 5.5..6.7). They are 0.1 m posts and the walkers are kept clear by `keep_walkers_clear`; the posts are real obstacles for the player on a 2 m wide strip, so I left them where they are and only checked the reach with `walk_check`. |
| S6 | Doors and facades z-fight, floating mullions, seams, misaligned windows | **Mostly dismissed.** Layer offsets on the facade are 0.01 to 0.1 m apart, nothing flickers in the shots. The ground floor mullion, ribbon windows and slab edges line up (windows 5.4..7.3 m inside slab to slab 4.4..8.0). Real defects: doors are flat stacked boxes with no reveal (see 14) and the stair tower is a flat dark slab (15). |
| S7 | Sports field items moved without a re-check | **Confirmed.** The scoreboard post and a palm intersect, a palm stands in the volleyball court, palms stand inside the cricket net lanes' reach, goal nets and cricket nets are opaque solid walls, auditorium windows are turned 90 degrees. |
| S8 | Skyline, clouds, gate boom and sign, bus stop, guard cabin blocky | **Confirmed.** Boom floats unattached beside its post, the gate sign and "WELCOME" overlap, skyline towers repeat one shape. |
| S9 | `Surface.set_clean` and `Weather.hide_beyond` static globals | **Dismissed.** `level_scene.gd` sets both on every level build (campus and market alike), and `Surface.set_clean` rewrites every cached material. Checked by reading the code only; a two-level run in one process is not part of this audit. |
| S10 | Texture / shader artefacts | **Partly.** Interior floor tiles are 0.9 x 0.6 m with a +-20 % brightness swing per slab, which reads as a loud patchwork and moire at distance. The wall texture is mild: no stretching or streaks seen. No sky banding seen. |
| S11 | Lighting | **Confirmed.** The roofs do not cast shadows, so the sun lights the floor straight through the roof in diagonal bands (light leak, and a different look in every room depending on sun angle, and none on Low). Fill lights are warm and weak; tube-light panels do not light anything. |
| S12 | Colours break the palette | **Confirmed.** Story props in `layouts.gd` use raw literals (`c0392b`, `2563b8`, `2f9e8f`, `d8a02a`), too saturated: the bookshelves and noticeboards along the walkway are bright red/blue/teal/yellow slabs. Cafeteria stools and library books are the same. |

## Numbered defect list

| # | Area | What is wrong | How seen | Severity | Planned fix | Status |
|---|------|---------------|----------|----------|-------------|--------|
| 1 | Sports field, goals | Goal nets are one opaque grey-white box 7.3 x 2.4 m: from the walkway exit the net is a solid wall hiding the whole street behind it | `field_from_walk`, `pitch_goal` | high | Net material with a see-through mesh pattern; slimmer net on the side and back | **fixed** (seen: `field_from_walk`, `pitch_goal`) |
| 2 | Sports field, cricket nets | Three lanes of opaque green walls, ~3.4 m tall | `nets`, `nets_close` | high | Same net material; posts and top rails kept | **fixed** (seen: `nets`, `nets_close`) |
| 3 | Interiors, furniture | Student desks, every chair, stools, benches, sofas, plants have no collider: people walk through them | code, S1 | high | Colliders for each | **fixed** (colliders for desks, chairs, stools, benches, sofas, plants; `campus_check` finds no person inside a solid; `walk_check` 0 problems; walking into each desk by hand was not tried) |
| 4 | Interiors, chairs | Seminar chairs and lab chairs face away from the stage / monitor (yaw wrong by 180 degrees) | `sem_b`, `lab_a`; code `_chair(... PI ...)` | high | Rotate to face the right way | **fixed** (seen: `sem_a`, `lab_a`) |
| 5 | Interiors, lighting | Sun comes through the roof (roof casts no shadow): diagonal light bands on every floor, nothing to do with the windows; absent on Low | all rooms | high | Interior meshes on a render layer the sun does not light; room lights carry the lighting; windows only look bright | **fixed** (seen: every room, no more bands; interiors are a little dimmer and warmer) |
| 6 | Camera | Spring arm 4.4 m in rooms: squeezed against walls near the exit door and in the corridor | code S3 | high | Shorter arm indoors, restored outside; eased | **fixed** (indoor arm 2.5 m; `campus_check` measured the shortest arm over a grid in every room: 0.30 m, only in dead-end spots against shelves, where the body now hides; the old arm was not measured for comparison) |
| 7 | Interiors, menu board | White text over cream panels over a dark rail, 6 cm from it | `caf_a` | medium | One dark board, text on it, panels removed | **fixed** (seen: `caf_b`, `caf_c`) |
| 8 | Gate | "WELCOME" label touches the college name; boom is a stick floating 2 m from its post | `gate`, `l2_gate` | medium | Move text; pivot the boom on the post, add counterweight | **fixed** (seen: `gate`, `l2_gate`) |
| 9 | Auditorium | 56 window boxes are turned 90 degrees and stick out of the drum like fins; no frames | `audit_front`, `audit_side` | medium | Align radially, shallow reveal | **fixed** (seen: `audit_front`) |
| 10 | Palms | Scoreboard post, volleyball court and cricket lane edge share spots with palms (and palm crowns look ragged / shredded) | `score`, `vball`, `palms_field` | medium | Exclusion zones; a clean generated crown made in GDScript (no Blender here) | **fixed** (seen: `score`, `palms`; crown made in code because Blender is not installed here, the old `palm_crown` mesh stays in campus.glb unused) |
| 11 | Colours | Saturated literals in story props, interior stools, library books, lab and classroom items, cafeteria stools | `street_e`, `caf_b` | medium | Map to palette colours; props keep their places | **partly** (story-prop literals in `_cmr_l1`/`_cmr_l2`, interior furniture and shelves softened; props in `props.gd` shared with the market levels were not touched) |
| 12 | Interiors, floor | Slab joints 0.9 x 0.6 m with strong random brightness per slab: patchwork, moire at distance, flat matte floor | `lib_b` | medium | Tile size and variation as shader parameters (campus floors only), a satin finish | **fixed** (seen: library and classroom floors; 60 cm tiles, satin, quiet shade variation) |
| 13 | Interiors, walls | Window and poster frames are empty bright squares; fan blades float beside a bare stem | `lab_c` | low | Poster fill, hub on the fan | **fixed** (fan hub and poster lines added; seen only at a distance) |
| 14 | Doors | Entrances are flat stacked boxes: no reveal, glass flush with the frame, canopy without a fascia | `door_s2` | medium | Recessed door set (reveal), fascia and lintel | **fixed** (seen: `door_s2`, `door_n1`) |
| 15 | Facade | Stair tower is a near-black slab; ground floor glass is flat | `street_high_e` | low | Lighter tinted glass, mullions | **fixed** (seen: `street_high_e`) |
| 16 | Facade | Ribbon windows have no sill | `facade_n` | low | A thin sill under each window bay | **fixed** (seen: `facade_close`) |
| 17 | Skyline | 26 towers of one box shape, only the banding differs | `towers`, `l2_gate` | low | Stepped tops and two body shapes | **partly** (wide towers get a second step; not looked at close up) |
| 18 | Clouds | Flat white ellipsoids, unshaded | sky shots | low | Fewer, softer, slightly shaded | **partly** (two-tone puffs; only seen at the edge of the frame) |
| 19 | Bus stop / guard cabin | Plain boxes | `busstop`, `gate_out` | low | Roof lip, bench, glazing bars on the cabin | **partly** (guard cabin got a window frame, sill and plinth, not looked at close up; the bus stop is shared with other levels and unchanged) |
| 20 | Garden | Hedges are dark green boxes | `garden_a` | low | Rounded hedge | **fixed** (seen: `garden_a`) |
| 21 | Court roof / auditorium | Roof arches are open; the court roof leaks sun on the floor (the court is open air by design) | `court_in` | low | No change: the court is meant to be open | **dismissed** (the court is meant to be open air) |
| 22 | Volleyball net | A 0.9 m tall white slab floating in the air with posts 2.4 m tall | `vball` | medium | Net in the net material at the right height, tape on top | **fixed** (seen: `vball`) |
| 23 | Cricket lane | Net lane box is not centred on the posts (posts at +-1.5, nets at +-1.53) | code | low | Match | **fixed** |
| 24 | Field gate | Open gate leaves are black (deep shadow) slabs | `street_w` | low | Iron frame look | **fixed** |
| 25 | Road | Dark rectangular patches on asphalt look like holes | `street_e` | low | Shared with the market levels, left alone | **open** (shared with the market levels) |
| 26 | Cmr_l1/l2 rain | cmr_l1 has no rain event; cmr_l2 neither (campus moods) | `rain_street` | info | No change | **dismissed** |
| 27 | Weather / globals | `Weather.hide_beyond` not reset on a return to the menu | code | low | Dismissed (set at every build) | **dismissed** |

## What was not verified, and what is still open
- No frame rate or draw-call numbers were taken (software Vulkan). The Batcher now keeps meshes on different render layers apart, so the rooms add a small number of extra merged meshes (one set per material on the room layer); this was not counted.
- Blender is not installed in this environment, so `tools/blender/build_campus.py` and `campus.glb` were not changed or re-exported.
- The interiors were judged from screenshots with the room lamps only; I did not tune them against the Intel Arc iGPU. Ambient light still applies to the rooms (it cannot be set per room in Godot).
- The bus stop, the dark patches on the asphalt (item 25) and the saturated colours in shared `props.gd` are untouched.
- `hint_test` was run on cmr_l1 and cmr_l2, `weather_check` on its own level (krm_l1) only, and the spawn screenshots of krm_l1, krm_l2, krm_l3 and spr_l1 were compared with `main` (differences are the same size as the run-to-run noise from walking people).
