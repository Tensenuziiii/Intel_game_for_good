# Zone Z2: the flower market under the flyover (Phase 2)

Captures: `docs/shots/z2/` (medium tier, Forward+, software Vulkan: FPS invalid). Numbers: `docs/shots/z2/metrics.json`.
Contracts: `docs/geo/layout_check_z2.txt` (ALL PASS, same 14 checks; the market lanes stay at least 2 m wide for a 2 m body).

## a) Shape
- **Flyover** (`krm_world.gd:_flyover`, ref 02): concrete deck on five red-brown painted piers with a white band and a flared cap, a slim railing
  (kerb, top rail and a baluster every 1.25 m) in place of the old solid parapet, three girders and a dark underside, eight pairs of tube lights hanging under it.
  Clearance 5.4 m (a person is 1.65 m, so the deck is about 3.3 persons up, as in the photo).
- **Trees** (`_trees`): six big shade trees along the south edge and the west corner (a trunk and six flattened leaf blobs each), like the canopies in refs 04 and 06.
- The hall's five roof bays (Z1) and the plastered walls round the market (weathered plaster colours, wear overlay).

## b) Clutter (`scatter.gd:market`, MultiMesh unless noted)
- **Blue tarps with concentric garland circles** (white, orange, yellow, magenta rings, ref 02): 14 beds at Medium, 2 circles per tarp, one seller sitting at the edge of each (new
  `pose = "sit"` in `person.gd`; full-rig people, 4 / 10 / 14 by tier).
- **Flower sacks**: big white sacks with a gathered mouth and a heap of red, magenta, purple, orange, yellow or white flowers, in leaning groups of three (20 groups at Medium),
  plus crates and umbrellas. Counts scale 0.5x / 1x / 1.4x by tier.
- Yellow-over-green autos parked at the edge (the auto prop takes a lower-body colour now), two handcarts (one with a load).
- Crowd: three busy lanes cross the market (the main lane under the deck twice), the figures fade out within 4.5 m of the player.
- Decals (`krm_world.gd:decals`, one draw call): trodden petals around the flower stalls and garland tarps, oil stains, posters on the street piers.
- Ground: darker, greyer patches in the dirt (`tint2` and `tint_amt` in the road shader; default off, so other levels are unchanged).

## c) Look
Same grade as Z1 (ACES, warm sun and cool sky, shadows, SSAO on Medium and High), saturation adjustment lowered 1.28 -> 1.2 to calm the flower-heavy frames.
Walls round the market are weathered plaster (g1), not the old pastel street palette, with the dirty-base and streak overlay on the hall's south wall and the block behind the market.

## d) Verify against the targets (dry, medium)

| Camera | L median (40-50) | L std (~21) | L p2 (6-15) | L p98 (82-94) | Sat (~0.35) | Shadow b* / highlight b* |
|---|---|---|---|---|---|---|
| CAM_FLOWERS | **44.4** | 22.8 (+9%) | **8.7** | **85.5** | 0.405 (+16%) | +1.0 / +23.0 |
| CAM_MARKET | 52.2 (+4%) | **21.6** | **10.1** | 95.1 (+1%) | 0.441 (+26%) | +1.1 / +26.0 |
| CAM_STREET | 51.0 (+2%) | 23.3 (+11%) | **8.3** | 96.3 (+2%) | **0.346** | -2.0 / +24.1 |

Saturation stays above 0.35 only in the two flower-heavy views. The reference photo of exactly this scene (ref 02) measures 0.43, and the grade
reference g2 0.37, so I read these as correct for flowers; I did not desaturate the flowers to hit the number.
Shadows are cool only in the wide street view: under the deck the blue ambient lights the shade but the warm sun does not reach it, so shadow b* is near zero.

Three loops: (1) shape, clutter and decals, measured; (2) denser tarps, sacks and sellers, thicker crowd legs, plaster walls, saturation 1.2; (3) crowd fade as a step.
Differences found against refs 02 and 05 and what was done: sacks looked like round pots -> lumpy, lower, in groups of three; empty lane -> crowd lanes; flat ground -> patchy tint;
bare grey wall -> plaster and wear; sparse ground -> more tarps, sacks and sellers.

## Performance (software Vulkan; draw calls and primitives are valid, FPS is not)
Medium, Forward+: CAM_STREET 479 draw calls dry / 571 rain, 260 k / 280 k primitives; CAM_MARKET 225 / 228, 182 k / 201 k. Budget 1,500 and 1.5 M.
Most of the growth since Z1 (383 -> 479) is the seated sellers (full-rig people at about 7+ draw calls each). Laptop FPS: UNVERIFIED (HUMAN).
Rain adds ~500 MB of video memory on Forward+ (the reflection probe), still to be capped in Phase 3.

## Open items
- The rain look is still the old milky grey (saturation 0.12-0.15, contrast L std 9-14): Phase 3.
- Z3 (approach street): narrower (OSM), autos at stalls, wires, handcarts and porters with loads, more crowd.
- The seated seller pose and the crowd figures are stiff at close range; fine for a game camera, not yet a close-up.
