# Phase 0a – Reference analysis

Owner: CLAUDE. Photos are internal references only (see `README.md` here); never ship them. All shop names in the
game stay invented; real brands visible in the photos (a phone brand, a sweets shop, a wire company) are **not** copied.
The mosque in `05` is a respectful, simplified background silhouette only.

`docs/refs/markets/` is **empty**: its download script needs `commons.wikimedia.org`, which the cloud session blocks.
HUMAN: run `python tools/get_market_refs.py` locally. Until then the "markets" column below is KR Market only.

## Per image: what to borrow

| Image | Silhouette / shape | Clutter and density | Colour | Wear |
|---|---|---|---|---|
| `kr_market/01_street_crowd_stalls` | Narrow street, 2-3 storey flat-roofed blocks on both sides; single-storey lean-to stalls with low corrugated roofs in front of them; a blue municipal sign on a pole | Autos parked nose-in at stalls, vegetable crates on the ground, umbrellas in pink / red / blue / green, SUV and yellow truck in the lane, crowd fills every gap | Saturated greens and orange fruit against grey-beige concrete; yellow-green autos; teal and blue roofs | Stained plaster, rolled shutters, painted signs faded |
| `02_flower_market_under_flyover` | **Low** flat concrete flyover deck with a slim railing, a red-brown pillar, trees behind | **Garland circles**: concentric rings (orange, yellow, white, purple, green) laid flat on a **blue tarp**; sellers sit on the ground; sacks at the edge | Orange / yellow / magenta flowers pop against blue tarp and grey ground | Damp ground, petals scattered, plain concrete |
| `03_heritage_gate` | Symmetrical red-brick facade with **white stone bands**; twin towers with **tiled pyramid roofs**, finials and rooftop ironwork; central clock above a teal Kannada board over an English panel; round-arched entrance flanked by smaller arches; grilled windows; flag pole at left | Stalls and umbrellas crowd the forecourt; autos at the corners; people carry loads on the head | Strong red-orange brick, white bands, teal board, blue sky | Slight fading, clean enough to read |
| `04_festival_crowd_aerial` | Row of **blue-teal barrel-vault roofs** (market hall) at the top; 3-storey concrete block with flat roof, tanks and dishes; large tree canopy at the left | Maximum density: the ground is almost entirely people; white sacks on heads, blue tarps, yellow autos, blue signs on poles | Grey overcast sky, saturated clothing | Concrete weathered to grey-brown |
| `05_flower_sellers_landmarks` | Green-domed mosque with minarets (background landmark, **simplify**), tall mast lights with two heads, a bus, rolled shutters | Women seated among **large white woven sacks** overflowing with red, magenta and purple flowers, blue tarp, scooter, leaf trash and petals on the ground, an orange bundle carried on the head | Overcast, soft light, saturated flowers | Dirty ground, discarded greens |
| `06_aerial_market_hall` | Barrel-vault hall roof behind a long horizontal-window block | Yellow tarps, trucks, blue signs on poles, crowd | Teal roof, warm ground | — |
| `look/g2` (POLYGON City) | Chunky blocks, flat roofs with AC units, fire-escape grilles, awnings | Cars and people as small clean shapes | Warm sun, cool shadows, saturated facades | Clean |
| `look/g3` (POLYGON City) | Same style, denser, signs and awnings | Rooftop clutter (units, tanks, banners) | Slightly brighter, lifted blacks | Clean |
| `look/g1` | Red and white heritage frontage with **fretwork balcony railings**, corrugated awnings over small shop doors | Wires, bilingual signage | — | **Use for plaster, grime, faded signs and rust only**; it is a white-background render (L median 95), so never match its contrast |

Measured look targets (tool: `tools/look_stats.py`, logo masked), matching your brief:

| | L median | L std | L p2 | L p98 | Saturation | Shadow b* | Highlight b* |
|---|---|---|---|---|---|---|---|
| g2 | 39.8 | 20.9 | 6.5 | 82.4 | 0.37 | -8.9 (cool) | +17.7 (warm) |
| g3 | 48.9 | 21.4 | 14.8 | 93.2 | 0.33 | +4.5 | +19.0 (warm) |

## The "Indian market" checklist (shared by every zone)

1. **Density first**: ground covered with people and goods; keep a 2 m walkable lane.
2. **Blue tarps** on the ground and as roofs, everywhere.
3. **White woven sacks** (flowers, vegetables): in rows on the ground and carried on heads.
4. **Garland circles**: concentric coloured rings laid flat on a tarp.
5. **Yellow / green autos** nose-in at stalls; tempos, small trucks, scooters.
6. **Umbrellas** in saturated colours (monsoon and sun).
7. **Lean-to stalls** with low corrugated roofs (blue, teal, grey) against taller buildings.
8. **3-5 storey worn blocks**: flat roofs, water tanks, AC boxes, grilled windows, small balconies, rolled shutters.
9. **Dense bilingual signage** (Kannada + English, invented names) plus blue municipal sign boards on poles.
10. **Overhead wires**, poles, tall mast lights.
11. **Heritage gate**: red brick with white stone bands, twin pyramid-roofed towers, clock, arched entrance.
12. **Low concrete flyover**: slim railings, pillars, dark underside.
13. **Arched market hall**: row of barrel-vault roofs seen over the street.
14. **Background landmarks and trees**: simplified dome silhouette, big tree canopies at the edges.
15. **Ground and sky**: beige-brown dirt and concrete with petals, leaf litter, puddles; overcast soft light with warm highlights and cool shadows; clothing in saturated mixed colours.

## What the current scene shows against this (CAM_STREET / spawn view, software render)

- Wide, empty dark road with lane markings and a straight line of 10 near-identical blocks: contradicts items 1, 7, 8.
- Pastel flat colours and a sunset-orange haze: far from the grey-beige base and saturated accents in the photos.
- The crowd figures read as pale pills (no clothes detail): the C3 impostors need to move to a proper low-poly person.
- Good: bilingual shop boards and string lights exist; Kannada renders with the bundled font.


## Update: OSM image supplied

`docs/refs/osm_kr_market.png` and `osm_kr_market_detail.png` are now in place. Reading and comparison with the layout: `docs/geo/osm_comparison.md`.
