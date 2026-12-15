# Graphics log

## STATUS FOR HUMAN (read this first)

**Setup changed:** Godot 4.8 and Blender 4.0.2 are now installed in the dev container, and the game renders here with the Mobile renderer through software Vulkan (lavapipe). Screenshots are real. **FPS from this path is meaningless**, and per your instruction FPS is not tracked for now.

**Done:** Loop 0 (baseline shots of all 6 poses, rubric), Loop 1 (sun shadows, kept), Loop 2 (wall and road surface detail, kept), Loop 3 (shop interiors, kept), Loop 4 (first Blender models: crates and barrels, kept), Loop 5 (crowd people, kept), Loop 6 (plank stall counters, kept), Loop 7 (window shutters and sills, kept), Loop 8 (auto-rickshaw nose and canopy, kept). Tests: `flow_test`, `walk_check`, `hint_test` pass after every loop (levels krm_l1, krm_l2, krm_l3, spr_l1, cmr_l1, cmr_l2 each covered by at least one test; the High tier and the cmr and spr levels were not looked at visually).
**Not done / blocked:** nothing blocked. No FPS numbers, so the performance score is not given. F3 and F12 are still untested by a human.
**3 best next steps:** (1) handcarts, the van, bus and truck, and the stall awning poles from Blender (same pipeline); (2) building details: balconies, arches, rooftop tanks, hanging cloth and signs; (3) the full-rig people (vendors, NPCs) are still primitive, and the crowd does not face where it walks.

Capture the poses yourself with `GODOT=... tools/capture_poses.sh OUT_DIR [pose ...]` (Linux) or `tools/capture_poses.ps1` (Windows).

## Merge with the KR Market redesign (read this)

My graphics loops (1 to 8) started from `main`. Your earlier redesign (heritage gate, flyover, plaza, trees, new crowd, "Phase 4") lives on `claude/krm-redesign-179724878531368` and was never merged into `main`, so my branch did not have it. It is now **merged into this branch**. How the two fit:
- Kept from the redesign: the layout (`layouts.gd`), the crowd (`crowd.gd`, with legs, arms, hair, lean and sway), and its tools (`game/tools/*`, `tools/run_capture_matrix.sh`).
- Kept from my loops: sun shadows (`lighting_presets.gd`), the surface shader on merged geometry (`surface_shader.gd`, `batcher.gd`), shop interiors, the Blender pipeline (`tools/blender/`) with crates, barrels, plank stall counters and the auto nose and canopy (the auto roof now uses the auto's body colour, to match the yellow-over-green autos).
- (Update, Loop 17: my Blender crowd person is in use again, wired into the redesign's crowd code.) Superseded for a while: my Blender crowd person (`crowd_person.glb`, `build_crowd_person.py`), because the redesign had its own crowd. My two barrels in the old krm_l1 layout were dropped with the old layout. Both can be re-added later.
- Checks on the merged tree (software rendering): your `layout_check` ALL PASS; `weather_check` ALL PASS; `flow_test` 0 fails on krm_l1 and krm_l2; `hint_test` no failures. `walk_check` still reports 1 to 2 problems on krm_l1, krm_l2 and krm_l3, **exactly the same counts as the redesign branch has on its own**, because that old grid assumes the old street. It is not caused by the merge.

## Scoring rubric (0 to 5, from screenshots)

| Item | Baseline | Now (after Loop 7) |
|---|---|---|
| Lighting | 1 (flat, no shadows, one soft gradient) | 2 (sun shadows on road and people; walls still evenly lit) |
| Ground materials | 1 (flat brown, noise only when wet) | 2 (asphalt grit and soft patches; pavement has grain; still no cracks or kerb paint) |
| Wall materials | 1 (flat colour boxes) | 2.5 (plaster grain, rain streaks, dirty bases, shuttered windows with sills; still no arches or peeling paint) |
| Stalls and props | 2 (recognisable shapes, flat colour) | 3 (crates, barrels and plank-built stall counters; carts, vehicles and goods are still simple) |
| Clutter density | 2 | 3 (barrels in krm_l1, and a believable crowd of people at the stalls) |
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

**Loop 2 | Ground and wall materials | Why: after shadows, the biggest gap left was that every surface was one flat colour | Changed: new `game/scripts/world/surface_shader.gd` (one shader, one generated noise texture, all tuning numbers at the top), `batcher.gd` (scenery uses it; people keep the flat material), `street.gd` (road shader gets asphalt grit; Low turns detail off) | FPS before/after: not measured (not tracked), but draw calls should not change because merged meshes still share one material per roughness | Scores: ground 1 to 2, walls 1 to 2 | Kept**
- Idea: instead of giving every wall its own texture (which would break the batching), the one shared merged material now reads a noise texture by world position. It adds fine grain, big soft patches, vertical rain streaks on walls and darker wall bases. No downloads, nothing to license.
- First try: road grit was blocky and the stone chips too big, the wall grain a bit too strong. Second try: smooth noise for the grit, tiny chips, softer wall grain. Better, kept.
- People are excluded on purpose, because wall grime on legs looked wrong in my plan.
- Tests: `flow_test`, `walk_check` and `hint_test` pass on krm_l1 and krm_l3. Low quality renders with no shader errors.
- Learned: you can add a lot of surface detail cheaply by putting it in the shared material instead of making new materials. The look is now "real plaster and tar", but the shapes are still plain boxes.
- Not checked yet: the High tier, and how it looks on the other 4 levels. Next: shop interiors, then Blender stalls.

**Loop 3 | Shop interiors | Why: the biggest visible flaw left was every shop opening being a flat, blown-out pale-yellow rectangle | Changed: `street.gd` `_building` only: dim wood back wall below, a smaller amber glow strip near the ceiling, and warmer, dimmer lit windows | FPS before/after: not measured; same number of boxes (one more per shop, merged) | Scores: lighting stays 2 (contrast is better but the score does not move a whole point), stalls and props 2 | Kept**
- Learned: the old glow box was lit by the sun AND glowing, so it clipped to near white. A darker colour with a lower glow reads as an interior lit by a lamp, and the stalls in front of it now stand out.
- Colliders and gameplay are not touched. `flow_test` krm_l2 passes.
- Next idea: the stalls and carts are still plain boxes. Build better ones with a Blender script.

**Loop 4 | Props: first Blender models | Why: the references are full of slatted crates and barrels, and ours were plain boxes | Changed: new `tools/blender/build_clutter.py` (re-runnable, exports `game/assets/models/crate.glb` and `barrel.glb`), new `scripts/world/models.gd` (loads a mesh from a .glb, falls back to the old boxes if missing), `kit.gd` (`Kit.mesh`), `batcher.gd` (accepts single-surface meshes from files so they still merge), `props.gd` (`crate_stack` uses the crate model; new `barrel`), `layouts.gd` (2 barrels in krm_l1 as a first test) | FPS before/after: not measured; the models are small and merge into the street meshes like before | Scores: props 2 to 2.5, clutter 2 to 2.5 | Kept**
- Blender needed `python3-numpy` for the glTF exporter in this container. The models have no textures: the game's shared material gives them colour and wood grain.
- First run showed a blank grey screen: a variable named `yaw` clashed with a function parameter. Fixed and re-captured.
- Tests: `walk_check` 0 problems on krm_l1, krm_l2, krm_l3 and spr_l1; `flow_test` krm_l1 0 fails; `hint_test` all PASS. The barrels have colliders and do not block any path.
- Learned: the pipeline works end to end (script, glb, import, game). Adding more props is now cheap: each is a function in the Blender script plus a few lines in `props.gd`.
- Next: stall and cart models. Their colliders and `stall_points` must stay the same, because the sound and the NPC spots depend on them.

**Loop 5 | Crowd people | Why: after the surfaces improved, the pill-shaped crowd (capsule body, ball head) was the most obviously fake thing in every street shot | Changed: new `tools/blender/build_crowd_person.py` (exports `crowd_person.glb`: body, dark and head meshes, about 200 faces), `crowd.gd` (uses the three meshes as three MultiMeshes; dark = legs, shoes and hair; falls back to the old capsules if the file is missing) | FPS before/after: not measured. Cost: one more MultiMesh draw call, and about 200 faces per person x 12/28/44 people by tier | Scores: clutter density 2.5 to 3, atmosphere stays 2 | Kept**
- Result: people now have shoulders, hanging arms, a kurta shape, legs, shoes and hair, so a crowd at a stall reads as people shopping.
- Not solved: the crowd does not turn to face where it walks (the figure is nearly front-back symmetric to hide this), and arms and legs do not swing.
- Tests: `flow_test` krm_l2 0 fails, `walk_check` cmr_l1 0 problems, `hint_test` no failures.
- Learned: the biggest jump per hour came from replacing a few repeated shapes, not from adding more detail everywhere. Meshes that repeat many times (crowd, crates, barrels) are the best things to model first.

**Loop 6 | Stall counters | Why: stalls are the heart of the market, and their counters were plain boxes | Changed: new `tools/blender/build_stall.py` (exports `stall.glb`: "counter" with vertical planks, corner posts and rails, "top" with six boards), `props.gd` (`stall` uses it, same size and place as the old boxes, falls back to boxes) | FPS before/after: not measured; about 290 faces per stall, merged into the street meshes | Scores: props 2.5 to 3 | Kept**
- My first version changed the awning colours and goods: a call to the random generator shifted the stall's sequence. I now tint the wood from the seed instead, so the stalls look exactly as before except for the counters.
- Colliders, `stall_points`, goods and awning are untouched. Tests: `walk_check` 0 problems on krm_l1, krm_l3 and spr_l1; `flow_test` krm_l3 0 fails.
- Learned: when adding a visual to an existing function, never draw from the function's random generator, or everything after it changes.

**Loop 7 | Building details | Why: facades were still flat boxes with bare rectangles for windows | Changed: `street.gd` `_building` only: a stone sill under every window, a pair of louvred shutters (4 colours, picked per building from its width), and a railing on balconies | FPS before/after: not measured; about 12 extra small boxes per window, all merged into the street meshes | Scores: wall materials 2 to 2.5 | Kept**
- Applied the Loop 6 lesson: no random numbers were used, so the street layout, facade colours and balcony positions are identical to before.
- Tests: `walk_check` 0 problems on krm_l1 and cmr_l2; `flow_test` and `hint_test` pass on spr_l1.
- Next: arched shop openings and rooftop clutter (tanks, dishes), then autos and carts from Blender.
- Not checked: the cost of the extra boxes on the real laptop. If the street feels slow, the shutter slats (4 per shutter) are the first thing to remove.

**Loop 8 | Auto-rickshaw | Why: the auto is the most recognisable vehicle in the references and ours was a stack of boxes | Changed: new `tools/blender/build_auto.py` (exports `auto.glb`: a rounded "nose" and a curved "roof" with a drooping visor, 112 faces), `props.gd` (`auto` uses them and a green canopy; chassis, seat, wheels, glass, lamp and collider unchanged; old boxes remain as the fallback) | FPS before/after: not measured; 2 small meshes per auto, merged | Scores: props stay 3 | Kept**
- The auto now has the right silhouette from the front: round nose, headlight, green canopy. Seen from the side or back it is still partly boxes.
- Tests: `walk_check` 0 problems on krm_l1, krm_l2 and cmr_l1; `flow_test` krm_l1 0 fails; `hint_test` krm_l2 no failures.
- Learned: shaping just the two most visible parts (front and roof) gives most of the look for 112 faces.
- Eight loops are done, so I stop here for this session as the plan says.

**Loop 9 (KR Market) | Palette and atmosphere to match the warm Indian references | Why: the redesign was tuned to a cool blue-sky look, but the references are warm, golden and hazy | Changed: `krm_world.gd` (MOOD: warm golden-hour sun 1.7 at 46 degrees, cream haze fog, warm sand ambient, softer sky; rain sun energy scaled to 1.02 so `weather_check` keeps its 40% ratio; PLASTER palette: ochre, terracotta, saffron, dusty pink, faded turquoise, lilac, cream, rust; warmer hall wall, flyover underside and girders), `surface_shader.gd` (wall streaks 0.22 to 0.12, because they looked like corrugated stripes on very large walls) | FPS: not measured | Kept**
- First try gave very saturated flat orange hall walls with stripes. Second try: cream-ochre hall walls and softer streaks. Better.
- Checks: `weather_check` ALL PASS, `flow_test` krm_l1 0 fails, `hint_test` no failures. `layout_check` was not re-run (only colours and light changed).
- Palette in use now: golden sun `#ffc882`, cream haze `#efd2ae`, warm ambient `#c9a98c`, plaster ochre `#d9a24e`, terracotta `#c4693f`, rust `#b5502f`, dusty pink `#d49a8a`, turquoise `#7fb3a8`, lilac `#b9a0c4`, cream `#e8d2a6`.
- Still missing compared with the references: arched shop openings and carved balconies on the approach street, hanging cloth and saris over shop fronts, painted signboards in strong red and magenta, rooftop water tanks and dishes, and more colour variety on the flyover market floor.

**Loop 10 (KR Market) | Shop fronts: painted signs and hanging cloth | Why: the references have bold red, magenta and blue signboards and cloth hanging at shop fronts; ours were all dark navy boards | Changed: `krm_block.gd` only: sign colour picked from 6 painted colours by the shop name, and a rail of hanging cloth (7 colours, varying lengths) under the shutter drum on two shops out of three. No random numbers used, so the layout and colliders are unchanged | FPS: not measured; about 6 small boxes per shop | Kept**
- Check: `flow_test` krm_l1 0 fails.
- Still missing: arched shop openings, carved wooden balconies, and more colour variety on the flyover market floor.

**Loop 11 (KR Market) | Arches, corbels and friezes | Changed: `krm_block.gd`: every upper window gets an arched head of seven stone blocks and a stone sill; balconies get stepped carved corbels at both ends; each building gets a two-tone frieze band under its cornice. No random numbers used, so the layout is unchanged | Kept**
- Reads best on the right-hand buildings in CAM_STREET. It is subtle from far away.

**Loop 12 (characters) | Indian clothing and finishing details | Changed: `crowd.gd` (clothes now saffron, magenta, teal, turmeric, white, maroon, indigo, rose; trousers include cream dhoti and pyjama), `person.gd` (gold hem and pallu border on saris, glass bangles and gold earrings on women, a button placket on kurtas) | Kept**
- Honest note: the people are still simple low-poly figures built from primitives. This loop improves colour and details, not the shapes. A real character upgrade (Blender-built bodies, faces, clothes with folds, walk animation) is a bigger job and would be its own plan.
- Checks: `flow_test` krm_l1 and krm_l3 0 fails, `hint_test` krm_l3 no failures.

**Loop 13 (KR Market) | Flyover market floor and pavements | Why: the floor under the flyover was one flat brown with asphalt grit, which is wrong for a market | Changed: `street.gd` road shader gets a `slab_amt` switch (default 0, so every other level is unchanged): stone slabs 0.9 x 0.6 m in running bond, each with its own warm shade, dark joints that fade with distance, worn patches; `krm_world.gd` turns it on with a pale dusty sandstone base | FPS: not measured; the pattern is a few extra shader instructions per pixel on the ground only | Kept**
- First try looked like orange terracotta tiles; I made the base paler and less orange.
- Checks: `weather_check` ALL PASS, `flow_test` krm_l1 0 fails, `walk_check` 0 problems on cmr_l1 and spr_l1 (other levels still load).
- The rain look keeps the wet darkening and puddles (checked in a screenshot).

**Loop 14 (characters) | Shaped bodies for the animated people | Why: vendors, citizens and workers were built from capsules and balls, so they had no shoulders, elbows, hands or jaw | Changed: new `tools/blender/build_person.py` (exports `person.glb`, 440 faces: male and female torso, tapered arm, hand with a thumb, leg with knee and calf, shoe, head with chin and ears), `person.gd` (uses the meshes in place of the capsules; the pivots, walk and talk animation, outfits, hair, accessories and the face details are unchanged; capsules remain as the fallback) | FPS: not measured; each limb is still merged into one or two draw calls, but each person has more faces | Kept**
- Seen in a close shot: Ravi now has shoulders, hands with thumbs and an ear-to-chin head; Lakshmi's gold earrings and sari trim show.
- Checks: `flow_test` 0 fails on krm_l1, spr_l1 and cmr_l2.
- Not done: faces still have only eyes, brows, nose and mouth as small shapes; clothes still have no folds (saris and kurtas are cylinders); the crowd figures were not changed; the player character was not changed.

**Loop 15 (characters) | Garments with folds | Why: saris, kurtas and lungis were plain cylinders | Changed: new `tools/blender/build_garments.py` (exports `garments.glb`, 482 faces: a pleated sari wrap with deepest pleats at the hem, a flared kurta with side slits, a lungi with soft folds and a knot at the front), `person.gd` (uses them; the old cylinders remain as the fallback; the sari hem band is a little wider so pleats do not poke out; the trouser top under the new shirts is smaller so it no longer shows as a black diamond at the waist) | FPS: not measured | Kept**
- Checked in a lineup of the player and six citizens under the KR Market sun (a throwaway script outside the repo), then `flow_test` 0 fails on krm_l1, krm_l2 and cmr_l1, and `hint_test` PASS on krm_l2.
- The player uses the same `Person` rig, so the player gets the new body automatically. The player's colours and backpack were not redesigned.
- Not done: faces are still simple shapes; hair is still low-poly caps and buns; the crowd figures are separate and unchanged; walk animation is still the old sine swing.

**Loop 16 (characters) | Hair and faces | Why: hair was domes and boxes, and eyes were black dots | Changed: new `tools/blender/build_hair.py` (exports `hair.glb`, 344 faces: a scalp cap with a real hairline, a bun, long hair with front locks, a wrapped turban), `person.gd` (uses them for short, bun, long, cap and turban styles; old shapes remain as the fallback; the old ear spheres are skipped when the shaped head, which has its own ears, is present; eyes get a white behind the pupil, and brows are heavier) | FPS: not measured | Kept**
- First two exports showed bare scalps: the cap was an open shape whose faces Blender flipped inward, and it was also smaller than the head near the crown, so it sat inside the skull. Fixed both, checked in a lineup of seven characters.
- Checks: `flow_test` 0 fails on krm_l1, krm_l3 and cmr_l2; `hint_test` krm_l1 no failures.
- Learned: an open Blender shape needs its faces pointed outward by hand, and a hair cap has to be a little larger than the head at every height, not just at the widest point.
- Not done: the crowd figures still use their own simple heads; the player has not been redesigned (it uses the same body, clothes and hair now); no beards or moustache meshes (moustaches are still small boxes); the walk is still the old sine swing.

**Loop 17 (characters) | Crowd people | Why: the crowd is what the player sees most, and its figures were plain cylinders with ball heads | Changed: `tools/blender/build_crowd_person.py` now exports four parts (body with shoulders and kurta shape, legs and shoes, hair cap, head; about 400 triangles per person, a quarter of the full-detail person, so the crowd of 26, 72 or 112 stays light), `crowd.gd` (uses them with the redesign's own movement, lean, sway, colours and umbrellas; the old cylinders and balls remain as the fallback) | FPS: not measured; triangles per crowd person go from about 250 to about 400, so the High crowd of 112 adds roughly 17k triangles | Kept**
- Hair and trousers keep their own colours because legs and hair are separate parts.
- The crowd still does not turn to face its walking direction; the figure is nearly the same from front and back to hide that.
- Checks: `flow_test` 0 fails on krm_l1, krm_l2 and spr_l1; `weather_check` ALL PASS; `hint_test` krm_l1 no failures.

**Loop 18 (player) | Player redesign | Why: the player was a generic teal-shirt figure with a bulky orange backpack, and is on screen all the time | Changed: `layouts.gd` `PLAYER_LOOK` (a young field researcher: teal cotton kurta shirt, jeans, round glasses, a notebook in hand, a cloth shoulder bag instead of the backpack), `person.gd` (new "jhola" accessory: a cross-body strap over the chest and back, a mustard bag with a flap and a red cloth patch at the hip) | FPS: not measured; about 8 extra boxes | Kept**
- Checked from four angles in a lineup (front, three-quarter, side, back) and in the real game camera. The strap and bag sit on the same hip front and back.
- Gameplay is unchanged: the player collision, camera, controls and animation are the same; only the look changed.
- Checks: `flow_test` 0 fails on krm_l1 and cmr_l1; `walk_check` spr_l1 0 problems.
- Not done: the player has no walk-specific animation beyond the shared limb swing; the notebook is a plain yellow box.

**Loop 19 (vehicles) | Autos and handcarts | Why: autos had a solid black plate down each side and a boxy black body, and handcart wheels were dark discs | Changed: new `tools/blender/build_vehicle_parts.py` (exports `vehicle_parts.glb`, 264 faces: a rounded auto body tub, wheel arches, a 12-spoke handcart wheel), `props.gd` (`auto` uses the tub and arches and has an open cabin with thin pillars and a door bar, so the seat shows; the default lower body colour is now green, like the yellow-over-green autos in the references; `cart` uses the spoked wheels; old shapes are the fallback; the collision shapes, `half_len` and all driving and jam logic are untouched) | FPS: not measured; a few hundred faces per auto | Kept**
- The black rectangle on the autos was the "side posts": 0.05 thick but 1.2 long, so from the side they were a solid wall.
- Checks: `flow_test` 0 fails on krm_l1, krm_l2, krm_l3 and spr_l1; `weather_check` ALL PASS.
- Not done: the van, bus, truck, tempo and scooter are still boxes; the auto has no mirrors, number plate or tail lights; spoked wheels are only on handcarts.

**Loop 20 (vehicles) | Van, bus, truck, tanker, tempo and scooter | Why: after the autos, the remaining vehicles were still plain boxes | Changed: new `tools/blender/build_vehicle_shells.py` (exports `vehicle_shells.glb`, 294 faces: rounded shells for the van body and cab, the bus, the truck and tanker cab, the tempo cab and a step-through scooter), `props.gd` (each vehicle uses its shell, the shell sits where the old box was; big wheel arches are added to the van, bus, truck, tanker and tempo; windows, bumpers, wheels, labels, colliders, `half_len` and all driving and jam logic are untouched; old boxes remain as the fallback) | FPS: not measured; a few hundred faces per vehicle | Kept**
- Seen: the scooters (rows of them along the college shops and in the KR lane) now have curved step-through bodies; the autos beside them are green and yellow; rain scenes still look right.
- Not seen directly: the bus from outside (my test camera was inside its side panel, then out of frame) and the van and truck cab from close up. They load and pass the tests; please check them on your machine.
- Checks: `flow_test` 0 fails on krm_l2, krm_l3, cmr_l1, cmr_l2 and spr_l1; `walk_check` cmr_l1 0 problems.
- Not done: no mirrors, number plates, tail lights or wipers on any vehicle; the truck load and tanker barrel are still primitive.

**Loop 21 (KR Market) | The realistic palette | Why: the team supplied a "Realistic game palette" sheet with rules (low saturation, accents on small things only, neutral walls and ground, darker and cooler in rain). The saturated Jaipur-style colours from loops 9 and 10 were the opposite | Changed: new `game/scripts/world/palette.gd` (every hex code from the sheet in one place, plus the rules); `kit.gd` (every colour passes through `Pal.mute`, a safety net that only pulls back colours more saturated than the sheet's own accents); `krm_world.gd` (mood: sunlight `#F2DDB8`, day fog `#D9D3C7`, hazy sky `#C8CCC8`; rain: rain sky `#8A9096` on the horizon and a slightly bluer top, rain fog `#5C6670`; grade saturation 1.0 and 0.9 in rain; building walls only from the neutral wall group; ground dusty pavement `#8C8273` with mud and silt patches; asphalt, flyover, trees); `krm_block.gd` (shutters, signs, cloth, shop-front drums from the palette); `props.gd` (awnings, goods, wood, vehicle default colours: auto yellow over auto green, jasmine van, tarp-blue bus and truck); `crowd.gd`, `scatter.gd`, `decal_atlas.gd`, `krm_gate.gd` (faded clothing, umbrellas, sacks, crates, flowers, tarps, petals, the heritage gate) | FPS: not measured; colours only | Kept**
- Result: the street changed from a warm saturated bazaar to a muted real one: limewash and plaster walls, weathered wood, faded red, green and blue signs, a hazy sky. The rain view uses the sheet's grey sky and fog.
- `weather_check` first failed on the sky test: the sheet's rain sky `#8A9096` is more neutral than the earlier "grey-blue" brief wants. The horizon keeps the sheet's colour and the top is slightly bluer, so both agree.

**Loop 22 (KR Market) | Small details of the shops | Why: the shop fronts were flat bright panels with three coloured boxes | Changed: `krm_block.gd`: the glaring interior panel is now a dim wall, and each shop gets three shelves of jars, tins, sacks and packets, a tube light, a wooden counter with a weighing scale and a cash tin, a lemon and chillies on the door jamb, a framed god picture with a marigold garland and an incense stick, an electricity meter with its conduit, a bucket and broom or a tied sack or a pot of tulsi on the pavement, hanging bananas on one shop in three, and a chalk price board on every other shop (Medium and High only, because a label costs a draw call). Everything is chosen from the shop name and width, never from the random generator, so the layout is unchanged | FPS: not measured; about 40 small boxes per shop, merged into the street meshes, plus one label on every other shop | Kept**
- Checks: `weather_check` ALL PASS; `flow_test` 0 fails on krm_l1, krm_l2, krm_l3, cmr_l1 and spr_l1.
- Not done: the palette is applied to the KR Market first; the cmr and spr levels get the muted safety net and the palette in the shared props, but their own building colours (`street.gd`) were not recoloured; price board text is a handful of fixed strings.

**Loop 23 (all levels) | The palette on the college and Shivajinagar-style levels | Changed: `street.gd` (moods from the palette, FACADES from the neutral wall group, asphalt from the sheet, campus wall, gate, trees and academic block from the palette, shop openings use the same shelves, counter, shrine, meter and pavement details as the KR Market via `KrmBlock._shop_details`, sign boards, shutters, banners and tanks from the palette, grade saturation 1.0), `person.gd` and `palette.gd` (`Pal.soften`: clothing a little more muted than paint) | Kept**
- Checks: `flow_test` 0 fails on krm_l1, krm_l2, krm_l3, cmr_l1, cmr_l2 and spr_l1; `walk_check` 0 problems on cmr_l1 and cmr_l2.

**Loop 24 (all levels) | Clear air | Why: the team liked the rain view for its clarity and asked for clear air everywhere: no haze, no pollution, crisp distance | Changed: `palette.gd` (`CLEAR_SKY_TOP` `#78A0C8`, `CLEAR_SKY_HOR` `#C4D8EA`, `CLEAR_AIR` fog density 0.0004), `krm_world.gd` and `street.gd` (every dry mood uses them; before, KR fog was 0.0085 and the other levels up to 0.013, with a milky sky); the distant backdrop buildings in `street.gd` are light neutral stone instead of dark blue blocks, because the haze that used to hide them is gone. The rain moods, which the team likes, are unchanged | FPS: not measured; fog is slightly cheaper to draw if anything | Kept**
- Seen: the heritage gate is crisp and fully coloured from the far end of the street; the sky is a clean blue; distant buildings keep their detail on every level I captured (KR, college road, Shivajinagar-style).
- Checks: `weather_check` ALL PASS; `flow_test` 0 fails on krm_l1, cmr_l1 and spr_l1; `walk_check` spr_l1 and `hint_test` spr_l1 run (see the note below).

**Loop 25 (cmr_l1, cmr_l2) | The CMRIT campus | Why: the college levels were the market street with different signs; the team asked for a real campus layout and environment, inspired by (not copied from) their campus photos | Changed: new `cmr_world.gd` (`CmrWorld.build_street`): four white blocks with ochre timber-fin bays, ribbon windows with sunshades, parapets, rooftop tanks and solar panels; the hero block "CMR INSTITUTE OF TECHNOLOGY" with a dark glass stair tower; a garden gap (lawn, benches, flagpole), a parking gap (yellow college buses, vans, scooters), an east gate with gantry, boom and cross road, a west sports field (murram ground, fence, pitch lines, round Dwani-style auditorium, a barrel-vault covered court), palms, an IT-park skyline and clouds. New `campus.glb` (palms, vault roof). `level_scene.gd` picks the builder by level prefix; `Surface.set_clean` (campus walls are cleaner than market walls); `Weather.hide_beyond` off on campus levels. Story geometry (walkway, drive, kerbs, facade line, vehicle paths, NPC and station spots) is unchanged | FPS: not measured | Kept**
- Checks: `hint_test` 0 failures; `walk_check` all citizens reachable; `flow_test` on cmr_l1 and cmr_l2 gives the same failures as `main` before this change (the results-screen wait, see the earlier note), nothing new.

**Loop 26 (cmr_l1, cmr_l2) | Enterable campus: doors, rooms and an open sports ground | Why: the team asked for the road names removed, doors into the blocks with rooms inside, and a sports ground people can walk to | Changed: new `cmr_interiors.gd` (classrooms with a corridor, computer and maker labs, seminar hall, library, cafeteria; each a separate box at x = 300+ so it never shares merged chunks with the street, open at the top so the sun lights it; doors both ways in `refs["doors"]`), `cmr_world.gd` (real entrances with frame, glass doors and canopy; block names and zone banners removed except the college name; the sports gate stands open and the field has its own floor and edge walls, a volleyball court and stepped seating), `layouts.gd` (arches, stair sign, notices, OPEN/CLOSED, E-WASTE, BOREWELL, WATER TODAY and the road-side timetable, lecture screen, library terminal and lab bench removed from the road; those story props now sit in their rooms; students in the rooms, players on the field), `level_scene.gd` (E at a door fades and moves the player; a teal marker sits over a door while its room still holds an uninspected clue), `world_fx.gd` (after-fix sign text removed), `walk_check.gd` (stations inside rooms are checked for a door and standing room) | FPS: not measured | Kept**
- The three clue stations (timetable board, library terminal, lab bench) are now inside rooms, so the player has to walk in to find them; the doors show the teal marker until each room's clue is read.
- Checks: `walk_check` 0 problems on cmr_l1 and cmr_l2; `hint_test` 0 failures; every door goes in and out, and the player walks on the field; `flow_test` fails the same six results-screen checks as `main` did before.

**Loop 27 (cmr_l1, cmr_l2) | Roofed, lit interiors | Why: the rooms were open at the top and plain | Changed: `cmr_interiors.gd` (a roof that casts no shadow so daylight still reaches the room, ceiling beams, tube lights, ceiling fans, three warm shadowless fill lights per room, bright windows; room names, posters, fire extinguisher, bins, bags, books, trays, menu and lab notices) | FPS: not measured; 3 unshadowed omni lights per room, only near the player | Kept**
- Checks: `walk_check` 0 problems on cmr_l1; every door works on cmr_l2; `flow_test` cmr_l2 shows the same 5 results-screen fails as `main`.

**Loop 28 (cmr_l1, cmr_l2) | Skyline, sports ground and a full check | Why: the towers behind the gate were flat grey slabs; the sports ground was bare | Changed: `cmr_world.gd` (`_tower`: glass-banded towers with crowns, plant rooms and masts; the near city across the road gets window bands, shutters and awnings; basketball keys, rims and nets; goal nets; three cricket net lanes; a scoreboard; palms moved to the field edge), `cmr_interiors.gd` (a game of basketball on the covered court), `STYLE_TARGET.md` (campus section) | FPS: not measured; towers add about ten boxes each, merged | Kept**
- Seen in renders: gate with banded towers behind, field with the auditorium, covered court with players, cricket nets, garden gap, car park with the college bus. Not re-rendered after the last tweak: the scoreboard move and the palm move.
- Checks: `walk_check` 0 problems on cmr_l1 and cmr_l2; `hint_test` 0 failures; `flow_test` cmr_l1 shows the same 6 results-screen fails as `main`.

**Loop 29 (cmr_l1, cmr_l2) | Quality pass, nothing new added | Changed: interior floors are now polished stone tiles (the campus slab shader) instead of one flat colour; campus wall weathering lowered again (`Surface.set_clean` 0.25) so walls read as clean paint; rounder shapes (tower tanks, stools, plant pots, auditorium drum and portico columns, rims); fuller shade trees (four smooth foliage blobs) | FPS: not measured; a few more triangles on round shapes only | Kept**
- Checks: `walk_check` 0 problems on cmr_l1 and cmr_l2; every door still works. Seen: library floor and street walls.
