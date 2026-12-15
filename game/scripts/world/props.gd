extends RefCounted
## Set pieces for the street: stalls, carts, vehicles, lamps, drains, heaps of waste.
## Every piece is built in local space with its front facing -Z, then placed with `pos` and `yaw`.

const Kit := preload("res://scripts/world/kit.gd")
const Models := preload("res://scripts/world/models.gd")

const Pal := preload("res://scripts/world/palette.gd")

const WOOD := Pal.WEATHERED_WOOD
const WOOD_DARK := Pal.DARK_WOOD
const CANVAS: Array[Color] = [Pal.TOMATO, Pal.MARIGOLD, Pal.AUTO_GREEN, Pal.JASMINE, Pal.TARP_BLUE, Pal.FADED_POSTER]   # awnings: faded accents

static func _node(parent: Node, pos: Vector3, yaw: float) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = yaw
	parent.add_child(n)
	return n

static func _wheel(parent: Node, pos: Vector3, r: float, w: float) -> void:
	var tyre := Kit.cyl(parent, pos, r, w, Color("1b1b1d"), -1.0, 12)
	tyre.rotation.z = PI / 2.0
	var hub := Kit.cyl(parent, pos + Vector3(signf(pos.x) * w * 0.52, 0, 0), r * 0.5, 0.03, Color("b9bcc4"), -1.0, 10, 0.4)
	hub.rotation.z = PI / 2.0

# ---- stalls and carts -----------------------------------------------------------------
## Where stalls were placed this level (read by the sound set-up; cleared by Street.build).
static var stall_points: Array[Vector3] = []
static var flower_points: Array[Vector3] = []

static func stall(parent: Node, pos: Vector3, yaw: float, kind: String, seed_i: int = 1) -> Node3D:
	stall_points.append(pos)
	if kind == "flowers":
		flower_points.append(pos)
	var n := _node(parent, pos, yaw)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_i * 977
	# counter
	var counter := Models.mesh("stall", "counter")   # plank-built counter from tools/blender/build_stall.py
	var top := Models.mesh("stall", "top")
	if counter != null and top != null:
		Kit.mesh(n, counter, Vector3(0, 0.45, 0), WOOD.darkened(fmod(seed_i * 0.37, 1.0) * 0.12))   # tint from the seed: keeps the stall's random sequence unchanged
		Kit.mesh(n, top, Vector3(0, 0.92, 0), WOOD_DARK)
	else:
		Kit.box(n, Vector3(0, 0.45, 0), Vector3(2.6, 0.9, 0.9), WOOD)
		Kit.box(n, Vector3(0, 0.92, 0), Vector3(2.7, 0.06, 1.0), WOOD_DARK)
	Kit.collider(n, Vector3(0, 0.6, 0), Vector3(2.7, 1.2, 1.0))
	# poles and awning
	for sx in [-1.3, 1.3]:
		Kit.cyl(n, Vector3(sx, 1.15, -0.5), 0.04, 2.3, WOOD_DARK, -1.0, 6)
		Kit.cyl(n, Vector3(sx, 1.05, 1.5), 0.04, 2.1, WOOD_DARK, -1.0, 6)
	var ca: Color = CANVAS[rng.randi() % CANVAS.size()]
	var cb := Color("f6f0e0")
	for i in 9:
		# Medium/High: the cloth sags between the poles and no two strips lie quite alike
		var t := (i - 4) / 4.0
		var sag := 0.07 * (1.0 - t * t) if Settings.quality > 0 else 0.0
		var strip := Kit.box(n, Vector3(-1.4 + i * 0.35, 2.25 - sag, 0.5), Vector3(0.35, 0.04, 2.2), ca if i % 2 == 0 else cb)
		strip.rotation.x = 0.17 + (sin(i * 2.3 + seed_i) * 0.03 if Settings.quality > 0 else 0.0)
	var valance := Kit.box(n, Vector3(0, 2.07, -0.58), Vector3(3.15, 0.18, 0.04), ca)
	valance.rotation.x = 0.0
	if Settings.quality > 1:
		# High: a brick tied on a rope at each end holds the tarp down
		for sx in [-1.5, 1.5]:
			Kit.box(n, Vector3(sx, 1.9, -0.6), Vector3(0.02, 0.3, 0.02), Color("3a3326"))
			Kit.box(n, Vector3(sx, 1.72, -0.6), Vector3(0.14, 0.07, 0.09), Color("9a5a44"))
	match kind:
		"flowers":
			_flower_goods(n, rng)
		"veg", "fruit":
			_veg_goods(n, rng, kind == "fruit")
		"tea":
			_tea_goods(n)
		"electronics":
			_laptop_goods(n, rng)
		"fabric":
			pass
	return n

static func _flower_goods(n: Node3D, rng: RandomNumberGenerator) -> void:
	var cols: Array[Color] = [Color("d99a38"), Pal.JASMINE, Color("b0607e"), Color("dcb84a"), Color("a8383a")]   # marigold, jasmine, rose, yellow, red: faded
	for i in 5:
		var bx := -1.0 + i * 0.5
		var basket := Kit.cyl(n, Vector3(bx, 1.02, -0.1), 0.2, 0.14, Color("b98b4e"), 0.24, 9)
		var col: Color = cols[i % cols.size()]
		for k in 9:
			Kit.sphere(n, Vector3(bx + rng.randf_range(-0.14, 0.14), 1.12 + rng.randf() * 0.07, -0.1 + rng.randf_range(-0.12, 0.12)), 0.07, col, 0.8, 6, 0.7, 0.25 if col == cols[1] else 0.0)
		basket.scale = Vector3(1, 1, 1)
	# hanging garlands along the front of the awning
	for g in 7:
		var gx := -1.35 + g * 0.45
		if absf(gx) < 0.5:
			continue   # keep the middle clear so the seller can be seen
		var gc: Color = cols[g % 3]
		for k in 4:
			Kit.sphere(n, Vector3(gx + sin(k * 0.8) * 0.03, 2.0 - k * 0.13, -0.55), 0.055, gc, 1.0, 6, 0.7, 0.2)
	# a bundle of jasmine strings on the counter edge
	for k in 10:
		Kit.sphere(n, Vector3(-1.2 + k * 0.05, 0.98, -0.5), 0.03, Color("fffdf5"), 1.0, 6, 0.6, 0.35)

static func _veg_goods(n: Node3D, rng: RandomNumberGenerator, fruit: bool) -> void:
	var piles: Array = [
		[Pal.TOMATO, 0.075], [Color("6a3f5c"), 0.08], [Color("7a9a4a"), 0.11], [Color("c8803a"), 0.07], [Pal.LEAFY, 0.06],
	]
	if fruit:
		piles = [[Pal.AUTO_YELLOW, 0.075], [Pal.TOMATO, 0.07], [Color("8aa04a"), 0.075], [Color("c8803a"), 0.08], [Color("d8c09a"), 0.07]]
	for i in 5:
		var bx := -1.0 + i * 0.5
		Kit.box(n, Vector3(bx, 1.02, -0.05), Vector3(0.42, 0.12, 0.5), Color("9c6b3c"))
		var p: Array = piles[i]
		for k in 12:
			Kit.sphere(n, Vector3(bx + rng.randf_range(-0.15, 0.15), 1.12 + rng.randf() * 0.1, -0.05 + rng.randf_range(-0.17, 0.17)), float(p[1]), p[0], 1.0, 6)
	# weighing scale
	Kit.cyl(n, Vector3(1.05, 1.05, 0.3), 0.03, 0.2, Color("444851"), -1.0, 6)
	Kit.cyl(n, Vector3(1.05, 1.17, 0.3), 0.14, 0.02, Color("b9bcc4"), -1.0, 10, 0.4)

static func _tea_goods(n: Node3D) -> void:
	Kit.cyl(n, Vector3(-0.7, 1.1, 0.0), 0.2, 0.34, Color("b9bcc4"), 0.16, 10, 0.35)   # kettle
	Kit.cyl(n, Vector3(0.0, 1.0, 0.0), 0.16, 0.1, Color("30343c"), -1.0, 10)          # stove
	for i in 8:
		Kit.cyl(n, Vector3(0.5 + (i % 4) * 0.16, 1.0, -0.15 + (i / 4) * 0.2), 0.04, 0.08, Color("f2efe6"), 0.05, 8)
	var jar := Kit.cyl(n, Vector3(1.0, 1.12, 0.3), 0.1, 0.3, Color("d8ecf0"), -1.0, 8, 0.2)
	jar.material_override = Kit.mat(Color(0.8, 0.9, 0.95, 0.55), 0.1)
	for i in 2:
		Kit.cyl(n, Vector3(-0.6 + i * 1.2, 0.2, -1.0), 0.18, 0.4, Color("c44a3a"), 0.22, 8)

static func _laptop_goods(n: Node3D, rng: RandomNumberGenerator) -> void:
	for i in 4:
		var bx := -0.95 + i * 0.62
		Kit.box(n, Vector3(bx, 0.99, -0.1), Vector3(0.42, 0.03, 0.3), Color("2a2d34"))
		var scr := Kit.box(n, Vector3(bx, 1.17, -0.24), Vector3(0.42, 0.28, 0.02), Color("1a1d22"))
		scr.rotation.x = -0.2
		Kit.box(n, Vector3(bx, 1.17, -0.235), Vector3(0.38, 0.24, 0.01), Color("6fb5ff"), 0.0, 0.4, 0.5).rotation.x = -0.2
	for i in 6:
		Kit.box(n, Vector3(-1.0 + i * 0.4, 0.99, 0.28), Vector3(0.28, 0.04, 0.2), Color("30343c"))

static func cart(parent: Node, pos: Vector3, yaw: float, kind: String = "veg", seed_i: int = 3) -> Node3D:
	var n := _node(parent, pos, yaw)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_i * 313
	Kit.box(n, Vector3(0, 0.82, 0), Vector3(2.0, 0.1, 1.0), Color("8a5a35"))
	Kit.box(n, Vector3(0, 0.95, -0.5), Vector3(2.0, 0.16, 0.05), Color("5e3b22"))
	Kit.box(n, Vector3(0, 0.95, 0.5), Vector3(2.0, 0.16, 0.05), Color("5e3b22"))
	for sx in [-1.0, 1.0]:
		var spoked := Models.mesh("vehicle_parts", "wheel_spoked")   # rim, 12 spokes and hub from tools/blender/build_vehicle_parts.py
		if spoked != null:
			Kit.mesh(n, spoked, Vector3(sx * 0.95, 0.42, 0.0), Color("3a2e24"), 0.0, 0.6)
		else:
			var w := Kit.cyl(n, Vector3(sx * 0.95, 0.42, 0.0), 0.42, 0.07, Color("2a2a2e"), -1.0, 14)
			w.rotation.z = PI / 2.0
			var hub := Kit.cyl(n, Vector3(sx * 0.95, 0.42, 0.0), 0.1, 0.1, Color("9aa0aa"), -1.0, 8, 0.4)
			hub.rotation.z = PI / 2.0
		Kit.box(n, Vector3(sx * 0.9, 0.62, 0.0), Vector3(0.05, 0.4, 0.06), Color("5e3b22"))
	# handles
	Kit.box(n, Vector3(-0.3, 0.8, 1.35), Vector3(0.05, 0.05, 1.0), Color("5e3b22"))
	Kit.box(n, Vector3(0.3, 0.8, 1.35), Vector3(0.05, 0.05, 1.0), Color("5e3b22"))
	if kind == "veg":
		var cols: Array[Color] = [Color("d8382b"), Color("8fcf55"), Color("7a3b8c"), Color("f08a24"), Color("5aa84a")]
		for i in 5:
			for k in 10:
				Kit.sphere(n, Vector3(-0.8 + i * 0.4 + rng.randf_range(-0.14, 0.14), 1.08 + rng.randf() * 0.1, rng.randf_range(-0.35, 0.35)), 0.075, cols[i], 1.0, 6)
		# umbrella
		Kit.cyl(n, Vector3(0.0, 1.7, 0.2), 0.025, 1.6, Color("e8e2cf"), -1.0, 6)
		var um := Kit.cyl(n, Vector3(0.0, 2.45, 0.2), 1.35, 0.35, Color("e0574a"), 0.05, 12)
		um.rotation.x = 0.0
	elif kind == "cargo":
		for i in 6:
			Kit.box(n, Vector3(-0.7 + (i % 3) * 0.7, 1.1 + (i / 3) * 0.3, rng.randf_range(-0.1, 0.1)), Vector3(0.55, 0.28, 0.5), Color("c9a063"))
	# the bed and its wheels, then the handles: all of the cart is solid, not only its middle
	Kit.collider(n, Vector3(0, 0.6, 0.0), Vector3(2.1, 1.2, 1.1))
	Kit.collider(n, Vector3(0, 0.6, 1.2), Vector3(0.7, 1.2, 1.3))
	return n

# ---- vehicles -----------------------------------------------------------------------
## Wheel arches over big wheels (the "fender" half ring from tools/blender/build_vehicle_parts.py, scaled up). `r` = wheel radius.
static func _arches(n: Node3D, wheels: Array, r: float, c: Color) -> void:
	var arch := Models.mesh("vehicle_parts", "fender")
	if arch == null:
		return
	var k := r / 0.27
	for w in wheels:
		var mi := Kit.mesh(n, arch, w as Vector3, c, 0.0, 0.7)
		mi.scale = Vector3(1.0 + (k - 1.0) * 0.6, k, k)

static func auto(parent: Node, pos: Vector3, yaw: float, body: Color = Pal.AUTO_YELLOW, lower: Color = Pal.AUTO_GREEN) -> Node3D:
	var n := _node(parent, pos, yaw)
	n.set_meta("half_len", 1.5)
	Kit.blob_shadow(n, Vector3(0, 0, 0.1), 1.5, 0.5)
	var tub := Models.mesh("vehicle_parts", "auto_tub")      # rounded lower body and wheel arches from tools/blender/build_vehicle_parts.py
	var arch := Models.mesh("vehicle_parts", "fender")
	if tub != null and arch != null:
		Kit.mesh(n, tub, Vector3.ZERO, lower, 0.0, 0.7)
		for sx in [-0.68, 0.68]:
			Kit.mesh(n, arch, Vector3(sx, 0.27, 0.7), lower.darkened(0.15), 0.0, 0.7)
	else:
		Kit.box(n, Vector3(0, 0.62, 0.3), Vector3(1.3, 0.6, 1.9), lower)
	# shaped nose and canopy from tools/blender/build_auto.py; the old boxes are the fallback
	var nose_mesh := Models.mesh("auto", "nose")
	var roof_mesh := Models.mesh("auto", "roof")
	var shaped := nose_mesh != null and roof_mesh != null
	if shaped:
		Kit.mesh(n, nose_mesh, Vector3.ZERO, body, 0.0, 0.45)
	else:
		Kit.box(n, Vector3(0, 0.55, -1.0), Vector3(0.7, 0.45, 0.8), body)      # nose
		var fender := Kit.box(n, Vector3(0, 0.88, -1.2), Vector3(0.74, 0.08, 0.7), body)
		fender.rotation.x = 0.1
	Kit.box(n, Vector3(0, 0.92, 0.6), Vector3(1.25, 0.34, 0.9), Color("30343c"))  # seat
	Kit.box(n, Vector3(0, 1.4, 0.9), Vector3(1.25, 0.9, 0.1), body)               # back panel
	for sx in [-1.0, 1.0]:
		# an open cabin: a pillar at the front and the back of each side, and a door bar between them (not a solid plate)
		for pz in [-0.1, 1.0]:
			Kit.box(n, Vector3(sx * 0.63, 1.4, pz), Vector3(0.05, 0.95, 0.06), Color(0.2, 0.2, 0.22, 1.0))
		Kit.box(n, Vector3(sx * 0.63, 1.05, 0.45), Vector3(0.035, 0.05, 1.1), Color(0.2, 0.2, 0.22, 1.0))
	if shaped:
		Kit.mesh(n, roof_mesh, Vector3.ZERO, body, 0.0, 0.6)                    # canopy in the body colour (yellow over green autos)
	else:
		Kit.box(n, Vector3(0, 1.88, 0.0), Vector3(1.4, 0.07, 2.3), body)              # canopy
		Kit.box(n, Vector3(0, 1.84, -1.1), Vector3(1.4, 0.07, 0.3), Color("1e2127")).rotation.x = 0.0
	var screen := Kit.box(n, Vector3(0, 1.35, -0.75), Vector3(1.0, 0.85, 0.03), Color(0.7, 0.85, 0.95, 0.35))
	screen.rotation.x = -0.12
	Kit.sphere(n, Vector3(0, 0.78, -1.42), 0.11, Color("fff3c0"), 1.0, 8, 0.3, 0.9)
	Kit.cyl(n, Vector3(0, 1.1, -0.9), 0.015, 0.5, Color("30343c"), -1.0, 6)
	_wheel(n, Vector3(0, 0.27, -1.1), 0.27, 0.12)
	_wheel(n, Vector3(-0.68, 0.27, 0.7), 0.27, 0.14)
	_wheel(n, Vector3(0.68, 0.27, 0.7), 0.27, 0.14)
	Kit.collider(n, Vector3(0, 0.9, 0.0), Vector3(1.5, 1.8, 2.8))
	return n

static func van(parent: Node, pos: Vector3, yaw: float, body: Color = Pal.JASMINE, label: String = "") -> Node3D:
	var n := _node(parent, pos, yaw)
	n.set_meta("half_len", 2.3)
	Kit.blob_shadow(n, Vector3(0, 0, 0), 2.3, 0.5)
	var v_body := Models.mesh("vehicle_shells", "van_body")   # rounded shells from tools/blender/build_vehicle_shells.py
	var v_cab := Models.mesh("vehicle_shells", "van_cab")
	if v_body != null and v_cab != null:
		Kit.mesh(n, v_body, Vector3.ZERO, body, 0.0, 0.6)
		Kit.mesh(n, v_cab, Vector3.ZERO, body, 0.0, 0.5)
		_arches(n, [Vector3(-0.98, 0.4, -1.4), Vector3(0.98, 0.4, -1.4), Vector3(-0.98, 0.4, 1.4), Vector3(0.98, 0.4, 1.4)], 0.4, body.darkened(0.25))
	else:
		Kit.box(n, Vector3(0, 1.2, 0.5), Vector3(2.0, 1.7, 3.1), body)
		Kit.box(n, Vector3(0, 0.85, -1.55), Vector3(1.9, 1.0, 1.0), body)
	Kit.box(n, Vector3(0, 1.55, -1.45), Vector3(1.8, 0.7, 0.9), Color("1f2a38"))   # cab glass
	Kit.box(n, Vector3(0, 0.38, -2.05), Vector3(1.95, 0.2, 0.2), Color("30343c"))  # bumper
	Kit.box(n, Vector3(0, 0.3, 0.5), Vector3(2.02, 0.12, 3.1), Color("30343c"))
	for sx in [-0.7, 0.7]:
		Kit.sphere(n, Vector3(sx, 0.78, -2.07), 0.1, Color("fff3c0"), 1.0, 8, 0.3, 0.8)
		Kit.sphere(n, Vector3(sx * 1.4, 2.12, 2.05), 0.08, Color("ff8a2b"), 1.0, 6, 0.3, 2.2)  # hazard blinkers
	if label != "":
		Kit.label3d(n, Vector3(1.02, 1.3, 0.5), label, 60, Color("1a3a8a"), PI / 2.0, 0.012)
		Kit.label3d(n, Vector3(-1.02, 1.3, 0.5), label, 60, Color("1a3a8a"), -PI / 2.0, 0.012)
	for sz in [-1.4, 1.4]:
		_wheel(n, Vector3(-0.98, 0.4, sz), 0.4, 0.22)
		_wheel(n, Vector3(0.98, 0.4, sz), 0.4, 0.22)
	Kit.collider(n, Vector3(0, 1.1, -0.1), Vector3(2.1, 2.2, 4.4))
	return n

static func truck(parent: Node, pos: Vector3, yaw: float) -> Node3D:
	var n := _node(parent, pos, yaw)
	n.set_meta("half_len", 3.7)
	Kit.blob_shadow(n, Vector3(0, 0, 0.5), 2.8, 0.5)
	var t_cab := Models.mesh("vehicle_shells", "truck_cab")
	if t_cab != null:
		Kit.mesh(n, t_cab, Vector3.ZERO, Pal.TARP_BLUE, 0.0, 0.5)
		_arches(n, [Vector3(-1.1, 0.5, -2.4), Vector3(1.1, 0.5, -2.4)], 0.5, Color("1c4a8a"))
	else:
		Kit.box(n, Vector3(0, 1.3, -2.4), Vector3(2.3, 1.7, 1.7), Color("2563b8"))
	Kit.box(n, Vector3(0, 1.9, -3.1), Vector3(2.0, 0.8, 0.08), Color("1f2a38"))
	Kit.box(n, Vector3(0, 0.75, 0.9), Vector3(2.4, 0.3, 5.0), Color("30343c"))
	for sx in [-1.2, 1.2]:
		Kit.box(n, Vector3(sx, 1.4, 0.9), Vector3(0.1, 1.2, 5.0), Color("e8873a"))
	Kit.box(n, Vector3(0, 1.4, 3.4), Vector3(2.4, 1.2, 0.1), Color("e8873a"))
	Kit.box(n, Vector3(0, 1.4, -1.55), Vector3(2.4, 1.2, 0.1), Color("e8873a"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 14:
		Kit.sphere(n, Vector3(rng.randf_range(-0.9, 0.9), 1.45 + rng.randf() * 0.5, rng.randf_range(-1.2, 3.1)), rng.randf_range(0.3, 0.45), Color("5aa84a") if i % 3 else Color("a98a52"), 0.8, 7)
	for sz in [-2.4, 0.4, 2.4]:
		_wheel(n, Vector3(-1.1, 0.5, sz), 0.5, 0.28)
		_wheel(n, Vector3(1.1, 0.5, sz), 0.5, 0.28)
	for sx in [-0.8, 0.8]:
		Kit.sphere(n, Vector3(sx, 0.95, -3.27), 0.12, Color("fff3c0"), 1.0, 8, 0.3, 0.8)
	Kit.collider(n, Vector3(0, 1.3, 0.5), Vector3(2.5, 2.6, 7.2))
	return n

## A water tanker lorry: cab at the front (-Z), a horizontal steel tank behind it.
static func water_tanker(parent: Node, pos: Vector3, yaw: float, label: String = "") -> Node3D:
	var n := _node(parent, pos, yaw)
	n.set_meta("half_len", 3.4)
	Kit.blob_shadow(n, Vector3(0, 0, 0.4), 2.6, 0.5)
	var tk_cab := Models.mesh("vehicle_shells", "truck_cab")
	if tk_cab != null:
		Kit.mesh(n, tk_cab, Vector3(0, -0.05, 0.1), Color("e8873a"), 0.0, 0.5)
		_arches(n, [Vector3(-1.1, 0.5, -2.4), Vector3(1.1, 0.5, -2.4)], 0.5, Color("b8601e"))
	else:
		Kit.box(n, Vector3(0, 1.25, -2.3), Vector3(2.3, 1.7, 1.6), Color("e8873a"))
	Kit.box(n, Vector3(0, 1.85, -3.05), Vector3(2.0, 0.8, 0.08), Color("1f2a38"))
	Kit.box(n, Vector3(0, 0.75, 0.9), Vector3(2.2, 0.3, 5.0), Color("30343c"))
	var tank := Kit.cyl(n, Vector3(0, 1.85, 0.9), 1.05, 4.6, Color("5b6f86"), -1.0, 14)
	tank.rotation.x = PI / 2.0
	for sz in [-1.1, 0.0, 1.1, 2.2, 3.3]:
		var band := Kit.cyl(n, Vector3(0, 1.85, sz + 0.0), 1.07, 0.08, Color("3b4656"), -1.0, 14)
		band.rotation.x = PI / 2.0
	Kit.cyl(n, Vector3(0, 2.95, 0.4), 0.28, 0.2, Color("3b4656"), -1.0, 8)   # filler cap
	Kit.box(n, Vector3(1.15, 1.0, 3.2), Vector3(0.12, 0.12, 0.9), Color("1f2329"))   # hose outlet
	if label != "":
		Kit.label3d(n, Vector3(1.12, 1.9, 0.9), label, 56, Color("fff4d9"), PI / 2.0, 0.012)
		Kit.label3d(n, Vector3(-1.12, 1.9, 0.9), label, 56, Color("fff4d9"), -PI / 2.0, 0.012)
	for sz in [-2.4, 0.4, 2.4]:
		_wheel(n, Vector3(-1.1, 0.5, sz), 0.5, 0.28)
		_wheel(n, Vector3(1.1, 0.5, sz), 0.5, 0.28)
	for sx in [-0.8, 0.8]:
		Kit.sphere(n, Vector3(sx, 0.95, -3.17), 0.12, Color("fff3c0"), 1.0, 8, 0.3, 0.8)
	Kit.collider(n, Vector3(0, 1.4, 0.5), Vector3(2.4, 2.8, 7.0))
	return n

## A raised blue water tank on four legs, with a pipe down to the ground. `overflow` adds a wet patch.
static func water_tank(parent: Node, pos: Vector3, overflow: bool = false) -> Node3D:
	var n := _node(parent, pos, 0.0)
	for sx in [-0.8, 0.8]:
		for sz in [-0.8, 0.8]:
			Kit.box(n, Vector3(sx, 1.4, sz), Vector3(0.12, 2.8, 0.12), Color("5a606c"))
	Kit.box(n, Vector3(0, 2.85, 0), Vector3(2.0, 0.12, 2.0), Color("4a505c"))
	Kit.cyl(n, Vector3(0, 3.55, 0), 0.95, 1.3, Color("2f7fc8"), -1.0, 14)
	Kit.cyl(n, Vector3(0, 4.25, 0), 0.99, 0.1, Color("245f98"), -1.0, 14)
	Kit.cyl(n, Vector3(1.1, 1.45, 0), 0.06, 2.9, Color("9aa0ac"), -1.0, 6)   # pipe
	Kit.label3d(n, Vector3(0, 3.5, -0.98), "HOSTEL TANK", 48, Color("fff4d9"), PI, 0.011)
	if overflow:
		var wet := Kit.cyl(n, Vector3(0, 0.012, -1.2), 1.1, 0.01, Color("3a6a90"), -1.0, 14, 0.2)
		wet.scale = Vector3(1.0, 1.0, 0.7)
		Kit.box(n, Vector3(0.0, 1.9, -1.02), Vector3(0.06, 2.0, 0.02), Color("6fb4e8"), 0.0, 0.2)   # water running down
	Kit.collider(n, Vector3(0, 1.4, 0), Vector3(2.0, 2.8, 2.0))
	return n

## A city or college bus, about 10.5 m long. Faces -Z in local space; the door is on the left (-X).
static func bus(parent: Node, pos: Vector3, yaw: float, body: Color = Pal.TARP_BLUE, label: String = "") -> Node3D:
	var n := _node(parent, pos, yaw)
	n.set_meta("half_len", 5.4)
	Kit.blob_shadow(n, Vector3(0, 0, 0), 5.4, 0.5)
	var b_body := Models.mesh("vehicle_shells", "bus_body")
	if b_body != null:
		Kit.mesh(n, b_body, Vector3.ZERO, body, 0.0, 0.55)
		_arches(n, [Vector3(-1.2, 0.5, -3.4), Vector3(1.2, 0.5, -3.4), Vector3(-1.2, 0.5, 3.2), Vector3(1.2, 0.5, 3.2)], 0.5, body.darkened(0.3))
	else:
		Kit.box(n, Vector3(0, 1.75, 0), Vector3(2.5, 2.7, 10.4), body)
	Kit.box(n, Vector3(0, 0.62, 0), Vector3(2.52, 0.5, 10.42), Color("e8e4d6"))      # lower band
	Kit.box(n, Vector3(0, 2.3, 0.4), Vector3(2.54, 0.85, 8.4), Color("1f2a38"))       # side windows
	Kit.box(n, Vector3(0, 2.1, -5.21), Vector3(2.3, 1.3, 0.04), Color("1f2a38"))      # windscreen
	Kit.box(n, Vector3(0, 3.12, 0), Vector3(2.3, 0.1, 10.0), body.darkened(0.15))     # roof
	Kit.box(n, Vector3(0, 0.45, -5.24), Vector3(2.4, 0.25, 0.15), Color("30343c"))   # bumper
	Kit.box(n, Vector3(-1.27, 1.45, -3.9), Vector3(0.04, 2.3, 1.1), Color("2a2d34"))  # front door, kerb side
	Kit.box(n, Vector3(-1.27, 1.45, 2.6), Vector3(0.04, 2.3, 1.1), Color("2a2d34"))   # rear door
	for sx in [-0.85, 0.85]:
		Kit.sphere(n, Vector3(sx, 0.85, -5.25), 0.12, Color("fff3c0"), 1.0, 8, 0.3, 0.8)
	if label != "":
		Kit.box(n, Vector3(0, 2.86, -5.22), Vector3(1.9, 0.34, 0.03), Color("14161c"))   # destination board
		Kit.label3d(n, Vector3(0, 2.86, -5.25), label, 28, Color("ffb347"), PI, 0.01)
		Kit.label3d(n, Vector3(1.28, 1.15, 0.6), label, 44, Color("1f2a38"), PI / 2.0, 0.011)
		Kit.label3d(n, Vector3(-1.28, 1.15, 0.6), label, 44, Color("1f2a38"), -PI / 2.0, 0.011)
	for sz in [-3.4, 3.2]:
		_wheel(n, Vector3(-1.2, 0.5, sz), 0.5, 0.3)
		_wheel(n, Vector3(1.2, 0.5, sz), 0.5, 0.3)
	Kit.collider(n, Vector3(0, 1.5, 0), Vector3(2.6, 3.0, 10.6))
	return n

static func tempo(parent: Node, pos: Vector3, yaw: float) -> Node3D:
	var n := _node(parent, pos, yaw)
	n.set_meta("half_len", 2.2)
	Kit.blob_shadow(n, Vector3(0, 0, 0.3), 1.8, 0.5)
	var tm_cab := Models.mesh("vehicle_shells", "tempo_cab")
	if tm_cab != null:
		Kit.mesh(n, tm_cab, Vector3.ZERO, Pal.AUTO_GREEN, 0.0, 0.5)
		_arches(n, [Vector3(-0.8, 0.33, -1.1), Vector3(0.8, 0.33, -1.1)], 0.33, Color("1f6a4c"))
	else:
		Kit.box(n, Vector3(0, 1.0, -1.1), Vector3(1.6, 1.4, 1.2), Color("2f8f6a"))
	Kit.box(n, Vector3(0, 1.3, -1.72), Vector3(1.4, 0.6, 0.05), Color("1f2a38"))
	Kit.box(n, Vector3(0, 0.62, 0.9), Vector3(1.7, 0.1, 2.1), Color("30343c"))
	for sx in [-0.85, 0.85]:
		Kit.box(n, Vector3(sx, 0.95, 0.9), Vector3(0.06, 0.5, 2.1), Color("2f8f6a"))
	Kit.box(n, Vector3(0, 0.95, 1.95), Vector3(1.7, 0.5, 0.06), Color("2f8f6a"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 6:
		Kit.box(n, Vector3(-0.4 + (i % 2) * 0.8, 1.05 + (i / 4) * 0.4, 0.3 + (i / 2 % 2) * 1.0), Vector3(0.6, 0.36, 0.6), Color("c9a063"))
	_wheel(n, Vector3(-0.8, 0.33, -1.1), 0.33, 0.16)
	_wheel(n, Vector3(0.8, 0.33, -1.1), 0.33, 0.16)
	_wheel(n, Vector3(-0.8, 0.33, 1.3), 0.33, 0.16)
	_wheel(n, Vector3(0.8, 0.33, 1.3), 0.33, 0.16)
	Kit.collider(n, Vector3(0, 1.0, 0.3), Vector3(1.8, 2.0, 4.2))
	return n

static func scooter(parent: Node, pos: Vector3, yaw: float, c: Color = Pal.TOMATO) -> Node3D:
	var n := _node(parent, pos, yaw)
	n.set_meta("half_len", 0.9)
	Kit.blob_shadow(n, Vector3.ZERO, 0.9, 0.45)
	var sc_shell := Models.mesh("vehicle_shells", "scooter_shell")
	if sc_shell != null:
		Kit.mesh(n, sc_shell, Vector3(0, 0, 0.0), c, 0.0, 0.45)
	else:
		Kit.box(n, Vector3(0, 0.5, 0.15), Vector3(0.38, 0.35, 1.0), c)
	Kit.box(n, Vector3(0, 0.74, 0.35), Vector3(0.34, 0.1, 0.6), Color("1e2127"))
	Kit.box(n, Vector3(0, 0.75, -0.45), Vector3(0.12, 0.7, 0.12), c)
	Kit.box(n, Vector3(0, 1.1, -0.45), Vector3(0.7, 0.05, 0.05), Color("30343c"))
	var w1 := Kit.cyl(n, Vector3(0, 0.22, -0.55), 0.22, 0.1, Color("1b1b1d"), -1.0, 10)
	w1.rotation.z = PI / 2.0
	var w2 := Kit.cyl(n, Vector3(0, 0.22, 0.65), 0.22, 0.12, Color("1b1b1d"), -1.0, 10)
	w2.rotation.z = PI / 2.0
	Kit.collider(n, Vector3(0, 0.6, 0.0), Vector3(0.6, 1.2, 1.6))
	return n

# ---- street furniture ------------------------------------------------------------------
static func lamp_post(parent: Node, pos: Vector3, with_light: bool, yaw: float = 0.0, tint: Color = Color("ffd9a0")) -> Node3D:
	var n := _node(parent, pos, yaw)
	Kit.cyl(n, Vector3(0, 2.4, 0), 0.07, 4.8, Color("2e333d"), 0.05, 8)
	Kit.box(n, Vector3(0, 4.75, -0.5), Vector3(0.1, 0.1, 1.1), Color("2e333d"))
	Kit.box(n, Vector3(0, 4.68, -1.0), Vector3(0.4, 0.1, 0.3), Color("2e333d"))
	Kit.sphere(n, Vector3(0, 4.6, -1.0), 0.16, tint, 0.6, 8, 0.3, 2.6)
	if with_light:
		var l := OmniLight3D.new()
		l.position = Vector3(0, 4.3, -1.0)
		l.light_color = tint
		l.light_energy = 1.4
		l.omni_range = 9.0
		l.omni_attenuation = 1.3
		l.shadow_enabled = false
		n.add_child(l)
	Kit.collider(n, Vector3(0, 1.0, 0), Vector3(0.3, 2.0, 0.3))
	return n

static func elec_pole(parent: Node, pos: Vector3, yaw: float = 0.0) -> Node3D:
	var n := _node(parent, pos, yaw)
	Kit.cyl(n, Vector3(0, 3.5, 0), 0.11, 7.0, Color("6a6e75"), 0.08, 8)
	Kit.box(n, Vector3(0, 6.6, 0), Vector3(2.2, 0.1, 0.1), Color("3a3d44"))
	Kit.box(n, Vector3(0, 5.8, 0), Vector3(1.6, 0.08, 0.08), Color("3a3d44"))
	Kit.box(n, Vector3(0.0, 4.9, 0.25), Vector3(0.5, 0.7, 0.3), Color("55606b"))
	for sx in [-1.0, -0.4, 0.4, 1.0]:
		Kit.cyl(n, Vector3(sx, 6.72, 0), 0.04, 0.16, Color("c9d2dc"), -1.0, 6)
	Kit.collider(n, Vector3(0, 1.0, 0), Vector3(0.3, 2.0, 0.3))
	return n

static func wire(parent: Node, a: Vector3, b: Vector3, sag: float, c: Color = Color("1a1c21"), segs: int = 8, thickness: float = 0.02) -> void:
	var prev := a
	for i in range(1, segs + 1):
		var t := float(i) / segs
		var p := a.lerp(b, t)
		p.y -= sag * 4.0 * t * (1.0 - t)
		var mid := (prev + p) * 0.5
		var m := Kit.cyl(parent, mid, thickness, prev.distance_to(p), c, -1.0, 4)
		m.look_at_from_position(mid, p, Vector3.UP)
		m.rotate_object_local(Vector3.RIGHT, PI / 2.0)
		prev = p

static func string_lights(parent: Node, a: Vector3, b: Vector3, sag: float, count: int, palette: Array[Color]) -> void:
	wire(parent, a, b, sag, Color("1a1c21"), 10, 0.012)
	for i in count:
		var t := (float(i) + 0.5) / count
		var p := a.lerp(b, t)
		p.y -= sag * 4.0 * t * (1.0 - t)
		Kit.sphere(parent, p + Vector3(0, -0.07, 0), 0.07, palette[i % palette.size()], 1.0, 6, 0.3, 3.0)

static func drain_grate(parent: Node, pos: Vector3, length: float, yaw: float = 0.0, clogged: bool = false) -> Node3D:
	var n := _node(parent, pos, yaw)
	Kit.box(n, Vector3(0, 0.005, 0), Vector3(length, 0.02, 0.55), Color("0c0d10"))
	var bars := int(length / 0.14)
	for i in bars:
		Kit.box(n, Vector3(-length * 0.5 + 0.07 + i * 0.14, 0.03, 0), Vector3(0.04, 0.03, 0.5), Color("4b5059"), 0.0, 0.5)
	if clogged:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(pos.x * 100.0)
		for i in 16:
			var col: Color = [Color("5f8a3a"), Color("7a5a2e"), Color("ece8e0"), Color("3d6fb0"), Color("c0b890")][i % 5]
			Kit.box(n, Vector3(rng.randf_range(-length * 0.45, length * 0.45), 0.06 + rng.randf() * 0.04, rng.randf_range(-0.2, 0.2)), Vector3(rng.randf_range(0.1, 0.3), 0.04, rng.randf_range(0.08, 0.22)), col, rng.randf() * TAU)
	return n

static func manhole(parent: Node, pos: Vector3, radius: float = 0.45) -> Node3D:
	var n := _node(parent, pos, 0.0)
	Kit.cyl(n, Vector3(0, 0.005, 0), radius + 0.06, 0.02, Color("0b0c0e"), -1.0, 14)
	var lid := Node3D.new()
	lid.name = "Lid"
	n.add_child(lid)
	Kit.cyl(lid, Vector3(0, 0.025, 0), radius, 0.03, Color("565b64"), -1.0, 14, 0.5)
	for i in 3:
		var rib := Kit.box(lid, Vector3(0, 0.045, 0), Vector3(radius * 1.7, 0.015, 0.05), Color("3c4048"))
		rib.rotation.y = i * PI / 3.0
	return n

static func bin(parent: Node, pos: Vector3, yaw: float = 0.0, c: Color = Color("2f8f5f")) -> Node3D:
	var n := _node(parent, pos, yaw)
	Kit.cyl(n, Vector3(0, 0.5, 0), 0.38, 1.0, c, 0.3, 8)
	Kit.box(n, Vector3(0, 1.02, 0), Vector3(0.7, 0.06, 0.7), c.darkened(0.2))
	Kit.collider(n, Vector3(0, 0.5, 0), Vector3(0.7, 1.0, 0.7))
	return n

static func crate_stack(parent: Node, pos: Vector3, yaw: float = 0.0, count: int = 4, seed_i: int = 1) -> Node3D:
	var n := _node(parent, pos, yaw)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_i
	var crate := Models.mesh("crate", "crate")   # slatted wooden crate from tools/blender/build_clutter.py
	for i in count:
		var p := Vector3(rng.randf_range(-0.1, 0.1), 0.2 + (i / 2) * 0.4, (i % 2) * 0.55 - 0.25)
		var c := Color("b88a52").darkened(rng.randf() * 0.2)
		var tilt := rng.randf_range(-0.1, 0.1)
		if crate != null:
			Kit.mesh(n, crate, p, c, tilt)
		else:
			Kit.box(n, p, Vector3(0.7, 0.38, 0.5), Color("c9a063").darkened(rng.randf() * 0.15), tilt)
	Kit.collider(n, Vector3(0, 0.4, 0), Vector3(0.9, 0.8, 1.2))
	return n

## A leaning pile of slumped grain/flower sacks with folded necks. Low: plain mounds; Medium: necks and
## mixed colours; High: one extra sack on top. The pile is built from the seed, so it never changes.
static func sacks(parent: Node, pos: Vector3, count: int = 4, seed_i: int = 1) -> Node3D:
	var n := _node(parent, pos, 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_i
	var palette: Array[Color] = [Color("d9c79a"), Color("c9b48a"), Color("d9c79a"), Color("e8e2cf"), Color("8fa4b8"), Color("9db38a")]
	var total := count + (1 if Settings.quality > 1 else 0)
	for i in total:
		var row := int(i * 0.5)
		var c: Color = palette[rng.randi() % palette.size()] if Settings.quality > 0 else Color("d9c79a")
		if row == 0:
			c = c.darkened(0.12)   # bottom row is grubby from the wet pavement
		var x := (i % 2) * 0.55 + row * 0.12 + rng.randf_range(-0.06, 0.06)
		var y := 0.22 + row * 0.33
		var z := row * 0.1 + rng.randf_range(-0.05, 0.05)
		var s := Kit.sphere(n, Vector3(x, y, z), 0.3, c.darkened(rng.randf() * 0.1), 0.7, 8)
		s.scale = Vector3(1.0, 0.72, 0.78)
		s.rotation = Vector3(rng.randf_range(-0.15, 0.15), rng.randf_range(-0.6, 0.6), rng.randf_range(-0.2, 0.2))
		if Settings.quality > 0:
			var neck := Kit.cyl(n, Vector3(x, y + 0.24, z), 0.07, 0.14, c.darkened(0.15), 0.04, 6)
			neck.rotation = Vector3(rng.randf_range(-0.3, 0.3), 0.0, rng.randf_range(-0.4, 0.4))
	Kit.collider(n, Vector3(0.25, 0.3, 0.0), Vector3(1.0, 0.6, 0.7))
	return n

## A wooden barrel with steel hoops (model from tools/blender/build_clutter.py). Solid, like the bins.
static func barrel(parent: Node, pos: Vector3, yaw: float = 0.0) -> Node3D:
	var n := _node(parent, pos, yaw)
	var wood := Models.mesh("barrel", "wood")
	var hoops := Models.mesh("barrel", "hoops")
	if wood != null and hoops != null:
		Kit.mesh(n, wood, Vector3(0, 0.4, 0), Color("8a5a35"))
		Kit.mesh(n, hoops, Vector3(0, 0.4, 0), Color("3c3f46"), 0.0, 0.5)
	else:
		Kit.cyl(n, Vector3(0, 0.4, 0), 0.25, 0.8, Color("8a5a35"), 0.22, 12)
	Kit.collider(n, Vector3(0, 0.4, 0), Vector3(0.5, 0.8, 0.5))
	return n

static func stool_set(parent: Node, pos: Vector3, yaw: float = 0.0) -> Node3D:
	var n := _node(parent, pos, yaw)
	Kit.box(n, Vector3(0, 0.45, 0), Vector3(1.4, 0.07, 0.32), Color("8a5a35"))
	for sx in [-0.6, 0.6]:
		Kit.box(n, Vector3(sx, 0.22, 0), Vector3(0.07, 0.45, 0.28), Color("5e3b22"))
	return n

## A heap of mixed market waste. Bits are plain boxes and balls in green, brown and plastic colours.
static func heap(parent: Node, pos: Vector3, radius: float, count: int, seed_i: int = 1) -> Node3D:
	var n := _node(parent, pos, 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_i * 41
	var cols: Array[Color] = [Color("5f8a3a"), Color("7a5a2e"), Color("ece8e0"), Color("3d6fb0"), Color("c0b890"), Color("b8452f"), Color("8fb04a"), Color("d9a63a")]
	for i in count:
		var ang := rng.randf() * TAU
		var d := sqrt(rng.randf()) * radius
		var h := (1.0 - d / radius) * radius * 0.75
		var p := Vector3(cos(ang) * d, 0.12 + h * rng.randf_range(0.5, 1.0), sin(ang) * d)
		var col: Color = cols[rng.randi() % cols.size()]
		if rng.randf() < 0.45:
			Kit.sphere(n, p, rng.randf_range(0.1, 0.22), col, 0.8, 6)
		else:
			Kit.box(n, p, Vector3(rng.randf_range(0.12, 0.4), rng.randf_range(0.05, 0.14), rng.randf_range(0.1, 0.3)), col, rng.randf() * TAU)
	return n

## Loose waste scattered over an area, used for the "spill" and for drain clutter.
static func scatter(parent: Node, centre: Vector3, extent: Vector2, count: int, seed_i: int = 1) -> Node3D:
	var n := _node(parent, centre, 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_i * 17
	var cols: Array[Color] = [Color("5f8a3a"), Color("7a5a2e"), Color("ece8e0"), Color("3d6fb0"), Color("c0b890"), Color("b8452f")]
	for i in count:
		Kit.box(n, Vector3(rng.randf_range(-extent.x, extent.x), 0.05, rng.randf_range(-extent.y, extent.y)), Vector3(rng.randf_range(0.12, 0.36), 0.05, rng.randf_range(0.1, 0.28)), cols[rng.randi() % cols.size()], rng.randf() * TAU)
	return n

static func bus_stop(parent: Node, pos: Vector3, yaw: float = 0.0) -> Node3D:
	var n := _node(parent, pos, yaw)
	for sx in [-1.2, 1.2]:
		Kit.cyl(n, Vector3(sx, 1.2, 0), 0.05, 2.4, Color("2e333d"), -1.0, 6)
	Kit.box(n, Vector3(0, 2.45, 0.1), Vector3(2.7, 0.08, 1.1), Color("3d7bd6"))
	Kit.box(n, Vector3(0, 0.5, 0.35), Vector3(2.0, 0.07, 0.45), Color("8a5a35"))
	Kit.box(n, Vector3(0, 1.2, 0.5), Vector3(2.4, 1.6, 0.04), Color(0.7, 0.85, 0.95, 0.25))
	Kit.label3d(n, Vector3(0, 2.2, -0.46), "BUS STOP", 40, Color("fff4d9"), 0.0, 0.01)
	return n
