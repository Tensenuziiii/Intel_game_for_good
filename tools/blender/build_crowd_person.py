"""Builds the background-crowd person and exports game/assets/models/crowd_person.glb.
Run (Blender 4.x, no window):   blender -b -P tools/blender/build_crowd_person.py
Four meshes, each drawn as one MultiMesh in the game with a per-person colour:
  "body": clothes (long kurta / shirt shape with shoulders and hanging arms), origin 0.75 m above the ground
  "legs": legs and shoes (trouser colour), same origin as body
  "hair": a hair cap sitting on the head, same origin as body
  "head": the head, origin at the head centre (0.87 m above the body origin)
About 200 faces (quads) in total. Nearly symmetric front to back, because the crowd does not turn to face a direction.
"""
import bpy, bmesh, math, os

OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "game", "assets", "models"))
os.makedirs(OUT, exist_ok=True)

def clear():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()
    for b in list(bpy.data.meshes):
        bpy.data.meshes.remove(b)

def lathe(bm, profile, seg=10, cx=0.0, cy=0.0, depth=1.0, cap_top=True, cap_bottom=True):
    """Turns (radius, z) points about the Z axis; `depth` squashes front-to-back (elliptical body)."""
    rings = []
    for (r, z) in profile:
        rings.append([bm.verts.new((cx + r * math.cos(2 * math.pi * k / seg), cy + r * depth * math.sin(2 * math.pi * k / seg), z)) for k in range(seg)])
    for a, b in zip(rings[:-1], rings[1:]):
        for k in range(seg):
            k2 = (k + 1) % seg
            bm.faces.new((a[k], a[k2], b[k2], b[k]))
    if cap_bottom:
        bm.faces.new(list(reversed(rings[0])))
    if cap_top:
        bm.faces.new(rings[-1])

def limb(bm, x, z0, z1, r0, r1, seg=6, lean=0.0):
    """A thin tapered tube from z0 (r0) up to z1 (r1); its top is shifted sideways by `lean`."""
    rings = []
    for (z, r, dx) in ((z0, r0, 0.0), (z1, r1, lean)):
        rings.append([bm.verts.new((x + dx + r * math.cos(2 * math.pi * k / seg), r * math.sin(2 * math.pi * k / seg), z)) for k in range(seg)])
    for k in range(seg):
        k2 = (k + 1) % seg
        bm.faces.new((rings[0][k], rings[0][k2], rings[1][k2], rings[1][k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[1])

def obj(bm, name):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob

def build():
    # body: z = 0 is 0.75 m above the ground (hips about -0.05), shoulders at 0.62
    bm = bmesh.new()
    lathe(bm, [(0.215, -0.34), (0.195, -0.12), (0.165, 0.18), (0.205, 0.46), (0.195, 0.58), (0.10, 0.64), (0.055, 0.67)], seg=10, depth=0.72)
    limb(bm, -0.235, -0.02, 0.56, 0.042, 0.055, lean=0.03)
    limb(bm, 0.235, -0.02, 0.56, 0.042, 0.055, lean=-0.03)
    body = obj(bm, "body")
    # legs and shoes
    bm = bmesh.new()
    for x in (-0.085, 0.085):
        limb(bm, x, -0.72, -0.30, 0.052, 0.068)
        lathe(bm, [(0.05, -0.75), (0.062, -0.72)], seg=6, cx=x, cy=0.02)     # shoe
    legs = obj(bm, "legs")
    # hair cap
    bm = bmesh.new()
    lathe(bm, [(0.128, 0.87), (0.132, 0.93), (0.11, 0.99), (0.06, 1.03)], seg=10, cap_bottom=False)
    hair = obj(bm, "hair")
    # head: sphere-ish, slightly tall, origin at its centre
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=0.115)
    for v in bm.verts:
        v.co.z *= 1.12
    head = obj(bm, "head")
    return [body, legs, hair, head]

clear()
objs = build()
bpy.ops.object.select_all(action="DESELECT")
for o in objs:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "crowd_person.glb"), export_format="GLB", use_selection=True,
                          export_yup=True, export_apply=True, export_materials="NONE", export_texcoords=False)
print("tris:", sum(len(o.data.polygons) for o in objs), "exported to", OUT)
