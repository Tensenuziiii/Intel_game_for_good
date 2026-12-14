"""Builds the garments of the animated people and exports game/assets/models/garments.glb.
Run (Blender 4.x, no window):   blender -b -P tools/blender/build_garments.py
Meshes (each centred on the point the game places it at; colours come from the game):
  "sari_skirt": pleated sari wrap from the waist to the ankles, 0.78 m tall, pleats deepest at the hem
  "kurta":      knee-length kurta with a flare and side slits, 0.45 m tall
  "lungi":      wrapped lungi with soft folds and a knot at the front, 0.62 m tall
The person faces Blender's -Y (Godot's +Z). Folds are radial sine ripples, so they read in the sun without textures.
"""
import bpy, bmesh, math, os

OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "game", "assets", "models"))
os.makedirs(OUT, exist_ok=True)

def clear():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()
    for b in list(bpy.data.meshes):
        bpy.data.meshes.remove(b)

def smooth(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)

def garment(name, profile, seg, folds, depth, slit=0.0, phase=0.0):
    """profile: [(z, radius, fold_amplitude)], bottom to top. `depth` squashes front to back.
    `slit` raises the bottom ring at the sides (kurta slits) by that many metres."""
    bm = bmesh.new()
    rings = []
    for i, (z, r, amp) in enumerate(profile):
        ring = []
        for k in range(seg):
            a = 2 * math.pi * k / seg
            rr = r * (1.0 + amp * math.sin(folds * a + phase))
            zz = z
            if slit and i <= 1:
                zz += slit * smooth(0.78, 1.0, abs(math.cos(a))) * (1.0 - i * 0.5)
            ring.append(bm.verts.new((rr * math.cos(a), rr * math.sin(a) * depth, zz)))
        rings.append(ring)
    for a_, b_ in zip(rings[:-1], rings[1:]):
        for k in range(seg):
            k2 = (k + 1) % seg
            bm.faces.new((a_[k], a_[k2], b_[k2], b_[k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    return bm

def finish(bm, name):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob

def sari():
    bm = garment("sari_skirt", [(-0.39, 0.275, 0.050), (-0.28, 0.262, 0.045), (-0.10, 0.232, 0.030),
                                (0.12, 0.200, 0.020), (0.30, 0.178, 0.012), (0.39, 0.170, 0.006)], 36, 18, 0.85)
    return finish(bm, "sari_skirt")

def kurta():
    bm = garment("kurta", [(-0.225, 0.262, 0.030), (-0.15, 0.248, 0.028), (0.0, 0.222, 0.020),
                           (0.14, 0.208, 0.012), (0.225, 0.20, 0.006)], 32, 10, 0.80, slit=0.13, phase=0.4)
    return finish(bm, "kurta")

def lungi():
    bm = garment("lungi", [(-0.31, 0.245, 0.040), (-0.20, 0.236, 0.036), (0.0, 0.212, 0.028),
                           (0.20, 0.192, 0.020), (0.31, 0.182, 0.010)], 32, 12, 0.80, phase=1.1)
    # the knot at the waist front (Godot +Z is Blender -Y)
    res = bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=5, radius=1.0)
    for v in res["verts"]:
        v.co = (v.co.x * 0.05, -0.20 + v.co.y * 0.045, 0.24 + v.co.z * 0.06)
    return finish(bm, "lungi")

clear()
objs = [sari(), kurta(), lungi()]
bpy.ops.object.select_all(action="DESELECT")
for o in objs:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "garments.glb"), export_format="GLB", use_selection=True,
                          export_yup=True, export_apply=True, export_materials="NONE", export_texcoords=False)
print("faces:", sum(len(o.data.polygons) for o in objs), "exported to", OUT)
