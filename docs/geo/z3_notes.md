# Zone Z3: the approach street (Phase 2)

Captures: `docs/shots/z3/` (medium tier, Forward+, software Vulkan: FPS invalid). Numbers: `docs/shots/z3/metrics.json`.
Contracts: `docs/geo/layout_check_z3.txt` (ALL PASS, same 14 checks).

## a) Shape
- **Narrowed** from 12.8 m to **11 m** between facades (`ROW_Z` 6.4 -> 5.5), with a 6.6 m lane between the stall fronts. The OSM lanes behind the market are narrower still
  (7-8 m): 11 m is the smallest that keeps the road_floods and traffic-jam objects readable in a game camera.
- **Modular worn blocks** (`krm_block.gd`, replacing `Street._building` for this level), 3 to 5 storeys (7.2 m to 13.6 m), each with: darker plinth,
  pilasters, floor bands, cornice and parapet, 1-3 faded paint patches, a shop opening with a rolled shutter drum and slats, a bilingual sign (Kannada above English),
  upper windows with frames and louvred shutters, balconies with iron grilles and pot plants, window AC boxes, washing, rooftop blue water tanks, stair heads and antennas.
  Weathered plaster colours, plus the wear overlay (vertical streaks, dirty base) from Z1.
- Overhead: three bundled cable runs along each side, four cross-street cable spans, string lights across (kept from Phase 1).

## b) Clutter
- Ten stalls (4 south, 6 north), five of them with vendors, set at z +-3.9 with their fronts to the lane.
- **Autos nose-in** to the stalls, yellow over green (3), a goods carrier with a load in the lane, a scooter, **five lean-to stalls** against the walls with blue, teal or grey corrugated roofs and crates.
- MultiMesh margin scatter (`Scatter.street`): tarps, sacks and crates in the strips between the stalls and the walls, never in the middle lane.
- The jam group was re-laid for the narrower lane (`layouts.gd:_jam_krm`): three autos, three scooters and a van between z -1.6 and 1.6.
- Crowd: more lanes through the middle of the street, counts 26 / 72 / 112 by tier.

## c) Look and d) Verify (dry, medium)

| Camera | L median (40-50) | L std (~21) | L p2 (6-15) | L p98 (82-94) | Sat (~0.35) | Shadow b* / highlight b* |
|---|---|---|---|---|---|---|
| CAM_STREET | 52.2 (+4%) | 23.8 (+13%) | 5.5 (-8%) | 96.9 (+3%) | 0.378 (+8%) | -1.1 / +30.6 |
| CAM_MARKET | 53.2 (+6%) | **21.1** | **11.0** | 95.6 (+2%) | 0.421 (+20%) | +2.6 / +24.1 |
| CAM_FLOWERS | **47.2** | 22.5 (+7%) | **10.2** | **86.3** | 0.412 (+18%) | +1.3 / +21.1 |

The street view is within 10% of every target except contrast (+13%). Saturation stays high only in the flower views (reference 02 itself: 0.43).
Loops: 2. Differences found against refs 01 and 04: the lane was too empty (crowd lanes added through the middle, counts raised); blacks slightly crushed (ambient lifted
0.8 -> 0.92). Left over: vans and trucks parked in the street, hanging or pole signs, dirt on the lane asphalt.

## Performance (software Vulkan; draw calls and primitives are valid, FPS is not)
Medium, Forward+: CAM_STREET 496 draw calls dry / 562 rain, 306 k / 325 k primitives; worst view CAM_TOP 533 / 633. Budget 1,500 and 1.5 M (the busiest view uses 42% of the draw calls, 22% of the triangles).
Laptop FPS: UNVERIFIED (HUMAN). Rain adds ~500 MB video memory on Forward+ (the reflection probe): Phase 3.
