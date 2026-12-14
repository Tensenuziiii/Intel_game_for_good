extends RefCounted
## MultiMesh scatter for the market floor: white flower sacks, crates, umbrellas, blue tarps and garland circles
## (refs 01, 02, 04, 05). Each kind is ONE draw call however many instances. Items never have collision and keep
## clear of the walking paths, stall counters and NPCs, so the player's lanes stay at least 2 m wide.
## Instance counts scale with the quality tier (Low 0.5x, Medium 1x, High 1.4x). Every mesh is <= 500 tris.

const UMBRELLAS: Array[Color] = [Color("e0574a"), Color("f2b134"), Color("2f9e8f"), Color("3d7bd6"), Color("e87aa6"), Color("c8d84a"), Color("8a4fa3")]
const SACKS: Array[Color] = [Color("ece6d8"), Color("e2dac6"), Color("f2efe6"), Color("d9d3c0"), Color("e8e0cc")]
const CRATES: Array[Color] = [Color("8a5a35"), Color("a06b3c"), Color("c9a063"), Color("7a4e2c")]
const TARPS: Array[Color] = [Color("2f6fb0"), Color("3d7bd6"), Color("2a5f9a"), Color("3b82c4"), Color("2f8f7a")]

static var _mat: StandardMaterial3D = null
static var _meshes: Dictionary = {}

static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.roughness = 0.95
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _mat

static func _mesh(kind: String) -> ArrayMesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var m: ArrayMesh
	match kind:
		"sack": m = _sack_mesh()
		"crate": m = _crate_mesh()
		"umbrella": m = _umbrella_mesh()
		"tarp": m = _tarp_mesh()
		"garland": m = _garland_mesh()
	_meshes[kind] = m
	return m

static func _sack_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sph := SphereMesh.new()
	sph.radius = 0.3
	sph.height = 0.6
	sph.radial_segments = 8
	sph.rings = 4
	# a slumped pile of three bags, the top one leaning (sacks of flowers in ref 05)
	for t in [
		Transform3D(Basis(Vector3.UP, 0.4).scaled(Vector3(1.0, 0.75, 0.8)), Vector3(0.0, 0.22, 0.0)),
		Transform3D(Basis(Vector3.UP, -0.5).scaled(Vector3(1.0, 0.72, 0.8)), Vector3(0.55, 0.21, 0.12)),
		Transform3D(Basis(Vector3(0, 0, 1), 0.25) * Basis(Vector3.UP, 0.9).scaled(Vector3(0.95, 0.7, 0.8)), Vector3(0.28, 0.52, 0.04)),
	]:
		st.append_from(sph, 0, t)
	return st.commit()

static func _crate_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.6, 0.38, 0.42)
	st.append_from(bm, 0, Transform3D(Basis(), Vector3(0.0, 0.19, 0.0)))
	st.append_from(bm, 0, Transform3D(Basis(Vector3.UP, 0.25), Vector3(0.03, 0.57, 0.02)))
	return st.commit()

static func _umbrella_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.025
	pole.bottom_radius = 0.03
	pole.height = 1.9
	pole.radial_segments = 5
	pole.rings = 1
	st.append_from(pole, 0, Transform3D(Basis(), Vector3(0.0, 0.95, 0.0)))
	var dome := SphereMesh.new()
	dome.radius = 0.95
	dome.height = 0.95
	dome.is_hemisphere = true
	dome.radial_segments = 10
	dome.rings = 4
	st.append_from(dome, 0, Transform3D(Basis(), Vector3(0.0, 1.85, 0.0)))
	return st.commit()

static func _tarp_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var q := QuadMesh.new()
	q.size = Vector2(2.6, 1.9)
	q.orientation = PlaneMesh.FACE_Y
	st.append_from(q, 0, Transform3D(Basis(), Vector3(0.0, 0.015, 0.0)))
	return st.commit()

## Concentric flower garland rings laid flat: white centre, then orange, yellow and magenta (ref 02).
static func _garland_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [[0.0, 0.2, Color("fffaf0")], [0.2, 0.42, Color("ff9a1f")], [0.42, 0.62, Color("ffd23f")], [0.62, 0.82, Color("e8467c")], [0.82, 0.98, Color("ff9a1f")]]
	var n := 18
	for ring in rings:
		var r0: float = ring[0]
		var r1: float = ring[1]
		var col: Color = ring[2]
		for i in n:
			var a0 := TAU * i / n
			var a1 := TAU * (i + 1) / n
			var p := [Vector3(cos(a0) * r0, 0.03, sin(a0) * r0), Vector3(cos(a0) * r1, 0.03, sin(a0) * r1), Vector3(cos(a1) * r1, 0.03, sin(a1) * r1), Vector3(cos(a1) * r0, 0.03, sin(a1) * r0)]
			st.set_normal(Vector3.UP)
			st.set_color(col)
			for k in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(p[k])
	return st.commit()

# ---- placement -----------------------------------------------------------------------------------------------------------
static func _blocked(p: Vector2, keep: Array, spacing: float) -> bool:
	for k in keep:
		var kp: Vector2 = k["p"]
		var kr: float = k["r"]
		if p.distance_to(kp) < kr + spacing * 0.5:
			return true
	return false

## Scatters `count` instances of `kind` inside `area` (x, z), avoiding the circles in `keep` ({p: Vector2, r}) and the
## rectangles in `paths`. Adds what it placed to `keep` so later kinds keep clear of earlier ones.
static func place(root: Node3D, kind: String, count: int, area: Rect2, rng: RandomNumberGenerator, keep: Array, paths: Array, spacing: float, smin: float, smax: float, colors: Array[Color], y: float = 0.0) -> MultiMeshInstance3D:
	var pts: Array[Vector2] = []
	var tries := 0
	while pts.size() < count and tries < count * 60:
		tries += 1
		var p := Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))
		var in_path := false
		for r in paths:
			if (r as Rect2).grow(spacing * 0.4).has_point(p):
				in_path = true
				break
		if in_path or _blocked(p, keep, spacing):
			continue
		pts.append(p)
		keep.append({"p": p, "r": spacing * 0.5})
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _mesh(kind)
	mm.instance_count = pts.size()
	mm.custom_aabb = AABB(Vector3(area.position.x - 3.0, -1.0, area.position.y - 3.0), Vector3(area.size.x + 6.0, 5.0, area.size.y + 6.0))
	for i in pts.size():
		var s := rng.randf_range(smin, smax)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.1), s))
		mm.set_instance_transform(i, Transform3D(b, Vector3(pts[i].x, y, pts[i].y)))
		mm.set_instance_color(i, colors[rng.randi() % colors.size()])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Scatter_" + kind
	mmi.multimesh = mm
	mmi.material_override = material()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)
	return mmi

## The gate forecourt and plaza (zone Z1). `spots` = NPC spots to keep clear. Counts follow the quality tier.
static func forecourt(root: Node3D, spots: Dictionary, seed_i: int) -> void:
	var k: float = [0.5, 1.0, 1.4][Settings.quality]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_i
	var keep: Array = []
	for sp in Props.stall_points:
		keep.append({"p": Vector2(sp.x, sp.z), "r": 1.5})
	for id in spots:
		var pos: Vector3 = (spots[id] as Dictionary)["pos"]
		keep.append({"p": Vector2(pos.x, pos.z), "r": 1.4})
	# clear walking lanes: the aisle to the arch, and the way from the plaza to the flower market
	var paths: Array = [Rect2(-14.0, -1.8, 12.5, 3.6), Rect2(-8.5, 1.5, 5.5, 8.5)]
	var area := Rect2(-13.6, -9.4, 11.4, 18.4)
	place(root, "tarp", int(7 * k), area, rng, keep, paths, 2.2, 0.9, 1.25, TARPS, 0.0)
	place(root, "umbrella", int(8 * k), area, rng, keep, paths, 2.0, 0.85, 1.1, UMBRELLAS, 0.0)
	place(root, "garland", int(3 * k), Rect2(-13.0, 3.5, 5.0, 5.0), rng, keep, paths, 1.8, 0.9, 1.2, [Color.WHITE], 0.0)
	place(root, "crate", int(9 * k), area, rng, keep, paths, 1.2, 0.9, 1.15, CRATES, 0.0)
	place(root, "sack", int(14 * k), area, rng, keep, paths, 1.4, 0.85, 1.2, SACKS, 0.0)

const Props := preload("res://scripts/world/props.gd")
