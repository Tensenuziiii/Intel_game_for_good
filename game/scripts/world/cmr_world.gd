extends RefCounted
## CMR Institute of Technology, Bengaluru: the campus the two CMR levels (the campus hub and the dry tap) are set in.
## Replaces the shop street those levels used to borrow from the market. Designed from the campus photos (white blocks with
## ochre and wood-tone bays, a round tan auditorium, an orange sports ground ringed with palms, a white arched pavilion, a
## yellow college bus, bike parking) and from the campus page (5 blocks, the Dwani auditorium, library, sports, cafeteria).
##
## What the story needs stays exactly where it was: the walkway runs along X from -26 to +26, the drive is z -4.5..4.5, the
## pavements reach the facades on z = +-8, and vehicles still arrive from x = +34. Everything else here is scenery.

const Kit := preload("res://scripts/world/kit.gd")
const Props := preload("res://scripts/world/props.gd")
const Street := preload("res://scripts/world/street.gd")
const Pal := preload("res://scripts/world/palette.gd")
const Models := preload("res://scripts/world/models.gd")
const Interiors := preload("res://scripts/world/cmr_interiors.gd")

const FRONT := 8.0            # the building fronts stand on z = +-8, as the story props expect
const GROUND_H := 4.4         # ground floor height
const FLOOR_H := 3.6
const NET_WHITE := Color("e6e6e0")
const NET_GREEN := Color("7f9a78")
const NORTH_GAP := Vector2(2.6, 6.8)     # a garden between Block A and Block B (x range)
const SOUTH_GAP := Vector2(-13.0, -9.0)  # the way through to the bus and bike parking (x range)

static func build_street(root: Node3D, level_id: String) -> Dictionary:
	var refs: Dictionary = {}
	Props.stall_points.clear()
	Props.flower_points.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(level_id)
	var mood: Dictionary = Street.CMR_MOOD if level_id == "cmr_l1" else Street.CMC_MOOD
	refs["mood"] = mood
	refs["kerb_z"] = 1000.0
	Street._ground(root, refs, rng)          # the drive, the kerbs, the pavements and their steps (all unchanged)
	_paving(root)
	_block(root, -1.0, -28.0, NORTH_GAP.x, 5, "CMR INSTITUTE OF TECHNOLOGY", true, [-24.5])
	_block(root, -1.0, NORTH_GAP.y, 28.0, 4, "", false, [12.5])
	_block(root, 1.0, -28.0, SOUTH_GAP.x, 4, "", false, [-24.5])
	_block(root, 1.0, SOUTH_GAP.y, 28.0, 4, "", false, [1.0, 24.0])
	_garden(root)
	_parking(root)
	_gate(root)
	_west_field(root, rng)
	_skyline(root, rng)
	_clouds(root)
	Street._lamps(root)
	Street._environment(root, refs, mood)
	Interiors.build_all(root, refs)
	_boundaries(root)
	return refs

# ---- ground ------------------------------------------------------------------------------------------------
## Pale paving slabs over the pavements (the same slab shader as the KR Market floor), with a red-and-white kerb edge.
static func _paving(root: Node3D) -> void:
	var sh := Shader.new()
	sh.code = Street.ROAD_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("dry_color", Color("bdb4a3"))
	m.set_shader_parameter("wet_color", Color("5d5850"))
	m.set_shader_parameter("slab_amt", 1.0)
	m.set_shader_parameter("detail", 0.0 if Settings.quality == 0 else 1.0)
	for side in [-1.0, 1.0]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(60.0, 0.01, 3.3)
		mi.mesh = bm
		mi.position = Vector3(0.0, Street.KERB_H + 0.006, side * 6.3)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	# the kerb faces painted red and white, as on a campus drive
	for side in [-1.0, 1.0]:
		for i in 60:
			Kit.box(root, Vector3(-29.0 + i * 1.0, 0.07, side * 4.62), Vector3(0.5, 0.1, 0.02), Pal.SIGNBOARD_RED if i % 2 == 0 else Pal.JASMINE)
	# two speed breakers across the drive
	for bx in [-5.0, 17.0]:
		for k in 8:
			Kit.box(root, Vector3(bx, 0.03, -4.0 + k * 1.15), Vector3(0.7, 0.05, 1.15), Pal.AUTO_YELLOW if k % 2 == 0 else Pal.DEEP_SHADOW)

# ---- the academic blocks ------------------------------------------------------------------------------
## A block whose front stands on z = side * 8. `hero` adds the big title and the dark glass stair tower of the story's one staircase.
static func _block(root: Node3D, side: float, x0: float, x1: float, floors: int, title: String, hero: bool, doors: Array) -> void:
	var w := x1 - x0
	var cx := (x0 + x1) * 0.5
	var depth := 14.0
	var h := GROUND_H + float(floors - 1) * FLOOR_H
	var zf := side * FRONT                       # the facade plane
	Kit.box(root, Vector3(cx, h * 0.5, side * (FRONT + depth * 0.5)), Vector3(w, h, depth), Pal.CAMPUS_WHITE)
	Kit.box(root, Vector3(cx, 0.55, zf - side * 0.07), Vector3(w, 1.1, 0.14), Pal.STAINED_CONCRETE.darkened(0.2))   # plinth
	for f in range(1, floors):   # a projecting slab edge at every floor
		Kit.box(root, Vector3(cx, GROUND_H + float(f - 1) * FLOOR_H - 0.1, zf - side * 0.09), Vector3(w, 0.22, 0.18), Pal.CAMPUS_WHITE_SHADE)
	var nb := maxi(3, int(round(w / 3.2)))
	var bw := w / float(nb)
	for k in nb:
		var bx := x0 + bw * (float(k) + 0.5)
		var accent := k % 4 == 2
		if accent:   # an ochre bay running the full height, with timber fins
			Kit.box(root, Vector3(bx, h * 0.5 + 0.5, zf - side * 0.05), Vector3(bw - 0.35, h - 1.0, 0.1), Pal.FADED_OCHRE)
			for fin in 5:
				Kit.box(root, Vector3(bx - 1.0 + float(fin) * 0.5, h * 0.5 + 0.5, zf - side * 0.22), Vector3(0.07, h - 1.4, 0.24), Pal.WEATHERED_WOOD)
		# ground floor: tall dark glazing between white mullions
		Kit.box(root, Vector3(bx, 2.75, zf - side * 0.1), Vector3(bw - 0.55, 2.7, 0.1), Pal.CAMPUS_GLASS_DARK, 0.0, 0.2)
		Kit.box(root, Vector3(bx, 2.75, zf - side * 0.12), Vector3(0.08, 2.8, 0.1), Pal.CAMPUS_WHITE)
		# upper floors: a ribbon window with a deep sunshade above it
		for f in range(1, floors):
			var wy := GROUND_H + float(f - 1) * FLOOR_H + FLOOR_H * 0.5 + 0.15
			if not accent:
				var bay_w := bw - 0.55
				var fr := Models.mesh("campus_kit", "bay_frame")
				var gl := Models.mesh("campus_kit", "bay_glass")
				var tr := Models.mesh("campus_kit", "bay_trim")
				if fr != null and gl != null and tr != null:
					# a modelled bay: bevelled frame with a mullion and transom, glass set back, a sill with a drip lip and a sunshade with a fascia
					var yaw := 0.0 if side < 0.0 else PI
					for part in [[fr, Pal.CAMPUS_WHITE, 0.6], [gl, Pal.CAMPUS_GLASS, 0.2], [tr, Pal.CAMPUS_WHITE_SHADE, 0.7]]:
						var bi := Kit.mesh(root, part[0], Vector3(bx, wy, zf), part[1], yaw, part[2])
						bi.scale = Vector3(bay_w / 2.7, 1.0, 1.0)
				else:
					Kit.box(root, Vector3(bx, wy, zf - side * 0.08), Vector3(bay_w, 1.95, 0.14), Pal.CAMPUS_WHITE_SHADE)
					Kit.box(root, Vector3(bx, wy, zf - side * 0.15), Vector3(bw - 0.95, 1.55, 0.06), Pal.CAMPUS_GLASS, 0.0, 0.2)
					Kit.box(root, Vector3(bx, wy, zf - side * 0.17), Vector3(0.05, 1.55, 0.05), Pal.CAMPUS_WHITE)
					Kit.box(root, Vector3(bx, wy - 1.0, zf - side * 0.2), Vector3(bw - 0.4, 0.06, 0.3), Pal.CAMPUS_WHITE_SHADE)
					Kit.box(root, Vector3(bx, wy + 1.12, zf - side * 0.33), Vector3(bw - 0.4, 0.07, 0.62), Pal.CAMPUS_WHITE)
			else:
				Kit.box(root, Vector3(bx, wy, zf - side * 0.3), Vector3(bw - 1.3, 1.55, 0.06), Pal.CAMPUS_GLASS, 0.0, 0.2)
	# the roofline: a parapet, rooftop tanks, a lift shaft, a row of solar panels
	Kit.box(root, Vector3(cx, h + 0.55, zf + side * 0.15), Vector3(w, 1.1, 0.3), Pal.CAMPUS_WHITE)
	Kit.box(root, Vector3(cx, h + 1.15, zf - side * 0.02), Vector3(w + 0.2, 0.14, 0.5), Pal.CAMPUS_WHITE_SHADE)
	var rz := side * (FRONT + 4.0)
	for t in 3:
		Kit.cyl(root, Vector3(x0 + w * (0.2 + 0.3 * float(t)), h + 1.4, rz), 0.8, 1.5, Color("2c3842"), -1.0, 20)
	Kit.box(root, Vector3(x1 - 3.0, h + 1.8, side * (FRONT + 8.0)), Vector3(3.2, 3.6, 3.2), Pal.CAMPUS_WHITE_SHADE)
	for p in 6:
		var pn := Kit.box(root, Vector3(x0 + 3.0 + float(p) * 2.2, h + 0.95, side * (FRONT + 10.5)), Vector3(1.9, 0.06, 1.1), Color("27364a"), 0.0, 0.2)
		pn.rotation.x = -0.45 * side
	# the block name, and (on the hero block) the college name in large letters on a band
	var face_rot := 0.0 if side < 0.0 else PI     # Label3D faces +Z; the north block faces +Z, the south block faces -Z
	var band_y := h - 0.9
	Kit.box(root, Vector3(cx, band_y, zf - side * 0.1), Vector3(minf(w - 2.0, 33.0), 1.7, 0.12), Pal.FADED_OCHRE if hero else Pal.CAMPUS_WHITE_SHADE)
	if hero:
		Kit.label3d(root, Vector3(cx, band_y, zf - side * 0.19), title, 66, Pal.DARK_WOOD, face_rot, 0.02)
	for dx in doors:
		_door(root, side, float(dx))
	if hero:
		# the dark glass stair tower that the story's one staircase leads into (x = -12)
		Kit.box(root, Vector3(-12.0, (h + 1.0) * 0.5, zf - side * 0.18), Vector3(4.6, h + 1.0, 0.36), Color("4d5b66"), 0.0, 0.25)
		for mxx in [-1.15, 0.0, 1.15]:   # slim mullions so the glass reads as panes, not a slab
			Kit.box(root, Vector3(-12.0 + mxx, (h + 1.0) * 0.5, zf - side * 0.4), Vector3(0.06, h + 0.8, 0.08), Pal.CAMPUS_WHITE_SHADE)
		for f in range(1, floors):
			Kit.box(root, Vector3(-12.0, GROUND_H + float(f - 1) * FLOOR_H + FLOOR_H * 0.5, zf - side * 0.4), Vector3(4.0, 0.05, 0.08), Pal.CAMPUS_WHITE)
		Kit.box(root, Vector3(-12.0, 3.4, zf - side * 0.4), Vector3(4.6, 0.12, 1.2), Pal.CAMPUS_WHITE)   # the entrance canopy

## A real entrance: an ochre frame, dark glass double doors with push bars, a white canopy on slim posts, and a mat.
static func _door(root: Node3D, side: float, x: float) -> void:
	var zf := side * FRONT
	# the surround stands proud of the wall; the glass doors are set back inside it, so the entrance has a real reveal
	for jx in [-1.0, 1.0]:
		Kit.box(root, Vector3(x + jx * 1.32, 1.75, zf - side * 0.18), Vector3(0.26, 3.5, 0.36), Pal.FADED_OCHRE)
	Kit.box(root, Vector3(x, 3.38, zf - side * 0.18), Vector3(2.9, 0.26, 0.36), Pal.FADED_OCHRE)   # the lintel
	Kit.box(root, Vector3(x, 1.4, zf - side * 0.06), Vector3(2.4, 2.8, 0.05), Pal.CAMPUS_GLASS_DARK.darkened(0.3))   # the dark opening
	for lf in [-1.0, 1.0]:
		Kit.box(root, Vector3(x + lf * 0.5, 1.4, zf - side * 0.1), Vector3(0.95, 2.7, 0.05), Pal.CAMPUS_GLASS_DARK, 0.0, 0.15)
		Kit.box(root, Vector3(x + lf * 0.12, 1.1, zf - side * 0.15), Vector3(0.04, 0.7, 0.04), Pal.TIN_SHEET, 0.0, 0.3)
	Kit.box(root, Vector3(x, 1.4, zf - side * 0.12), Vector3(0.06, 2.7, 0.06), Pal.CAMPUS_WHITE)
	Kit.box(root, Vector3(x, 0.07, zf - side * 0.12), Vector3(2.5, 0.05, 0.3), Pal.STAINED_CONCRETE)   # the threshold
	# the canopy: a slab with a thin fascia, on two slim posts
	Kit.box(root, Vector3(x, 3.6, zf - side * 1.0), Vector3(4.0, 0.14, 2.0), Pal.CAMPUS_WHITE)
	Kit.box(root, Vector3(x, 3.5, zf - side * 1.97), Vector3(4.04, 0.3, 0.07), Pal.FADED_OCHRE)
	for px in [-1.85, 1.85]:
		Kit.cyl(root, Vector3(x + px, 1.75, zf - side * 1.9), 0.06, 3.5, Pal.SHUTTER_GREY, -1.0, 8)
	Kit.box(root, Vector3(x, Street.KERB_H + 0.01, zf - side * 0.9), Vector3(2.4, 0.02, 1.4), Pal.DEEP_SHADOW)

static func _boundaries(root: Node3D) -> void:
	var hl := Street.HALF_LEN
	# the street: closed at the gate end, open to the sports ground at the west end
	Kit.collider(root, Vector3(hl + 0.5, 3, 0), Vector3(1, 8, 20))
	for sz in [-7.9, 7.9]:
		Kit.collider(root, Vector3(0.0, 3, sz), Vector3(hl * 2.0 + 4.0, 8, 0.4))
	# the wall line behind the blocks' west ends: only the street mouth (|z| < 8) leads out to the field
	for sz in [-1.0, 1.0]:
		Kit.collider(root, Vector3(-28.2, 3, sz * 29.0), Vector3(0.4, 8, 42.0))
	# the sports ground: a floor and an invisible edge all round
	Kit.collider(root, Vector3(-81.0, -0.5, 0.0), Vector3(104.0, 1.0, 100.0))
	Kit.collider(root, Vector3(-133.5, 3, 0), Vector3(1, 8, 100))
	for sz in [-50.5, 50.5]:
		Kit.collider(root, Vector3(-81.0, 3, sz), Vector3(104.0, 8, 1))
	# the auditorium and the covered court
	Kit.collider(root, Vector3(-60.0, 3, -34.0), Vector3(20.0, 6, 20.0))
	for sx in [-10.0, -3.5, 3.5, 10.0]:
		for sz in [-7.5, 7.5]:
			Kit.collider(root, Vector3(-60.0 + sx, 2.5, 34.0 + sz), Vector3(0.6, 5.0, 0.6))

# ---- the garden gap in the north facade, and the parking gap in the south ---------------------------------
static func _garden(root: Node3D) -> void:
	var cx := (NORTH_GAP.x + NORTH_GAP.y) * 0.5
	var w := NORTH_GAP.y - NORTH_GAP.x
	Kit.box(root, Vector3(cx, -0.05, -21.0), Vector3(w, 0.1, 26.0), Pal.LAWN)
	Kit.box(root, Vector3(cx, 0.01, -21.0), Vector3(1.2, 0.04, 26.0), Pal.CAMPUS_WHITE_SHADE)   # a paved path down the middle
	for hx in [NORTH_GAP.x + 0.25, NORTH_GAP.y - 0.25]:
		Kit.box(root, Vector3(hx, 0.15, -8.6), Vector3(0.5, 0.3, 2.0), Pal.LEAFY.darkened(0.2))
		for hz in [-9.4, -8.6, -7.8]:
			Kit.sphere(root, Vector3(hx, 0.34, hz), 0.38, Pal.LEAFY.darkened(0.12), 0.85, 12)
	Kit.box(root, Vector3(cx, 0.3, -8.35), Vector3(w, 0.1, 0.3), Pal.STAINED_CONCRETE)   # the low kerb at the edge
	for b in 2:   # benches under the palms, facing the path
		_bench(root, Vector3(cx + (-1.0 if b == 0 else 1.0) * 1.7, 0.0, -16.0), PI * 0.5 if b == 0 else -PI * 0.5)
	_palm(root, Vector3(cx - 1.6, 0.0, -13.0), 1.0, 0.3)
	_palm(root, Vector3(cx + 1.6, 0.0, -19.0), 1.15, 1.7)
	# a flagpole with the tricolour at the far end
	Kit.cyl(root, Vector3(cx, 5.5, -27.0), 0.06, 11.0, Pal.TIN_SHEET, -1.0, 8, 0.4)
	Kit.box(root, Vector3(cx + 0.95, 10.1, -27.0), Vector3(1.8, 0.4, 0.02), Color("d8873a"))
	Kit.box(root, Vector3(cx + 0.95, 9.7, -27.0), Vector3(1.8, 0.4, 0.02), Pal.JASMINE)
	Kit.box(root, Vector3(cx + 0.95, 9.3, -27.0), Vector3(1.8, 0.4, 0.02), Pal.AUTO_GREEN)

static func _parking(root: Node3D) -> void:
	# a car park behind Block C and D, seen through the gap: a yellow college bus, cars and rows of bikes
	Kit.box(root, Vector3(-8.5, -0.04, 20.0), Vector3(39.0, 0.1, 24.0), Pal.DRY_ASPHALT)   # ends at the wall line (x = -28): it used to spill 7 m onto the sports field
	for k in 7:
		Kit.box(root, Vector3(-26.0 + float(k) * 4.0, 0.02, 16.0), Vector3(0.1, 0.02, 7.0), Pal.JASMINE)   # bay lines
	Props.bus(root, Vector3(-12.0, 0.0, 17.5), PI / 2.0 + 0.1, Pal.AUTO_YELLOW, "CMRIT BUS")
	Props.bus(root, Vector3(-4.5, 0.0, 22.5), PI / 2.0, Pal.AUTO_YELLOW, "CMRIT BUS")
	var cars: Array[Color] = [Pal.JASMINE, Pal.SHUTTER_GREY, Pal.TARP_BLUE, Pal.JASMINE]
	for i in 4:
		Props.van(root, Vector3(-24.0 + float(i) * 3.4, 0.0, 14.5), 0.0, cars[i], "")
	for r in 3:   # bike rows
		for i in 14:
			Props.scooter(root, Vector3(-26.5 + float(i) * 0.95, 0.0, 26.0 + float(r) * 1.6), PI * 0.5 * (1.0 if r % 2 == 0 else -1.0), [Pal.TOMATO, Pal.TARP_BLUE, Pal.JASMINE, Pal.SHUTTER_GREY, Pal.AUTO_GREEN][(i + r) % 5])
	for px in [-30.0, -22.0, 0.0, 4.0]:
		_palm(root, Vector3(px, 0.0, 12.0), 1.0, px)

# ---- the main gate and the public road beyond it ----------------------------------------------------------
static func _gate(root: Node3D) -> void:
	var gx := 27.6
	for sz in [-1.0, 1.0]:
		Kit.box(root, Vector3(gx, 2.4, sz * 5.6), Vector3(1.3, 4.8, 1.3), Pal.CAMPUS_WHITE)
		Kit.box(root, Vector3(gx, 4.95, sz * 5.6), Vector3(1.6, 0.3, 1.6), Pal.FADED_OCHRE)
		Kit.box(root, Vector3(gx, 0.5, sz * 5.6), Vector3(1.5, 1.0, 1.5), Pal.STAINED_CONCRETE)
	Kit.box(root, Vector3(gx, 6.2, 0.0), Vector3(0.7, 1.4, 12.6), Pal.CAMPUS_WHITE)
	Kit.box(root, Vector3(gx, 6.2, 0.0), Vector3(0.75, 0.3, 12.8), Pal.FADED_OCHRE)
	for face in [-1.0, 1.0]:
		Kit.label3d(root, Vector3(gx + face * 0.4, 6.55, 0.0), "CMR INSTITUTE OF TECHNOLOGY", 52, Pal.DARK_WOOD, -PI / 2.0 if face < 0.0 else PI / 2.0, 0.016)
		Kit.label3d(root, Vector3(gx + face * 0.4, 5.8, 0.0), "WELCOME", 26, Pal.SHUTTER_GREY, -PI / 2.0 if face < 0.0 else PI / 2.0, 0.014)
	# the boom barrier, raised, and the guard's cabin
	Kit.box(root, Vector3(gx + 0.5, 0.55, 5.0), Vector3(0.3, 1.1, 0.3), Pal.SHUTTER_GREY)
	Kit.cyl(root, Vector3(gx + 0.5, 1.2, 5.0), 0.17, 0.2, Pal.SHUTTER_GREY, -1.0, 10)   # the motor housing the arm turns on
	var pivot := Node3D.new()
	pivot.position = Vector3(gx + 0.5, 1.2, 5.0)
	pivot.rotation.x = 1.1     # raised: it swings up and toward the road
	root.add_child(pivot)
	Kit.box(pivot, Vector3(0, 0, -2.1), Vector3(0.12, 0.12, 4.2), Pal.SIGNBOARD_RED)
	for k in 4:   # white bands along the arm
		Kit.box(pivot, Vector3(0, 0, -0.8 - float(k) * 0.9), Vector3(0.125, 0.125, 0.4), Pal.JASMINE)
	Kit.box(pivot, Vector3(0, 0, 0.35), Vector3(0.12, 0.12, 0.7), Pal.SHUTTER_GREY)   # the short counterweight end
	Kit.box(root, Vector3(gx + 2.0, 1.4, -7.0), Vector3(2.6, 2.8, 2.6), Pal.CAMPUS_WHITE)
	Kit.box(root, Vector3(gx + 2.0, 1.7, -5.69), Vector3(1.8, 1.0, 0.05), Pal.CAMPUS_GLASS_DARK)
	Kit.box(root, Vector3(gx + 2.0, 1.7, -5.66), Vector3(2.0, 1.2, 0.03), Pal.CAMPUS_WHITE_SHADE)   # a frame round the window
	Kit.box(root, Vector3(gx + 2.0, 1.16, -5.6), Vector3(2.1, 0.07, 0.2), Pal.CAMPUS_WHITE_SHADE)    # and a sill
	Kit.box(root, Vector3(gx + 2.0, 0.12, -7.0), Vector3(2.8, 0.24, 2.8), Pal.STAINED_CONCRETE)       # the plinth the cabin stands on
	Kit.box(root, Vector3(gx + 2.0, 2.95, -7.0), Vector3(3.0, 0.15, 3.0), Pal.SHUTTER_GREY)
	# the public road the vehicles come in from (x = 34), with kerbs, a far pavement and the city beyond
	Kit.box(root, Vector3(36.0, -0.1, 0.0), Vector3(11.0, 0.2, 140.0), Pal.DRY_ASPHALT)
	for i in 14:
		Kit.box(root, Vector3(36.0, 0.006, -63.0 + float(i) * 9.0), Vector3(0.14, 0.012, 4.0), Pal.JASMINE)
	Kit.box(root, Vector3(30.2, 0.06, 0.0), Vector3(0.3, 0.12, 140.0), Pal.DUSTY_PAVEMENT)
	Kit.box(root, Vector3(41.8, 0.06, 0.0), Vector3(0.3, 0.12, 140.0), Pal.DUSTY_PAVEMENT)
	Kit.box(root, Vector3(45.0, -0.04, 0.0), Vector3(6.0, 0.1, 140.0), Pal.DUSTY_PAVEMENT)
	Kit.box(root, Vector3(29.0, -0.04, 0.0), Vector3(2.4, 0.1, 140.0), Pal.DUSTY_PAVEMENT)
	for z in [-40.0, -24.0, 24.0, 40.0]:
		_palm(root, Vector3(29.0, 0.0, z), 1.0, z)
	# a college bus stop on the public pavement
	Props.bus_stop(root, Vector3(44.5, 0.1, 10.0), PI / 2.0)

# ---- the sports ground west of the walkway, with the auditorium and the arched pavilion ----------------
static func _west_field(root: Node3D, rng: RandomNumberGenerator) -> void:
	Kit.box(root, Vector3(-80.0, -0.12, 0.0), Vector3(106.0, 0.2, 100.0), Pal.MURRAM)
	# gate pillars with the double gate swung open against a short iron fence, so the walkway runs straight onto the field
	for sz in [-1.0, 1.0]:
		for i in 7:
			Kit.box(root, Vector3(-27.0, 1.0, sz * (5.8 + float(i) * 0.4)), Vector3(0.05, 2.0, 0.05), Pal.SHUTTER_GREY)
		Kit.box(root, Vector3(-27.0, 1.9, sz * 7.0), Vector3(0.06, 0.06, 2.6), Pal.DEEP_SHADOW)
		Kit.box(root, Vector3(-27.0, 0.25, sz * 7.0), Vector3(0.06, 0.06, 2.6), Pal.DEEP_SHADOW)
		Kit.box(root, Vector3(-27.0, 1.3, sz * 5.4), Vector3(0.5, 2.6, 0.5), Pal.CAMPUS_WHITE)
		Kit.box(root, Vector3(-27.0, 2.65, sz * 5.4), Vector3(0.7, 0.14, 0.7), Pal.FADED_OCHRE)
		Kit.box(root, Vector3(-28.2, 1.0, sz * 4.2), Vector3(2.4, 2.0, 0.05), Pal.SHUTTER_GREY, 0.0, 0.8)
	# the football pitch markings
	var cx := -66.0
	for k in [-1.0, 1.0]:
		Kit.box(root, Vector3(cx, 0.0, k * 20.0), Vector3(62.0, 0.02, 0.18), Pal.JASMINE)
		Kit.box(root, Vector3(cx + k * 31.0, 0.0, 0.0), Vector3(0.18, 0.02, 40.0), Pal.JASMINE)
	Kit.box(root, Vector3(cx, 0.0, 0.0), Vector3(0.18, 0.02, 40.0), Pal.JASMINE)
	for k in [-1.0, 1.0]:   # goalposts
		for gz in [-3.6, 3.6]:
			Kit.cyl(root, Vector3(cx + k * 31.0, 1.2, gz), 0.07, 2.4, Pal.CAMPUS_WHITE, -1.0, 6)
		Kit.box(root, Vector3(cx + k * 31.0, 2.4, 0.0), Vector3(0.1, 0.1, 7.3), Pal.CAMPUS_WHITE)
	_sports_extras(root)
	# the Dwani auditorium: a round tan drum with window bands and a portico, on the north side of the field
	var ar := Vector3(-60.0, 0.0, -34.0)
	Kit.cyl(root, ar + Vector3(0, 5.5, 0), 11.0, 11.0, Pal.SANDSTONE, -1.0, 48, 0.9)
	Kit.cyl(root, ar + Vector3(0, 11.25, 0), 11.4, 0.5, Pal.CAMPUS_WHITE, -1.0, 48, 0.9)
	Kit.cyl(root, ar + Vector3(0, 2.2, 0), 11.12, 0.5, Pal.FADED_OCHRE, -1.0, 48, 0.9)
	for i in 28:
		var a := TAU * float(i) / 28.0
		for ly in [4.2, 7.6]:
			# the thin side of the box points along the radius, so the glass lies flat on the drum
			Kit.box(root, ar + Vector3(cos(a) * 11.0, ly, sin(a) * 11.0), Vector3(0.12, 1.75, 1.45), Pal.CAMPUS_WHITE, -a, 0.8)   # frame
			Kit.box(root, ar + Vector3(cos(a) * 11.06, ly, sin(a) * 11.06), Vector3(0.1, 1.5, 1.2), Pal.CAMPUS_GLASS_DARK, -a, 0.2)
	Kit.box(root, ar + Vector3(0, 3.2, 12.2), Vector3(9.0, 0.35, 4.0), Pal.CAMPUS_WHITE)   # the entrance canopy facing the field
	for px in [-3.8, -1.3, 1.3, 3.8]:
		Kit.cyl(root, ar + Vector3(px, 1.5, 13.6), 0.3, 3.0, Pal.CAMPUS_WHITE, -1.0, 16)
	# the covered court under a white arched roof, on the south side of the field
	var pv := Vector3(-60.0, 0.0, 34.0)
	Kit.box(root, pv + Vector3(0, 0.02, 0), Vector3(26.0, 0.06, 14.0), Color("5f7f8a"))
	for k in [-1.0, 1.0]:
		Kit.box(root, pv + Vector3(k * 11.0, 0.05, 0), Vector3(0.15, 0.02, 14.0), Pal.JASMINE)
		Kit.cyl(root, pv + Vector3(k * 12.4, 1.55, 0), 0.07, 3.1, Pal.SHUTTER_GREY, -1.0, 6)     # basketball posts
		Kit.box(root, pv + Vector3(k * 12.0, 3.1, 0), Vector3(0.06, 0.9, 1.4), Pal.CAMPUS_WHITE)
	for k in [-1.0, 1.0]:   # painted keys, rims and nets
		Kit.box(root, pv + Vector3(k * 8.9, 0.04, 0), Vector3(4.6, 0.01, 5.0), Color("b5573a"))
		Kit.torus(root, pv + Vector3(k * 11.4, 2.95, 0), 0.2, 0.25, Pal.SIGNBOARD_RED)
		Kit.cyl(root, pv + Vector3(k * 11.4, 2.7, 0), 0.21, 0.5, Pal.CAMPUS_WHITE, 0.13, 14)
	Kit.box(root, pv + Vector3(0, 0.04, 0), Vector3(0.12, 0.01, 14.0), Pal.JASMINE)
	for sx in [-10.0, -3.5, 3.5, 10.0]:
		for sz in [-7.5, 7.5]:
			Kit.box(root, pv + Vector3(sx, 2.5, sz), Vector3(0.5, 5.0, 0.5), Pal.CAMPUS_WHITE)
	var vroof := Models.mesh("campus", "vault_roof")
	var vribs := Models.mesh("campus", "vault_ribs")
	if vroof != null and vribs != null:
		var r1 := Kit.mesh(root, vroof, pv + Vector3(0, 5.0, 0), Pal.CAMPUS_WHITE, 0.0, 0.5)
		r1.scale = Vector3(1.0, 1.0, 1.0)
		Kit.mesh(root, vribs, pv + Vector3(0, 5.0, 0), Pal.SHUTTER_GREY, 0.0, 0.5)
	else:
		Kit.box(root, pv + Vector3(0, 6.0, 0), Vector3(26.0, 0.3, 16.0), Pal.CAMPUS_WHITE)
	# palm trees all round the field (fewer on Low)
	var n_palms: int = [8, 18, 28][Settings.quality]
	for i in n_palms:
		var t := float(i) / float(n_palms)
		var px: float
		var pz: float
		if i % 3 == 0:
			px = lerpf(-30.0, -130.0, t)
			pz = 24.0
		elif i % 3 == 1:
			px = lerpf(-30.0, -130.0, t)
			pz = -24.0
		else:
			px = -130.0
			pz = lerpf(-20.0, 20.0, t)
		var ps := rng.randf_range(0.9, 1.2)
		var pyaw := rng.randf() * TAU
		if not _palm_ok(px, pz):
			continue   # keep clear of the auditorium, the court, the nets, the scoreboard and the goals
		_palm(root, Vector3(px, 0.0, pz), ps, pyaw)
	for i in 6:   # spreading shade trees along the walkway edge of the field
		var tp := Vector3(-34.0 - float(i) * 7.0, 0.0, 12.5 if i % 2 == 0 else -9.5)
		_shade_tree(root, tp, 1.0 + 0.1 * float(i % 3), float(i) * 1.3)

## A broadleaf shade tree from tools/blender/build_campus_kit.py: a flared, branching trunk under a full two-tone canopy.
static func _shade_tree(root: Node3D, pos: Vector3, scale: float, yaw: float) -> void:
	var tk := Models.mesh("campus_kit", "tree_trunk")
	var dk := Models.mesh("campus_kit", "tree_dark")
	var lt := Models.mesh("campus_kit", "tree_light")
	if tk != null and dk != null and lt != null:
		for part in [[tk, Pal.WEATHERED_WOOD.darkened(0.1), 0.95], [dk, Pal.LEAFY.darkened(0.1), 0.85], [lt, Pal.LEAFY.lightened(0.1), 0.85]]:
			var mi := Kit.mesh(root, part[0], pos, part[1], yaw, part[2])
			mi.scale = Vector3.ONE * scale
	else:
		Kit.cyl(root, pos + Vector3(0, 1.5, 0), 0.25, 3.0, Pal.WEATHERED_WOOD, 0.2, 7)
		Kit.sphere(root, pos + Vector3(0, 4.2, 0), 2.6, Pal.LEAFY, 0.8, 16)
		Kit.sphere(root, pos + Vector3(1.4, 3.6, 0.8), 1.8, Pal.LEAFY.lightened(0.08), 0.8, 14)
		Kit.sphere(root, pos + Vector3(-1.5, 3.7, -0.6), 1.6, Pal.LEAFY.darkened(0.06), 0.8, 14)
	Kit.collider(root, pos + Vector3(0, 1.0, 0), Vector3(0.6, 2.0, 0.6) * scale)   # the trunk is solid

## A slatted park bench from the kit, facing +Z rotated by `yaw`. Solid.
static func _bench(root: Node3D, pos: Vector3, yaw: float) -> void:
	var bw := Models.mesh("campus_kit", "bench_wood")
	var bi := Models.mesh("campus_kit", "bench_iron")
	if bw != null and bi != null:
		Kit.mesh(root, bw, pos, Pal.WEATHERED_WOOD, yaw, 0.85)
		Kit.mesh(root, bi, pos, Pal.SHUTTER_GREY, yaw, 0.5)
	else:
		Kit.box(root, pos + Vector3(0, 0.45, 0), Vector3(1.8, 0.08, 0.5), Pal.WEATHERED_WOOD, yaw)
		Kit.box(root, pos + Vector3(0, 0.22, 0), Vector3(1.7, 0.44, 0.4), Pal.STAINED_CONCRETE, yaw)
	var cb := Kit.collider(root, pos + Vector3(0, 0.45, 0).rotated(Vector3.UP, yaw), Vector3(1.8, 0.9, 0.55))
	cb.rotation.y = yaw

## True when a palm at (x, z) would stand clear of everything built on the field.
static func _palm_ok(x: float, z: float) -> bool:
	var rects: Array[Rect2] = [
		Rect2(-96.0, -25.0, 12.0, 6.0),     # scoreboard and its posts
		Rect2(-111.0, 21.0, 22.0, 13.0),    # volleyball court and its run-off
		Rect2(-131.0, -14.0, 26.0, 28.0),   # the three cricket lanes
		Rect2(-102.0, -8.0, 9.0, 16.0),     # west goal and its net
		Rect2(-40.0, -8.0, 9.0, 16.0),      # east goal and its net
		Rect2(-78.0, 23.0, 36.0, 22.0),     # covered court and its roof
		Rect2(-55.0, -19.0, 18.0, 9.0),     # stepped seating
		Rect2(-41.0, 10.0, 14.0, 6.0),      # the benches
	]
	for r in rects:
		if r.has_point(Vector2(x, z)):
			return false
	return Vector2(x + 60.0, z + 34.0).length() > 16.0   # the auditorium drum and portico

static var _crown_mesh: ArrayMesh = null

## A palm crown made in code: 12 arching fronds, each a folded ribbon that narrows to a tip, drooping at the end. Two-sided, one
## surface, so the Batcher merges every palm on the field into the same few meshes.
static func _crown() -> ArrayMesh:
	if _crown_mesh != null:
		return _crown_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fronds := 12
	var segs := 7
	for f in fronds:
		var yaw := TAU * float(f) / float(fronds) + 0.31 * float(f % 3)
		var len_f := 2.7 + 0.5 * float((f * 7) % 5) / 4.0
		var lift := 0.5 + 0.35 * float((f * 3) % 4) / 3.0
		var dir := Vector3(cos(yaw), 0.0, sin(yaw))
		var side := Vector3(-dir.z, 0.0, dir.x)
		var prev_l := Vector3.ZERO
		var prev_r := Vector3.ZERO
		for i in segs + 1:
			var t := float(i) / float(segs)
			var centre := dir * (len_f * t) + Vector3(0.0, lift * 2.0 * t - 1.7 * t * t * (len_f / 2.7), 0.0)
			var wd := 0.62 * sin(minf(1.0, t * 1.15 + 0.12) * PI * 0.9) * (1.0 - 0.55 * t) + 0.02
			var l := centre + side * wd + Vector3(0.0, 0.14 * wd, 0.0)
			var r := centre - side * wd + Vector3(0.0, 0.14 * wd, 0.0)
			if i > 0:
				st.add_vertex(prev_l); st.add_vertex(prev_r); st.add_vertex(l)
				st.add_vertex(prev_r); st.add_vertex(r); st.add_vertex(l)
				st.add_vertex(prev_l); st.add_vertex(l); st.add_vertex(prev_r)
				st.add_vertex(prev_r); st.add_vertex(l); st.add_vertex(r)
			prev_l = l
			prev_r = r
	st.generate_normals()
	_crown_mesh = st.commit()
	return _crown_mesh

## A royal palm from tools/blender/build_campus_kit.py: a ringed trunk and a pinnate crown (the old code crown is the fallback).
static func _palm(root: Node3D, pos: Vector3, scale: float, yaw: float) -> void:
	var trunk := Models.mesh("campus_kit", "palm_trunk")
	var crown := Models.mesh("campus_kit", "palm_crown")
	if trunk != null and crown != null:
		var t := Kit.mesh(root, trunk, pos, Pal.WEATHERED_WOOD.lightened(0.18), yaw, 0.9)
		t.scale = Vector3.ONE * scale
		var c := Kit.mesh(root, crown, pos + Vector3(0.0, (trunk.get_aabb().end.y - 0.05) * scale, 0.0), Pal.LEAFY, yaw, 0.8)
		c.scale = Vector3.ONE * scale
		return
	var old_trunk := Models.mesh("campus", "palm_trunk")
	if old_trunk != null:
		var t2 := Kit.mesh(root, old_trunk, pos, Pal.WEATHERED_WOOD.lightened(0.18), yaw, 0.9)
		t2.scale = Vector3.ONE * scale
		var c2 := Kit.mesh(root, _crown(), pos + Vector3(0.0, (old_trunk.get_aabb().end.y - 0.35) * scale, 0.0), Pal.LEAFY, yaw, 0.8)
		c2.scale = Vector3.ONE * scale
	else:
		Kit.cyl(root, pos + Vector3(0, 3.5 * scale, 0), 0.25 * scale, 7.0 * scale, Pal.WEATHERED_WOOD, 0.18 * scale, 7)
		var c3 := Kit.mesh(root, _crown(), pos + Vector3(0.0, 7.0 * scale, 0.0), Pal.LEAFY, yaw, 0.8)
		c3.scale = Vector3.ONE * scale

# ---- the world around -----------------------------------------------------------------------------------
static func _skyline(root: Node3D, rng: RandomNumberGenerator) -> void:
	# the IT park beyond the campus: glass-banded office towers with crowns and plant rooms, not blank slabs
	var cols: Array[Color] = [Color("a9b3b8"), Color("c2bcae"), Color("9fb0b9"), Color("cbc6ba"), Color("b4a898")]
	for i in 26:
		var a := TAU * float(i) / 26.0
		var dist := rng.randf_range(95.0, 150.0)
		var cxp := -15.0 + cos(a) * dist
		var czp := sin(a) * dist
		if cxp < -25.0 and absf(czp) < 60.0:
			continue   # the field side stays open
		var th := rng.randf_range(28.0, 70.0)
		_tower(root, Vector3(cxp, 0.0, czp), rng.randf_range(14.0, 26.0), rng.randf_range(14.0, 26.0), th, cols[i % cols.size()], Color("46606f"), i % 3 == 0)
	# the near city across the public road: low office blocks and shop fronts with window bands
	var near: Array[Color] = [Pal.OLD_PLASTER, Pal.LIMEWASH, Pal.SANDSTONE]
	for i in 8:
		var bz := -56.0 + float(i) * 15.0
		_tower(root, Vector3(54.0, 0.0, bz), 10.0, 13.0, 12.0 + float(i % 3) * 6.0, near[i % 3], Color("5c6770"), false)
		Kit.box(root, Vector3(48.9, 1.6, bz), Vector3(0.3, 3.0, 12.0), Pal.SHUTTER_GREY)   # a shopfront shutter row at street level
		Kit.box(root, Vector3(48.8, 3.4, bz), Vector3(0.9, 0.12, 12.0), [Pal.TOMATO, Pal.TARP_BLUE, Pal.AUTO_GREEN][i % 3])   # awning

## A tower: a body, dark glass bands that wrap all four faces, a crown, a plant room and (sometimes) a mast.
static func _tower(root: Node3D, base: Vector3, w: float, d: float, h: float, body: Color, glass: Color, mast: bool) -> void:
	Kit.box(root, base + Vector3(0, h * 0.5, 0), Vector3(w, h, d), body, 0.0, 0.5)
	var floors := int((h - 3.0) / 3.6)
	for k in floors:
		Kit.box(root, base + Vector3(0, 3.0 + float(k) * 3.6 + 1.0, 0), Vector3(w + 0.14, 1.5, d + 0.14), glass, 0.0, 0.25)
	Kit.box(root, base + Vector3(0, h + 0.4, 0), Vector3(w + 0.5, 0.8, d + 0.5), body.lightened(0.12), 0.0, 0.6)
	Kit.box(root, base + Vector3(w * 0.12, h + 2.2, d * 0.1), Vector3(w * 0.4, 2.8, d * 0.4), body.darkened(0.1), 0.0, 0.6)
	if w > 18.0:   # the wider towers step in once more
		Kit.box(root, base + Vector3(-w * 0.1, h + 1.0, -d * 0.1), Vector3(w * 0.62, 1.2, d * 0.6), body.lightened(0.05), 0.0, 0.6)
	if mast:
		Kit.cyl(root, base + Vector3(-w * 0.25, h + 5.0, 0), 0.15, 8.0, Pal.SHUTTER_GREY, -1.0, 6)

static func _clouds(root: Node3D) -> void:
	# soft cumulus: each puff is a flattened sphere; the lower ones are a touch bluer-grey so the cloud has a base and a lit top
	var top := Kit.mat(Color("f6f5f2"), 1.0, 0.0, true)
	var base := Kit.mat(Color("dfe5ec"), 1.0, 0.0, true)
	var spots: Array[Vector3] = [Vector3(-30, 80, -60), Vector3(20, 95, 40), Vector3(60, 85, -50), Vector3(-90, 90, 30), Vector3(0, 110, 90), Vector3(90, 100, 40), Vector3(-60, 100, -110)]
	for sp in spots:
		for k in 7:
			var puff := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 8.0 + float((k * 5) % 4) * 2.5
			sm.height = sm.radius * 1.3
			sm.radial_segments = 14
			sm.rings = 7
			puff.mesh = sm
			var low := k % 2 == 0
			puff.material_override = base if low else top
			puff.position = sp + Vector3(float(k) * 7.5 - 22.0, (0.0 if low else 3.2) + float(k % 3), float(k % 3) * 4.0)
			puff.scale = Vector3(1.0, 0.8 if low else 1.0, 1.0)
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(puff)

## What makes the field a place to be: a volleyball court, stepped seating facing the pitch, benches and a water cooler.
static func _sports_extras(root: Node3D) -> void:
	var vb := Vector3(-100.0, 0.0, 28.0)
	Kit.box(root, vb + Vector3(0, 0.02, 0), Vector3(18.0, 0.02, 9.0), Color("c98a5a"))
	for k in [-1.0, 1.0]:
		Kit.cyl(root, vb + Vector3(0, 1.22, k * 4.5), 0.06, 2.44, Pal.SHUTTER_GREY, -1.0, 8)
	Kit.net(root, vb + Vector3(0, 1.93, 0), 9.0, 1.0, Pal.DEEP_SHADOW.lightened(0.3), PI * 0.5, 0.0, 0.1)
	Kit.box(root, vb + Vector3(0, 2.4, 0), Vector3(0.04, 0.07, 9.0), Pal.CAMPUS_WHITE, 0.0, 0.9)   # the white tape along the top
	for tier in 3:
		Kit.box(root, Vector3(-46.0, 0.2 + float(tier) * 0.3, -14.0 - float(tier) * 0.6), Vector3(14.0, 0.4, 0.6), Pal.STAINED_CONCRETE.lightened(0.1))
	Kit.collider(root, Vector3(-46.0, 0.5, -14.6), Vector3(14.0, 1.0, 1.8))
	for i in 4:
		_bench(root, Vector3(-38.0 + float(i) * 3.0, 0.0, 13.9), PI)   # facing the pitch
	# goal nets behind and beside each goal: real see-through netting, so the pitch and the street stay in view
	for k in [-1.0, 1.0]:
		var gx: float = -66.0 + k * 31.0
		Kit.net(root, Vector3(gx + k * 1.3, 1.2, 0), 7.3, 2.4, NET_WHITE, PI * 0.5)
		for gz in [-3.6, 3.6]:
			Kit.net(root, Vector3(gx + k * 0.65, 1.2, gz), 1.3, 2.4, NET_WHITE)
		Kit.net(root, Vector3(gx + k * 0.65, 2.4, 0), 1.3, 7.3, NET_WHITE, 0.0, PI * 0.5)
		for gz in [-3.6, 3.6]:   # back stanchions, so the net hangs from something
			Kit.cyl(root, Vector3(gx + k * 1.3, 1.2, gz), 0.04, 2.4, Pal.CAMPUS_WHITE, -1.0, 6)
	# cricket nets: three practice lanes with a pitch strip, at the far west end. The netting is see-through.
	for lane in 3:
		var nz := -9.0 + float(lane) * 6.0
		Kit.box(root, Vector3(-118.0, 0.015, nz), Vector3(20.0, 0.02, 2.6), Color("c8b07a"))
		for fx in [-127.0, -109.0]:
			for fz in [-1.5, 1.5]:
				Kit.cyl(root, Vector3(fx, 1.7, nz + fz), 0.06, 3.4, Pal.SHUTTER_GREY, -1.0, 6)
			Kit.box(root, Vector3(fx, 3.4, nz), Vector3(0.08, 0.08, 3.1), Pal.SHUTTER_GREY)
		for sz in [-1.5, 1.5]:
			Kit.box(root, Vector3(-118.0, 3.4, nz + sz), Vector3(18.0, 0.08, 0.08), Pal.SHUTTER_GREY)
			Kit.net(root, Vector3(-118.0, 1.7, nz + sz), 18.0, 3.4, NET_GREEN, 0.0, 0.0, 0.16)
		Kit.net(root, Vector3(-127.0, 1.7, nz), 3.0, 3.4, NET_GREEN, PI * 0.5, 0.0, 0.16)   # the stop net behind the batter
	# a scoreboard on the touchline
	for px in [-3.0, 3.0]:
		Kit.cyl(root, Vector3(-90.0 + px, 1.5, -22.0), 0.08, 3.0, Pal.SHUTTER_GREY, -1.0, 6)
	Kit.box(root, Vector3(-90.0, 3.6, -22.0), Vector3(8.0, 2.4, 0.2), Color("1b2a3a"))
	Kit.label3d(root, Vector3(-90.0, 3.9, -21.85), "HOME  0     1  GUEST", 30, Pal.JASMINE, 0.0, 0.03)
	Kit.cyl(root, Vector3(-36.0, 0.5, -13.0), 0.25, 1.0, Pal.CAMPUS_WHITE, -1.0, 8)
	Kit.cyl(root, Vector3(-36.0, 1.2, -13.0), 0.22, 0.5, Pal.TARP_BLUE, -1.0, 8, 0.3)
