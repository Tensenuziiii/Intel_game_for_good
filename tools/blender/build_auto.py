"""Builds the shaped parts of the auto-rickshaw and exports game/assets/models/auto.glb.
Run (Blender 4.x, no window):   blender -b -P tools/blender/build_auto.py
Meshes (origin = the auto's own origin, so the game places them at (0,0,0)):
  "nose": the rounded front fairing, from the headlight back to the windscreen
  "roof": the curved canopy with a drooping front visor
The chassis, seat, wheels, glass, lamp and collider stay in props.gd.
Blender is Z-up and its +Y is the auto's front; the glTF exporter turns that into Godot's -Z (front).
"""
import bpy, bmesh, math, os

OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "game", "assets", "models"))
os.makedirs(OUT, exist_ok=True)

def clear():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()
    for b in list(bpy.data.meshes):
        bpy.data.meshes.remove(b)

def ring(bm, y, cx, zc, rx, rz, seg, p):
    """One ring of a rounded box: p < 1 squares the shape, p = 1 is an ellipse."""
    out = []
    for k in range(seg):
        a = 2 * math.pi * k / seg
        c, s = math.cos(a), math.sin(a)
        x = cx + rx * math.copysign(abs(c) ** p, c)
        z = zc + rz * math.copysign(abs(s) ** p, s)
        out.append(bm.verts.new((x, y, z)))
    return out

def loft(bm, stations, seg=12, p=0.6):
    rings = [ring(bm, y, cx, zc, rx, rz, seg, p) for (y, cx, zc, rx, rz) in stations]
    for a, b in zip(rings[:-1], rings[1:]):
        for k in range(seg):
            k2 = (k + 1) % seg
            bm.faces.new((a[k], a[k2], b[k2], b[k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])

def obj(bm, name):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob

def build():
    bm = bmesh.new()
    # (y forward, centre x, centre height, half width, half height)
    loft(bm, [(1.44, 0.0, 0.60, 0.07, 0.10), (1.34, 0.0, 0.60, 0.20, 0.19), (1.12, 0.0, 0.62, 0.33, 0.28),
              (0.86, 0.0, 0.66, 0.38, 0.34), (0.55, 0.0, 0.70, 0.39, 0.36)], seg=12, p=0.7)
    nose = obj(bm, "nose")
    bm = bmesh.new()
    loft(bm, [(1.32, 0.0, 1.76, 0.60, 0.03), (1.15, 0.0, 1.82, 0.68, 0.04), (0.60, 0.0, 1.92, 0.73, 0.045),
              (0.0, 0.0, 1.96, 0.74, 0.05), (-0.70, 0.0, 1.93, 0.74, 0.05), (-1.15, 0.0, 1.85, 0.70, 0.045)], seg=12, p=0.35)
    roof = obj(bm, "roof")
    return [nose, roof]

clear()
objs = build()
bpy.ops.object.select_all(action="DESELECT")
for o in objs:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "auto.glb"), export_format="GLB", use_selection=True,
                          export_yup=True, export_apply=True, export_materials="NONE", export_texcoords=False)
print("faces:", sum(len(o.data.polygons) for o in objs), "exported to", OUT)
