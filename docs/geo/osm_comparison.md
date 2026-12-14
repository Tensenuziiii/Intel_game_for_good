# OpenStreetMap vs the Phase 1 layout

Source: `docs/refs/osm_kr_market.png` (2126 x 1870 px, OpenStreetMap contributors, ODbL) and the close-up
`docs/refs/osm_kr_market_detail.png` (south end, Tipu's Summer Palace and Fort High School). Both stay untracked
like the photos (see `docs/refs/.gitignore`); credit "(c) OpenStreetMap contributors" if shown publicly.

## What the map shows (pixel positions are in the big image)

1. **The spine is Krishna Rajendra Road** (orange arterial, ~30-36 px wide), running south-south-west to north-north-east.
   The side lanes are ~10-14 px wide, i.e. roughly a third of its width.
2. **Krishna Rajendra Market is one long building** (about 130 x 280 px, around x 770-900, y 330-610) pressed against the east
   side of that road, its long axis parallel to the road. The labels A to E and "Platform 2" and the double grey tracks
   (x 775-850, y 270-600) show the metro station and elevated line running alongside it.
3. **The market's south end meets IMA Junction** (760, 640), where Aluri Venkata Rao Road (yellow) crosses the arterial. This is
   the open, busy junction in front of the building: a plausible place for the heritage gate forecourt (UNVERIFIED which
   end carries the gate).
4. **Behind (east of) the market** is a dense grid of small blocks, with lanes between them about 7-8 m wide if the arterial is
   ~24 m (E Street, 1st Main Road, 3rd Cross Road, Dispensary Road). This is the "narrow, crowded streets" part.
5. **Green and open space**: a small park with trees at (1060, 440), a green strip at the market's north end (880-940, 240-330), Tipu's
   Summer Palace and its gardens west of the road. The photos show large tree canopies at the market edge (04, 06).
6. The road flyover is **not drawn** on this map (OSM draws a bridge as the road itself). The grey elevated line is the metro.

Scale: not printed on the export. If Krishna Rajendra Road is about 24 m wide (a four-lane arterial), 1 px is about 0.7 m, which makes the
market building roughly 90 x 195 m. **This is an estimate (UNVERIFIED).**

## How the grey-box layout compares

| Aspect | OSM | Phase 1 layout | Verdict |
|---|---|---|---|
| Route: junction -> gate -> flower market under flyover -> hall behind | gate end faces a junction; hall runs along the road behind it | approach street -> plaza (the junction) -> gate -> hall; flower market on the south side under the flyover | order matches |
| Hall orientation | long axis parallel to the main road, ~195 m | long axis along x, 26 m (a playable slice) | right direction, ~7x too short: deliberate gameplay compression |
| Flyover / elevated line | runs alongside the market, parallel to its long side | along x, 15 m south of the hall, parallel to it | consistent |
| Lanes behind the market | 7-8 m between blocks | approach street 12.8 m building to building | **too wide**: narrow it |
| Open junction in front of the gate | wide (the arterial plus the side road) | plaza 12 x 19 m | plausible at game scale |
| Trees and a park nearby | present | none | add in Z2/Z3 (big canopy trees at the edges, ref 04) |

## What this changes

- **Z3 (approach street)**: narrow it to about 9 m between facades (building fronts at z +-4.5) so it reads as a market lane, with the
  stalls on both sides and a 3.5 m lane left for the flood and jam. The contracts move with it (logged then).
- **Z2 (flower market)**: add big tree canopies at the edges and the arterial's side of the flyover, per refs 04 and 06.
- The hall can read longer by repeating bays beyond what is walkable (the visible roof bays run to x -44; extending the roof
  without extending the interior costs only tris).
- No change to the gate position now: the OSM map supports a gate forecourt at a junction, which is what the plaza is.
