"""Builds the rounded body shells of the van, bus, truck, tempo and scooter and exports game/assets/models/vehicle_shells.glb.
Run (Blender 4.x, no window):   blender -b -P tools/blender/build_vehicle_shells.py
Every mesh sits at the same place and size as the box it replaces in props.gd (origin = the vehicle's own origin), with softly
rounded corners and a slightly tapered nose or tail. Colours come from the game; windows, bumpers, wheels and colliders stay there.
  "van_body", "van_cab", "bus_body", "truck_cab", "tempo_cab", "scooter_shell"
Blender is Z-up and a vehicle's front is +Y (the exporter turns that into Godot's -Z, the way props.gd builds vehicles).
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
    out = []
    for k in range(seg):
        a = 2 * math.pi * k / seg
        c, s = math.cos(a), math.sin(a)
        out.append(bm.verts.new((cx + rx * math.copysign(abs(c) ** p, c), y, zc + rz * math.copysign(abs(s) ** p, s))))
    return out

def shell(name, stations, p=0.4, seg=16, cx=0.0):
    """stations: (y forward, centre height, half width, half height), front to back."""
    bm = bmesh.new()
    rings = [ring(bm, y, cx, zc, rx, rz, seg, p) for (y, zc, rx, rz) in stations]
    for a, b in zip(rings[:-1], rings[1:]):
        for k in range(seg):
            k2 = (k + 1) % seg
            bm.faces.new((a[k], a[k2], b[k2], b[k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob

clear()
objs = [
    shell("van_body", [(1.05, 1.20, 0.93, 0.80), (0.90, 1.20, 1.00, 0.85), (-1.95, 1.20, 1.00, 0.85), (-2.05, 1.20, 0.95, 0.80)]),
    shell("van_cab", [(2.05, 0.72, 0.80, 0.38), (1.85, 0.80, 0.93, 0.46), (1.05, 0.85, 0.95, 0.50)]),
    shell("bus_body", [(5.20, 1.75, 1.15, 1.25), (5.00, 1.75, 1.25, 1.35), (-5.00, 1.75, 1.25, 1.35), (-5.20, 1.75, 1.20, 1.30)], p=0.35, seg=18),
    shell("truck_cab", [(3.25, 1.20, 1.05, 0.75), (3.00, 1.30, 1.15, 0.85), (1.55, 1.30, 1.15, 0.85)]),
    shell("tempo_cab", [(1.70, 0.88, 0.70, 0.55), (1.50, 1.00, 0.80, 0.70), (0.50, 1.00, 0.80, 0.70)]),
    shell("scooter_shell", [(0.62, 0.62, 0.10, 0.30), (0.50, 0.66, 0.19, 0.36), (0.36, 0.64, 0.20, 0.34), (0.20, 0.40, 0.19, 0.12),
                            (-0.05, 0.38, 0.18, 0.10), (-0.30, 0.52, 0.17, 0.20), (-0.55, 0.60, 0.16, 0.22), (-0.80, 0.58, 0.13, 0.18)], p=0.6, seg=12),
]
bpy.ops.object.select_all(action="DESELECT")
for o in objs:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "vehicle_shells.glb"), export_format="GLB", use_selection=True,
                          export_yup=True, export_apply=True, export_materials="NONE", export_texcoords=False)
print("faces:", sum(len(o.data.polygons) for o in objs), "exported to", OUT)
