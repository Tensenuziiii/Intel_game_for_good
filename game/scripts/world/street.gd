extends RefCounted
## The street block: ground, kerbs, drains, buildings, wires, lights, sky and mood.
## Level-specific people and props are added by layouts.gd.
## Street runs along X (-26 .. +26). Road is z in [-4.5, 4.5]; pavements beyond that.

const Kit := preload("res://scripts/world/kit.gd")
const Props := preload("res://scripts/world/props.gd")

const HALF_LEN := 26.0
const ROAD_HALF := 4.5
const KERB_H := 0.12

## Mood presets per level (time of day). rain_* are the values the drizzle blends toward.
const MOODS: Dictionary = {
	"krm_l1": {"sky_top": Color("3a4a86"), "sky_hor": Color("ff9a5c"), "ground": Color("7a5a52"), "ambient": Color("8c7a92"), "ambient_e": 0.9,
		"sun": Color("ffb066"), "sun_e": 1.15, "sun_rot": Vector3(-14, 62, 0), "fog": Color("e8a070"), "fog_d": 0.010},
	"krm_l2": {"sky_top": Color("34477c"), "sky_hor": Color("f2a47e"), "ground": Color("72584f"), "ambient": Color("9a94a8"), "ambient_e": 0.95,
		"sun": Color("ffb88a"), "sun_e": 1.05, "sun_rot": Vector3(-10, 58, 0), "fog": Color("e0b098"), "fog_d": 0.010},
	"krm_l3": {"sky_top": Color("4a6aa8"), "sky_hor": Color("ffd0a0"), "ground": Color("8a7a78"), "ambient": Color("9aa4c0"), "ambient_e": 0.95,
		"sun": Color("ffd9a8"), "sun_e": 1.0, "sun_rot": Vector3(-12, -70, 0), "fog": Color("f0d0b8"), "fog_d": 0.013},
	"spr_l1": {"sky_top": Color("6c84ac"), "sky_hor": Color("e6dcc8"), "ground": Color("8a8478"), "ambient": Color("a6aab8"), "ambient_e": 1.0,
		"sun": Color("fff0d0"), "sun_e": 0.95, "sun_rot": Vector3(-36, 40, 0), "fog": Color("d4ccbc"), "fog_d": 0.009},
}
## A clear weekday morning outside the college.
const CMR_MOOD := {"sky_top": Color("4f86d0"), "sky_hor": Color("ffe2b8"), "ground": Color("8a8070"), "ambient": Color("a9b6cc"), "ambient_e": 1.0,
	"sun": Color("fff1d6"), "sun_e": 1.2, "sun_rot": Vector3(-24, 118, 0), "fog": Color("e9dcc6"), "fog_d": 0.008}

## Midday inside the campus in summer: bright, dry and a little hazy.
const CMC_MOOD := {"sky_top": Color("5a94dc"), "sky_hor": Color("fff0d0"), "ground": Color("9a8e78"), "ambient": Color("b4bfd0"), "ambient_e": 1.05,
	"sun": Color("fff4dc"), "sun_e": 1.35, "sun_rot": Vector3(-52, 118, 0), "fog": Color("efe4cc"), "fog_d": 0.007}

const RAIN_MOOD := {"sky_top": Color("3b434f"), "sky_hor": Color("8d949e"), "ground": Color("4c5058"), "ambient": Color("7c828e"), "ambient_e": 0.8,
	"sun": Color("b8c2d4"), "sun_e": 0.28, "fog": Color("8e969f"), "fog_d": 0.028}

const FACADES: Array[Color] = [Color("d4a373"), Color("c07a63"), Color("8fb0a2"), Color("e0cfa0"), Color("7f93b8"), Color("d198a4"), Color("c9b48a"), Color("a9c27f")]

const SHOP_NAMES := {
	"krm": ["JASMINE STORES", "SRI LAKSHMI FLOWERS", "FRESH VEGETABLES", "BANGALORE TRADERS", "NEW AMBIKA STORES", "FRUIT CENTRE", "MARIGOLD TRADERS", "RAJU PROVISIONS", "SAI TEA CENTRE", "VINAYAKA STORES"],
	"cmr": ["XEROX AND PRINTS", "JUICE CORNER", "STATIONERY MART", "TEA POINT", "BAKERY AND SWEETS", "MOBILE ACCESSORIES", "MEDICAL STORE", "BOOK CENTRE", "DARSHINI CAFE", "PG FOR STUDENTS"],
	"cmc": ["CANTEEN", "CENTRAL LIBRARY", "HOSTEL BLOCK B", "ACADEMIC BLOCK A", "MAKERSPACE", "PLACEMENT CELL", "HOSTEL BLOCK A", "ACADEMIC BLOCK B", "CAFETERIA", "SPORTS ROOM"],
	"spr": ["LAPTOP ZONE", "CCTV AND SECURITY", "CABLE HOUSE", "NEW MOBILE CARE", "PC PARTS", "RAM AND SSD", "COMPUTER SPARES", "POWER BANK HUB", "SERVICE CENTRE"],
}

## Builds the shared street into `root` and returns references the level needs.
static func build(level_id: String, root: Node3D) -> Dictionary:
	var refs: Dictionary = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(level_id)
	var prefix := level_id.substr(0, 3)
	if level_id == "cmr_l2":
		prefix = "cmc"   # inside the campus: blocks on both sides, no college wall and gate
	var mood: Dictionary = MOODS.get(level_id, MOODS["krm_l1"])
	if prefix == "cmr":
		mood = CMR_MOOD
	elif prefix == "cmc":
		mood = CMC_MOOD
	refs["mood"] = mood
	_ground(root, refs, rng)
	_buildings(root, rng, prefix)
	_street_ends(root, rng, prefix)
	_backdrop(root, rng)
	_overhead(root, rng, mood, prefix)
	_lamps(root)
	_environment(root, refs, mood)
	_flood_and_puddles(root, refs, rng)
	_boundaries(root)
	return refs

# ---- ground -----------------------------------------------------------------------------
static func _ground(root: Node3D, refs: Dictionary, rng: RandomNumberGenerator) -> void:
	# far ground so the world never ends in a void
	Kit.box(root, Vector3(0, -0.35, 0), Vector3(240, 0.3, 240), Color("2a2622"))
	# road, with a material we can darken and make shiny when it rains
	var road_mat := StandardMaterial3D.new()
	road_mat.albedo_color = Color("3a3a40")
	road_mat.roughness = 0.92
	road_mat.metallic_specular = 0.3
	var road := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(HALF_LEN * 2.0 + 6.0, 0.2, ROAD_HALF * 2.0)
	road.mesh = bm
	road.position = Vector3(0, -0.1, 0)
	road.material_override = road_mat
	root.add_child(road)
	refs["road_mat"] = road_mat
	refs["road_base_color"] = road_mat.albedo_color
	# physics floor (flat; kerbs are ramps)
	Kit.collider(root, Vector3(0, -0.5, 0), Vector3(HALF_LEN * 2.0 + 10.0, 1.0, 60.0))
	# lane markings
	for i in 26:
		Kit.box(root, Vector3(-25.0 + i * 2.0, 0.006, 0), Vector3(1.0, 0.012, 0.12), Color("e8e2c8"))
	Kit.box(root, Vector3(0, 0.006, -4.1), Vector3(HALF_LEN * 2.0, 0.012, 0.1), Color("d8d2b8"))
	Kit.box(root, Vector3(0, 0.006, 4.1), Vector3(HALF_LEN * 2.0, 0.012, 0.1), Color("d8d2b8"))
	# patches and cracks for age
	for i in 22:
		var p := Kit.box(root, Vector3(rng.randf_range(-24, 24), 0.004, rng.randf_range(-3.8, 3.8)), Vector3(rng.randf_range(0.8, 3.0), 0.008, rng.randf_range(0.5, 1.6)), Color("2f2f35") if i % 2 == 0 else Color("45454c"), rng.randf() * 0.3)
		p.rotation.y = rng.randf_range(-0.2, 0.2)
	# pavements, kerbs, tiles
	for side in [-1.0, 1.0]:
		var zc: float = side * 6.25
		Kit.box(root, Vector3(0, KERB_H * 0.5, zc), Vector3(HALF_LEN * 2.0 + 6.0, KERB_H, 3.5), Color("77726b"))
		Kit.box(root, Vector3(0, KERB_H * 0.5, side * 4.62), Vector3(HALF_LEN * 2.0 + 6.0, KERB_H, 0.24), Color("a29d94"))
		for i in 44:
			Kit.box(root, Vector3(-26.0 + i * 1.2, KERB_H + 0.002, zc), Vector3(0.03, 0.004, 3.4), Color("5f5b55"))
		# walkable pavement: a wedge collider so the 12 cm kerb can be stepped up
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var hull := ConvexPolygonShape3D.new()
		var x0 := -HALF_LEN - 3.0
		var x1 := HALF_LEN + 3.0
		var z_in: float = side * 4.2
		var z_kerb: float = side * 4.5
		var z_out: float = side * 8.0
		hull.points = PackedVector3Array([
			Vector3(x0, -0.5, z_in), Vector3(x1, -0.5, z_in), Vector3(x0, 0.0, z_in), Vector3(x1, 0.0, z_in),
			Vector3(x0, KERB_H, z_kerb), Vector3(x1, KERB_H, z_kerb),
			Vector3(x0, KERB_H, z_out), Vector3(x1, KERB_H, z_out), Vector3(x0, -0.5, z_out), Vector3(x1, -0.5, z_out)])
		shape.shape = hull
		body.add_child(shape)
		root.add_child(body)
		# storm drain grates in the road gutter, every few metres
		for i in 9:
			Props.drain_grate(root, Vector3(-22.0 + i * 5.6, 0.0, side * 4.28), 1.1, 0.0, false)

# ---- buildings ----------------------------------------------------------------------------
static func _buildings(root: Node3D, rng: RandomNumberGenerator, prefix: String) -> void:
	var names: Array = SHOP_NAMES.get(prefix, SHOP_NAMES["krm"])
	for side in [1.0, -1.0]:
		if prefix == "cmr" and side < 0.0:
			_campus(root, rng)
			continue
		var x := -HALF_LEN - 3.0
		var idx := 0
		while x < HALF_LEN + 3.0:
			var w := rng.randf_range(5.0, 7.5)
			var h := rng.randf_range(8.5, 15.0)
			var holder := Node3D.new()
			holder.position = Vector3(x + w * 0.5, 0, side * 8.0)
			holder.rotation.y = 0.0 if side > 0 else PI
			root.add_child(holder)
			_building(holder, w, h, rng, FACADES[rng.randi() % FACADES.size()], str(names[(idx + (0 if side > 0 else 3)) % names.size()]))
			x += w + 0.1
			idx += 1

## One building, facing -Z in local space (its front face is the plane z = 0).
static func _building(n: Node3D, w: float, h: float, rng: RandomNumberGenerator, col: Color, shop_name: String) -> void:
	var depth := 9.0
	Kit.box(n, Vector3(0, h * 0.5, depth * 0.5), Vector3(w, h, depth), col)
	Kit.collider(n, Vector3(0, h * 0.5, depth * 0.5 - 0.5), Vector3(w, h, depth - 1.0))
	# base band and cornice
	Kit.box(n, Vector3(0, 0.4, -0.04), Vector3(w + 0.1, 0.8, 0.1), col.darkened(0.25))
	Kit.box(n, Vector3(0, h + 0.1, -0.12), Vector3(w + 0.35, 0.3, 0.4), col.lightened(0.15))
	# ground-floor shop opening
	var open_w := w - 1.2
	Kit.box(n, Vector3(0, 1.35, -0.05), Vector3(open_w, 2.5, 0.08), Color("1d1a18"))
	Kit.box(n, Vector3(0, 1.3, -0.12), Vector3(open_w - 0.3, 2.2, 0.04), Color("ffcf7a"), 0.0, 0.9, 0.55)   # warm glow from inside
	var shutter_col: Color = [Color("3d7bd6"), Color("e0574a"), Color("2f9e8f"), Color("7d4fa3"), Color("d8a02a")][rng.randi() % 5]
	Kit.box(n, Vector3(0, 2.45, -0.14), Vector3(open_w, 0.55, 0.1), shutter_col)
	for i in 3:
		Kit.box(n, Vector3(-open_w * 0.4 + i * open_w * 0.4, 0.7 + i * 0.1, -0.2), Vector3(open_w * 0.3, 0.5 + i * 0.1, 0.25), [Color("d9a441"), Color("c44a3a"), Color("5aa84a")][i], 0.0, 0.9)
	# sign board
	Kit.box(n, Vector3(0, 3.35, -0.18), Vector3(w - 0.5, 0.62, 0.12), Color("1f2430"))
	Kit.label3d(n, Vector3(0, 3.35, -0.26), shop_name, 36, Color("ffe6a8"), PI, 0.011)
	# upper floors: windows, balconies, a few AC boxes
	var floors := int((h - 4.2) / 3.0)
	var cols := maxi(2, int((w - 1.0) / 1.7))
	for f in floors:
		var y := 4.7 + f * 3.0
		for c in cols:
			var wx := -w * 0.5 + (w / cols) * (c + 0.5)
			var lit := rng.randf() < 0.5
			Kit.box(n, Vector3(wx, y, -0.06), Vector3(0.95, 1.35, 0.1), Color("33291f"))
			var glass: Color = Color("ffcf7a") if lit else Color("30425e")
			Kit.box(n, Vector3(wx, y, -0.12), Vector3(0.78, 1.18, 0.04), glass, 0.0, 0.3, 0.8 if lit else 0.0)
			if rng.randf() < 0.35:
				Kit.box(n, Vector3(wx, y - 0.72, -0.4), Vector3(1.2, 0.08, 0.7), col.darkened(0.3))
				Kit.box(n, Vector3(wx, y - 0.4, -0.72), Vector3(1.2, 0.7, 0.04), Color("3a3d44"))
				if rng.randf() < 0.5:
					Kit.sphere(n, Vector3(wx + 0.3, y - 0.55, -0.5), 0.18, Color("4f9a45"), 0.8, 6)
			elif rng.randf() < 0.18:
				Kit.box(n, Vector3(wx + 0.2, y - 0.2, -0.3), Vector3(0.6, 0.45, 0.4), Color("c9ced6"))
	# roof clutter
	Kit.box(n, Vector3(0, h + 0.35, depth - 0.2), Vector3(w, 0.5, 0.3), col.darkened(0.2))
	if rng.randf() < 0.6:
		Kit.cyl(n, Vector3(rng.randf_range(-w * 0.3, w * 0.3), h + 0.9, 2.5), 0.6, 1.2, Color("2a6fb0"), -1.0, 8)
	# hanging banner or flag now and then
	if rng.randf() < 0.4:
		Kit.box(n, Vector3(rng.randf_range(-w * 0.3, w * 0.3), 5.4, -0.55), Vector3(0.05, 1.3, 0.5), [Color("e0574a"), Color("f2b134"), Color("2f9e8f")][rng.randi() % 3])

# ---- the college side of the road (cmr levels) -------------------------------------------------
## A compound wall with a gate in the middle, trees inside, and the academic block behind.
## The gate is decoration: the level is about getting to it, so the player stays on the road side.
static func _campus(root: Node3D, rng: RandomNumberGenerator) -> void:
	var wall := Color("e6dcc4")
	var coping := Color("a8442f")
	for seg in [[-HALF_LEN - 3.5, -4.2], [4.2, HALF_LEN + 3.5]]:
		var x0: float = seg[0]
		var x1: float = seg[1]
		var cx := (x0 + x1) * 0.5
		Kit.box(root, Vector3(cx, 1.1, -8.25), Vector3(x1 - x0, 2.2, 0.3), wall)
		Kit.box(root, Vector3(cx, 2.27, -8.25), Vector3(x1 - x0, 0.14, 0.42), coping)
		var n := int((x1 - x0) / 3.0)
		for k in n + 1:
			Kit.box(root, Vector3(x0 + k * (x1 - x0) / n, 1.2, -8.1), Vector3(0.36, 2.4, 0.2), wall.darkened(0.08))
	# the gate: two pillars, a name board, a raised boom barrier and the guard's cabin
	for gx in [-4.0, 4.0]:
		Kit.box(root, Vector3(gx, 1.7, -8.25), Vector3(0.9, 3.4, 0.9), Color("7a2e2a"))
		Kit.box(root, Vector3(gx, 3.5, -8.25), Vector3(1.1, 0.2, 1.1), Color("d9b46a"))
	Kit.box(root, Vector3(0, 3.95, -8.25), Vector3(8.8, 0.9, 0.3), Color("1f3b6e"))
	Kit.label3d(root, Vector3(0, 3.95, -8.08), "CMR INSTITUTE OF TECHNOLOGY", 44, Color("fff4d9"), 0.0, 0.011)
	Kit.box(root, Vector3(-3.4, 0.6, -8.0), Vector3(0.3, 1.2, 0.3), Color("30343c"))
	var boom := Kit.box(root, Vector3(-3.4, 2.4, -8.0), Vector3(0.12, 3.6, 0.12), Color("e0574a"))
	boom.rotation.z = 0.12
	Kit.box(root, Vector3(5.6, 1.3, -9.8), Vector3(2.0, 2.6, 2.0), Color("d8d2c0"))
	Kit.box(root, Vector3(5.6, 1.6, -8.79), Vector3(1.4, 0.8, 0.04), Color("1f2a38"))
	Kit.box(root, Vector3(5.6, 2.7, -9.8), Vector3(2.3, 0.15, 2.3), coping)
	# inside: driveway, trees, the academic block
	Kit.box(root, Vector3(0, 0.005, -16.0), Vector3(7.6, 0.02, 15.0), Color("55524c"))
	for k in 12:
		var tx := -27.0 + k * 4.9
		if absf(tx) < 5.0:
			continue
		var tz := -10.6 - rng.randf() * 1.2
		Kit.cyl(root, Vector3(tx, 1.4, tz), 0.18, 2.8, Color("6b4a32"), -1.0, 6)
		Kit.sphere(root, Vector3(tx, 3.6, tz), rng.randf_range(1.5, 2.0), Color("3f7a3a"), 0.9, 8)
		Kit.sphere(root, Vector3(tx + 0.6, 4.4, tz + 0.3), rng.randf_range(1.0, 1.4), Color("4f8f45"), 0.9, 8)
	var block := Color("dcd4c2")
	Kit.box(root, Vector3(0, 8.0, -27.0), Vector3(36.0, 16.0, 10.0), block)
	Kit.box(root, Vector3(0, 16.2, -27.0), Vector3(36.4, 0.4, 10.4), block.darkened(0.15))
	for row in 4:
		for col in 15:
			Kit.box(root, Vector3(-15.4 + col * 2.2, 2.6 + row * 3.6, -21.96), Vector3(1.4, 1.6, 0.06), Color("2b3a52"))
	Kit.box(root, Vector3(-26.0, 6.0, -24.0), Vector3(12.0, 12.0, 8.0), block.darkened(0.05))
	Kit.box(root, Vector3(26.0, 5.0, -24.0), Vector3(12.0, 10.0, 8.0), block.darkened(0.05))

# ---- both ends of the street ------------------------------------------------------------------
## The block ends at a cross road with a row of buildings facing us, and a striped
## barricade stands exactly where the invisible wall is, so the edge of the level
## reads as "road closed" instead of an empty fog you can't walk into.
static func _street_ends(root: Node3D, rng: RandomNumberGenerator, prefix: String) -> void:
	var names: Array = SHOP_NAMES.get(prefix, SHOP_NAMES["krm"])
	for sx in [-1.0, 1.0]:
		# the cross road and the far pavement
		Kit.box(root, Vector3(sx * (HALF_LEN + 5.5), -0.1, 0), Vector3(7.0, 0.2, 50.0), Color("3a3a40"))
		Kit.box(root, Vector3(sx * (HALF_LEN + 9.0), KERB_H * 0.5, 0), Vector3(1.6, KERB_H, 50.0), Color("77726b"))
		for i in 12:
			Kit.box(root, Vector3(sx * (HALF_LEN + 5.5), 0.006, -22.0 + i * 4.0), Vector3(0.12, 0.012, 2.0), Color("e8e2c8"))
		# a row of shops facing down our street
		var z := -24.0
		var idx := 3
		while z < 24.0:
			var w := rng.randf_range(5.0, 7.5)
			var h := rng.randf_range(8.5, 14.0)
			var holder := Node3D.new()
			holder.position = Vector3(sx * (HALF_LEN + 9.8), 0, z + w * 0.5)
			holder.rotation.y = sx * PI / 2.0
			root.add_child(holder)
			_building(holder, w, h, rng, FACADES[rng.randi() % FACADES.size()], str(names[idx % names.size()]))
			z += w + 0.1
			idx += 1
		_barricade(root, sx * (HALF_LEN + 0.15), sx, "NO ENTRY" if prefix == "cmc" else "ROAD CLOSED")

static func _barricade(root: Node3D, x: float, facing: float, sign_text: String = "ROAD CLOSED") -> void:
	var yellow := Color("f2c230")
	var black := Color("1f1f24")
	for k in 7:
		var zc := -6.6 + k * 2.2
		var y0 := KERB_H if absf(zc) > 4.5 else 0.0
		for dz in [-0.95, 0.95]:
			Kit.box(root, Vector3(x, y0 + 0.5, zc + dz), Vector3(0.08, 1.0, 0.08), Color("cfd3da"))
		for board_y in [0.55, 0.95]:
			Kit.box(root, Vector3(x, y0 + board_y, zc), Vector3(0.06, 0.22, 2.1), yellow)
			for s in 4:
				Kit.box(root, Vector3(x - facing * 0.035, y0 + board_y, zc - 0.78 + s * 0.52), Vector3(0.01, 0.22, 0.24), black)
	var sign_x := x - facing * 0.06
	Kit.box(root, Vector3(x, 1.6, 0.0), Vector3(0.06, 0.62, 3.6), Color("c0392b"))
	Kit.label3d(root, Vector3(sign_x - facing * 0.01, 1.6, 0.0), sign_text, 40, Color("fff4d9"), -facing * PI / 2.0, 0.011)

# ---- distant skyline ------------------------------------------------------------------------
static func _backdrop(root: Node3D, rng: RandomNumberGenerator) -> void:
	for i in 26:
		var x := -70.0 + i * 5.5
		for side in [-1.0, 1.0]:
			var h := rng.randf_range(14.0, 34.0)
			var c := Color(0.22, 0.26, 0.36).lerp(Color(0.34, 0.3, 0.38), rng.randf())
			Kit.box(root, Vector3(x, h * 0.5, side * rng.randf_range(24.0, 36.0)), Vector3(rng.randf_range(4, 8), h, rng.randf_range(4, 8)), c)
			for k in 3:
				Kit.box(root, Vector3(x + rng.randf_range(-2, 2), rng.randf_range(4, h - 1), side * 24.0 - side * 3.0), Vector3(0.7, 0.9, 0.1), Color("ffcf7a"), 0.0, 0.5, 0.9)
	# the street ends: cross-buildings far away at both ends
	Kit.box(root, Vector3(-44, 8, 0), Vector3(8, 16, 40), Color("39425c"))
	Kit.box(root, Vector3(46, 10, 0), Vector3(8, 20, 40), Color("39425c"))

# ---- wires, bunting, string lights ---------------------------------------------------------------
static func _overhead(root: Node3D, rng: RandomNumberGenerator, mood: Dictionary, prefix: String = "krm") -> void:
	var palette: Array[Color] = [Color("ffd27a"), Color("ff9a4a"), Color("fff0c0"), Color("ff7a5a")]
	for i in 5:
		if prefix == "cmr" or prefix == "cmc":
			break   # no festival lights across a college road
		var x := -20.0 + i * 10.0
		Props.string_lights(root, Vector3(x, 6.2, -7.6), Vector3(x + 1.5, 6.2, 7.6), 0.9, 16, palette)
	for i in 6:
		var x2 := -23.0 + i * 9.0
		Props.wire(root, Vector3(x2, 8.2, -7.8), Vector3(x2 + rng.randf_range(-2, 2), 8.6, 7.8), 0.6)
	Props.wire(root, Vector3(-26, 7.4, -5.8), Vector3(26, 7.4, -5.8), 1.2)
	Props.wire(root, Vector3(-26, 7.0, 5.8), Vector3(26, 7.0, 5.8), 1.2)
	for i in 3:
		Props.elec_pole(root, Vector3(-16.0 + i * 16.0, 0.0, -5.9), 0.0)

static func _lamps(root: Node3D) -> void:
	var xs := [-21.0, -7.0, 8.0, 21.0]
	for i in xs.size():
		Props.lamp_post(root, Vector3(xs[i], 0.0, 5.2), i % 2 == 0, PI)
		Props.lamp_post(root, Vector3(xs[i] + 6.0, 0.0, -5.2), false, 0.0)

# ---- sky, light, mood ----------------------------------------------------------------------------
static func _environment(root: Node3D, refs: Dictionary, mood: Dictionary) -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = mood["sky_top"]
	sky_mat.sky_horizon_color = mood["sky_hor"]
	sky_mat.ground_horizon_color = mood["ground"]
	sky_mat.ground_bottom_color = Color("1c1a1e")
	sky_mat.sky_curve = 0.18
	sky_mat.sun_angle_max = 6.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = mood["ambient"]
	env.ambient_light_energy = float(mood["ambient_e"])
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_light_color = mood["fog"]
	env.fog_density = float(mood["fog_d"])
	env.fog_sky_affect = 0.5
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.05
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.06
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = mood["sun"]
	sun.light_energy = float(mood["sun_e"])
	sun.shadow_enabled = false
	var r: Vector3 = mood["sun_rot"]
	sun.rotation_degrees = r
	root.add_child(sun)
	refs["env"] = env
	refs["sky_mat"] = sky_mat
	refs["sun"] = sun

## 0 = dry mood, 1 = full rain mood. Called while the drizzle fades in.
static func apply_rain_mood(refs: Dictionary, amount: float) -> void:
	var mood: Dictionary = refs["mood"]
	var env: Environment = refs["env"]
	var sky_mat: ProceduralSkyMaterial = refs["sky_mat"]
	var sun: DirectionalLight3D = refs["sun"]
	var a := clampf(amount, 0.0, 1.0)
	sky_mat.sky_top_color = (mood["sky_top"] as Color).lerp(RAIN_MOOD["sky_top"], a)
	sky_mat.sky_horizon_color = (mood["sky_hor"] as Color).lerp(RAIN_MOOD["sky_hor"], a)
	sky_mat.ground_horizon_color = (mood["ground"] as Color).lerp(RAIN_MOOD["ground"], a)
	env.ambient_light_color = (mood["ambient"] as Color).lerp(RAIN_MOOD["ambient"], a)
	env.ambient_light_energy = lerpf(float(mood["ambient_e"]), float(RAIN_MOOD["ambient_e"]), a)
	env.fog_light_color = (mood["fog"] as Color).lerp(RAIN_MOOD["fog"], a)
	env.fog_density = lerpf(float(mood["fog_d"]), float(RAIN_MOOD["fog_d"]), a)
	sun.light_color = (mood["sun"] as Color).lerp(RAIN_MOOD["sun"], a)
	sun.light_energy = lerpf(float(mood["sun_e"]), float(RAIN_MOOD["sun_e"]), a)
	# wet road: darker and shinier
	var road: StandardMaterial3D = refs["road_mat"]
	road.roughness = lerpf(0.92, 0.22, a)
	road.albedo_color = (refs["road_base_color"] as Color).lerp(Color("23252b"), a)
	for p in refs.get("puddles", []):
		(p as MeshInstance3D).visible = a > 0.05
		((p as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = 0.78 * a

# ---- flood water and puddles ---------------------------------------------------------------------------
static func _flood_and_puddles(root: Node3D, refs: Dictionary, rng: RandomNumberGenerator) -> void:
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.30, 0.24, 0.17, 0.82)
	wm.roughness = 0.06
	wm.metallic = 0.15
	wm.metallic_specular = 0.9
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var flood := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(HALF_LEN * 2.0 + 4.0, 0.3, ROAD_HALF * 2.0 - 0.1)
	flood.mesh = bm
	flood.material_override = wm
	flood.position = Vector3(0, -0.4, 0)
	flood.visible = false
	root.add_child(flood)
	refs["flood"] = flood
	var puddles: Array = []
	for i in 9:
		var pm := StandardMaterial3D.new()
		pm.albedo_color = Color(0.1, 0.12, 0.16, 0.0)
		pm.roughness = 0.04
		pm.metallic = 0.2
		pm.metallic_specular = 1.0
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var pud := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = rng.randf_range(0.6, 1.8)
		cm.bottom_radius = cm.top_radius
		cm.height = 0.01
		cm.radial_segments = 14
		pud.mesh = cm
		pud.scale = Vector3(1.0, 1.0, rng.randf_range(0.5, 0.9))
		pud.position = Vector3(rng.randf_range(-22.0, 22.0), 0.012, rng.randf_range(-3.5, 3.5))
		pud.material_override = pm
		pud.visible = false
		root.add_child(pud)
		puddles.append(pud)
	refs["puddles"] = puddles

# ---- invisible walls so the player stays in the block ------------------------------------------------------------
static func _boundaries(root: Node3D) -> void:
	Kit.collider(root, Vector3(-HALF_LEN - 0.5, 3, 0), Vector3(1, 8, 20))
	Kit.collider(root, Vector3(HALF_LEN + 0.5, 3, 0), Vector3(1, 8, 20))
	Kit.collider(root, Vector3(0, 3, -7.9), Vector3(HALF_LEN * 2.0 + 4.0, 8, 0.4))
	Kit.collider(root, Vector3(0, 3, 7.9), Vector3(HALF_LEN * 2.0 + 4.0, 8, 0.4))
