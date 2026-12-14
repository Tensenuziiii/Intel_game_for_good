extends Node3D
## Civic Observation Lens (Q or right-click): a procedural overlay that shows the stress vectors that
## are live while a timed event runs: queues bunching up, water backing up, runoff finding its way.
##
## Each vector comes from the level file (`lens`): a path on the street, the event that wakes it, a
## short label and a note. It is one flat ribbon (one mesh, vertex colours, a tiny animated shader, no
## textures, nothing from outside), so the cost is one draw call per live vector and nothing when the
## lens is off. Walk up to a vector and press E to tag it into the notebook. A tag is something the
## player saw, so it can be shown to a citizen like any other clue. The lens never changes scores.

const Kit := preload("res://scripts/world/kit.gd")

const RANGE := 3.0           # how close (metres) you must be to a vector to tag it
const LIFT := 0.2            # ribbon height above the road
const SHADER_CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform float speed = 0.9;
uniform float direction = 1.0;
uniform float strength = 1.0;
varying vec4 vcol;
void vertex() { vcol = COLOR; }
void fragment() {
	float t = fract(UV.x - TIME * speed * direction);
	float head = smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.3, 1.0, t));
	float edge = smoothstep(0.0, 0.25, UV.y) * (1.0 - smoothstep(0.75, 1.0, UV.y));
	ALBEDO = vcol.rgb;
	ALPHA = (0.2 + 0.7 * head) * edge * strength;
}
"""
## kind -> [colour at the start, colour at the end, width, pulse direction (+1 along the path, -1 back up it)]
const KINDS := {
	"congestion": [Color("ffb02e"), Color("e0412f"), 0.9, -1.0],
	"backflow": [Color("2fd0c0"), Color("1a6f8f"), 0.7, 1.0],
	"runoff": [Color("7fc4ff"), Color("3d86d6"), 0.6, 1.0],
}

var on := false
var vectors: Dictionary = {}     # id -> {"data": Dictionary, "node": MeshInstance3D, "label": Label3D, "pts": Array, "active": bool, "tagged": bool}
var _shader: Shader

func setup(level: Dictionary) -> void:
	name = "CivicLens"
	_shader = Shader.new()
	_shader.code = SHADER_CODE
	for v in level.get("lens", []):
		var d: Dictionary = v
		var pts: Array = []
		for p in d["path"]:
			pts.append(Vector2(float(p[0]), float(p[1])))
		var kind: Array = KINDS.get(str(d.get("kind", "congestion")), KINDS["congestion"])
		var mi := MeshInstance3D.new()
		mi.mesh = _ribbon(pts, kind[0], kind[1], float(kind[2]))
		var m := ShaderMaterial.new()
		m.shader = _shader
		m.set_shader_parameter("direction", float(kind[3]))
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		var mid: Vector2 = pts[pts.size() / 2]
		var lbl := Label3D.new()
		lbl.text = str(d.get("label", ""))
		lbl.font_size = 30
		lbl.pixel_size = 0.0040
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.modulate = Color("fff4d9")
		lbl.outline_size = 10
		lbl.outline_modulate = Color(0.05, 0.07, 0.12, 0.95)
		lbl.position = Vector3(mid.x, 2.2, mid.y)
		lbl.visible = false
		add_child(lbl)
		vectors[str(d["id"])] = {"data": d, "node": mi, "label": lbl, "pts": pts, "active": false, "tagged": false}

## One flat strip along the path. UV.x counts a pulse per 3 m, UV.y runs across.
static func _ribbon(pts: Array, c0: Color, c1: Color, width: float) -> ArrayMesh:
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var total := 0.0
	for i in range(1, pts.size()):
		total += (pts[i] as Vector2).distance_to(pts[i - 1])
	var run := 0.0
	for i in pts.size():
		var p: Vector2 = pts[i]
		var dir: Vector2
		if i == 0:
			dir = (pts[1] as Vector2) - p
		elif i == pts.size() - 1:
			dir = p - (pts[i - 1] as Vector2)
		else:
			dir = (pts[i + 1] as Vector2) - (pts[i - 1] as Vector2)
		dir = dir.normalized()
		var side := Vector2(-dir.y, dir.x) * width * 0.5
		if i > 0:
			run += p.distance_to(pts[i - 1])
		var col := c0.lerp(c1, run / maxf(total, 0.001))
		verts.append(Vector3(p.x + side.x, LIFT, p.y + side.y))
		verts.append(Vector3(p.x - side.x, LIFT, p.y - side.y))
		cols.append(col)
		cols.append(col)
		uvs.append(Vector2(run / 3.0, 0.0))
		uvs.append(Vector2(run / 3.0, 1.0))
		if i > 0:
			var b := (i - 1) * 2
			idx.append_array(PackedInt32Array([b, b + 1, b + 2, b + 1, b + 3, b + 2]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func set_on(value: bool) -> void:
	on = value
	_refresh()

func toggle() -> bool:
	set_on(not on)
	return on

## A timed event started: its vectors are live from now on.
func activate_event(event_id: String) -> int:
	var n := 0
	for id in vectors.keys():
		var v: Dictionary = vectors[id]
		if str((v["data"] as Dictionary).get("event", "")) == event_id and not bool(v["active"]):
			v["active"] = true
			n += 1
	_refresh()
	return n

func any_active() -> bool:
	for v in vectors.values():
		if bool((v as Dictionary)["active"]):
			return true
	return false

func is_active(id: String) -> bool:
	return vectors.has(id) and bool(vectors[id]["active"])

func _refresh() -> void:
	for v in vectors.values():
		var d: Dictionary = v
		var show: bool = on and bool(d["active"])
		(d["node"] as Node3D).visible = show
		(d["label"] as Node3D).visible = show
		var mat: ShaderMaterial = (d["node"] as MeshInstance3D).material_override
		mat.set_shader_parameter("strength", 0.35 if bool(d["tagged"]) else 1.0)
		(d["label"] as Label3D).modulate = Color("9fe8dc") if bool(d["tagged"]) else Color("fff4d9")

## The live, untagged vector closest to `pos` (x, z) within RANGE: {"id", "point": Vector3, "dist"} or {}.
func nearest(pos: Vector3) -> Dictionary:
	if not on:
		return {}
	var best: Dictionary = {}
	var best_d := RANGE
	for id in vectors.keys():
		var v: Dictionary = vectors[id]
		if not bool(v["active"]) or bool(v["tagged"]):
			continue
		var pts: Array = v["pts"]
		for i in range(1, pts.size()):
			var q := Geometry2D.get_closest_point_to_segment(Vector2(pos.x, pos.z), pts[i - 1], pts[i])
			var d := Vector2(pos.x, pos.z).distance_to(q)
			if d < best_d:
				best_d = d
				best = {"id": str(id), "point": Vector3(q.x, 0.0, q.y), "dist": d}
	return best

## Tag a live vector: returns its level-file entry ({} if it is not live or already tagged).
func tag(id: String) -> Dictionary:
	if not is_active(id) or bool(vectors[id]["tagged"]):
		return {}
	vectors[id]["tagged"] = true
	_refresh()
	return vectors[id]["data"]

func is_tagged(id: String) -> bool:
	return vectors.has(id) and bool(vectors[id]["tagged"])
