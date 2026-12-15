"""Builds the CMRIT campus pieces and exports game/assets/models/campus.glb.
Run (Blender 4.x, no window):   blender -b -P tools/blender/build_campus.py
Meshes (origin at the foot / centre of the thing; colours come from the game):
  "palm_trunk": a ringed, slightly leaning royal-palm trunk, 7.6 m tall
  "palm_crown": 12 drooping fronds with serrated edges (double-sided, so they show from below), centred at the top of the trunk
  "vault_roof": an arched membrane roof 24 m long, 16 m span, 4 m rise, with a thickness, sitting on y = 0 (like the covered
                court in the photo)
  "vault_ribs": the steel arches and purlins under it (one colour)
Blender is Z-up; the exporter turns that into Godot's Y-up. The vault runs along Blender's X axis.
"""
import bpy, bmesh, math, os, random
from mathutils import Vector

OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "game", "assets", "models"))
os.makedirs(OUT, exist_ok=True)

def clear():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()
    for b in list(bpy.data.meshes):
        bpy.data.meshes.remove(b)

def finish(bm, name, flip_check=False):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob

def palm_trunk():
    bm = bmesh.new()
    H, seg, rings = 7.6, 10, 26
    rng = random.Random(5)
    prev = None
    for i in range(rings + 1):
        t = i / rings
        z = H * t
        # a slow lean, a swelling near the foot, thinner toward the crown, a ring bulge every other step
        cx = 0.35 * t * t
        r = 0.20 + 0.12 * (1 - t) ** 3 - 0.05 * t
        if i % 2 == 1:
            r *= 1.10    # the leaf-scar rings of a royal palm
        ring = [bm.verts.new((cx + r * math.cos(2 * math.pi * k / seg), r * math.sin(2 * math.pi * k / seg), z)) for k in range(seg)]
        if prev:
            for k in range(seg):
                k2 = (k + 1) % seg
                bm.faces.new((prev[k], prev[k2], ring[k2], ring[k]))
        prev = ring
    bm.faces.new(prev)
    return finish(bm, "palm_trunk")

def palm_crown():
    bm = bmesh.new()
    rng = random.Random(9)
    top = Vector((0.35, 0.0, 7.6))
    nfr = 12
    for f in range(nfr):
        a = 2 * math.pi * f / nfr + rng.uniform(-0.12, 0.12)
        L = rng.uniform(2.9, 3.6)
        pitch0 = math.radians(rng.uniform(30, 52))
        droop = math.radians(rng.uniform(70, 100))
        segs = 12
        pts = []
        pos = Vector((0, 0, 0))
        for s in range(segs + 1):
            t = s / segs
            pitch = pitch0 - droop * t * t
            step = L / segs
            pos = pos + Vector((math.cos(pitch) * step, 0, math.sin(pitch) * step)) if s > 0 else pos
            pts.append((pos.copy(), t))
        def rot(v):
            return Vector((v.x * math.cos(a) - v.y * math.sin(a), v.x * math.sin(a) + v.y * math.cos(a), v.z))
        left, mid, right = [], [], []
        for s, (p, t) in enumerate(pts):
            w = 0.62 * (math.sin(math.pi * min(0.98, t * 0.95 + 0.05)) ** 0.7) * (1.0 + (0.28 if s % 2 else -0.22))   # serrated edge: leaflets
            w = max(w, 0.02)
            fold = 0.07 * w
            base = rot(p) + top
            side = rot(Vector((0, 1, 0)))
            left.append(bm.verts.new(base + side * w + Vector((0, 0, -fold))))
            mid.append(bm.verts.new(base + Vector((0, 0, fold * 1.5))))
            right.append(bm.verts.new(base - side * w + Vector((0, 0, -fold))))
        for s in range(segs):
            for (a0, a1) in ((left, mid), (mid, right)):
                q = (a0[s], a0[s + 1], a1[s + 1], a1[s])
                bm.faces.new(q)
                back = [bm.verts.new(v.co + Vector((0, 0, -0.004))) for v in reversed(q)]   # separate points: the back face, so the frond shows from below too
                bm.faces.new(back)
    return finish(bm, "palm_crown")

def vault():
    L, span, rise, th = 24.0, 16.0, 4.0, 0.12
    # circle through the foot points (+-span/2, 0) and the crown (0, rise)
    R = (span * span / 4 + rise * rise) / (2 * rise)
    cz = rise - R
    n = 16
    arc = []
    for i in range(n + 1):
        a = -math.asin((span / 2) / R) + 2 * math.asin((span / 2) / R) * i / n
        arc.append((R * math.sin(a), cz + R * math.cos(a)))
    bm = bmesh.new()
    xs = [-L / 2, L / 2]
    for (outer, inner) in ((0.0, -th),):
        rings = []
        for x in xs:
            ro = [bm.verts.new((x, y, z)) for (y, z) in arc]
            ri = [bm.verts.new((x, y * (R - th) / R, cz + (z - cz) * (R - th) / R)) for (y, z) in arc]
            rings.append((ro, ri))
        for i in range(n):
            bm.faces.new((rings[0][0][i], rings[1][0][i], rings[1][0][i + 1], rings[0][0][i + 1]))      # outer skin
            bm.faces.new((rings[0][1][i + 1], rings[1][1][i + 1], rings[1][1][i], rings[0][1][i]))      # inner skin
        for ri_, (ro, ri) in enumerate(rings):                                                          # the two open ends
            for i in range(n):
                if ri_ == 0:
                    bm.faces.new((ro[i], ro[i + 1], ri[i + 1], ri[i]))
                else:
                    bm.faces.new((ro[i + 1], ro[i], ri[i], ri[i + 1]))
    roof = finish(bm, "vault_roof")
    bm = bmesh.new()
    def tube(p0, p1, r=0.07, seg=6):
        d = (Vector(p1) - Vector(p0))
        ln = d.length
        res = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r, depth=ln)
        q = Vector((0, 0, 1)).rotation_difference(d.normalized())
        for v in res["verts"]:
            v.co = q @ v.co + (Vector(p0) + Vector(p1)) / 2
    for x in (-L / 2 + 0.3, -L / 4, 0.0, L / 4, L / 2 - 0.3):         # five steel arches
        pts = [(x, y * (R - 0.25) / R, cz + (z - cz) * (R - 0.25) / R) for (y, z) in arc]
        for i in range(n):
            tube(pts[i], pts[i + 1], 0.09)
        for i in range(0, n + 1, 4):                                     # hangers up to the roof
            tube(pts[i], (x, arc[i][0] * (R - th) / R, cz + (arc[i][1] - cz) * (R - th) / R), 0.04)
    for k in (-0.3, 0.3, 0.0):                                            # purlins along the length
        i = int((0.5 + k) * n)
        tube((-L / 2 + 0.3, *( arc[i][0] * (R - 0.25) / R, cz + (arc[i][1] - cz) * (R - 0.25) / R)), (L / 2 - 0.3, arc[i][0] * (R - 0.25) / R, cz + (arc[i][1] - cz) * (R - 0.25) / R), 0.05)
    ribs = finish(bm, "vault_ribs")
    return [roof, ribs]

clear()
objs = [palm_trunk(), palm_crown()] + vault()
bpy.ops.object.select_all(action="DESELECT")
for o in objs:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "campus.glb"), export_format="GLB", use_selection=True,
                          export_yup=True, export_apply=True, export_materials="NONE", export_texcoords=False)
print("faces:", sum(len(o.data.polygons) for o in objs), "exported to", OUT)
