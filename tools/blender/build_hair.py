"""Builds the hair and head-wear and exports game/assets/models/hair.glb.
Run (Blender 4.x, no window):   blender -b -P tools/blender/build_hair.py
Meshes (origin = the head's middle, the same origin as "head" in person.glb; colours come from the game):
  "cap":   a scalp cap that follows the skull: low at the nape, over the ears, a hairline above the brows
  "bun":   a hair bun at the back and top of the head
  "long":  long hair falling behind the shoulders, with a lock in front of each ear
  "turban": a wrapped turban with twisted folds
Blender is Z-up and the face looks toward -Y (Godot's +Z), as in build_person.py.
"""
import bpy, bmesh, math, os
from mathutils import Vector

OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "game", "assets", "models"))
os.makedirs(OUT, exist_ok=True)

def clear():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()
    for b in list(bpy.data.meshes):
        bpy.data.meshes.remove(b)

def finish(bm, name, open_shape=False):
    if open_shape:
        # an open shape (a cap, a curtain of hair) has no inside for Blender to detect, so point every face away from the head
        bm.normal_update()
        for f in bm.faces:
            if f.normal.dot(f.calc_center_median() - Vector((0, 0, 0.02))) < 0:
                f.normal_flip()
    else:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob

def cap_mesh(rx, ry, rz, bottom, seg=16, rows=6, cy=0.004):
    """A cap on an ellipsoid. `bottom(sin_theta, cos_theta)` is the height of its lower edge at each angle."""
    bm = bmesh.new()
    top = bm.verts.new((0, cy, rz))
    rings = []
    for j in range(1, rows + 1):
        ring = []
        for k in range(seg):
            th = 2 * math.pi * k / seg
            zb = max(-rz * 0.98, min(rz * 0.98, bottom(math.sin(th), math.cos(th))))
            phi_max = math.acos(zb / rz)
            phi = phi_max * j / rows
            ring.append(bm.verts.new((rx * math.sin(phi) * math.cos(th), cy + ry * math.sin(phi) * math.sin(th), rz * math.cos(phi))))
        rings.append(ring)
    for k in range(seg):
        bm.faces.new((top, rings[0][(k + 1) % seg], rings[0][k]))
    for a, b in zip(rings[:-1], rings[1:]):
        for k in range(seg):
            k2 = (k + 1) % seg
            bm.faces.new((a[k], a[k2], b[k2], b[k]))
    return bm

def ellipsoid(bm, c, r, seg=8, rings=5):
    res = bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=1.0)
    for v in res["verts"]:
        v.co = (c[0] + v.co.x * r[0], c[1] + v.co.y * r[1], c[2] + v.co.z * r[2])

def tube(bm, pts, radii, seg=6):
    """A tube through points (x, y, z) with a radius at each."""
    rings = []
    for (x, y, z), r in zip(pts, radii):
        rings.append([bm.verts.new((x + r * math.cos(2 * math.pi * k / seg), y + r * math.sin(2 * math.pi * k / seg), z)) for k in range(seg)])
    for a, b in zip(rings[:-1], rings[1:]):
        for k in range(seg):
            k2 = (k + 1) % seg
            bm.faces.new((a[k], a[k2], b[k2], b[k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])

def cap():
    # front (theta = -90 deg, sin = -1) hairline high; back (sin = +1) low at the nape; sides above the ears
    bm = cap_mesh(0.168, 0.172, 0.190, lambda s, c: -0.004 - 0.082 * s)
    return finish(bm, "cap", True)

def bun():
    bm = bmesh.new()
    ellipsoid(bm, (0, 0.135, 0.105), (0.07, 0.07, 0.065), seg=10, rings=6)
    return finish(bm, "bun")

def long_hair():
    bm = bmesh.new()
    # the curtain behind: a wide flattened tube from the nape down to mid-back
    pts = [(0, 0.115, -0.05), (0, 0.125, -0.20), (0, 0.130, -0.34), (0, 0.128, -0.44)]
    rings = []
    for (x, y, z), w in zip(pts, [0.135, 0.145, 0.14, 0.11]):
        rings.append([bm.verts.new((x + w * math.cos(2 * math.pi * k / 12), y + 0.045 * math.sin(2 * math.pi * k / 12), z)) for k in range(12)])
    for a, b in zip(rings[:-1], rings[1:]):
        for k in range(12):
            k2 = (k + 1) % 12
            bm.faces.new((a[k], a[k2], b[k2], b[k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    for sx in (-1, 1):   # a lock in front of each ear
        tube(bm, [(sx * 0.150, -0.01, 0.03), (sx * 0.158, -0.005, -0.10), (sx * 0.150, 0.01, -0.22)], [0.026, 0.030, 0.018])
    return finish(bm, "long")

def turban():
    bm = bmesh.new()
    prof = [(-0.005, 0.176, 0.05), (0.055, 0.192, 0.06), (0.115, 0.186, 0.055), (0.165, 0.158, 0.045), (0.205, 0.100, 0.03), (0.222, 0.030, 0.0)]
    rings = []
    for i, (z, r, amp) in enumerate(prof):
        ring = []
        for k in range(24):
            a = 2 * math.pi * k / 24
            rr = r * (1.0 + amp * math.sin(4 * a + z * 28.0))    # folds that spiral up the wrap
            ring.append(bm.verts.new((rr * math.cos(a), 0.006 + rr * 1.02 * math.sin(a), z)))
        rings.append(ring)
    for a, b in zip(rings[:-1], rings[1:]):
        for k in range(24):
            k2 = (k + 1) % 24
            bm.faces.new((a[k], a[k2], b[k2], b[k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    return finish(bm, "turban")

clear()
objs = [cap(), bun(), long_hair(), turban()]
bpy.ops.object.select_all(action="DESELECT")
for o in objs:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "hair.glb"), export_format="GLB", use_selection=True,
                          export_yup=True, export_apply=True, export_materials="NONE", export_texcoords=False)
print("faces:", sum(len(o.data.polygons) for o in objs), "exported to", OUT)
