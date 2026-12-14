"""Builds the body parts of the animated people (vendors, citizens, workers) and exports game/assets/models/person.glb.
Run (Blender 4.x, no window):   blender -b -P tools/blender/build_person.py
Meshes (each centred on the pivot the game rotates it about; colours come from the game, so they are untextured):
  "torso_m" / "torso_f": shirt and blouse torso with shoulders, chest and waist, origin at the torso middle
  "arm":  tapered sleeve with an elbow, origin at the shoulder, hanging down to the wrist at z = -0.46
  "hand": a flattened hand with a thumb, centred on its own middle
  "leg":  thigh, knee and calf, origin at the hip, ending at the ankle at z = -0.80
  "shoe": a rounded sandal / shoe, centred on its own middle, toe forward
  "head": egg-shaped head with jaw, chin and ears, origin at the head middle (the face details stay in the game)
In this model the person faces Blender's -Y, which the exporter turns into Godot's +Z (how the Person scene is built).
"""
import bpy, bmesh, math, os

OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "game", "assets", "models"))
os.makedirs(OUT, exist_ok=True)

def clear():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()
    for b in list(bpy.data.meshes):
        bpy.data.meshes.remove(b)

def ring(bm, z, cx, cy, rx, ry, seg, p):
    out = []
    for k in range(seg):
        a = 2 * math.pi * k / seg
        c, s = math.cos(a), math.sin(a)
        out.append(bm.verts.new((cx + rx * math.copysign(abs(c) ** p, c), cy + ry * math.copysign(abs(s) ** p, s), z)))
    return out

def loft(bm, st, seg=12, p=0.85, cap_top=True, cap_bottom=True):
    """st: list of (z, cx, cy, rx, ry), bottom to top (or any order)."""
    rings = [ring(bm, z, cx, cy, rx, ry, seg, p) for (z, cx, cy, rx, ry) in st]
    for a, b in zip(rings[:-1], rings[1:]):
        for k in range(seg):
            k2 = (k + 1) % seg
            bm.faces.new((a[k], a[k2], b[k2], b[k]))
    if cap_bottom:
        bm.faces.new(list(reversed(rings[0])))
    if cap_top:
        bm.faces.new(rings[-1])

def ellipsoid(bm, c, r, seg=8, rings=5):
    res = bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=1.0)
    for v in res["verts"]:
        v.co = (c[0] + v.co.x * r[0], c[1] + v.co.y * r[1], c[2] + v.co.z * r[2])

def obj(bm, name):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob

def torso(female):
    bm = bmesh.new()
    if female:
        st = [(-0.31, 0, 0, 0.185, 0.125), (-0.18, 0, 0, 0.165, 0.115), (-0.04, 0, -0.005, 0.175, 0.125),
              (0.10, 0, -0.02, 0.205, 0.15), (0.22, 0, 0, 0.20, 0.13), (0.28, 0, 0, 0.15, 0.11), (0.31, 0, 0, 0.07, 0.07)]
    else:
        st = [(-0.31, 0, 0, 0.205, 0.135), (-0.14, 0, 0, 0.19, 0.13), (0.06, 0, -0.01, 0.235, 0.15),
              (0.22, 0, 0, 0.255, 0.14), (0.28, 0, 0, 0.17, 0.115), (0.31, 0, 0, 0.075, 0.075)]
    loft(bm, st, seg=12, p=0.8)
    return obj(bm, "torso_f" if female else "torso_m")

def arm():
    bm = bmesh.new()
    loft(bm, [(0.065, 0, 0, 0.060, 0.060), (0.0, 0, 0, 0.064, 0.064), (-0.14, 0, 0, 0.055, 0.055),
              (-0.27, 0, 0, 0.047, 0.047), (-0.38, 0, 0, 0.041, 0.041), (-0.46, 0, 0, 0.037, 0.037)], seg=8, p=1.0)
    return obj(bm, "arm")

def hand():
    bm = bmesh.new()
    ellipsoid(bm, (0, 0, -0.04), (0.040, 0.020, 0.058), seg=8, rings=5)
    ellipsoid(bm, (0.032, -0.012, -0.012), (0.014, 0.014, 0.03), seg=6, rings=4)   # thumb
    return obj(bm, "hand")

def leg():
    bm = bmesh.new()
    loft(bm, [(0.0, 0, 0, 0.088, 0.092), (-0.18, 0, 0, 0.082, 0.085), (-0.42, 0, 0.002, 0.060, 0.064),
              (-0.60, 0, 0.006, 0.062, 0.070), (-0.75, 0, 0, 0.042, 0.044), (-0.80, 0, 0, 0.040, 0.042)], seg=8, p=1.0)
    return obj(bm, "leg")

def shoe():
    bm = bmesh.new()
    # a rounded shoe: long and low at the sole (toe toward -Y), shorter at the ankle opening
    loft(bm, [(-0.040, 0, -0.040, 0.058, 0.130), (-0.005, 0, -0.035, 0.062, 0.125), (0.030, 0, -0.012, 0.052, 0.075)], seg=10, p=0.8)
    return obj(bm, "shoe")

def head():
    bm = bmesh.new()
    # (z, cx, cy, rx, ry): chin pushed a little forward (-Y), crown rounded
    loft(bm, [(-0.150, 0, -0.012, 0.040, 0.050), (-0.125, 0, -0.012, 0.085, 0.085), (-0.07, 0, -0.005, 0.124, 0.122),
              (0.0, 0, 0, 0.143, 0.146), (0.07, 0, 0.004, 0.146, 0.150), (0.12, 0, 0.006, 0.125, 0.130),
              (0.155, 0, 0.004, 0.075, 0.080), (0.168, 0, 0.003, 0.025, 0.028)], seg=12, p=1.0)
    for sx in (-1, 1):   # ears
        ellipsoid(bm, (sx * 0.145, 0.012, 0.0), (0.018, 0.034, 0.045), seg=6, rings=4)
    return obj(bm, "head")

clear()
objs = [torso(False), torso(True), arm(), hand(), leg(), shoe(), head()]
bpy.ops.object.select_all(action="DESELECT")
for o in objs:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "person.glb"), export_format="GLB", use_selection=True,
                          export_yup=True, export_apply=True, export_materials="NONE", export_texcoords=False)
print("faces:", sum(len(o.data.polygons) for o in objs), "exported to", OUT)
