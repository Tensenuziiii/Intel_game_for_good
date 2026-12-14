"""Builds vehicle parts and exports game/assets/models/vehicle_parts.glb.
Run (Blender 4.x, no window):   blender -b -P tools/blender/build_vehicle_parts.py
Meshes (origin = where the game places them; colours come from the game):
  "auto_tub":  the rounded lower body of an auto-rickshaw, 1.3 m wide, from z = -0.65 to z = +1.25, centred at height 0.62 (Godot axes)
  "fender":    a wheel arch (a half ring, 0.16 m wide) for a wheel of radius 0.27; origin at the wheel centre
  "wheel_spoked": a handcart wheel with a rim, 12 spokes and a hub, radius 0.42, 0.07 m wide, axis along X
Blender is Z-up and the front of a vehicle is +Y (the exporter turns that into Godot's -Z).
"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "game", "assets", "models"))
os.makedirs(OUT, exist_ok=True)

def clear():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()
    for b in list(bpy.data.meshes):
        bpy.data.meshes.remove(b)

def finish(bm, name):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob

def ring(bm, y, cx, zc, rx, rz, seg, p):
    out = []
    for k in range(seg):
        a = 2 * math.pi * k / seg
        c, s = math.cos(a), math.sin(a)
        out.append(bm.verts.new((cx + rx * math.copysign(abs(c) ** p, c), y, zc + rz * math.copysign(abs(s) ** p, s))))
    return out

def auto_tub():
    bm = bmesh.new()
    # stations along the vehicle: (y forward in Blender = -z in Godot), centre height, half width, half height
    st = [(0.65, 0.60, 0.50, 0.20), (0.20, 0.62, 0.63, 0.29), (-0.60, 0.62, 0.66, 0.30), (-1.25, 0.60, 0.62, 0.25)]
    rings = [ring(bm, y, 0.0, zc, rx, rz, 14, 0.45) for (y, zc, rx, rz) in st]
    for a, b in zip(rings[:-1], rings[1:]):
        for k in range(14):
            k2 = (k + 1) % 14
            bm.faces.new((a[k], a[k2], b[k2], b[k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    return finish(bm, "auto_tub")

def fender():
    bm = bmesh.new()
    R, r, w, n = 0.335, 0.30, 0.08, 10
    outer = []
    inner = []
    for i in range(n + 1):
        a = math.pi * i / n
        outer.append((R * math.cos(a), R * math.sin(a)))
        inner.append((r * math.cos(a), r * math.sin(a)))
    def v(x, y, z):
        return bm.verts.new((x, y, z))
    for i in range(n):
        for (pa, pb, flip) in ((outer, outer, False), (inner, inner, True)):
            pass
        # outer surface, inner surface and the two side faces of each segment
        o0, o1 = outer[i], outer[i + 1]
        i0, i1 = inner[i], inner[i + 1]
        a = [v(-w, o0[0], o0[1]), v(w, o0[0], o0[1]), v(w, o1[0], o1[1]), v(-w, o1[0], o1[1])]
        b = [v(-w, i0[0], i0[1]), v(w, i0[0], i0[1]), v(w, i1[0], i1[1]), v(-w, i1[0], i1[1])]
        bm.faces.new(a)
        bm.faces.new(list(reversed(b)))
        bm.faces.new((a[0], a[3], b[3], b[0]))
        bm.faces.new((a[1], b[1], b[2], a[2]))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    return finish(bm, "fender")

def wheel_spoked():
    bm = bmesh.new()
    R, rim_w, rim_t, seg = 0.42, 0.07, 0.035, 24
    # the rim: a ring with a square-ish profile
    outer_r, inner_r = R, R - rim_t
    rings = []
    for (r_, x_) in ((outer_r, -rim_w / 2), (outer_r, rim_w / 2), (inner_r, rim_w / 2), (inner_r, -rim_w / 2)):
        rings.append([bm.verts.new((x_, r_ * math.cos(2 * math.pi * k / seg), r_ * math.sin(2 * math.pi * k / seg))) for k in range(seg)])
    for i in range(4):
        a, b = rings[i], rings[(i + 1) % 4]
        for k in range(seg):
            k2 = (k + 1) % seg
            bm.faces.new((a[k], a[k2], b[k2], b[k]))
    # 12 spokes: thin bars from the hub to the rim
    for s in range(12):
        ang = 2 * math.pi * s / 12
        res = bmesh.ops.create_cube(bm, size=1.0)
        vs = res["verts"]
        bmesh.ops.scale(bm, vec=Vector((0.014, R - rim_t - 0.05, 0.014)), verts=vs)
        bmesh.ops.translate(bm, vec=Vector((0, (R - rim_t + 0.05) / 2, 0)), verts=vs)
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(ang, 3, "X"), verts=vs)
    # the hub
    hub = bmesh.ops.create_cone(bm, cap_ends=True, segments=10, radius1=0.05, radius2=0.05, depth=0.10)
    bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, "Y"), verts=hub["verts"])
    return finish(bm, "wheel_spoked")

clear()
objs = [auto_tub(), fender(), wheel_spoked()]
bpy.ops.object.select_all(action="DESELECT")
for o in objs:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "vehicle_parts.glb"), export_format="GLB", use_selection=True,
                          export_yup=True, export_apply=True, export_materials="NONE", export_texcoords=False)
print("faces:", sum(len(o.data.polygons) for o in objs), "exported to", OUT)
