# Style target: warm, realistic Indian street market

> **Similar, not the same.** The references set the mood, materials, light and colour. Do not rebuild any image. Do not reuse real shop names, brand logos, crate branding or readable sign text from them. Invent our own signs, layouts and props.

Studied from 14 reference images (not stored in the repo). "Ref N" = the image's place when the zip files are sorted by name; Ref 14 repeats Ref 5.
Colours are read by eye and from sampled pixels, so they are approximate.

## 1. Materials (rough = matte, shiny = glossy)
- **Asphalt road** (Ref 3): very rough, dark grey, small pale stones. Dusty beige when dry (Ref 5, 11). Only shiny when wet.
- **Pavement and lane stone** (Ref 5, 9, 13): rough, cracked, uneven slabs. Kerb edges painted yellow-black or blue-white (Ref 5, 12).
- **Plaster walls** (Ref 2, 8, 12, 13): rough, chalky, stained and peeling, with posters. Painted in faded ochre, blue, pink and lilac.
- **Old wood** (Ref 1, 4, 10): rough, grey-brown and sun-bleached, visible grain and cracks. Boards, crates, cart bodies, shutters.
- **Fabric and tarp** (Ref 1, 7, 11): matte. Striped awnings (yellow-white, green-white), red and orange cloth, hanging clothes.
- **Metal** (Ref 2, 10, 12): mostly dull and rusty. Corrugated tin roofs, grey roller shutters, black grilles, cart wheels. Kettles and pots are the only semi-shiny parts.
- **Fruit, flowers, sacks** (Ref 5, 11, 9): fruit slightly glossy, sacks and flowers fully matte.
- **Glass** (Ref 6, 12): small, clean, reflects the sky. Rare.

## 2. Lighting
- **Sun:** low and warm, about 15-35 degrees above the horizon, coming from the side of the street, so shadows fall long across the road (Ref 5, 13, 9).
- **Colour:** golden, orange-white. Shade is cool blue-grey and not black (Ref 5, 13).
- **Shadows:** crisp near the objects, softer farther away. Strong light-and-dark contrast under awnings (Ref 7, 9).
- **Haze:** light dusty haze that fades the far end of the street to a pale cream-pink (Ref 13, 11). Sky is pale blue with warm horizon (Ref 6).
- **Bounce light:** shaded walls glow orange from sunlit ground and cloth (Ref 7, 9).
- **Glow:** a few warm lamps and shop interiors in the shade (Ref 7, 9).

## 3. Colour palette (approximate)
- Dusty road beige `#b0a78c`
- Warm wall ochre `#d9be8b`
- Weathered wood brown `#8a6040`
- Deep shade brown `#31221a`
- Tomato / marigold orange `#e8542a` / `#f2a31a`
- Signboard red-magenta `#c8244a`
- Teal / sky blue accents `#2f8f9a` / `#6fa0c8`
- Cloth yellow and green stripes `#e8c63a` / `#4e9a4a`

## 4. Props and clutter (what, and where)
- **Handcarts with wheels:** fruit, vegetables, juice and tea carts at the kerb (Ref 5, 10, 12).
- **Wooden stalls with awnings:** along shop fronts and under tarps (Ref 1, 4, 11).
- **Crates and boxes:** stacked beside every stall, some tipped over (Ref 1, 11).
- **Fruit and vegetable piles:** on tables and in crates. Loose fruit and peel on the ground (Ref 11).
- **Barrels, clay pots, baskets, sacks of spice:** by shop doors and steps (Ref 1, 9).
- **Hanging goods:** clothes on rails, snack packets, garlands on shop fronts (Ref 5, 12).
- **Coloured bunting and tarps** strung across the street (Ref 7, 9).
- **Stools and plastic crates** beside tea carts (Ref 10, 12).
- **Gas cylinder, kettles, pots** on tea and food carts (Ref 10).
- **Autos, bicycles and motorbikes** in the street (Ref 6).
- **Street furniture:** red post box, bins, concrete poles with posters (Ref 5, 12, 13).
- **Trees** with large roots at the edges (Ref 6). **People** in bright clothes (Ref 6, 13).

## 5. Building details
- **Facades:** 2-4 floors, narrow shop fronts, every shop different in colour.
- **Balconies:** carved wood or stone, overhanging, with railings (Ref 2, 8, 13).
- **Arches and doors:** pointed arched doorways with carved wood and lattice (Ref 6, 13).
- **Windows:** wooden shutters (Ref 13), grilles (Ref 9), some small AC boxes (Ref 8).
- **Shop signs:** large painted boards, red or magenta, with Hindi or English text, set above the shop (Ref 5, 11, 12). Smaller hand-lettered boards (Ref 12).
- **Roller shutters** and folding grilles on closed shops (Ref 12).
- **Overhead wires:** thick bundles on concrete poles, crossing the street (Ref 2, 5, 13).
- **Rooftops:** tin sheets, water tanks, satellite dishes, TV antennas, flags, small domed pavilions, billboards, potted plants (Ref 2, 8).
- **Wear:** stains, peeling paint, patched plaster, posters and stickers (Ref 12).

## 6. Hard on an integrated GPU, and the cheap trick
| Hard thing | Cheap trick |
|---|---|
| Real-time shadows everywhere | One sun with a short shadow range and few cascades. Keep the blob shadows under people and carts. Bake shade into vertex colours on walls. |
| Many detailed props | Instance repeated props with MultiMesh (already used for the crowd). Keep triangle counts low and add wear with textures. |
| Many lights | Keep 1 sun and 2-4 omni lights. Fake shop glow with emissive quads and the glow effect (already done). |
| High-resolution textures | 512 px tiling textures for roads and walls, 256 px for props. Use compressed textures. Reuse one atlas for posters and stains. |
| Detail on every wall | One shared set of wall and wood textures with colour tint per shop. Put signs and posters on flat quads. |
| Wires and thin geometry | Few long wire meshes with a slight sag. Use FXAA or MSAA so thin lines don't flicker. |
| Dust and haze | Use depth fog with a warm colour. Volumetric fog is too slow. |
| Bounce light and soft shade | Use ambient light from the sky and a warm ground tint. No real global illumination. |
| Cloth and awnings | Static curved meshes with a striped texture. No cloth simulation. |
| Wet roads and puddles | Already a road shader and one reflection probe. Keep it to one probe. |
| Crowds | Keep MultiMesh crowds and full rigs only for the few people close by. |
| Distant buildings | Simple boxes with a facade texture, and hide them beyond a set distance. |

## UPDATE: the realistic palette (supersedes the warm saturated colours above)

From the team's "Realistic game palette" sheet. All the hex codes are in one file, `game/scripts/world/palette.gd`; change a colour there.

**Rules from the sheet**
- Keep saturation low: every colour under about 50% saturation (the sheet's accents go up to about 73%).
- Accents only on small things: signs, fruit, flowers, autos, tarps. Walls and ground always come from the neutral groups.
- Rain: wet surfaces about 30% darker, so wet asphalt instead of dry, and the rain fog.
- Tint textures, not flat colours: the hex codes are albedo tints; the surface shader adds the dirt and variation.

**Palette**
- Ground and road: dry asphalt `#4A4743`, wet asphalt `#2E2C2A`, dusty pavement `#8C8273`, mud and silt `#6B5640`, drain stone `#5A5650`, gutter grime `#3A3631`
- Walls: old plaster `#B5A58C`, sandstone `#A08A6C`, faded limewash `#C9C1B0`, stained concrete `#7E7A72`, faded ochre `#B08A55`, faded blue wash `#6E8790`
- Wood and metal: weathered wood `#6E5440`, dark wood `#3B2A1E`, rusted iron `#7A4A2E`, tin sheet `#8E9294`, shutter grey `#55504A`, gunny sack `#9A8A70`
- Light and atmosphere: sunlight `#F2DDB8`, day fog `#D9D3C7`, hazy sky `#C8CCC8`, rain sky `#8A9096`, rain fog `#5C6670`, deep shadow `#2A2420`
- Faded accents: signboard red `#A8443A`, marigold `#D9A53A`, jasmine `#E6E1D3`, tomato `#B04A33`, leafy greens `#5E7A3A`, auto green `#4F7A3E`, auto yellow `#D4B23A`, tarp blue `#3F5F7A`, faded poster `#8A4F6A`

**Small details of a real shop front (built in `krm_block.gd`)**
- Shelves along the back with jars, tins, sacks and packets, a tube light, a wooden counter with a weighing scale, a ledger or cash tin
- A lemon and chillies hung on the door jamb, a framed god picture with a marigold garland and incense
- An electricity meter and its conduit on the wall pillar
- On the pavement: a bucket and broom, a sack with a tied neck, or a pot of tulsi
- Hanging bananas, a chalk price board, hanging cloth, a rolling-shutter drum, a painted sign

## UPDATE: the CMRIT campus (cmr_l1, cmr_l2)
Designed from the team's campus photos, not copied from them (`cmr_world.gd`, `cmr_interiors.gd`, `campus.glb`).
- Blocks: white `#F1EDE3` bodies, floor slab edges, ribbon windows with deep sunshades, every fourth bay ochre with timber fins, parapet, rooftop tanks and solar panels; entrances with an ochre frame, dark glass doors and a white canopy.
- Open spaces: garden gap with lawn, path, benches and flagpole; car park with yellow college buses; east gate with a gantry and a raised boom; the public road beyond; an IT-park skyline of glass-banded towers.
- Sports ground (open to the player): orange murram `#B5784F`, football pitch with nets, volleyball court, cricket nets, covered barrel-vault basketball court, round tan Dwani-style auditorium, stepped seating, scoreboard, palms all round.
- Interiors (separate boxes at x = 300+, entered by a door with E): classrooms, labs, seminar hall, library, cafeteria. Roofed, lit by shadowless tube-light panels and three fill lights, daylight through bright windows. No road-side zone names; names appear inside.
- Cheap tricks: rooms far from the street so merged chunks stay tight; roof casts no shadow so the sun still reaches the room; windows and tower bands are plain boxes; people inside are frozen into one mesh each.

## UPDATE: the CMRIT audit pass (Loop 30)
- Interiors: warm limewash walls (a step darker than the sunlit facades), even 60 cm satin floor tiles with quiet shade variation, large furniture in softened accents, three shadowless warm lamps under the tube lights. The rooms sit on render layer 20 and the sun skips that layer, so no daylight shines through the roofs; the windows only look bright.
- Facades: entrances are recessed (ochre surround, lintel, glass set back, threshold), every ribbon window has a sill, the stair tower has mullions.
- Sports field: all nets are see-through netting (white goals, green cricket lanes, a dark volleyball net with white tape). Palms keep clear of every structure; the crown is generated in code (`CmrWorld._crown`).
- Camera: 2.5 m arm indoors, 4.4 m outside.
