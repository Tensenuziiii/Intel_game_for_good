# KR Market: final report (Phases 0 to 2 and 4)

**Phase 3 (weather) was not done.** The rain state in every table below still has the original milky grey grade. Everything else in the brief's order was done: references and baseline,
layout, three zones (Z1 gate, Z2 flower market, Z3 approach street) and the quality tiers.
**Real frame rate on the Intel laptop is UNVERIFIED.** This report was produced in a cloud session with a software Vulkan renderer (llvmpipe): draw calls, primitives and
video memory are valid, FPS is not. The command to get the real FPS is at the end.

![before and after](shots/final/grid_before_after.png)

*Left: the original wide street (baseline). Right: the final build, same cameras, dry, Medium tier.*

## What was built

| Phase | Result | Notes |
|---|---|---|
| 0 | Reference analysis, baseline, tools (`capture.tscn`, `look_stats.py`, `layout_check.gd`), contracts map | `docs/refs/01_analysis.md`, `docs/budget.md`, `docs/geo/contracts.md` |
| 1 | New layout for krm_l1: approach street, plaza, heritage gate, arched hall, flower market under a flyover | `docs/geo/phase1_layout.md`, `docs/geo/osm_comparison.md` |
| 2 Z1 | Gate with real proportions (arch, towers, clock, Kannada board), forecourt clutter, daylight grade | `docs/geo/z1_notes.md` |
| 2 Z2 | Flower market: flyover, trees, garland tarps with seated sellers, flower sacks, petals | `docs/geo/z2_notes.md` |
| 2 Z3 | Approach street narrowed to 11 m, worn 3-5 storey blocks, stalls, autos, lean-tos, crowd, cables | `docs/geo/z3_notes.md` |
| 3 | **Not done** | rain grade, 3 s tween: see "What is left" |
| 4 | Quality tiers, Forward+ default, reflection memory cap, this report | below |

## Quality tiers

| | Low | Medium | High |
|---|---|---|---|
| 3D render scale | 0.70 with FSR | 0.85 with FSR | 1.00 |
| Anti-aliasing | none | FXAA | MSAA 2x |
| SSAO (Forward+ only) | off (contact darkening from the wall overlay) | on, half resolution | on, full resolution |
| Glow | off | on | on |
| Sun shadow atlas | 1024 | 2048 | 2048 |
| Crowd impostors / sellers / scatter | 26 / 4 / 0.5x | 72 / 10 / 1x | 112 / 14 / 1.4x |
| Reflection probe in rain | off | on | on |

Settings live in `Settings.apply_quality` and `Street.apply_tier`. The grade (tone mapper, exposure, saturation, contrast, sun and sky colours) is **the same on every tier**:

| CAM_STREET, dry | L median | L std | L p2 | L p98 | Saturation |
|---|---|---|---|---|---|
| Low | 53.6 | 23.7 | 7.3 | 94.6 | 0.346 |
| Medium | 52.0 | 22.6 | 8.8 | 94.6 | 0.356 |
| High | 52.4 | 23.3 | 9.1 | 94.8 | 0.347 |

![tiers](shots/final/grid_tiers.png)

## Numbers vs budget (software Vulkan, Forward+)

Budget: draw calls <= 1,500; visible triangles <= 1.5 M (primitives are used as the triangle count).

| Tier | Weather | CAM_STREET draw calls / primitives | Busiest of the 4 cameras | Video MB |
|---|---|---|---|---|
| Low | dry / rain | 396 / 253 k and 480 / 268 k | 480 draw calls | 129 / 129 |
| Medium | dry / rain | 496 / 305 k and 562 / 324 k | 562 draw calls | 176 / 227 |
| High | dry / rain | 536 / 337 k and 602 / 365 k | 602 draw calls | 179 / 230 |

Worst case (High, rain, street): **602 draw calls (40% of the budget) and 365 k primitives (24%)**. Low saves about 20% of the draw calls and 17% of the triangles against Medium.
Full table, with the other cameras and the Mobile renderer: `docs/final_tables.md`.

**Video memory:** rain used to add about 500 MB on Forward+ (the reflection probe's atlas of 64 cube slots). Capping the atlas to 4 slots
(`reflection_count=4` in `project.godot`) brings it down to about +50 MB (176 -> 227 MB at Medium). This matters on a laptop where the iGPU shares memory with a 1.5B model.

## Look vs the targets (dry, Medium)

| Camera | L median (40-50) | L std (~21) | L p2 (6-15) | L p98 (82-94) | Saturation (~0.35) | Shadows / highlights |
|---|---|---|---|---|---|---|
| CAM_STREET | 52.0 (+4%) | 22.6 (+8%) | 8.8 | 94.6 (+1%) | 0.356 | cool (-1.7) / warm (+28.9) |
| CAM_FLOWERS | 47.6 | 20.9 | 13.6 | 83.9 | 0.376 (+7%) | neutral (+0.9) / warm (+19.5) |
| CAM_MARKET | 53.1 (+6%) | 19.7 (-6%) | 14.1 | 93.1 | 0.393 (+12%) | neutral (+1.9) / warm (+23.1) |
| CAM_GATE (facade close-up) | 64.2 | 17.4 | 21.2 | 89.2 | 0.362 | neutral (+0.8) / warm (+11.4) |

Every street and flower view is within 10% of the target except the market lane's saturation (+12%, flowers) and the gate close-up, which is above the
median target on purpose (ref 03 itself measures median 64.8). Shadows are cool in the wide street view; under the flyover and inside the facade shadows the warm sun does not reach,
so shadow b* is near zero there.

## Renderer

`project.godot` now defaults to **Forward+** (you said the game runs on a PC): SSAO, FSR scaling and the tiers need it. The Mobile renderer is one flag away
(`--rendering-method mobile`). On the software renderer it uses about 5% fewer draw calls and 25-30% less video memory (Medium dry street: 472 vs 496 draw calls; 130 vs 176 MB).
It has no SSAO. **Which is faster on the Intel iGPU is UNVERIFIED**: run the capture on the laptop with both and pick by FPS.

## Gameplay contracts

`tools/layout_check.gd` (physics-based, since the project has no navmesh) passes all 14 checks on the final build (`docs/geo/layout_check_final.txt`): spawn, Lakshmi, Suresh and Ravi
reachable within talk range, the waste heap and clogged drain reachable, a 2 m wide route from the street through the plaza, the gate arch, the hall and the flower market, a sealed world, and the
flood and jam objects present. The rain timer, notebook, fix board and scoring were never touched. Every design change is in `docs/geo/changes.md` (what, why, contracts affected, how verified).

## What is left (in priority order)

1. **Real FPS on the Intel Core Ultra laptop with the LLM loaded**, per tier and renderer. This is the only way to confirm 30+ FPS. The command is below.
2. **Phase 3, weather.** The rain grade is a milky wash (street: saturation 0.22 vs 0.36 dry, contrast L std 16 vs 23). The brief asks for saturation -10%, contrast -5%, sun -40%, a grey-blue sky,
   wet ground roughness 0.2-0.35, and a 3 s tween between the two states.
3. Check the Kannada board spelling (`ಶ್ರೀ ಕೃಷ್ಣರಾಜೇಂದ್ರ ಮಾರುಕಟ್ಟೆ`) and the shop-name translations in `street.gd` (`SHOP_NAMES_KN`).
4. The market photos (`docs/refs/markets/`, via `python tools/get_market_refs.py`): not available to the cloud session.
5. Levels 2 and 3 still use the old street. They need the same treatment, with their own contracts (van, service lane, spill, pooled water).
6. Close-range crowd figures and the seated pose are stiff; vans, trucks and hanging signs are missing from the street.

## Reproduce

```
python tools/sync_content.py
GODOT=/path/to/godot tools/run_capture_matrix.sh final_laptop krm1_greybox "forward_plus mobile"   # on the laptop, real FPS in docs/shots/final_laptop/metrics.json
python tools/summarize_shots.py final_laptop
python tools/make_grid.py
godot --headless --path game -s res://tools/layout_check.gd -- check krm_l1                      # contracts
```
Assets: only the Noto Sans Kannada font (SIL OFL, approved exception, `docs/ASSETS.md`); everything else is code. No real brands; the photos in `docs/refs/` are references only and are not tracked.
