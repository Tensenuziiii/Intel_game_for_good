# The game (Godot)

**Engine:** Godot **4.8-stable** (official build, GDScript). Renderer: **Mobile** (falls back to OpenGL/Compatibility if Vulkan is missing).
All art and sound is made by code (primitives, flat colours, generated audio), so there are **no third-party assets** and nothing to list in `docs/ASSETS.md`.

## Run it

1. `python tools/sync_content.py` (copies `content/levels/*.json` into `game/data/levels/`; never edit those copies by hand).
2. Optional AI service: `python ai/mock_server.py` (or the real `python ai/server.py`). The game works without it.
3. Open `game/` in Godot 4.8 and press F5. The main scene is the map (`scenes/map_screen.tscn`).

Controls: **WASD** walk, **Shift** run, **mouse** look (click to capture), **E** talk, **N** notebook, **V** first/third person, **Esc** menu, **F3** demo overlay.

## How a level plays

Map -> pick a society -> level -> walk and talk -> events (rain) -> notebook -> "What is the real problem?" -> planning board -> results (score, MET/MISSED, advisor, unlock) -> map.

- Level files are the only content: `scenes/level_scene.tscn` is one reusable scene that builds the street, citizens, events and UI from the JSON.
- Looks and positions of each level live in `scripts/world/layouts.gd` (`LOOKS` per citizen id, one layout function per level). A level id with no layout falls back to the KR Market one, so new data still plays.
- Unlock chain is in `autoload/game_state.gd` (`UNLOCK_AFTER`) because the level files have no `next_level` field.

## Works without the AI service

`AiClient` times out after 8 s (chat) and 3 s (everything else). On failure citizens speak from their notes (`scripts/logic/local_rules.gd`) and plans are scored locally with the same points table. The game never claims a device that did not run a model: the F3 overlay shows what `/health` says (`SCRIPTED` for the mock) and "-" where a value is missing.

## Tests (all run headless, no GPU needed)

```
godot --headless --path game --import
# full automated playthrough: talk to everyone, wait for the rain, diagnose, place cards, submit, check score + unlock
godot --path game --rendering-method gl_compatibility -s res://tests/flow_test.gd -- krm_l1 shots perfect   # or: partial
# screenshots:  -s res://tests/screenshot.gd -- res://scenes/level_scene.tscn out.png 20 [setup.gd]
# draw-call count of a level: setup script res://tests/perf_probe.gd with SHOT_LEVEL=krm_l1
```

Use `xvfb-run -a` on a machine without a display. `flow_test.gd` prints PASS/FAIL lines and exits with the number of failures.

## Performance notes

- Static scenery is merged into vertex-coloured meshes (`scripts/world/batcher.gd`): draw calls per frame went from 2,390 / 2,033 / 2,001 / 1,636 to 359 / 364 / 263 / 249 (krm_l1 / krm_l2 / krm_l3 / spr_l1, measured with `tests/perf_probe.gd`; 80-125k triangles). No real-time shadows, no SSAO/SSR; fog and a little glow only.
- **Frame rate has not been measured on real hardware.** The test machine had no GPU (software OpenGL), so use F3 on the demo laptop and set Options > Graphics quality to Low if it is under ~30 fps.

## Not tested yet

Windows `.exe` export (the preset in `export_presets.cfg` is recognised and the `.pck` runs, but export templates were not available here), the Mobile renderer, sound (no audio device), the real OpenVINO model path, Windows "Power saving" graphics.
