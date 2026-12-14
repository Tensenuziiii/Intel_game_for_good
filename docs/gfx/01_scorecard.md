# Phase 2 – Scorecard, 0-3 per layer

**Scale:** 0 = absent, 1 = placeholder, 2 = recognisable but generic, 3 = a Bengaluru player says "that's KR Market".
**Caveats (read first):**
- `docs/refs/` does not exist, so scores are **provisional**: judged against the PRD/README and general knowledge of KR Market in monsoon, not against photos. Re-score when photos land.
- FPS costs are **estimates (est.)** from how Godot's Mobile renderer generally behaves on an Intel iGPU. Nothing was measured; no Godot or GPU here. Format: Low / Med / High delta in ms-per-frame-ish terms: `~0` = under 0.3 ms, `S` ~0.3-1 ms, `M` ~1-3 ms, `L` > 3 ms.
- Hours = one developer, includes the Low/Med/High toggle and a before/after capture.
- Licence rule: CC0 or MIT only. Where a gap needs third-party art, that is flagged `LIC`.

Summary table (details below):

| # | Layer | Score now | Biggest single gap |
|---|---|---|---|
| 1 | Render & post | 1.5 | warm-dusk grade for a rain scene; no AA beyond MSAA-High |
| 2 | Light & sky | 1 | no overcast sky, no shadows, only 2 real lights, nothing reflects shop light |
| 3 | Materials | 0.5 | every surface is a flat colour; wet look is one roughness number |
| 4 | Objects/props | 1.5 | good coverage, but shapes are boxes/spheres; no Kannada signs, no flyover |
| 5 | People | 1 | 5-7 line-walkers; no crowd, no idle variety |
| 6 | Interaction feel | 1 | text prompt only; no focus highlight, no camera ease, no inspect |
| 7 | Sound | 1 | two 2D loops; no spatial sound, no footsteps, no reverb |
| 8 | Weather & time | 1.5 | rain streaks exist; no splashes, puddles just fade in |
| 9 | UI in-world | 1 | name tags and a bobbing sphere; `docs/ui/` absent |

---

## 1. Render & post - **1.5 / 3**

**Now.** Mobile renderer (`game/project.godot:54`). Filmic tonemap, exposure 1.05 (`street.gd:221-222`); glow with HDR threshold 1.05 (`:227-230`); saturation 1.12 / contrast 1.06 (`:231-233`); exponential fog 0.010-0.013 dry, 0.028 rain (`:225,25`). AA is MSAA 2x on High only; render scale 0.70/0.85/1.0 (`settings.gd:112-122`). No SSAO/SSR (not offered by Mobile, UNVERIFIED vs 4.8 docs), no TAA/FXAA.
**Gap.** Saturation boost + warm glow suit a sunset postcard, not a grey monsoon street. On Low/Med there is no AA at all, so wires, string lights and 0.03 m tile seams (`street.gd:86-87`) will shimmer - the wires are 0.02 m thick (`props.gd:275`).
**Fix.** (a) Per-mood grade: lower saturation and contrast in `RAIN_MOOD`, slightly cooler white balance, gentle vignette via `adjustment` or a `CanvasLayer` quad. (b) Try AgX vs Filmic as an A/B (AgX availability in 4.8: UNVERIFIED, check `Environment.TONE_MAPPER_*` in the editor). (c) Low/Med: `Viewport.screen_space_aa = FXAA` (exists in Godot 4.x; confirm in 4.8) instead of nothing. (d) Glow off on Low.
**Cost** 2 h. **FPS** ~0 (grade), S for FXAA. **Realism gain** high for hours spent.

## 2. Light & sky - **1 / 3**

**Now.** `ProceduralSkyMaterial` (`street.gd:206-214`), four hand-set moods, all warm (`:14-23`). One sun, **shadows off** (`:240`). Exactly 2 `OmniLight3D` in the game (`props.gd:253`, used at `street.gd:201`). Shop interiors and string lights are emissive meshes that light nothing (`street.gd:136`, `props.gd:287`). Blob shadows under people (`kit.gd:124`). No `ReflectionProbe`, `LightmapGI`, `VoxelGI`.
**Gap.** An overcast monsoon sky is flat, bright and soft; here the sky is a gradient with a visible sun disc (`sun_angle_max = 6`, `:212`). With the sun at 0.28 energy in rain (`:25`) the scene is lit almost only by ambient, so forms go flat. Wet roads should show streaked reflections of shop glow; here they can only reflect the procedural sky.
**Fix.** (a) Overcast preset: reduce sky contrast, larger `sky_curve`, sun energy and disc down. (b) One `ReflectionProbe` over the road, updated once (not every frame), Medium/High only; supported by Mobile (UNVERIFIED for 4.8 box-projection quality). (c) 4-6 fake "shop light spill" quads (additive, unshaded) on the wet road in front of shop openings instead of real lights. (d) Sun shadow: 1 split, 40 m, High only. (e) LightmapGI: **skip** - the world is built at runtime from code, baking would need a scene export pipeline.
**Cost** (a) 1 h, (b) 2 h, (c) 2 h, (d) 1 h. **FPS** (a) ~0, (b) S, (c) ~0 (+ some overdraw), (d) M-L on iGPU.
**Realism gain** (a)+(c) high; (b) medium; (d) low under overcast.

## 3. Materials - **0.5 / 3**

**Now.** Every surface is `Kit.mat(colour, roughness)` (`kit.gd:8-25`); no textures, no shaders, no normal maps. `Batcher` bakes colour into vertices (`batcher.gd:1-8`) which is why draw calls dropped from ~2,390 to 359 (README). Wet look = `road_mat.roughness 0.92 -> 0.22` and a darker albedo (`street.gd:265-267`); 9 alpha discs as puddles (`:290-310`). No decals, no wear, no stains.
**Gap.** Concrete, asphalt, tarp, tin, wood and sack all read as identical clean plastic. No grime at wall bases, no tyre marks, no petals, no posters. A puddle is a perfect dark disc with hard edges.
**Fix (cheapest first).**
 1. **Procedural wet-road shader** (`ShaderMaterial` on `road_mat` only): world-space noise as puddle mask, darker albedo + roughness ~0.05 inside puddles, a scrolling ripple normal. No textures, so no licence issue. Rain amount `a` becomes a uniform. Replaces the 9 discs.
 2. **Triplanar grime** shader for pavement and building bases (noise only).
 3. **Tiled CC0 PBR** (ambientCG / Poly Haven, both CC0) for asphalt, concrete, tin: `LIC` ok but add to an assets list; breaks vertex-colour batching for those meshes (draw calls up, est. +10-25).
 4. **Decals** (`Decal` node, Mobile supports, 8-16 max): oil stains, petals near the flower stall, posters on walls. Textures can be generated by code.
**Cost** 1: 4 h; 2: 3 h; 3: 6 h; 4: 3 h. **FPS** 1: S, 2: S, 3: M (more draws + texture bandwidth), 4: S.
**Realism gain** 1 very high; 3 high; 2 and 4 medium.

## 4. Objects / props - **1.5 / 3**

**Now.** Broad prop set in `props.gd`: stalls with awnings and hanging garlands (`:66`), carts with umbrella (`:135`), autos, vans, tempo, scooters, lamp posts, poles, wires with sag, string lights, drain grates, manholes, bins, crates, sacks, stools, waste heap, bus stop. Heritage-style gate with marigold bunting (`layouts.gd:59-72`). Sacks = 4 squashed spheres (`props.gd:337-345`). Shop signs `Label3D`, English only (`street.gd:29-32,143`); no Kannada string exists in the repo. No flyover, no goods carriers (handcarts exist as `cart`). No `MultiMeshInstance3D`, but static merging is done (`batcher.gd`). Colliders on most props.
**Gap.** Silhouettes: sacks should be slumped, tied at the neck, stacked; tarps should sag and be weighted with bricks/ropes; flower heaps should be mounds of coloured cones, not boxes. Bilingual signboards are the cheapest "this is Bengaluru" signal and are missing. KR Market's flyover is the most recognisable landmark and is absent (landmark, treat respectfully; no brands).
**Fix.** (a) Kannada + English signs (needs a font: Noto Sans Kannada is **OFL, not CC0/MIT** -> `LIC` decision needed; default Godot font fallback for Kannada glyphs: UNVERIFIED). (b) Better sacks/tarps/flower mounds from existing primitives via a small vertex-displaced mesh, still merged by `Batcher`. (c) Flyover: one long box deck + pillars at the far end of the street, built from primitives, no collision. (d) `MultiMesh` for the 44 tile seams, 26 lane dashes, string-light bulbs (they already merge, so gain is small; **low priority**).
**Cost** (a) 3 h + decision, (b) 2 h per prop family, (c) 3 h, (d) 2 h. **FPS** ~0-S (all merged). **Realism gain** (a) very high, (b) medium-high, (c) high for recognition.

## 5. People - **1 / 3**

**Now.** Primitive-built `Person` with limb pivots swung by `sin()` (`person.gd:205-234`), breathing, "talking" arm gesture, head follows the player within 7.5 m (`level_scene.gd:364-367`; this already satisfies "NPC turns head"). 5-7 background walkers per level on a straight pavement line (`layouts.gd:82-106`, calls `:158,205,237,289`), fixed count regardless of quality. Vendors stand at stalls (`layouts.gd:_bg_vendor`). Accessories incl. garland, towel, bag (`person.gd:7`). No `AnimationTree`, no `NavigationAgent3D`.
**Gap.** KR Market is dense: people squeezed between stalls, carrying loads on heads, bargaining, sorting flowers. Here the street feels empty, and walkers pass through each other and through stall fronts without avoidance.
**Fix.** (a) Crowd zones: a list of rectangles with density per zone; walkers pick lanes inside zones; count scaled by `Settings.density()` (Low 0.35). (b) 3-4 idle poses on the existing rig (sort flowers, bargain, head-load) by setting limb rotations in `_process`; no AnimationTree needed. (c) Far crowd (> 18 m) as simple billboards/low-res blobs. (d) `NavigationAgent3D` avoidance: **defer** - needs a navmesh from runtime code; large effort for a 52 m street.
**Cost** (a) 3 h, (b) 4 h, (c) 3 h, (d) 8 h+. **FPS** each person is a few merged draws (`person.gd` uses `Batcher.merge_direct`); doubling to ~15 people est. +20-40 draws = S-M. Billboards win it back.
**Realism gain** (a) high, (b) medium, (c) neutral/perf, (d) low.

## 6. Interaction feel - **1 / 3**

**Now.** Nearest NPC inside `TALK_RANGE = 3.7` (`level_scene.gd:25,357`) sets a plain screen-space `Label` "E   Talk to X" (`:373`). Bobbing amber sphere above unspoken NPCs (`:131,362-363`). Name `Label3D` always visible, `no_depth_test` (`:117-130`). Dialogue is a UI panel; the camera does not move. No focus highlight, no inspect mode, no clue objects in the world (clues come from dialogue and timed events only). Sound feedback: `Sfx.play("click"/"chime")` exist (`sfx.gd:73-79`); whether every action calls them: UNVERIFIED.
**Gap.** No visual response in the world when you get close; no sense of "I'm looking at this".
**Fix.** (a) Focus highlight: fresnel/outline `next_pass` material toggled on the nearest NPC (cheap; ~2 extra draws). (b) World-anchored prompt (`Label3D` billboard above the head replaces the HUD text). (c) Camera ease: tween `SpringArm3D` length/FOV and a slight pivot offset on dialogue open/close (`player.gd:43-57`). (d) 100 ms feedback audit: click sound + UI pulse on E. (e) Inspect mode: **later**, needs a new gameplay concept (clue objects) - out of scope per "don't touch gameplay".
**Cost** (a) 2 h, (b) 1 h, (c) 2 h, (d) 1.5 h. **FPS** ~0. **Realism/demo gain** high for demo (judges see it immediately).

## 7. Sound - **1 / 3**

**Now.** All audio is synthesised at runtime (`sfx.gd:2`): one filtered-noise rain loop and one noise "murmur" loop as 2D `AudioStreamPlayer`s on Master (`sfx.gd:16-17,42-52`), 6 one-shot voices (`:18-22`), sine tones for UI and honk (`:73-79`). No `AudioStreamPlayer3D`, no custom buses, no reverb, no footsteps, no vendor calls, no language texture.
**Gap.** Everything is non-positional and the same everywhere. A market's sound changes as you move: calls near a stall, honks from the road, drumming on a tarp near awnings, echo under a flyover.
**Fix.** (a) `AudioStreamPlayer3D` for 3-4 placed loops (murmur at the stall cluster, rain-on-tarp near awnings, a distant honk scheduler) with distance falloff. (b) Footstep tick tied to `walk_amount` and surface (pavement vs road, wet vs dry) from generated noise. (c) Buses: `Ambience`, `SFX` with a reverb effect for the flyover zone (needs the flyover). (d) Vendor calls / Kannada-Tamil-Hindi voice samples: **cannot be synthesised honestly** and recording/using voices needs CC0 recordings `LIC` - UNVERIFIED availability; defer.
**Cost** (a) 3 h, (b) 2 h, (c) 2 h, (d) n/a. **FPS** ~0-S (CPU mixing; the LLM shares the CPU, keep voice count <= 8). **Realism gain** high for (a)+(b), medium for (c).

## 8. Weather & time - **1.5 / 3**

**Now.** `GPUParticles3D` rain, 2,200 x density drops, 0.9 s life, box-shaped streaks, follows the player (`weather.gd:21-47`, `level_scene.gd:310`). Wet transition: tween of mood over 4-8 s (`weather.gd:49-57`, `street.gd:249-270`). Flood box rises (`weather.gd:89-96`). Manhole lid pops and a pool grows (`weather.gd:138-149`). Fog density doubles in rain (`street.gd:25,261`).
**Gap.** No impact: drops vanish before the ground, no ripples on puddles, no splashes on stall roofs. Puddles are fixed-size discs that fade in (`street.gd:268-270`) instead of growing as rain continues. Rain density only varies with quality, not with the event's intensity (drizzle vs downpour).
**Fix.** (a) Splash sprites: a second small `GPUParticles3D` (flat quad, 0.15 s) near the player at ground level; Low = off. (b) Puddle growth: scale and alpha over `elapsed` since rain start, combined with the road shader mask from layer 3. (c) Drizzle vs downpour presets: `amount`, `velocity`, fog. (d) Wet-to-dry transition after rain stops (road roughness back over 20 s, already half-implemented in `rain_on(false)`).
**Cost** (a) 2 h, (b) 2 h, (c) 1 h, (d) 1 h. **FPS** (a) S (overdraw), others ~0. **Realism gain** (a) high, (b) high.

## 9. UI in-world - **1 / 3**

**Now.** `docs/ui/` does not exist. HUD style lives in `autoload/ui.gd` (SAFFRON accent used at `level_scene.gd:_toast`). In-world UI is limited to NPC name tags and the bobbing marker (`level_scene.gd:117-131`).
**Gap.** Unknown without a UI spec; the Label3D tags look like game UI pasted on a street rather than something painted on a signboard.
**Fix.** After layer 6: style name tags as small hanging cloth/painted-board plates, fade by distance. Defer until `docs/ui/` or a UI direction exists.
**Cost** 2 h. **FPS** ~0. **Gain** medium.

---

## Cross-cutting prerequisite

**P0 - Graphics toggle table.** There is no per-feature Low/Med/High mechanism (`settings.gd:9-13,112-122` only handle MSAA/scale/rain). Every item above needs one. Add a single `Settings.gfx(feature) -> int` table (a `Dictionary` of feature -> [low, med, high]) and a `quality_changed` listener. ~1 h, no visual change, no gameplay/save impact (settings.json already stores `quality`).
