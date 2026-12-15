"""Builds the classroom furniture and fittings and exports game/assets/models/classroom_kit.glb.
Run (Blender 4.x / 5.x, no window):  blender -b -P tools/blender/build_classroom_kit.py     (or:  python tools/blender/build_classroom_kit.py  with the bpy module)

Godot +Z (toward the viewer) is Blender -Y. One mesh = one colour (the game colours them), so each material is its own mesh.

  desk_top     laminate desk top with a raised front lip and rounded corners, 0.90 x 0.50 m, top face at y 0.74. Origin: floor, centre of the desk.
  desk_frame   steel tube frame: four legs, rails, a book shelf under the top, rubber feet.
  chair_seat   moulded plastic seat and a curved back, seat 0.45 m high. Origin: floor under the seat centre. The sitter faces Godot -Z (Blender +Y).
  chair_frame  steel tube legs and back supports, with feet.
  fan_motor    ceiling canopy, down rod, motor drum and cap. Origin: the ceiling fixing point; hangs down.
  fan_blades   three curved, pitched blades with rounded tips on a hub plate.
  tube_housing a 1.2 m batten channel with end caps and a diffuser lip. Origin: ceiling mounting plane, centre.
  tube_glow    the diffuser itself (the game makes it emissive).
  win_frame    painted window frame, two sashes, outer bars (grille), and a projecting sill. 2.6 x 1.1 m glass opening. Origin: opening centre on the wall plane, faces the room.
  win_glass    the pane (the game makes it a bright daylight panel).
  board_frame  aluminium whiteboard frame with a marker tray. 4.2 m wide, 1.2 m tall (scale x for other widths).
  board_face   the white writing surface.
"""
import bpy, bmesh, math, os, random
from mathutils import Vector

OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "game", "assets", "models"))
os.makedirs(OUT, exist_ok=True)
SMOOTH = {"chair_seat", "fan_motor", "fan_blades"}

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
        for p in me.polygons:
            p.use_smooth = True
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob

def box(bm, c, s, bevel=0.0, seg=1, rot=None):
    r = bmesh.ops.create_cube(bm, size=1.0)
    v = r["verts"]
    bmesh.ops.scale(bm, vec=Vector(s), verts=v)
    if rot is not None:
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=rot, verts=v)
    bmesh.ops.translate(bm, vec=Vector(c), verts=v)
    if bevel > 0.0:
        edges = list({e for x in v for e in x.link_edges})
        bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=seg, affect="EDGES")
    return v

def tube(bm, p0, p1, r0, r1=None, seg=8, caps=True):
    r1 = r0 if r1 is None else r1
    p0, p1 = Vector(p0), Vector(p1)
    z = (p1 - p0).normalized()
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
    if caps:
        bm.faces.new(list(reversed(a)))
        bm.faces.new(b)

# ---- the student desk -------------------------------------------------------------------------------------------
def desk_top():
    bm = bmesh.new()
    box(bm, (0, 0, 0.725), (0.90, 0.50, 0.035), 0.012, 2)                  # the top, with rounded edges
    box(bm, (0, 0.235, 0.755), (0.88, 0.03, 0.03), 0.008, 2)               # a raised lip at the far edge (pencil stop)
    box(bm, (0, 0.0, 0.46), (0.78, 0.40, 0.02), 0.006, 1)                  # the book shelf under the top
    box(bm, (0, -0.19, 0.49), (0.78, 0.02, 0.06), 0.004, 1)                # its front lip
    return finish(bm, "desk_top")

def desk_frame():
    bm = bmesh.new()
    for sx in (-0.41, 0.41):
        for sy in (-0.2, 0.2):
            tube(bm, (sx, sy, 0.0), (sx, sy, 0.71), 0.016, 0.016, 8)
            box(bm, (sx, sy, 0.006), (0.045, 0.045, 0.012), 0.004)          # rubber foot
        tube(bm, (sx, -0.2, 0.68), (sx, 0.2, 0.68), 0.014, 0.014, 6)        # side rails
        tube(bm, (sx, -0.2, 0.30), (sx, 0.2, 0.30), 0.012, 0.012, 6)        # low rails
    tube(bm, (-0.41, 0.2, 0.68), (0.41, 0.2, 0.68), 0.014, 0.014, 6)
    tube(bm, (-0.41, -0.2, 0.30), (0.41, -0.2, 0.30), 0.012, 0.012, 6)
    return finish(bm, "desk_frame")

# ---- the chair --------------------------------------------------------------------------------------------------
def chair_seat():
    bm = bmesh.new()
    box(bm, (0, 0, 0.44), (0.43, 0.42, 0.045), 0.02, 3)                     # moulded seat pan
    # a back made of two slightly leaning, rounded slabs with a gap, like a school chair
    for z, h in ((0.64, 0.12), (0.80, 0.12)):
        box(bm, (0, -0.205 - (z - 0.64) * 0.18, z), (0.40, 0.03, h), 0.012, 3)
    return finish(bm, "chair_seat")

def chair_frame():
    bm = bmesh.new()
    for sx in (-0.18, 0.18):
        tube(bm, (sx, 0.17, 0.0), (sx, 0.15, 0.43), 0.013, 0.013, 8)        # front legs, slightly splayed
        tube(bm, (sx, -0.19, 0.0), (sx, -0.17, 0.45), 0.013, 0.013, 8)      # back legs
        tube(bm, (sx, -0.17, 0.45), (sx - 0.0, -0.215, 0.86), 0.012, 0.012, 8)   # back posts
        box(bm, (sx, 0.17, 0.006), (0.04, 0.04, 0.012), 0.004)
        box(bm, (sx, -0.19, 0.006), (0.04, 0.04, 0.012), 0.004)
    tube(bm, (-0.18, 0.0, 0.2), (0.18, 0.0, 0.2), 0.01, 0.01, 6)           # stretcher
    return finish(bm, "chair_frame")

# ---- ceiling fan ------------------------------------------------------------------------------------------------
def fan_motor():
    bm = bmesh.new()
    tube(bm, (0, 0, 0.0), (0, 0, -0.05), 0.09, 0.07, 14)                   # canopy
    tube(bm, (0, 0, -0.05), (0, 0, -0.50), 0.012, 0.012, 8)                # down rod
    tube(bm, (0, 0, -0.50), (0, 0, -0.62), 0.05, 0.14, 16)                 # upper cone
    tube(bm, (0, 0, -0.62), (0, 0, -0.78), 0.14, 0.14, 16)                 # motor drum
    tube(bm, (0, 0, -0.78), (0, 0, -0.82), 0.14, 0.06, 16)                 # lower cap
    return finish(bm, "fan_motor")

def fan_blades():
    bm = bmesh.new()
    from mathutils import Matrix
    for k in range(3):
        a = 2 * math.pi * k / 3
        before = set(bm.verts)
        # a closed, bevelled slab 0.52 m long and 0.15 m wide, pitched about its length so one edge is higher, rounded corners
        box(bm, (0, 0, 0), (0.52, 0.15, 0.014), 0.035, 3, Matrix.Rotation(math.radians(9), 3, "X"))
        mine = [v for v in bm.verts if v not in before]      # includes the vertices the bevel added
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(a, 3, "Z"), verts=mine)
        r = 0.14 + 0.26
        bmesh.ops.translate(bm, vec=Vector((math.cos(a) * r, math.sin(a) * r, -0.80)), verts=mine)
    tube(bm, (0, 0, -0.80), (0, 0, -0.84), 0.16, 0.16, 16)               # the hub plate the blades bolt to
    return finish(bm, "fan_blades")

# ---- tube light ------------------------------------------------------------------------------------------------
def tube_housing():
    bm = bmesh.new()
    box(bm, (0, 0, -0.025), (1.24, 0.095, 0.05), 0.008, 2)
    for sx in (-0.62, 0.62):
        box(bm, (sx, 0, -0.045), (0.025, 0.1, 0.055), 0.006, 1)             # end caps
    return finish(bm, "tube_housing")

def tube_glow():
    bm = bmesh.new()
    tube(bm, (-0.58, 0, -0.058), (0.58, 0, -0.058), 0.016, 0.016, 10)
    box(bm, (0, 0, -0.054), (1.14, 0.075, 0.008))                           # the diffuser strip
    return finish(bm, "tube_glow")

# ---- window ------------------------------------------------------------------------------------------------------
def win_frame():
    bm = bmesh.new()
    W, H, t, D = 2.6, 1.1, 0.06, 0.07
    # outward from the wall is Blender -Y (Godot +Z, into the room)
    box(bm, (0, -D / 2, H / 2 + t / 2), (W + 2 * t, D, t), 0.005)
    box(bm, (0, -D / 2, -H / 2 - t / 2), (W + 2 * t, D, t), 0.005)
    box(bm, (-W / 2 - t / 2, -D / 2, 0), (t, D, H + 2 * t), 0.005)
    box(bm, (W / 2 + t / 2, -D / 2, 0), (t, D, H + 2 * t), 0.005)
    box(bm, (0, -D / 2, 0), (0.05, D, H), 0.004)                            # the meeting stile of the two sashes
    box(bm, (0, -D / 2, 0.0), (W, D * 0.6, 0.04), 0.003)                    # a transom
    for k in range(-2, 3):                                                  # outer grille bars
        tube(bm, (k * 0.5, -D - 0.015, -H / 2), (k * 0.5, -D - 0.015, H / 2), 0.008, 0.008, 6)
    tube(bm, (-W / 2, -D - 0.015, 0.0), (W / 2, -D - 0.015, 0.0), 0.007, 0.007, 6)
    box(bm, (0, -0.12, -H / 2 - t - 0.015), (W + 0.3, 0.24, 0.03), 0.008, 2)   # the sill: it projects into the room
    return finish(bm, "win_frame")

def win_glass():
    bm = bmesh.new()
    box(bm, (0, -0.012, 0), (2.6, 0.012, 1.1))
    return finish(bm, "win_glass")

# ---- whiteboard -------------------------------------------------------------------------------------------------
def board_frame():
    bm = bmesh.new()
    W, H, t, D = 4.2, 1.2, 0.045, 0.04
    box(bm, (0, -D / 2, H / 2 + t / 2), (W + 2 * t, D, t), 0.006)
    box(bm, (0, -D / 2, -H / 2 - t / 2), (W + 2 * t, D, t), 0.006)
    box(bm, (-W / 2 - t / 2, -D / 2, 0), (t, D, H + 2 * t), 0.006)
    box(bm, (W / 2 + t / 2, -D / 2, 0), (t, D, H + 2 * t), 0.006)
    box(bm, (0, -D - 0.035, -H / 2 - t - 0.01), (W * 0.8, 0.09, 0.03), 0.008, 2)   # the marker tray
    box(bm, (0, -D - 0.075, -H / 2 - t + 0.005), (W * 0.8, 0.02, 0.025), 0.004)    # its front lip
    return finish(bm, "board_frame")

def board_face():
    bm = bmesh.new()
    box(bm, (0, -0.012, 0), (4.2, 0.012, 1.2), 0.002)
    return finish(bm, "board_face")

clear()
objs = [desk_top(), desk_frame(), chair_seat(), chair_frame(), fan_motor(), fan_blades(), tube_housing(), tube_glow(),
        win_frame(), win_glass(), board_frame(), board_face()]
bpy.ops.object.select_all(action="DESELECT")
for o in objs:
    o.select_set(True)
bpy.context.view_layer.objects.active = objs[0]
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "classroom_kit.glb"), export_format="GLB", use_selection=True,
                          export_yup=True, export_apply=True, export_materials="NONE", export_texcoords=False)
print("faces:", {o.name: len(o.data.polygons) for o in objs}, "exported to", OUT)
