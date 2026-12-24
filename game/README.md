# The game (Godot)

**Engine:** Godot **4.8-stable** (official build, GDScript). Renderer: **Forward+** on PC (SSAO and the quality tiers need it); falls back to OpenGL/Compatibility if Vulkan is missing. For a slower GPU start with `--rendering-method mobile` (no SSAO, otherwise the same look).
The streets, the campus and most props are built by code (primitives, flat colours) and by our own Blender scripts in `tools/blender/`. The people are Quaternius CC0 models (`assets/characters/`, used unchanged). Rain, footsteps and speech blips are made by code; the optional voice clips come from `tools/make_voices.py` (`docs/audio.md`). The front title panel uses the MIT-licensed widgets of godot-liquid-ui and the Bungee font (SIL OFL); see `assets/CREDITS_liquid_ui.md`. Every asset is listed in `docs/ASSET_LICENSES.md`.

## Run it

1. `python tools/sync_content.py` (copies `content/levels/*.json` into `game/data/levels/`; never edit those copies by hand).
2. Optional AI service: `python ai/mock_server.py` (or the real `python ai/server.py`). The game works without it.
3. Open `game/` in Godot 4.8 and press F5. The main scene is the map (`scenes/map_screen.tscn`).

Controls: **WASD** walk, **Shift** run, **mouse** look (click to capture), **E** talk, **N** notebook, **H** hint, **V** first/third person, **Esc** menu, **F3** demo overlay.

On phones and tablets, use landscape for the clearest view. The on-screen joystick moves, the right side swipes to look, and **Use / Talk**, **Notes**, **Hint**, **Lens**, **View**, and **Run** replace the keyboard controls. Dialogue supports the starter-question buttons or typing with the phone keyboard. The optional fight adds **Punch**, **Kick**, **Block**, **Run**, and **Pause** touch controls.

## How a level plays

Map -> pick a society -> level -> walk and talk -> events (rain) -> notebook -> "What is the real problem?" -> planning board -> results (score, MET/MISSED, advisor, unlock) -> map.

- Level files are the only content: `scenes/level_scene.tscn` is one reusable scene that builds the street, citizens, events and UI from the JSON.
- Looks and positions of each level live in `scripts/world/layouts.gd` (`LOOKS` per citizen id, one layout function per level). A level id with no layout falls back to the KR Market one, so new data still plays.
- Unlock chain is in `autoload/game_state.gd` (`UNLOCK_AFTER`) because the level files have no `next_level` field.
  The start screen shows two maps, KR Market and CMR IT College (`SOCIETIES`). One attempt at or above a
  level's `unlock_next_at` (100) opens the next: krm_l1 opens krm_l2 and cmr_l1, krm_l2 opens krm_l3, cmr_l1 opens cmr_l2 (inside the campus). The game starts on a title screen (PLAY, OPTIONS, QUIT) and then goes to the map.
- Citizens always "think" for at least 3 s before answering (`Settings.min_reply_seconds`), even scripted ones.
- **H / Hint button**: says the next step (who to talk to, what to watch, open the notebook), never the
  answer. Logic in `scripts/logic/hints.gd`.
- Both ends of every street have a ROAD CLOSED barricade at the edge of the walkable area, with a row of
  buildings beyond it, instead of an invisible wall into fog. Vehicles that drive in stay hidden until
  they are past it, and hidden props (the jam before the rain) have no collision.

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

```
# can the player reach everywhere, and every citizen? (optional PNG: green reachable, red closed off)
godot --path game --rendering-method gl_compatibility -s res://tests/walk_check.gd -- krm_l1 [map.png]
# the 3-second thinking pause and the Hint button
godot --path game --rendering-method gl_compatibility -s res://tests/hint_test.gd -- krm_l1
# nobody walks through a vehicle, a stall or a prop (the street's walkers, the crowd, and the people the level's events bring)
godot --path game --rendering-method gl_compatibility -s res://tests/vehicle_test.gd -- cmr_l2
# the conversation screen shows the same 3D character as the street, and the player is the Male Adventurer
godot --path game --rendering-method gl_compatibility -s res://tests/portrait_test.gd -- krm_l1
# show-a-clue, the Observation Lens, before/after street changes; the solution cutscene; the 24-hour preview
godot --path game --rendering-method gl_compatibility -s res://tests/mechanics_test.gd -- krm_l1
godot --path game --rendering-method gl_compatibility -s res://tests/cutscene_test.gd -- krm_l1
godot --path game --rendering-method gl_compatibility -s res://tests/ripple_test.gd
# campus: doors, the walk onto the field, people inside furniture, the camera in tight spots
godot --path game --rendering-method gl_compatibility -s res://tests/campus_check.gd -- cmr_l1
# boss fight rules (no level argument) and the title panel
godot --path game --rendering-method gl_compatibility -s res://tests/boss_rules_test.gd
godot --path game -s res://tests/title_test.gd
```

## Performance notes

- Static scenery is merged into vertex-coloured meshes (`scripts/world/batcher.gd`): draw calls per frame went from 2,390 / 2,033 / 2,001 / 1,636 to 359 / 364 / 263 / 249 (krm_l1 / krm_l2 / krm_l3 / spr_l1, measured with `tests/perf_probe.gd`; 80-125k triangles). No real-time shadows, no SSAO/SSR; fog and a little glow only.
- **Frame rate has not been measured on real hardware.** The test machine had no GPU (software OpenGL), so use F3 on the demo laptop and set Options > Graphics quality to Low if it is under ~30 fps.

## Not tested yet

Windows `.exe` export (the preset in `export_presets.cfg` is recognised and the `.pck` runs, but export templates were not available here), the Mobile renderer, sound (no audio device), the real OpenVINO model path, Windows "Power saving" graphics.
