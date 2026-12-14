# Zone Z1: the gate (Phase 2)

Captures: `docs/shots/z1/` (medium tier, Forward+, software Vulkan: FPS invalid). Numbers: `docs/shots/z1/metrics.json`.
Contracts: `docs/geo/layout_check_z1.txt` (ALL PASS, same 14 checks as Phase 1).

## a) Shape
`game/scripts/world/krm_gate.gd`. Proportions follow ref 03: symmetrical red-brick facade (18 m, three storeys of 4.6 / 3.2 / 3.2 m),
white horizontal bands and corner quoins, twin 11 m towers with tiled pyramid roofs, finials and iron crosses, a curved clock gable,
a round-arched entrance (3.6 m wide, 4.4 m high) with a white moulding, 11 arched windows and 2 barred windows,
the English panel "SRI KRISHNARAJENDRA MARKET" and the teal Kannada board `ಶ್ರೀ ಕೃಷ್ಣರಾಜೇಂದ್ರ ಮಾರುಕಟ್ಟೆ` (Noto Sans Kannada, OFL,
see `docs/ASSETS.md`), a candy-striped flag pole with a red and yellow flag, and two notice boards (invented wording).
Five barrel-vault roof bays run behind it along the hall. Scale checks: person 1.65 m, auto 2.6 m, storey 3.2-4.6 m, entrance 4.4 m.
**Triangles: 1,336 in the custom meshes, plus an estimated 1.7 k of merged box detail, about 3 k in total (budget 15 k).**
HUMAN: please check the Kannada board spelling.

## b) Clutter and crowd
- `scatter.gd`: MultiMesh scatter in the forecourt: blue tarps (7), umbrellas (8), crates (9), flower sacks (7) at Medium, scaled 0.5x / 1x / 1.4x by tier. One draw
  call per kind, no collision, kept clear of stalls, NPCs and the 2 m lanes to the arch and to the flower market. Every mesh is under 500 tris.
- Two flower stalls along the gate wall with vendors against the wall; a veg cart; three invented blue municipal sign poles.
- `crowd.gd`: the pill figures are gone. Each impostor now has two legs, a torso with arms, a head and a hair cap (4 multimeshes, plus umbrellas
  in rain). Counts: 20 / 52 / 84 by tier. Height varies +-7%.
- Not done yet: yellow-green autos (the current auto prop has one body colour), handcarts in the lane, goods carriers with loads, overhead wires
  at the gate. These move to Z3 with the street.

## c) Look
`krm_world.gd` `MOOD` and `_look`: daylight with a warm sun (48 deg, 40 deg yaw) against a cool sky and ambient, ACES tone mapping at exposure 0.68, saturation 1.28 and
contrast 1.08, soft sun shadows on every tier (atlas 1024 / 2048 / 2048), SSAO on Medium and High where the renderer is Forward+,
glow 0.25, light cool fog (0.004). Matte materials (roughness 0.9). Wear from g1: a grime overlay on the gate and street facades (vertical streaks and a
dirty base). A/B of tone mappers (dry CAM_STREET): Filmic median 63 / std 19.9 / p2 25, ACES 62.5 / 23.6 / 15.5, AGX 49.8 / 17.5 / 16.5. ACES kept for contrast.

## d) Verify: Z1 results against the targets

| Camera | L median (40-50) | L std (~21) | L p2 (6-15) | L p98 (82-94) | Sat (~0.35) | Shadow b* / highlight b* |
|---|---|---|---|---|---|---|
| CAM_STREET (gate at the end of the street) | **50.0** | 23.9 (+14%) | **7.8** | 96.6 (+3%) | **0.358** | -2.6 / +25.9 (cool / warm) |
| CAM_FLOWERS (Z2 area) | **47.8** | **19.1** | **10.9** | 68.0 (Z2: no sky or highlights) | **0.343** | -8.7 / +24.4 |
| CAM_GATE (close-up of the facade) | 65.2 (a lit red facade) | 17.7 | 18.9 | **89.7** | 0.434 | -0.6 / +12.5 |

The CAM_GATE close-up is above the target on purpose: the reference photo of the same facade (ref 03) measures median 64.8 and saturation 0.40, so a framing
filled with red brick will always read brighter and more saturated than the street grade. The grade is judged on CAM_STREET, which includes the gate.

Loops used: 3 (look A/B and exposure; scatter, crowd and boards; wear overlay and colour). Five differences found against refs 03 and g2/g3 and what
was done: (1) bare ground -> scatter fixed (its keep-out zones had rejected nearly everything); (2) paper-doll crowd -> new figure, and a bug that stopped the
crowd building at all was found and fixed (`ArrayMesh` has no `material`); (3) flat brick -> deeper brick, wear overlay; (4) dark roofs -> terracotta tile; (5)
no contact shading -> shadows and SSAO and the dirty wall base. Still open: autos, wires and loads (Z3), tree canopies (Z2), the rain grade (Phase 3).

## Performance (software Vulkan; draw calls and primitives are valid, FPS is not)
Medium, Forward+: draw calls 383 (street, dry) / 475 (street, rain); primitives 203 k / 223 k. Budget: 1,500 and 1.5 M. FPS on the laptop: UNVERIFIED (HUMAN).
Rain still adds ~500 MB video memory on Forward+ (the reflection probe): to be capped in Phase 3.
