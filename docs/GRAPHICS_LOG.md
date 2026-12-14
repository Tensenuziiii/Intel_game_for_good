# Graphics log

## STATUS FOR HUMAN (read this first)

**Stopped at Loop 0. Nothing in the game looks different yet.** The loop needs a running Godot 4.8 to take screenshots and read FPS. This dev container has neither Godot 4 (only Godot 3 exists in its package list) nor Blender, and no GPU. So I did not guess any look, score or FPS.

**Done**
- `docs/STYLE_TARGET.md` written from the 14 reference images. A note was added: the goal is a *similar* look, not a copy (no real shop names, logos or readable sign text).
- `game/tests/graphics_poses.txt`: the 6 fixed camera poses (derived from code, not yet seen in a render).
- `tools/capture_poses.ps1`: captures all 6 poses at 1920x1080 on your laptop (written but **not tested**).
- `docs/ASSET_LICENSES.md` (empty, nothing downloaded) and this log. `docs/PERF_LOG.md` already exists and still has no measured numbers.
- F3 overlay now shows FPS, frame ms, draw calls and objects. F12 saves a screenshot (both done earlier, still **untested**).

**Needs from you (NEEDS HUMAN)**
1. Put the reference images in a `reference/` folder for study (they are gitignored on purpose, and I will never copy them into the game). I studied them from the zip you sent.
2. On the laptop, with Godot 4.8 installed, from the repo root in PowerShell:
   ```powershell
   git pull
   .\tools\capture_poses.ps1 -Godot "C:\Godot\Godot_v4.8-stable_win64_console.exe" -Out screenshots\baseline
   ```
   (Run `godot --headless --path game --import` once first.) Commit nothing from `screenshots/` (it is gitignored); send me the 6 PNGs.
3. For each pose, run the game, press F3, wait 10 s, and write down FPS, frame ms and draw calls into `docs/PERF_LOG.md`. High quality for `crowd_dense`, Medium for the rest.
4. Run the regression tests once (commands in the Stage 2 report) so we know they pass **before** any change.
5. Tell me the branch name to use. I stayed on `claude/sharp-fermat-xo8mxm` (the one this session may push to) instead of creating `graphics-loop`.

**Current scores:** not scored. Honest scoring needs the screenshots.

**3 best next steps once the baseline exists**
1. Lighting and sky: a low warm sun with short-range shadows, sky-based ambient light, and a warm haze. No assets, so it is cheap and gives the largest visual change.
2. Ground and wall materials: small tiling textures made by a script (dusty asphalt, stained plaster, old wood) with colour tint per shop.
3. Stall and cart models (Blender script into `game/assets/models/`), but only after the first two, because they need a pipeline and a Blender install.

## Scoring rubric (0 to 5 each; score from screenshots only)
lighting, ground materials, wall materials, stalls and props, clutter density, atmosphere, performance.

| Item | Baseline | Now |
|---|---|---|
| Lighting | not scored | |
| Ground materials | not scored | |
| Wall materials | not scored | |
| Stalls and props | not scored | |
| Clutter density | not scored | |
| Atmosphere | not scored | |
| Performance | not scored | |

## Facts from reading the code (not from screenshots)
- Sun has `shadow_enabled = false`; ambient comes from a flat colour; 2 omni lights; no textures; one reflection probe (rain only). See the Stage 1 audit.
- Anything that adds textured materials will cost draw calls, because `Batcher` only merges plain colour materials (`batcher.gd:_is_plain`).
- Mobile renderer support for directional shadows, reflection probes, fog and glow is expected, but **UNVERIFIED** on the Arc GPU. SSAO and volumetric fog should not be used on Mobile.

## Loop entries
(none yet)
