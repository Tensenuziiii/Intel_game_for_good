# Graphics log

## STATUS FOR HUMAN (read this first)

**Setup changed:** Godot 4.8 and Blender 4.0.2 are now installed in the dev container, and the game renders here with the Mobile renderer through software Vulkan (lavapipe). Screenshots are real. **FPS from this path is meaningless**, and per your instruction FPS is not tracked for now.

**Done:** Loop 0 (baseline shots of all 6 poses, rubric) and Loop 1 (sun shadows, kept). Tests: `flow_test`, `walk_check`, `hint_test` pass on krm_l1.
**Not done / blocked:** nothing blocked. No FPS numbers, so the performance score is not given. F3 and F12 are still untested by a human.
**3 best next steps:** (1) ground and wall textures, made by script, with colour tint per shop; (2) tone down the blown-out pale-yellow shop interiors and add depth to them; (3) stall and cart models from Blender scripts.

Capture the poses yourself with `GODOT=... tools/capture_poses.sh OUT_DIR [pose ...]` (Linux) or `tools/capture_poses.ps1` (Windows).

## Scoring rubric (0 to 5, from screenshots)

| Item | Baseline | After Loop 1 |
|---|---|---|
| Lighting | 1 (flat, no shadows, one soft gradient) | 2 (real sun shadows on road and people, still no light variation on walls) |
| Ground materials | 1 (flat brown, noise only when wet) | 1 |
| Wall materials | 1 (flat colour boxes) | 1 |
| Stalls and props | 2 (recognisable shapes, flat colour) | 2 |
| Clutter density | 2 | 2 |
| Atmosphere | 2 (warm haze good, rain view is the best shot) | 2 |
| Performance | not scored (FPS not tracked) | not scored |

## Facts from reading the code (not from screenshots)
- Ambient comes from a flat colour; 2 omni lights; no textures; one reflection probe (rain only).
- Anything that adds textured materials will cost draw calls, because `Batcher` only merges plain colour materials (`batcher.gd:_is_plain`).
- SSAO and volumetric fog are not available on the Mobile renderer; do not use them.

## Loop entries

**Loop 1 | Lighting: sun shadows | Why: every shot was flat; shadows give depth for the least cost and need no assets | Changed: new `game/scripts/world/lighting_presets.gd` (all sun and shadow numbers in one place), `street.gd` (uses it), `kit.gd` and `batcher.gd` (meshes now cast shadows; glowing or see-through groups do not) | FPS before/after: not measured (not tracked) | Scores before/after: lighting 1 to 2 | Kept**
- First try, sun lifted only to 26 degrees: the building shadows covered the whole road, so the street looked darker and muddier. Worse, so I changed it.
- Second try, sun at 45 degrees: crisp shadow bands across the road and a real shadow under the player. Better. Kept.
- Low quality has shadows off. Medium uses 2048 map and 42 m range. High uses 4096 and 60 m.
- Learned: a very low sun looks nice in a sky but is bad for shadows in a narrow street, because the tall buildings shade everything. Next: the shop interiors are still blown-out flat yellow, and walls and road still have no texture.
- Not checked yet: the dry shadows with rain mood (shadows fade with the sun's energy), and the High tier.
