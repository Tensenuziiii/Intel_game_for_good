"""Builds the market-stall counter and exports game/assets/models/stall.glb.
Run (Blender 4.x, no window):   blender -b -P tools/blender/build_stall.py
Meshes (both centred on their own middle; the game places them where the old boxes were):
  "counter": plank-built body, 2.60 wide x 0.90 deep x 0.90 high (vertical planks, corner posts, a toe board)
  "top":     boarded work surface, 2.70 x 1.00 x 0.06, six boards with hairline gaps and uneven ends
Hand-made look: every plank has a slightly different length, tilt and depth. Deterministic (fixed seed).
Blender is Z-up; the glTF exporter converts to Godot's Y-up.
"""
import bpy, bmesh, math, os, random
from mathutils import Vector, Matrix

OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "game", "assets", "models"))
os.makedirs(OUT, exist_ok=True)

def clear():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()
    for b in list(bpy.data.meshes):
        bpy.data.meshes.remove(b)

def box(bm, c, size, rz=0.0, rx=0.0):
    res = bmesh.ops.create_cube(bm, size=1.0)
    v = res["verts"]
    bmesh.ops.scale(bm, vec=Vector(size), verts=v)
    bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(rz, 3, "Z") @ Matrix.Rotation(rx, 3, "X"), verts=v)
    bmesh.ops.translate(bm, vec=Vector(c), verts=v)

def obj(bm, name):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob

def build():
    rng = random.Random(11)
    W, D, H = 2.60, 0.90, 0.90
    bm = bmesh.new()
    # corner posts and a toe board near the ground
    for sx in (-1, 1):
        for sy in (-1, 1):
            box(bm, (sx * (W / 2 - 0.045), sy * (D / 2 - 0.045), 0), (0.09, 0.09, H))
    # vertical planks on the long sides (front and back), about 0.20 wide with gaps
    n = 13
    pw = (W - 0.18) / n
    for side in (-1, 1):
        for i in range(n):
            x = -W / 2 + 0.09 + pw * (i + 0.5)
            h = H - 0.10 - rng.uniform(0.0, 0.05)
            box(bm, (x, side * (D / 2 - 0.012), -H / 2 + 0.04 + h / 2 + 0.02), (pw - 0.012, 0.024, h), rng.uniform(-0.01, 0.01))
    # planks on the short ends
    m = 4
    pd = (D - 0.18) / m
    for side in (-1, 1):
        for i in range(m):
            y = -D / 2 + 0.09 + pd * (i + 0.5)
            h = H - 0.10 - rng.uniform(0.0, 0.05)
            box(bm, (side * (W / 2 - 0.012), y, -H / 2 + 0.04 + h / 2 + 0.02), (0.024, pd - 0.012, h), rng.uniform(-0.01, 0.01))
    # two horizontal rails that tie the planks together, proud of the surface
    for z in (-0.28, 0.22):
        for side in (-1, 1):
            box(bm, (0, side * (D / 2 + 0.004), z), (W - 0.12, 0.016, 0.06))
    counter = obj(bm, "counter")
    # top: six boards along the length
    bm = bmesh.new()
    k = 6
    bd = 1.00 / k
    for i in range(k):
        y = -0.5 + bd * (i + 0.5)
        L = 2.70 - rng.uniform(0.0, 0.06)
        box(bm, (rng.uniform(-0.02, 0.02), y, rng.uniform(-0.004, 0.004)), (L, bd - 0.008, 0.06), rng.uniform(-0.006, 0.006))
    top = obj(bm, "top")
    return [counter, top]

clear()
objs = build()
bpy.ops.object.select_all(action="DESELECT")
for o in objs:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "stall.glb"), export_format="GLB", use_selection=True,
                          export_yup=True, export_apply=True, export_materials="NONE", export_texcoords=False)
print("faces:", sum(len(o.data.polygons) for o in objs), "exported to", OUT)
