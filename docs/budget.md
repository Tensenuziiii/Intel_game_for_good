# Budget (single source of truth)

Target machine: Intel Core Ultra iGPU laptop with the local 1.5B LLM loaded. **30+ FPS** on every tier. FPS only counts
when measured on that laptop; the cloud session runs on software Vulkan (llvmpipe), where draw calls, primitives and
video memory are valid and FPS is not.

## Limits

| Item | Limit | Status |
|---|---|---|
| Frame draw calls | <= 1,500 | ESTIMATE, refine after the laptop baseline |
| Visible triangles | <= 1.5 M | ESTIMATE |
| Hero asset (gate, flyover) | <= 15 k tris | |
| Building | <= 3 k tris | |
| Clutter item | <= 500 tris | no collision, or one simple box |
| Walkable lane | >= 2 m | |
| FPS, laptop, all tiers | >= 30 | to be measured (HUMAN) |
| Video memory | to be set after the laptop run | see "Findings" below: rain adds ~0.5 GB on Forward+ |

## Baseline (commit f28f6f6 + capture tools, `krm_l1`, layout `baseline`, software Vulkan)

Source: `docs/shots/baseline/metrics.json`, tables in `docs/look/00_baseline_tables.md`. "Primitives" is Godot's
`RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME` and is used as the triangle count.

| Renderer / tier | Weather | Draw calls (gate / flowers / street) | Primitives (gate / flowers / street) | Video MB |
|---|---|---|---|---|
| Forward+ Low | dry | 84 / 39 / 215 | 38 k / 52 k / 94 k | 126 |
| Forward+ Low | rain | 172 / 56 / 329 | 50 k / 66 k / 112 k | 126 |
| Forward+ Medium | dry | 104 / 42 / 288 | 47 k / 57 k / 114 k | 182 |
| Forward+ Medium | rain | 187 / 46 / 373 | 66 k / 76 k / 131 k | 682 |
| Forward+ High | dry | 125 / 42 / 309 | 56 k / 61 k / 123 k | 212 |
| Forward+ High | rain | 192 / 54 / 394 | 79 k / 91 k / 149 k | 712 |
| Mobile Medium | dry | 91 / 37 / 242 | 49 k / 57 k / 113 k | 148 |
| Mobile Medium | rain | 166 / 55 / 329 | 66 k / 80 k / 131 k | 411 |

Reading it:
- The current scene uses at most **394 draw calls and 149 k primitives** in any of the three views: about 26% of the
  draw-call budget and 10% of the triangle budget. There is room to add the clutter and crowd density the references show.
- Rain adds ~85 draw calls (umbrellas, splashes, spill and probe) and **~500 MB video memory on Forward+** (+263 MB on
  Mobile). That is the A3b reflection probe's cost on this build. It must be capped before the Low/Medium tiers
  (Phase 3 task: smaller probe or none on Low).
- Mobile uses fewer draw calls (242 vs 288 at CAM_STREET, dry) and less memory; its relative FPS cannot be judged here.
- Frame rates in `metrics.json` are software numbers and are not a speed result.

## What I need from HUMAN to finish the baseline (the numbers that count)

On the Intel laptop, with the LLM running (`python ai/server.py` or the mock), after `python tools/sync_content.py` and
opening `game/` once in Godot 4.8 so everything imports:

```
GODOT="C:/path/to/Godot_v4.8-stable_win64.exe" bash tools/run_capture_matrix.sh baseline_laptop baseline "forward_plus mobile"
```

(or run `res://tools/capture.tscn` by hand with `-- --label baseline_laptop --tier medium --weather dry`). Send me
`docs/shots/baseline_laptop/metrics.json`: its `fps` column is real there. If bash is not available, running the scene
once per tier and weather works the same.

## Final numbers (Phase 4, commit after `49190bd`; full detail in `docs/final_report.md` and `docs/final_tables.md`)

Forward+, software Vulkan, krm1_greybox, 4 cameras. Draw calls / primitives at CAM_STREET, the busiest ordinary view:

| Tier | dry | rain | video MB (dry / rain) |
|---|---|---|---|
| Low | 396 / 253 k | 483 / 268 k | 129 / 129 |
| Medium | 496 / 305 k | 562 / 324 k | 176 / 227 |
| High | 536 / 337 k | 602 / 365 k | 179 / 230 |

Peak: 602 draw calls (40% of 1,500), 365 k primitives (24% of 1.5 M). Rain used to add ~500 MB of video memory (reflection atlas); `reflection_count=4` cut it to ~50 MB.
FPS on the laptop: UNVERIFIED. Hero (gate): about 3 k triangles (limit 15 k).
