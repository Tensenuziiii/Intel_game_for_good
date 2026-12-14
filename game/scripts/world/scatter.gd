extends RefCounted
## MultiMesh scatter for the market floor: white flower sacks, crates, umbrellas, blue tarps and garland circles
## (refs 01, 02, 04, 05). Each kind is ONE draw call however many instances. Items never have collision and keep
## clear of the walking paths, stall counters and NPCs, so the player's lanes stay at least 2 m wide.
## Instance counts scale with the quality tier (Low 0.5x, Medium 1x, High 1.4x). Every mesh is <= 500 tris.

const UMBRELLAS: Array[Color] = [Color("a8443a"), Color("d9a53a"), Color("4f7a3e"), Color("3f5f7a"), Color("8a4f6a"), Color("7a8a3a"), Color("5a3f6a")]   # faded accents
const SACKS: Array[Color] = [Color("9a8a70"), Color("a89878"), Color("c9c1b0"), Color("8e7f66"), Color("b5a58c")]   # gunny sack and limewash
const CRATES: Array[Color] = [Color("6e5440"), Color("8a6a4a"), Color("a08a6c"), Color("5a4232")]   # weathered wood
const FLOWERS: Array[Color] = [Color("a8383a"), Color("b0607e"), Color("6a3f7a"), Color("d99a38"), Color("dcb84a"), Color("e6e1d3"), Color("b04a33")]   # faded marigold, jasmine, rose
const TARPS: Array[Color] = [Color("3f5f7a"), Color("456a86"), Color("35546e"), Color("4a7088"), Color("4f7a3e")]   # tarp blue, one faded green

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
		"fsack": m = _fsack_mesh()
		"ffill": m = _ffill_mesh()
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

## A big white woven sack with a gathered mouth (ref 05); `ffill` is the heap of flowers poured into it.
static func _fsack_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := SphereMesh.new()
	body.radius = 0.4
	body.height = 0.8
	body.radial_segments = 9
	body.rings = 4
	st.append_from(body, 0, Transform3D(Basis(Vector3(0, 0, 1), 0.07).scaled(Vector3(1.2, 0.78, 0.95)), Vector3(0.0, 0.31, 0.0)))
	var mouth := CylinderMesh.new()
	mouth.top_radius = 0.38
	mouth.bottom_radius = 0.32
	mouth.height = 0.1
	mouth.radial_segments = 9
	mouth.rings = 1
	st.append_from(mouth, 0, Transform3D(Basis(Vector3(0, 0, 1), 0.07), Vector3(0.0, 0.55, 0.0)))
	return st.commit()

static func _ffill_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var heap := SphereMesh.new()
	heap.radius = 0.3
	heap.height = 0.6
	heap.radial_segments = 8
	heap.rings = 4
	st.append_from(heap, 0, Transform3D(Basis().scaled(Vector3(1.15, 0.75, 1.0)), Vector3(0.0, 0.62, 0.0)))
	for o in [Vector3(0.22, 0.72, 0.1), Vector3(-0.2, 0.74, -0.08), Vector3(0.0, 0.8, 0.02)]:
		st.append_from(heap, 0, Transform3D(Basis().scaled(Vector3(0.45, 0.4, 0.45)), o))
	return st.commit()

## Concentric flower garland rings laid flat: white centre, then orange, yellow and magenta (ref 02).
static func _garland_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [[0.0, 0.2, Color("e6e1d3")], [0.2, 0.42, Color("d99a38")], [0.42, 0.62, Color("dcb84a")], [0.62, 0.82, Color("b0607e")], [0.82, 0.98, Color("d99a38")]]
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

## Picks up to `count` points inside `area` (x, z), clear of the circles in `keep` ({p, r}) and the rectangles in `paths`,
## and adds the picks to `keep` so later kinds keep clear of earlier ones.
static func pick(count: int, area: Rect2, rng: RandomNumberGenerator, keep: Array, paths: Array, spacing: float) -> Array[Vector2]:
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
	return pts

## One MultiMeshInstance3D of `kind` at the given points (each point may carry an offset yaw and its own scale).
static func emit(root: Node3D, kind: String, pts: Array, rng: RandomNumberGenerator, smin: float, smax: float, colors: Array[Color], y: float = 0.0, yaws: Array = [], scales: Array = []) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _mesh(kind)
	mm.instance_count = pts.size()
	mm.custom_aabb = AABB(Vector3(-70.0, -1.0, -30.0), Vector3(110.0, 8.0, 70.0))
	for i in pts.size():
		var s := float(scales[i]) if i < scales.size() else rng.randf_range(smin, smax)
		var yaw := float(yaws[i]) if i < yaws.size() else rng.randf() * TAU
		var b := Basis(Vector3.UP, yaw).scaled(Vector3(s, s * rng.randf_range(0.9, 1.1), s))
		mm.set_instance_transform(i, Transform3D(b, Vector3(pts[i].x, y, pts[i].y)))
		mm.set_instance_color(i, colors[rng.randi() % colors.size()])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Scatter_" + kind
	mmi.multimesh = mm
	mmi.material_override = material()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)
	return mmi

static func place(root: Node3D, kind: String, count: int, area: Rect2, rng: RandomNumberGenerator, keep: Array, paths: Array, spacing: float, smin: float, smax: float, colors: Array[Color], y: float = 0.0) -> Array[Vector2]:
	var pts := pick(count, area, rng, keep, paths, spacing)
	emit(root, kind, pts, rng, smin, smax, colors, y)
	return pts

## The margins of the approach street (zone Z3): sacks, crates and tarps in the 1.9 m strips between the stalls and the
## walls, never in the middle lane. `extra` = stalls, autos and lean-tos to keep clear of (Vector2 x, z).
static func street(root: Node3D, extra: Array, seed_i: int) -> void:
	var k: float = [0.5, 1.0, 1.4][Settings.quality]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_i
	var keep: Array = []
	for p in extra:
		keep.append({"p": p, "r": 1.5})
	var north := Rect2(-1.0, -5.1, 26.0, 1.4)
	var south := Rect2(4.5, 3.7, 21.0, 1.4)
	var none: Array = []
	for area in [north, south]:
		place(root, "tarp", int(3 * k), area, rng, keep, none, 2.0, 0.8, 1.1, TARPS, 0.0)
		place(root, "sack", int(6 * k), area, rng, keep, none, 1.2, 0.85, 1.2, SACKS, 0.0)
		place(root, "crate", int(5 * k), area, rng, keep, none, 1.1, 0.9, 1.15, CRATES, 0.0)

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

const Kit := preload("res://scripts/world/kit.gd")
const Props := preload("res://scripts/world/props.gd")
const Person := preload("res://scripts/world/person.gd")

## The flower market under the flyover (zone Z2, refs 02 and 05): blue tarps with concentric garland circles and a seated
## seller beside each, big white sacks overflowing with flowers, crates and umbrellas. Lanes of 2.4 m stay clear.
## `looks` = person looks for the sellers. Counts follow the tier (0.5x / 1x / 1.4x).
static func market(root: Node3D, refs: Dictionary, spots: Dictionary, seed_i: int, looks: Array) -> void:
	var k: float = [0.5, 1.0, 1.4][Settings.quality]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_i
	var keep: Array = []
	for sp in Props.stall_points:
		keep.append({"p": Vector2(sp.x, sp.z), "r": 1.5})
	for id in spots:
		var pos: Vector3 = (spots[id] as Dictionary)["pos"]
		keep.append({"p": Vector2(pos.x, pos.z), "r": 1.4})
	var paths: Array = [Rect2(-46.0, 16.3, 48.0, 2.6), Rect2(-6.8, 8.5, 5.4, 6.0), Rect2(-46.0, 9.0, 48.0, 2.3), Rect2(-46.0, 21.5, 48.0, 2.0)]
	var area := Rect2(-44.0, 11.4, 41.0, 9.0)
	# blue tarps with garland circles on them, and a seller sitting at the edge of each
	var beds := pick(int(14 * k), area, rng, keep, paths, 3.1)
	refs["beds"] = beds
	emit(root, "tarp", beds, rng, 1.3, 1.6, TARPS)
	var rings: Array = []
	var ring_scales: Array = []
	for b in beds:
		rings.append(b + Vector2(-0.55, -0.15))
		ring_scales.append(rng.randf_range(0.95, 1.2))
		rings.append(b + Vector2(0.75, 0.2))
		ring_scales.append(rng.randf_range(0.7, 0.95))
	emit(root, "garland", rings, rng, 1.0, 1.0, [Color.WHITE], 0.0, [], ring_scales)
	var sellers := mini(beds.size(), [4, 10, 14][Settings.quality])
	for i in sellers:
		var p := Person.new()
		root.add_child(p)
		var look: Dictionary = looks[(i * 2 + 1) % looks.size()]
		p.build(look)
		p.pose = "sit"
		var side := 1.0 if i % 2 == 0 else -1.0
		p.position = Vector3(beds[i].x + 0.2, 0.0, beds[i].y + side * 1.35)
		p.rotation.y = Kit.yaw_to(0.0, -side)
	# white sacks full of flowers, in the gaps; the flower heap shares each sack's transform
	var heaps := pick(int(20 * k), area, rng, keep, paths, 1.9)
	var sacks: Array = []
	var yaws: Array = []
	var scl: Array = []
	for h in heaps:   # each heap is a leaning group of three sacks of different sizes
		for o in [Vector2(0.0, 0.0), Vector2(0.62, 0.18), Vector2(-0.3, 0.6)]:
			sacks.append(h + o)
			yaws.append(rng.randf() * TAU)
			scl.append(rng.randf_range(0.8, 1.3))
	emit(root, "fsack", sacks, rng, 1.0, 1.0, SACKS, 0.0, yaws, scl)
	emit(root, "ffill", sacks, rng, 1.0, 1.0, FLOWERS, 0.0, yaws, scl)
	place(root, "crate", int(8 * k), area, rng, keep, paths, 1.3, 0.9, 1.15, CRATES, 0.0)
	place(root, "umbrella", int(6 * k), Rect2(-44.0, 19.0, 41.0, 1.6), rng, keep, paths, 2.6, 0.9, 1.1, UMBRELLAS, 0.0)
