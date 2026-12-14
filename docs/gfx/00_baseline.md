# Phase 1 – Baseline (no code changed)

Status: **inventory complete; numbers NOT captured.** This container has no Godot binary and no GPU, so every FPS / VRAM cell is `UNVERIFIED` and is left blank on purpose. Draw-call figures below are the ones already measured by the team (README), not by me.

## 0. Things the brief assumed that do not exist in the repo

| Brief says | Reality |
|---|---|
| Read `.github/copilot-instructions.md` | File does not exist (`.github/` is absent). |
| Compare against `docs/refs/` | Folder does not exist. **There are no reference photos.** Every "gap vs refs" in Phase 2 is therefore judged from the PRD/README and my own knowledge of KR Market, and is marked provisional. |
| `project.godot` at repo root | It is at `game/project.godot`. Engine tag `4.8`, feature `Mobile` (`game/project.godot:15`). |
| "NPC scenes", "materials", "props" as assets | Nothing is an asset. The whole world is code: primitives with flat colours (`game/scripts/world/kit.gd:8-25`), generated audio (`game/autoload/sfx.gd:2`). No `.glb`, `.png`, `.ogg`, `.gdshader` or `.tres` exist anywhere in `game/`. |

**Ask:** please drop 8-12 photos (street, Lakshmi-type flower stall, sacks, wet road, junction, wires, signboards) into `docs/refs/` with a one-line caption each. Without them I cannot honestly score "matches reference".

## 1. Renderer and project settings

| Item | Value | Evidence |
|---|---|---|
| Renderer | **Mobile** (Vulkan/D3D12 clustered-forward-lite); README says it falls back to Compatibility | `game/project.godot:54` `renderer/rendering_method="mobile"`; `game/README.md:3` |
| Windows driver | d3d12, fallback OpenGL3 | `game/project.godot:52` |
| Physics | Jolt | `game/project.godot:48` |
| Stretch | `canvas_items`, `expand`, 1280x720 | `game/project.godot:35-36` |
| Anti-aliasing | MSAA 2x on High only; none on Low/Medium | `game/autoload/settings.gd:112-122` |
| 3D render scale | 0.70 / 0.85 / 1.00 (Low/Med/High) | `game/autoload/settings.gd:116-122` |
| What "quality" controls | **Only** MSAA, render scale, and rain particle count (`Settings.density()` -> `weather.gd:23`). Nothing else is toggled. | `grep Settings.quality\|density` -> only `level_scene.gd:68,76,88` |

Consequence for the hard limit "every visual feature must have a Low/Medium/High toggle": the scaffolding for per-feature toggles does not exist yet. It is the first small change in the plan (see `02_plan.md`, item P0).

## 2. Inventory (where each thing lives)

**Environment / post** - built per level in `street.gd:_environment` (`game/scripts/world/street.gd:205-246`)
- `WorldEnvironment` with `ProceduralSkyMaterial` (`:206-214`), ambient from colour not sky (`:218-220`).
- Tonemap **Filmic**, exposure 1.05 (`:221-222`). Fog on, density 0.010-0.013, 0.028 in rain (`:223-226`, `:25`).
- Glow on: intensity 0.55, bloom 0.08, HDR threshold 1.05 (`:227-230`). Adjustment: saturation 1.12, contrast 1.06 (`:231-233`).
- No SSAO, SSR, SSIL, volumetric fog, DOF, TAA/FXAA. (Mobile renderer does not offer SSAO/SSR/SDFGI per the Godot 4 renderer feature table - UNVERIFIED against the 4.8 docs because no network docs access here.)

**Lights** - exactly 3 light nodes in the whole game (`grep` result)
- 1x `DirectionalLight3D`, `shadow_enabled = false` (`street.gd:237-243`). Per-level time-of-day presets in `MOODS` (`street.gd:14-23`), all four are warm dusk/daylight; `RAIN_MOOD` lerp target (`street.gd:24-25`, `apply_rain_mood :249-270`).
- 2x `OmniLight3D` (lamp posts, `i % 2 == 0` of 4) range 9, energy 1.4, no shadow (`props.gd:252-261`, `street.gd:200-202`).
- Shop "glow" and string lights are **emissive boxes/spheres, not lights** (`street.gd:136`, `props.gd:287`).
- No `ReflectionProbe`, `LightmapGI`, `VoxelGI`, `Decal`.

**Materials** - `Kit.mat()` returns cached `StandardMaterial3D` keyed by colour/roughness/emission (`kit.gd:8-25`). Zero textures, zero `ShaderMaterial`.
- `Batcher.merge_static()` bakes plain materials to vertex colour and joins meshes per 16 m street slice (`batcher.gd:1-8,17-24`), called at `level_scene.gd:86`. Any textured/shader material would take the non-plain branch (`batcher.gd:97-99`) - works, but breaks that group's merging.
- Wet road: one shared `road_mat`; rain tween lerps roughness 0.92->0.22 and albedo to `#23252b` (`street.gd:265-267`). Puddles: 9 alpha cylinders that fade in (`street.gd:290-310`, `:268-270`). Flood: one alpha box that rises (`street.gd:273-288`, `weather.gd:89-96`).

**Props** - `game/scripts/world/props.gd` (390 lines): stall, cart, auto, van, truck, tempo, scooter, lamp_post, elec_pole, wire, string_lights, drain_grate, manhole, bin, crate_stack, sacks, stool_set, heap, scatter, bus_stop. Heritage-style gate with marigold bunting: `layouts.gd:59-72`. Sacks = 4 squashed spheres + one box collider (`props.gd:337-345`). No `MultiMeshInstance3D` anywhere (Batcher merges instead). No flyover. Shop signs are **English only** `Label3D` (`street.gd:29-32,143`); no Kannada string exists in the repo.

**People** - `Person` is a primitive-built rig with limb pivots driven by `sin()` in `_process` (`person.gd:205-234`): walk swing, breathing, "talking" gesture, head follows player within 7.5 m (`level_scene.gd:364-367`). No `AnimationTree`/`AnimationPlayer`, no `NavigationAgent3D`. Background walkers: 5-7 per level, straight line on the pavement, fixed count (`layouts.gd:82-106`, calls at `:158,205,237,289`) - not scaled by quality.

**Interaction** - proximity only: nearest NPC within `TALK_RANGE`, prompt is a plain `Label` "E   Talk to X" (`level_scene.gd:354-379`), bobbing amber sphere marker above unspoken NPCs (`:131,362-363`), name `Label3D` (`:117-130`). No outline/highlight, no camera ease, no inspect mode. Clues come only from dialogue or timed events.

**Audio** - generated at runtime (`sfx.gd`): one rain loop and one murmur loop as **2D** `AudioStreamPlayer`s on Master (`sfx.gd:16-17,42-52`), 6-voice one-shot pool (`:18-22`), tones for click/chime/honk (`:73-79`). No `AudioStreamPlayer3D`, no custom buses, no reverb, no footsteps. Master volume only (`settings.gd:99-100`).

**Rain** - one `GPUParticles3D`, `amount = max(200, 2200*density)`, lifetime 0.9 s, 0.014x0.5x0.014 m unshaded alpha boxes, follows the player at +11 m (`weather.gd:21-47`, `level_scene.gd:308-310`). No splash particles, no ripples.

**Cameras / existing measuring tools**
- Player camera: `SpringArm3D` 4.4 m third person or first person, fov 68, far 140 (`player.gd:43-57,88`).
- `tests/shot_pose.gd` poses the camera from `POSE="x,z,yaw_deg,pitch_deg,dist"`; `tests/screenshot.gd` saves a PNG; `tests/perf_probe.gd` prints draw calls / primitives / objects (`perf_probe.gd:11-13,46`); F3 overlay shows live FPS (`demo_overlay.gd:123`).

## 3. Fixed camera spots (proposed - no "junction" exists in code, UNVERIFIED which one you mean)

Level `krm_l1`. Yaw convention from `player.gd:60` (`yaw = atan2(-face.x, -face.z)`); +X = -90 deg, +Z (towards the south pavement) = 180 deg.

| # | Spot | POSE (`x,z,yaw,pitch,dist`) | Basis |
|---|---|---|---|
| A | Street start | `-20,0.5,-90,-10,4.4` | spawn `layouts.gd:159` returns spawn `(-20,0,0.5)` facing +X |
| B | Lakshmi's stall | `-8,3.0,180,-8,3.5` | stall at `(-8,0.12,6.2)`, Lakshmi at `(-8,0.12,7.1)` (`layouts.gd:128-129`) |
| C | Junction | `18,0,-90,-8,4.4` | looks at the KR Market gate at x=25 (`layouts.gd:125`) with the auto stand and jam queue (`:108-122,138-139`) |

Run (editor-free screenshot, software GL, from `game/README.md`):
```
SHOT_LEVEL=krm_l1 POSE="-20,0.5,-90,-10,4.4" HIDE_UI=1 \
xvfb-run -a godot --path game --rendering-method gl_compatibility --rendering-driver opengl3 \
  -s res://tests/screenshot.gd -- res://scenes/level_scene.tscn docs/gfx/shots/baseline_A.png 20 res://tests/shot_pose.gd
```
For raster-cost numbers use `res://tests/perf_probe.gd` as the setup script (it also fires events, so it shows the rainy state).

## 4. Numbers

Hardware for all rows: **UNVERIFIED / to be filled on the target laptop with the 1.5B LLM running** (`ai/server.py`), quality = Medium, 1280x720, F3 overlay on.

| Metric | A Street start | B Lakshmi's stall | C Junction |
|---|---|---|---|
| FPS Low (30 target) | | | |
| FPS Medium (60 target) | | | |
| FPS High | | | |
| Draw calls (Debugger -> Monitors -> Video) | | | |
| Primitives | | | |
| VRAM / video mem used | | | |
| Frame time CPU vs GPU | | | |

Already-measured reference (software OpenGL, **not a speed test**), from `game/README.md` "Performance notes": draw calls per frame **359 / 364 / 263 / 249** for krm_l1 / krm_l2 / krm_l3 / spr_l1 after batching (2,390 / 2,033 / 2,001 / 1,636 before), 80-125k triangles. README states frame rate has not been measured on real hardware. I did not re-run it.

How to capture in the editor, once per spot, dry and after the drizzle event (F9 = `debug_skip_event`, `settings.gd:38`):
1. Open `game/` in Godot 4.8, F5, pick KR Market level 1, press F3.
2. Move to the spot (or use `shot_pose.gd`), wait 10 s, read FPS (average over 10 s).
3. Debugger -> Monitors: note Draw Calls, Primitives, Video Mem. Repeat for Low and Medium via Options -> Graphics.

## 5. Screenshots list (none taken yet)

`docs/gfx/shots/baseline_{A,B,C}_{dry,rain}_{low,med,high}.png` - 18 files. Plus one reference-photo-matched crop per spot once `docs/refs/` exists.

## 6. Open points

1. No reference photos (above).
2. No GPU/Godot in this environment, so no FPS/VRAM. All Phase 2 FPS costs are estimates (`est.`), not measurements.
3. "Assets: CC0 or MIT only" vs Kannada signage: the usual free Kannada fonts (Noto Sans Kannada) are SIL OFL, not CC0/MIT. Needs your decision (see plan).
