"""Builds the modelled pieces that make the CMRIT campus read as real up close, and exports game/assets/models/campus_kit.glb.
Run (Blender 4.x or 5.x, no window):   blender -b -P tools/blender/build_campus_kit.py
Or with the `bpy` module:               python tools/blender/build_campus_kit.py

Conventions: Blender is Z-up, and "outward" (toward the viewer, Godot +Z after export) is Blender -Y.
Colours come from the game (one mesh = one colour), so every part that has its own colour is its own mesh.

  bay_frame   white window surround: bevelled frame, centre mullion and a top transom. 2.70 m wide x 1.95 m tall, 0.14 m deep. Origin: window centre on the wall plane.
  bay_glass   the glass pane, set back inside the frame (a real reveal).
  bay_trim    sill (with a drip lip) and a sunshade with a fascia lip above the window.
  tree_trunk  a branching trunk with a root flare, about 5 m tall.
  tree_dark   the dense inner canopy (displaced blobs).        tree_light  lighter clumps on top and on the sun side.
  palm_trunk  a straight ringed royal-palm trunk, 7.4 m tall, origin at the foot.
  palm_crown  14 arching fronds with pinnate leaflets, two-sided, origin at the point where the fronds start.
  bench_wood  five seat slats and three back slats, 1.8 m long.   bench_iron  the cast-iron frame (ends, arms, legs).
"""
import bpy, bmesh, math, os, random
from mathutils import Vector, noise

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
    if name in SMOOTH:
        for poly in me.polygons:
            poly.use_smooth = True
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob

SMOOTH = {"tree_trunk", "tree_dark", "tree_light", "palm_trunk"}   # organic shapes get smooth normals; hard-edged parts keep their bevels

def box(bm, c, s, bevel=0.0):
    """An axis-aligned box centred on c with size s; optionally with bevelled edges."""
    r = bmesh.ops.create_cube(bm, size=1.0)
    verts = r["verts"]
    bmesh.ops.scale(bm, vec=Vector(s), verts=verts)
    bmesh.ops.translate(bm, vec=Vector(c), verts=verts)
    if bevel > 0.0:
        edges = list({e for v in verts for e in v.link_edges})
        bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect="EDGES")
    return verts

def tube(bm, p0, p1, r0, r1, seg=8):
    p0, p1 = Vector(p0), Vector(p1)
    d = (p1 - p0)
    ln = d.length
    z = d.normalized()
    x = z.cross(Vector((0, 0, 1)))
    if x.length < 1e-4:
        x = Vector((1, 0, 0))
    x.normalize()
    y = z.cross(x)
    a, b = [], []
    for k in range(seg):
        ang = 2 * math.pi * k / seg
        o = x * math.cos(ang) + y * math.sin(ang)
        a.append(bm.verts.new(p0 + o * r0))
        b.append(bm.verts.new(p1 + o * r1))
    for k in range(seg):
        k2 = (k + 1) % seg
        bm.faces.new((a[k], a[k2], b[k2], b[k]))
    bm.faces.new(list(reversed(a)))
    bm.faces.new(b)

# ---- a window bay -----------------------------------------------------------------------------------------------
def bay_frame():
    bm = bmesh.new()
    W, H, D, t = 2.70, 1.95, 0.14, 0.15
    # the four sides of the frame; outward is -Y, so the frame spans y = 0 .. -D
    box(bm, (0, -D / 2, H / 2 - t / 2), (W, D, t), 0.012)
    box(bm, (0, -D / 2, -H / 2 + t / 2), (W, D, t), 0.012)
    box(bm, (-W / 2 + t / 2, -D / 2, 0), (t, D, H - 2 * t), 0.012)
    box(bm, (W / 2 - t / 2, -D / 2, 0), (t, D, H - 2 * t), 0.012)
    box(bm, (0, -D / 2 + 0.01, 0), (0.06, D - 0.02, H - 2 * t), 0.006)             # centre mullion
    box(bm, (0, -D / 2 + 0.01, 0.52), (W - 2 * t, D - 0.02, 0.05), 0.006)           # transom: the top vent row
    return finish(bm, "bay_frame")

def bay_glass():
    bm = bmesh.new()
    box(bm, (0, -0.045, 0), (2.42, 0.025, 1.66))
    return finish(bm, "bay_glass")

def bay_trim():
    bm = bmesh.new()
    # sill: a slab that runs past the frame and tilts down at the front with a drip lip
    box(bm, (0, -0.12, -0.99), (2.95, 0.26, 0.06), 0.01)
    box(bm, (0, -0.24, -1.025), (2.95, 0.04, 0.05), 0.008)
    # sunshade: a slab that projects 0.64 m with a deeper fascia lip on its front edge
    box(bm, (0, -0.32, 1.10), (3.05, 0.64, 0.07), 0.012)
    box(bm, (0, -0.62, 1.03), (3.05, 0.05, 0.2), 0.01)
    return finish(bm, "bay_trim")

# ---- a shade tree -----------------------------------------------------------------------------------------------
def tree_trunk():
    bm = bmesh.new()
    # trunk with a root flare
    pts = [((0, 0, 0), 0.48), ((0, 0, 0.35), 0.30), ((0, 0, 1.4), 0.23), ((0.05, 0.0, 2.6), 0.2)]
    for (p0, r0), (p1, r1) in zip(pts[:-1], pts[1:]):
        tube(bm, p0, p1, r0, r1, 10)
    top = Vector(pts[-1][0])
    # three main limbs
    for a, up, ln in [(0.4, 1.7, 1.9), (2.5, 1.5, 1.7), (4.5, 1.6, 1.8)]:
        d = Vector((math.cos(a) * ln * 0.55, math.sin(a) * ln * 0.55, up))
        mid = top + d * 0.5
        tube(bm, top, top + d, 0.17, 0.09, 7)
        tube(bm, top + d, top + d + Vector((math.cos(a) * 0.5, math.sin(a) * 0.5, 0.6)), 0.09, 0.05, 6)
    return finish(bm, "tree_trunk")

def blob(bm, c, r, sy, seed, detail=2, push=0.22):
    """A noisy squashed icosphere: a leaf clump."""
    res = bmesh.ops.create_icosphere(bm, subdivisions=detail, radius=r)
    for v in res["verts"]:
        n = noise.noise(v.co * 1.3 + Vector((seed, seed * 0.7, seed * 1.3)))
        v.co = v.co * (1.0 + push * n)
        v.co.z *= sy
        if v.co.z < -r * sy * 0.45:
            v.co.z = -r * sy * 0.45 + (v.co.z + r * sy * 0.45) * 0.3   # a flatter underside
        v.co += Vector(c)
    return res["verts"]

def tree_leaves(dark):
    bm = bmesh.new()
    rng = random.Random(21 if dark else 22)
    base = Vector((0.0, 0.0, 4.0))
    if dark:
        for i in range(6):
            a = 2 * math.pi * i / 6
            c = base + Vector((math.cos(a) * 1.45, math.sin(a) * 1.45, rng.uniform(-0.35, 0.2)))
            blob(bm, c, rng.uniform(1.25, 1.6), 0.8, i * 3.1)
        blob(bm, base + Vector((0, 0, 0.35)), 1.75, 0.8, 11.0)
    else:
        for i in range(7):
            a = 2 * math.pi * i / 7 + 0.4
            c = base + Vector((math.cos(a) * 1.35, math.sin(a) * 1.35, 0.85 + rng.uniform(-0.1, 0.45)))
            blob(bm, c, rng.uniform(0.7, 1.0), 0.75, 40 + i * 2.3, 2, 0.28)
        blob(bm, base + Vector((0.2, 0.0, 1.45)), 1.05, 0.75, 77.0, 2, 0.28)
    return finish(bm, "tree_light" if not dark else "tree_dark")

# ---- a royal palm -----------------------------------------------------------------------------------------------
def palm_trunk():
    bm = bmesh.new()
    H, seg, rings = 7.4, 12, 30
    prev = None
    for i in range(rings + 1):
        t = i / rings
        r = 0.21 + 0.10 * (1 - t) ** 3 - 0.045 * t
        if i % 2 == 1:
            r *= 1.09   # leaf-scar rings
        ring = [bm.verts.new((r * math.cos(2 * math.pi * k / seg), r * math.sin(2 * math.pi * k / seg), H * t)) for k in range(seg)]
        if prev:
            for k in range(seg):
                k2 = (k + 1) % seg
                bm.faces.new((prev[k], prev[k2], ring[k2], ring[k]))
        prev = ring
    bm.faces.new(prev)
    # the green crown shaft: a smooth sleeve where the fronds start
    tube(bm, (0, 0, H - 0.1), (0, 0, H + 0.55), 0.17, 0.12, 12)
    return finish(bm, "palm_trunk")

def quad2(bm, a, b, c, d):
    """A quad visible from both sides."""
    va = [bm.verts.new(p) for p in (a, b, c, d)]
    bm.faces.new(va)
    vb = [bm.verts.new(p) for p in (d, c, b, a)]
    bm.faces.new(vb)

def palm_crown():
    bm = bmesh.new()
    rng = random.Random(13)
    nfr = 14
    for f in range(nfr):
        yaw = 2 * math.pi * f / nfr + rng.uniform(-0.1, 0.1)
        ln = rng.uniform(2.9, 3.5)
        lift = rng.uniform(0.7, 1.5) if f % 3 else rng.uniform(1.7, 2.3)     # a few young fronds stand up in the middle
        d = Vector((math.cos(yaw), math.sin(yaw), 0))
        s = Vector((-d.y, d.x, 0))
        n = 18
        def spine(t):
            return d * (ln * t) + Vector((0, 0, lift * 1.6 * t - 2.0 * t * t * (ln / 3.0)))
        for i in range(n):
            t0, t1 = i / n, (i + 1) / n
            p0, p1 = spine(t0), spine(t1)
            tm = (t0 + t1) * 0.5
            # leaflets get shorter toward the tip, and hang down at about 50 degrees on both sides
            ll = 0.95 * math.sin(math.pi * min(1.0, tm * 0.92 + 0.1)) * (1.0 - 0.45 * tm) + 0.12
            drop = 0.55
            for sgn in (-1.0, 1.0):
                w = 0.075
                a0 = p0 + s * sgn * 0.01
                a1 = p1 + s * sgn * 0.01
                out = s * sgn * ll * 0.82 + Vector((0, 0, -ll * drop)) + d * ll * 0.28    # leaflets sweep toward the tip
                quad2(bm, a0, a1, a1 + out + d * w, a0 + out - d * w * 0.2)
        # the rachis (the frond's spine) as a thin strip
        for i in range(n):
            p0, p1 = spine(i / n), spine((i + 1) / n)
            quad2(bm, p0 + s * 0.035, p1 + s * 0.035, p1 - s * 0.035, p0 - s * 0.035)
    return finish(bm, "palm_crown")

# ---- a park bench -----------------------------------------------------------------------------------------------
def bench_wood():
    bm = bmesh.new()
    L = 1.8
    for k in range(5):   # seat slats, 0.42 m high, depth about 0.45
        box(bm, (0, -0.06 - k * 0.09, 0.45), (L, 0.075, 0.04), 0.006)
    for k in range(3):   # back slats, leaning a little
        box(bm, (0, 0.17 - 0.015 * k, 0.62 + k * 0.12), (L, 0.04, 0.09), 0.006)
    return finish(bm, "bench_wood")

def bench_iron():
    bm = bmesh.new()
    for sx in (-0.82, 0.82):
        box(bm, (sx, -0.25, 0.22), (0.06, 0.06, 0.44), 0.004)      # front leg
        box(bm, (sx, 0.2, 0.22), (0.06, 0.06, 0.44), 0.004)        # rear leg
        box(bm, (sx, 0.0, 0.43), (0.05, 0.5, 0.04), 0.004)         # seat rail
        box(bm, (sx, 0.19, 0.64), (0.05, 0.05, 0.42), 0.004)       # back post
        box(bm, (sx, -0.12, 0.64), (0.05, 0.42, 0.04), 0.004)      # arm rest
    return finish(bm, "bench_iron")

clear()
objs = [bay_frame(), bay_glass(), bay_trim(), tree_trunk(), tree_leaves(True), tree_leaves(False), palm_trunk(), palm_crown(), bench_wood(), bench_iron()]
bpy.ops.object.select_all(action="DESELECT")
for o in objs:
    o.select_set(True)
bpy.context.view_layer.objects.active = objs[0]
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "campus_kit.glb"), export_format="GLB", use_selection=True,
                          export_yup=True, export_apply=True, export_materials="NONE", export_texcoords=False)
print("faces:", {o.name: len(o.data.polygons) for o in objs}, "exported to", OUT)
