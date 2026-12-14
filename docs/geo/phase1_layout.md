# Phase 1 layout (grey-box), KR Market level 1

Source: the six KR Market photos and the route in the brief. **`docs/refs/osm_kr_market.png` was not supplied**, so
proportions are not yet checked against the map (UNVERIFIED). All distances are in the constants of
`game/scripts/world/krm_world.gd`, so moving a block to match the OSM image is a one-line change.

```
 z -20  +--------------------------------------------------------------+   north: blocks behind the rows
        |  hall north mass (x -46..-14)  | plaza N | north row (shops)   |
 z  -9  +--------+--------------------+--+  mass   +---------------------+
        | HALL   |  GATE (facade x-14)|  PLAZA     |  APPROACH STREET -> spawn (23,0.5)
 z   0  | x-44..-17.6  arch 3.6 m  <--+  x -14..-2 |  road 5.2 m, shops both sides
        | stalls |                    |            |  stalls, autos (Ravi), jam queue
 z   9  +--------+--------------------+--+---------+---+
        |  FLOWER MARKET under the FLYOVER (deck z 10.5..19.5, 5.4 m clear, pillars every 10 m)
        |  Lakshmi (-4, 15.5), two rows of flower stalls, sacks, crates                   south row
 z  24  +----------------------------------------------+   south: blocks, world edge
       x -48                                          x 4                              x 27
```

Top-down render: `docs/shots/phase1/CAM_TOP_dry_medium.png`. Walk grid: `docs/shots/phase1/walkgrid.png`
(green = a 2 m wide body fits, yellow = only the player capsule, red = open but cut off, dark = solid).

Known grey-box limits, all for the zone phases: facades are the old generic blocks, the gate/hall/flyover are plain
massing, the crowd figures are still the pill shapes, nothing is graded to the look targets yet, ground-effect
overlays (spill, grime, decals) are off for this level.
