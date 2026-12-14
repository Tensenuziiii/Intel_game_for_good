"""Builds the street clutter models and exports them as .glb into game/assets/models/.
Run (Blender 4.x, no window):   blender -b -P tools/blender/build_clutter.py
Models: crate.glb (open slatted wooden crate, 0.70 x 0.50 x 0.38 m, origin at the centre),
        barrel.glb (two meshes named "wood" and "hoops", 0.50 m wide, 0.80 m tall, origin at the centre).
Deterministic (fixed seed), so re-running gives the same files. No textures: colour and surface detail
come from the game's materials, so the meshes stay small and keep merging with the rest of the street.
Blender is Z-up; the glTF exporter converts to Godot's Y-up, so Blender's -Y side faces Godot's +Z.
"""
import bpy, bmesh, math, os, random
from mathutils import Vector

OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "game", "assets", "models"))
os.makedirs(OUT, exist_ok=True)

def clear():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()
    for block in (bpy.data.meshes, bpy.data.materials):
        for b in list(block):
            block.remove(b)

def add_box(bm, centre, size, rot_z=0.0):
    """A box added to bmesh `bm`, centred at `centre` with full `size`, turned about Z by rot_z."""
    res = bmesh.ops.create_cube(bm, size=1.0)
    verts = res["verts"]
    bmesh.ops.scale(bm, vec=Vector(size), verts=verts)
    bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=__import__("mathutils").Matrix.Rotation(rot_z, 3, "Z"), verts=verts)
    bmesh.ops.translate(bm, vec=Vector(centre), verts=verts)

def to_object(bm, name):
    me = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob

def build_crate():
    rng = random.Random(7)
    W, D, H = 0.70, 0.50, 0.38       # x, y (depth), z (height)
    post = 0.045
    bm = bmesh.new()
    # four corner posts, standing a touch proud so the crate has an edge
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_box(bm, (sx * (W / 2 - post / 2), sy * (D / 2 - post / 2), 0), (post, post, H))
    # slats: three per side, with gaps, each a little different so it looks hand-made
    slat_h, gap = 0.085, 0.032
    z0 = -H / 2 + 0.03
    for i in range(3):
        z = z0 + slat_h / 2 + i * (slat_h + gap)
        for sy in (-1, 1):   # long sides
            add_box(bm, (rng.uniform(-0.004, 0.004), sy * (D / 2 - 0.012), z + rng.uniform(-0.004, 0.004)),
                    (W - 0.01 - rng.uniform(0, 0.02), 0.024, slat_h), rng.uniform(-0.012, 0.012))
        for sx in (-1, 1):   # short sides
            add_box(bm, (sx * (W / 2 - 0.012), rng.uniform(-0.004, 0.004), z + rng.uniform(-0.004, 0.004)),
                    (0.024, D - 0.01 - rng.uniform(0, 0.02), slat_h), rng.uniform(-0.012, 0.012))
    # floor boards
    for i in range(4):
        add_box(bm, (0, -D / 2 + 0.06 + i * ((D - 0.12) / 3), -H / 2 + 0.014), (W - 0.04, 0.09, 0.028))
    # a top rim on the long sides
    for sy in (-1, 1):
        add_box(bm, (0, sy * (D / 2 - 0.012), H / 2 - 0.012), (W, 0.03, 0.024))
    return to_object(bm, "crate")

def lathe(profile, segments, name):
    """Turns a list of (radius, z) points about the Z axis into a closed mesh."""
    bm = bmesh.new()
    rings = []
    for (r, z) in profile:
        ring = [bm.verts.new((r * math.cos(2 * math.pi * k / segments), r * math.sin(2 * math.pi * k / segments), z))
                for k in range(segments)]
        rings.append(ring)
    for a, b in zip(rings[:-1], rings[1:]):
        for k in range(segments):
            k2 = (k + 1) % segments
            bm.faces.new((a[k], a[k2], b[k2], b[k]))
    for ring, flip in ((rings[0], True), (rings[-1], False)):
        bm.faces.new(list(reversed(ring)) if flip else ring)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return to_object(bm, name)

def build_barrel():
    H, R_END, R_MID = 0.80, 0.215, 0.26
    prof = []
    n = 8
    for i in range(n + 1):
        t = i / n
        prof.append((R_END + (R_MID - R_END) * math.sin(math.pi * t), -H / 2 + H * t))
    wood = lathe(prof, 16, "wood")
    # steel hoops: slightly proud thin rings
    bm = bmesh.new()
    for t in (0.12, 0.30, 0.70, 0.88):
        r = R_END + (R_MID - R_END) * math.sin(math.pi * t) + 0.008
        z = -H / 2 + H * t
        ring_o = [bm.verts.new((r * math.cos(2 * math.pi * k / 16), r * math.sin(2 * math.pi * k / 16), z + dz)) for dz in (-0.018, 0.018) for k in range(16)]
        lo, hi = ring_o[:16], ring_o[16:]
        for k in range(16):
            k2 = (k + 1) % 16
            bm.faces.new((lo[k], lo[k2], hi[k2], hi[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    hoops = to_object(bm, "hoops")
    return wood, hoops

def export(objs, filename):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, filename), export_format="GLB", use_selection=True,
                              export_yup=True, export_apply=True, export_materials="NONE", export_texcoords=False)

clear()
export([build_crate()], "crate.glb")
clear()
export(list(build_barrel()), "barrel.glb")
print("exported to", OUT)
