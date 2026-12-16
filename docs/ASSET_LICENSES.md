# External assets

The only downloaded assets are the Quaternius characters (CC0, see the row below). Models we build ourselves are listed here too. The world is still built in code, and the fonts are listed in `game/assets/CREDITS_liquid_ui.md` and `game/assets/fonts/OFL.txt`. The voice clips were made offline with Kokoro (Apache 2.0), see `docs/audio.md`.

Rule: only CC0 assets (Quaternius, Poly Haven, ambientCG). Add one row per asset: name, URL, licence, where it is used.

| Name | URL | Licence | Used in |
|---|---|---|---|
| crate.glb, barrel.glb | built by `tools/blender/build_clutter.py` (Blender 4.0.2) | made by this project, no third-party content | `Props.crate_stack`, `Props.barrel` |
| crowd_person.glb | built by `tools/blender/build_crowd_person.py` (Blender 4.0.2) | made by this project, no third-party content | `Crowd.build` |
| stall.glb | built by `tools/blender/build_stall.py` (Blender 4.0.2) | made by this project, no third-party content | `Props.stall` |
| auto.glb | built by `tools/blender/build_auto.py` (Blender 4.0.2) | made by this project, no third-party content | `Props.auto` |
| person.glb | built by `tools/blender/build_person.py` (Blender 4.0.2) | made by this project, no third-party content | `Person.build` |
| garments.glb | built by `tools/blender/build_garments.py` (Blender 4.0.2) | made by this project, no third-party content | `Person.build` (sari, kurta, lungi) |
| hair.glb | built by `tools/blender/build_hair.py` (Blender 4.0.2) | made by this project, no third-party content | `Person._hair` |
| vehicle_parts.glb | built by `tools/blender/build_vehicle_parts.py` (Blender 4.0.2) | made by this project, no third-party content | `Props.auto` (tub, wheel arches), `Props.cart` (spoked wheels) |
| vehicle_shells.glb | built by `tools/blender/build_vehicle_shells.py` (Blender 4.0.2) | made by this project, no third-party content | `Props.van`, `bus`, `truck`, `water_tanker`, `tempo`, `scooter` |
| campus.glb | built by `tools/blender/build_campus.py` (Blender 4.0.2) | made by this project, no third-party content | `CmrWorld._palm` (palm trunk and crown), covered court vault roof and ribs |
| characters/*.glb (male_adventurer, male_punk, male_worker, male_farmer, male_suit, male_casual_2, male_casual_hoodie, female_casual, female_formal, female_suit, female_worker) | Quaternius, Ultimate Modular Men and Ultimate Modular Women packs (https://quaternius.com), via LuanDucate/Ducz.CharacterCreator | CC0 1.0 (public domain); licence text in `game/assets/characters/LICENSE-Quaternius.txt` | `Person._build_rigged`: the player (male_adventurer) and every citizen, used unchanged |

## CMRIT audit pass (Loop 30)
No new assets. The net texture and the palm crown are generated in code at run time (`Kit.net`, `CmrWorld._crown`). `campus.glb` keeps its `palm_crown` mesh, which the game no longer uses.

## campus_kit.glb (Loop 31)
Made for this game by `tools/blender/build_campus_kit.py` (window bay, shade tree, royal palm, park bench), with Blender's `bpy` module from PyPI (Blender Foundation, GPL, used only as a tool; its output is ours). No outside models or textures.

## classroom_kit.glb (Loop 32)
Made for this game by `tools/blender/build_classroom_kit.py` with the `bpy` module (desk, chair, fan, tube light, window, whiteboard). No outside assets.

## Seated students (Loop 33)
No new assets. `seated_student.gd` poses the existing Quaternius character models in `game/assets/characters/` (CC0, see `LICENSE-Quaternius.txt`), recolours their flat materials and bakes them into static meshes at run time. The recoloured, baked copies are never saved to disk.
