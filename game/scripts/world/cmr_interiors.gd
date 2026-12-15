extends RefCounted
## The rooms inside the CMRIT blocks: classrooms, labs, a seminar hall, the library and the cafeteria.
##
## Each room is a separate box far to the east of the campus (x = 300 and up, so its geometry is never in the street's view and
## never shares a merged chunk with it). The player walks up to a door on the street, presses E, the screen fades, and the
## player is placed inside; the door by the room's south wall brings them back. Rooms are open at the top so the sun lights them.
##
## The story's three "inspect" stations that used to stand on the road (timetable board, library terminal, lab bench) now
## live in the rooms they belong to; see story_props().

const Kit := preload("res://scripts/world/kit.gd")
const Pal := preload("res://scripts/world/palette.gd")
const Person := preload("res://scripts/world/person.gd")
const Street := preload("res://scripts/world/street.gd")
const Models := preload("res://scripts/world/models.gd")
const WorldFx := preload("res://scripts/world/world_fx.gd")
const SeatedStudent := preload("res://scripts/world/seated_student.gd")
const Batcher := preload("res://scripts/world/batcher.gd")

const H := 3.8
## The rooms live on their own render layer. The sun does not light that layer (otherwise it shines through the roof in bands
## that have nothing to do with the windows), so the room is lit by its own lights and the daylight at the windows is painted on.
const LAYER := 1 << 19
const FLOOR_COL := Color("b9aa90")

## id -> {x (street door), side (-1 north, +1 south), size (x, z), name (for the prompt)}
const ROOMS := {
	"classrooms": {"x": -24.5, "side": -1.0, "size": Vector2(30, 16), "name": "the classrooms", "idx": 0},
	"labs": {"x": 12.5, "side": -1.0, "size": Vector2(28, 16), "name": "the computer and maker labs", "idx": 1},
	"seminar": {"x": -24.5, "side": 1.0, "size": Vector2(22, 16), "name": "the seminar hall", "idx": 2},
	"library": {"x": 1.0, "side": 1.0, "size": Vector2(26, 16), "name": "the library", "idx": 3},
	"cafeteria": {"x": 24.0, "side": 1.0, "size": Vector2(26, 16), "name": "the cafeteria", "idx": 4},
}

static func origin(id: String) -> Vector3:
	return Vector3(300.0 + float(int(ROOMS[id]["idx"])) * 40.0, 0.0, 0.0)

# ---- building ----------------------------------------------------------------------------------------------
## Builds every room and registers the doors (both ways) in refs["doors"].
static func build_all(root: Node3D, refs: Dictionary) -> void:
	var doors: Array = []
	var sun: DirectionalLight3D = refs.get("sun")
	if sun != null:
		sun.light_cull_mask = 0xFFFFF & ~LAYER
	for id in ROOMS.keys():
		var spec: Dictionary = ROOMS[id]
		var o := origin(id)
		var sz: Vector2 = spec["size"]
		var first := root.get_child_count()
		_shell(root, o, sz, str(id))
		_roof(root, o, sz)
		_details(root, o, sz, str(id))
		match id:
			"classrooms": _classrooms(root, o)
			"labs": _labs(root, o)
			"seminar": _seminar(root, o)
			"library": _library(root, o)
			"cafeteria": _cafeteria(root, o)
		for ci in range(first, root.get_child_count()):
			_set_layer(root.get_child(ci), LAYER)
		var side: float = spec["side"]
		var sx: float = spec["x"]
		var inside_exit := Vector3(o.x, 0.0, o.z + sz.y * 0.5 - 0.9)
		var inside_spawn := Vector3(o.x, 0.0, o.z + sz.y * 0.5 - 3.1)
		doors.append({"id": "enter_" + id, "pos": Vector3(sx, 0.12, side * 6.7), "label": "Go into %s" % spec["name"],
			"dest": inside_spawn, "face": Vector3(0, 0, -1), "room": id})
		doors.append({"id": "exit_" + id, "pos": inside_exit, "label": "Go outside",
			"dest": Vector3(sx, 0.12, side * 4.9), "face": Vector3(0, 0, -side), "room": ""})
	refs["doors"] = doors

static func _set_layer(n: Node, layer: int) -> void:
	if n is VisualInstance3D:
		(n as VisualInstance3D).layers = layer
	for c in n.get_children():
		_set_layer(c, layer)

## Puts the people standing in the rooms on the room layer too (the street people stay lit by the sun).
static func _room_person(p: Node) -> void:
	_set_layer(p, LAYER)

const KIT := "classroom_kit"

## A mesh from the classroom kit (tools/blender/build_classroom_kit.py), or null if the .glb is missing (callers fall back to boxes).
static func _k(name: String) -> Mesh:
	return Models.mesh(KIT, name)

## A soft, slightly greyer version of an accent colour, for the large furniture (the palette says accents go on small things).
static func _soft(c: Color) -> Color:
	var o := Pal.soften(c)
	o.s *= 0.75
	return o

## Floor, four walls (all solid), skirting, and the way out on the south wall.
static func _shell(root: Node3D, o: Vector3, sz: Vector2, room_id: String = "") -> void:
	var w := sz.x
	var d := sz.y
	Kit.box(root, o + Vector3(0, -0.15, 0), Vector3(w, 0.2, d), FLOOR_COL.darkened(0.2))
	Kit.collider(root, o + Vector3(0, -0.5, 0), Vector3(w + 2.0, 1.0, d + 2.0))
	# a tiled floor: the same slab shader as the campus paving, in a pale polished stone
	var sh := Shader.new()
	sh.code = Street.ROAD_SHADER
	var fm := ShaderMaterial.new()
	fm.shader = sh
	fm.set_shader_parameter("dry_color", Color("cdbfa2"))
	fm.set_shader_parameter("wet_color", Color("8a7f6a"))
	fm.set_shader_parameter("slab_amt", 1.0)
	fm.set_shader_parameter("slab_size", Vector2(0.6, 0.6))   # even 60 cm tiles
	fm.set_shader_parameter("bond", 0.0)
	fm.set_shader_parameter("slab_var", 0.3)
	fm.set_shader_parameter("joint_amt", 0.5)
	fm.set_shader_parameter("floor_rough", 0.4)                 # a satin finish
	fm.set_shader_parameter("detail", 0.0)
	var fl := MeshInstance3D.new()
	var fbm := BoxMesh.new()
	fbm.size = Vector3(w, 0.02, d)
	fl.mesh = fbm
	fl.material_override = fm
	fl.position = o + Vector3(0, -0.005, 0)
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(fl)
	var wall := Pal.LIMEWASH.lightened(0.18)   # a warm interior paint, a step darker than the sunlit facades
	for s in [-1.0, 1.0]:
		Kit.box(root, o + Vector3(0, H * 0.5, s * (d * 0.5 + 0.15)), Vector3(w + 0.6, H, 0.3), wall)
		Kit.collider(root, o + Vector3(0, H * 0.5, s * (d * 0.5 + 0.15)), Vector3(w + 0.6, H, 0.3))
		Kit.box(root, o + Vector3(s * (w * 0.5 + 0.15), H * 0.5, 0), Vector3(0.3, H, d), wall)
		Kit.collider(root, o + Vector3(s * (w * 0.5 + 0.15), H * 0.5, 0), Vector3(0.3, H, d))
		Kit.box(root, o + Vector3(0, 0.12, s * (d * 0.5 - 0.02)), Vector3(w, 0.24, 0.06), Pal.DARK_WOOD)
		Kit.box(root, o + Vector3(s * (w * 0.5 - 0.02), 0.12, 0), Vector3(0.06, 0.24, d), Pal.DARK_WOOD)
	# a painted dado round the walls (the lower metre in a muted blue-green, finished with a thin ochre line), and soft contact
	# shadows where the walls meet the floor and the ceiling
	for s in [-1.0, 1.0]:
		Kit.box(root, o + Vector3(0, 0.52, s * (d * 0.5 - 0.015)), Vector3(w, 0.96, 0.03), Pal.FADED_BLUE_WASH.darkened(0.12), 0.0, 0.7)
		Kit.box(root, o + Vector3(0, 1.03, s * (d * 0.5 - 0.02)), Vector3(w, 0.05, 0.04), Pal.FADED_OCHRE)
		Kit.box(root, o + Vector3(s * (w * 0.5 - 0.015), 0.52, 0), Vector3(0.03, 0.96, d), Pal.FADED_BLUE_WASH.darkened(0.12), 0.0, 0.7)
		Kit.box(root, o + Vector3(s * (w * 0.5 - 0.02), 1.03, 0), Vector3(0.04, 0.05, d), Pal.FADED_OCHRE)
		Kit.ao_strip(root, o + Vector3(0, 0.55, s * (d * 0.5 - 0.04)), w, 0.7, 0.0 if s < 0.0 else PI, 0.28)
		Kit.ao_strip(root, o + Vector3(s * (w * 0.5 - 0.04), 0.55, 0), d, 0.7, PI * 0.5 if s < 0.0 else -PI * 0.5, 0.28)
		Kit.ao_strip(root, o + Vector3(0, H - 0.3, s * (d * 0.5 - 0.04)), w, 0.5, 0.0 if s < 0.0 else PI, 0.22, true)
		Kit.ao_strip(root, o + Vector3(s * (w * 0.5 - 0.04), H - 0.3, 0), d, 0.5, PI * 0.5 if s < 0.0 else -PI * 0.5, 0.22, true)
	# windows high on the north wall: a painted frame with two sashes, outer bars and a projecting sill, and a bright daylight pane
	var wf := _k("win_frame")
	var wg := _k("win_glass")
	for k in int(w / 5.0):
		var wx := -w * 0.5 + 2.5 + float(k) * 5.0
		if room_id == "classrooms" and absf(wx) < 4.0:
			continue   # the lecture screen hangs there, and a sill would stand in front of it
		if wf != null and wg != null:
			Kit.mesh(root, wf, o + Vector3(wx, 3.0, -d * 0.5), Pal.CAMPUS_WHITE_SHADE, 0.0, 0.5)
			Kit.mesh(root, wg, o + Vector3(wx, 3.0, -d * 0.5), Color("cfe3ee"), 0.0, 0.3, 0.8)
		else:
			Kit.box(root, o + Vector3(wx, 3.0, -d * 0.5 + 0.03), Vector3(2.6, 1.1, 0.05), Color("cfe3ee"), 0.0, 0.3, 0.8)
			Kit.box(root, o + Vector3(wx, 3.0, -d * 0.5 + 0.06), Vector3(2.7, 0.06, 0.06), Pal.CAMPUS_WHITE)
			Kit.box(root, o + Vector3(wx, 3.0, -d * 0.5 + 0.06), Vector3(0.06, 1.2, 0.06), Pal.CAMPUS_WHITE)
	# the door out: a frame, a bright panel of daylight, and a push bar
	var zs := d * 0.5
	Kit.box(root, o + Vector3(0, 1.4, zs - 0.03), Vector3(2.5, 2.9, 0.06), Pal.FADED_OCHRE)
	Kit.box(root, o + Vector3(0, 1.35, zs - 0.07), Vector3(2.0, 2.6, 0.05), Color("dfe9ee"), 0.0, 0.3, 0.6)   # daylight through the glass
	for sx in [-0.98, -0.04, 0.04, 0.98]:   # the leaves' stiles
		Kit.box(root, o + Vector3(sx, 1.35, zs - 0.1), Vector3(0.09, 2.6, 0.05), Pal.FADED_OCHRE.darkened(0.15), 0.0, 0.55)
	for ry in [0.05, 1.0, 2.62]:            # bottom, middle and top rails
		Kit.box(root, o + Vector3(0, ry, zs - 0.1), Vector3(2.0, 0.1 if ry != 1.0 else 0.07, 0.05), Pal.FADED_OCHRE.darkened(0.15), 0.0, 0.55)
	for kx in [-0.5, 0.5]:
		Kit.box(root, o + Vector3(kx, 0.3, zs - 0.115), Vector3(0.84, 0.5, 0.02), Pal.TIN_SHEET, 0.0, 0.35)   # kick plates
		Kit.box(root, o + Vector3(kx * 0.28, 1.0, zs - 0.16), Vector3(0.04, 0.04, 0.3), Pal.TIN_SHEET, 0.0, 0.3)   # push bars
	Kit.box(root, o + Vector3(0.0, 2.85, zs - 0.12), Vector3(1.0, 0.1, 0.08), Pal.SHUTTER_GREY, 0.0, 0.5)         # the door closer
	Kit.box(root, o + Vector3(1.9, 1.3, zs - 0.03), Vector3(0.12, 0.17, 0.03), Pal.CAMPUS_WHITE)                    # a light switchboard
	for sy in [-0.04, 0.04]:
		Kit.box(root, o + Vector3(1.9, 1.3 + sy, zs - 0.05), Vector3(0.04, 0.05, 0.02), Pal.SHUTTER_GREY)
	Kit.box(root, o + Vector3(0, 0.02, zs - 0.8), Vector3(1.8, 0.02, 0.8), Pal.DEEP_SHADOW)

## A flat roof over the room (it casts no shadow, so the daylight still reaches the room), tube lights, a few warm lamps,
## and ceiling fans. The roof is kept out of the batcher so its shadow setting survives.
static func _roof(root: Node3D, o: Vector3, sz: Vector2) -> void:
	var w := sz.x
	var d := sz.y
	var roof := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w + 0.6, 0.2, d + 0.6)
	roof.mesh = bm
	roof.material_override = Kit.mat(Color("e6e1d4"), 1.0)
	roof.position = o + Vector3(0, H + 0.1, 0)
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	roof.set_meta("no_merge", true)
	root.add_child(roof)
	# beams across the ceiling and rows of tube lights
	for i in int(w / 5.0) + 1:
		Kit.box(root, o + Vector3(-w * 0.5 + float(i) * 5.0, H - 0.12, 0), Vector3(0.25, 0.24, d), Color("d3cdbd"))
	for rz in [-4.0, 1.0, 5.5]:
		for rx in range(-int(w / 7.0), int(w / 7.0) + 1):
			var tp := o + Vector3(float(rx) * 7.0 + 2.5, H - 0.24, rz)
			var th := _k("tube_housing")
			var tg := _k("tube_glow")
			if th != null and tg != null:
				var h1 := Kit.mesh(root, th, tp, Pal.CAMPUS_WHITE, 0.0, 0.5)
				h1.scale = Vector3(1.3, 1.0, 1.0)
				var g1 := Kit.mesh(root, tg, tp, Color("fff6dc"), 0.0, 0.4, 1.8)
				g1.scale = Vector3(1.3, 1.0, 1.0)
			else:
				Kit.box(root, o + Vector3(float(rx) * 7.0 + 2.5, H - 0.28, rz), Vector3(1.6, 0.06, 0.18), Color("fff6dc"), 0.0, 0.4, 1.6)
	# ceiling fans over the middle of the room
	var fm := _k("fan_motor")
	var fb := _k("fan_blades")
	for fx in [-w * 0.25, w * 0.25]:
		if fm != null and fb != null:
			Kit.mesh(root, fm, o + Vector3(fx, H, -1.0), Pal.CAMPUS_WHITE_SHADE, 0.0, 0.45)
			Kit.mesh(root, fb, o + Vector3(fx, H, -1.0), Pal.WEATHERED_WOOD.darkened(0.05), fx * 0.7, 0.5)
		else:
			Kit.cyl(root, o + Vector3(fx, H - 0.55, -1.0), 0.04, 0.5, Pal.SHUTTER_GREY, -1.0, 8)
			for b in 3:
				var blade := Kit.box(root, o + Vector3(fx, H - 0.82, -1.0) + Vector3(cos(float(b) * TAU / 3.0), 0.0, sin(float(b) * TAU / 3.0)) * 0.55, Vector3(1.0, 0.025, 0.2), Pal.CAMPUS_WHITE_SHADE)
				blade.rotation.y = -float(b) * TAU / 3.0
	# the room's own light: three soft, shadowless lamps under the middle row of tube lights (the tubes are the visible source)
	for k in 3:
		var l := OmniLight3D.new()
		l.position = o + Vector3(-w * 0.3 + float(k) * w * 0.3, H - 0.6, 0.5)
		l.omni_range = 12.0
		l.light_energy = 0.9
		l.omni_attenuation = 1.2
		l.light_color = Color("fff3dc")
		l.light_specular = 0.6
		l.shadow_enabled = false
		l.light_cull_mask = LAYER
		root.add_child(l)

## Wall posters, a room name over the way out, a fire extinguisher, a bin, and small things left on the furniture.
static func _details(root: Node3D, o: Vector3, sz: Vector2, id: String) -> void:
	var w := sz.x
	var d := sz.y
	var titles := {"classrooms": "CLASSROOMS  |  BLOCK A", "labs": "COMPUTER LAB  |  MAKERSPACE", "seminar": "SEMINAR HALL", "library": "CENTRAL LIBRARY  -  SILENCE PLEASE", "cafeteria": "CAFETERIA"}
	Kit.label3d(root, o + Vector3(0, 3.25, d * 0.5 - 0.06), str(titles[id]), 30, Pal.DARK_WOOD, PI, 0.012)
	# posters on the east and west walls
	var pcols: Array[Color] = [Pal.TOMATO, Pal.TARP_BLUE, Pal.JASMINE, Pal.AUTO_GREEN, Color("8a5a7a")]
	for k in 4:
		var z := -5.5 + float(k) * 3.4
		Kit.box(root, o + Vector3(-w * 0.5 + 0.05, 1.9, z), Vector3(0.03, 0.9, 0.65), pcols[(k + id.length()) % 5])
		Kit.box(root, o + Vector3(-w * 0.5 + 0.075, 1.9, z), Vector3(0.02, 0.7, 0.45), Pal.CAMPUS_WHITE)
		Kit.box(root, o + Vector3(w * 0.5 - 0.05, 1.9, z + 0.8), Vector3(0.03, 0.9, 0.65), pcols[(k + 2 + id.length()) % 5])
		Kit.box(root, o + Vector3(w * 0.5 - 0.075, 1.9, z + 0.8), Vector3(0.02, 0.7, 0.45), Pal.CAMPUS_WHITE)
		for ln in 3:   # a few printed lines, so the poster is not an empty frame
			Kit.box(root, o + Vector3(-w * 0.5 + 0.09, 2.05 - float(ln) * 0.16, z), Vector3(0.01, 0.05, 0.34 - float(ln) * 0.06), Pal.SHUTTER_GREY)
			Kit.box(root, o + Vector3(w * 0.5 - 0.09, 2.05 - float(ln) * 0.16, z + 0.8), Vector3(0.01, 0.05, 0.34 - float(ln) * 0.06), Pal.SHUTTER_GREY)
	# fire extinguisher and a bin beside the way out
	Kit.cyl(root, o + Vector3(1.9, 0.6, d * 0.5 - 0.25), 0.1, 0.5, Pal.SIGNBOARD_RED, -1.0, 8)
	Kit.box(root, o + Vector3(1.9, 1.25, d * 0.5 - 0.1), Vector3(0.3, 0.6, 0.04), Pal.TOMATO)
	Kit.cyl(root, o + Vector3(-1.9, 0.3, d * 0.5 - 0.4), 0.22, 0.6, Pal.SHUTTER_GREY, 0.18, 8)
	# things left on the furniture
	match id:
		"classrooms":
			var east_faces: Array[float] = [-5.1, 4.9, 14.95]
			for ri in 3:   # a cork notice board with pinned papers on each room's east wall
				var nx := east_faces[ri] - 0.03
				Kit.box(root, o + Vector3(nx, 1.7, -3.5), Vector3(0.05, 0.95, 1.5), Pal.DARK_WOOD, 0.0, 0.7)
				Kit.box(root, o + Vector3(nx - 0.02, 1.7, -3.5), Vector3(0.03, 0.82, 1.38), Color("a8825a"), 0.0, 0.95)
				for pk in 5:
					Kit.box(root, o + Vector3(nx - 0.04, 1.85 - float(pk % 2) * 0.32, -4.0 + float(pk) * 0.26), Vector3(0.01, 0.24, 0.18), [Pal.CAMPUS_WHITE, Pal.JASMINE, Pal.MARIGOLD, Pal.CAMPUS_WHITE, Pal.TARP_BLUE][pk])
			for rc in [-10.0, 0.0, 10.0]:
				for col in [0, 2]:
					Kit.box(root, o + Vector3(rc - 3.0 + float(col) * 2.0 + 0.1, 0.88, -4.5), Vector3(0.28, 0.22, 0.12), [Pal.TARP_BLUE, Pal.AUTO_YELLOW, Pal.TOMATO][col % 3])
					Kit.box(root, o + Vector3(rc - 3.0 + float(col) * 2.0 - 0.2, 0.79, -2.4), Vector3(0.3, 0.04, 0.22), Pal.CAMPUS_WHITE)
		"library":
			for i in 3:
				for b in 3:
					Kit.box(root, o + Vector3(-9.5 + float(i) * 3.6 - 0.6 + float(b) * 0.55, 0.8, 2.0 + float(b % 2) * 0.1), Vector3(0.3, 0.05, 0.22), [Pal.TOMATO, Pal.TARP_BLUE, Pal.AUTO_GREEN][b])
			Kit.box(root, o + Vector3(9.5, 1.3, 1.2), Vector3(0.5, 0.35, 0.04), Color("1a1f26"))
			Kit.box(root, o + Vector3(9.5, 1.3, 1.22), Vector3(0.44, 0.28, 0.01), Color("7fb6d8"), 0.0, 0.4, 0.7)
		"cafeteria":
			for r in 3:
				for c in 4:
					Kit.cyl(root, o + Vector3(-8.0 + float(c) * 5.0 - 0.3, 0.8, -2.0 + float(r) * 3.2), 0.18, 0.04, Pal.TIN_SHEET, -1.0, 10, 0.4)
					Kit.cyl(root, o + Vector3(-8.0 + float(c) * 5.0 + 0.4, 0.84, -2.0 + float(r) * 3.2), 0.06, 0.12, Pal.TARP_BLUE, -1.0, 8)
			Kit.label3d(root, o + Vector3(-3.0, 2.85, -7.7), "TODAY'S MENU\nMEALS  |  DOSA  |  TEA", 24, Pal.CAMPUS_WHITE_SHADE, 0.0, 0.012).outline_size = 0
		"labs":
			Kit.label3d(root, o + Vector3(-7.0, 3.0, -7.82), "NO FOOD OR DRINK IN THE LAB", 18, Pal.SIGNBOARD_RED, 0.0, 0.012)
		"seminar":
			Kit.label3d(root, o + Vector3(0, 2.3, -7.78), "WELCOME", 40, Color("2b3a4f"), 0.0, 0.02)

# ---- furniture ---------------------------------------------------------------------------------------------
## A school desk with a chair behind it (the chair is on the +z side; the desk faces -z).
static func _desk(root: Node3D, p: Vector3, tone: Color = Pal.WEATHERED_WOOD) -> void:
	var dt := _k("desk_top")
	var df := _k("desk_frame")
	var cs := _k("chair_seat")
	var cf := _k("chair_frame")
	if dt != null and df != null and cs != null and cf != null:
		Kit.mesh(root, dt, p, tone.lightened(0.08), 0.0, 0.45)          # laminate top with a lip and a book shelf
		Kit.mesh(root, df, p, Pal.SHUTTER_GREY, 0.0, 0.35)              # steel tube frame
		Kit.mesh(root, cs, p + Vector3(0, 0, 0.58), _soft(Pal.TARP_BLUE), 0.0, 0.5)   # moulded chair
		Kit.mesh(root, cf, p + Vector3(0, 0, 0.58), Pal.SHUTTER_GREY, 0.0, 0.35)
	else:
		Kit.box(root, p + Vector3(0, 0.74, 0), Vector3(0.9, 0.05, 0.5), tone)
		for sx in [-0.4, 0.4]:
			Kit.box(root, p + Vector3(sx, 0.37, 0), Vector3(0.04, 0.74, 0.44), Pal.SHUTTER_GREY)
		var seat := _soft(Pal.TARP_BLUE)
		Kit.box(root, p + Vector3(0, 0.45, 0.55), Vector3(0.42, 0.05, 0.42), seat)
		Kit.box(root, p + Vector3(0, 0.72, 0.76), Vector3(0.42, 0.4, 0.05), seat)
		Kit.box(root, p + Vector3(0, 0.22, 0.55), Vector3(0.36, 0.44, 0.04), Pal.SHUTTER_GREY)
	Kit.blob_shadow(root, p + Vector3(0, 0, 0.3), 0.7, 0.22)   # soft contact shadow under desk and chair
	Kit.collider(root, p + Vector3(0, 0.45, 0.0), Vector3(0.9, 0.9, 0.5))      # the desk
	Kit.collider(root, p + Vector3(0, 0.45, 0.6), Vector3(0.44, 0.9, 0.46))    # the chair behind it

static func _table(root: Node3D, p: Vector3, size: Vector2, tone: Color = Pal.WEATHERED_WOOD, solid: bool = true) -> void:
	Kit.box(root, p + Vector3(0, 0.75, 0), Vector3(size.x, 0.06, size.y), tone)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			Kit.box(root, p + Vector3(sx * (size.x * 0.5 - 0.07), 0.37, sz * (size.y * 0.5 - 0.07)), Vector3(0.06, 0.74, 0.06), Pal.SHUTTER_GREY)
	if solid:
		Kit.collider(root, p + Vector3(0, 0.45, 0), Vector3(size.x, 0.9, size.y))

static func _chair(root: Node3D, p: Vector3, yaw: float, tone: Color, solid: bool = true) -> void:
	tone = _soft(tone)
	if solid:
		var cb := Kit.collider(root, p + Vector3(0, 0.45, 0.04).rotated(Vector3.UP, yaw), Vector3(0.46, 0.9, 0.5))
		cb.rotation.y = yaw
	var cs := _k("chair_seat")
	var cf := _k("chair_frame")
	if cs != null and cf != null:
		Kit.mesh(root, cs, p, tone, yaw, 0.5)
		Kit.mesh(root, cf, p, Pal.SHUTTER_GREY, yaw, 0.35)
		return
	var b := Node3D.new()
	b.position = p
	b.rotation.y = yaw
	root.add_child(b)
	Kit.box(b, Vector3(0, 0.45, 0), Vector3(0.42, 0.05, 0.42), tone)
	Kit.box(b, Vector3(0, 0.72, 0.2), Vector3(0.42, 0.45, 0.05), tone)
	Kit.box(b, Vector3(0, 0.22, 0), Vector3(0.05, 0.44, 0.05), Pal.SHUTTER_GREY)

static func _monitor(root: Node3D, p: Vector3, yaw: float = 0.0) -> void:
	var b := Node3D.new()
	b.position = p
	b.rotation.y = yaw
	root.add_child(b)
	Kit.box(b, Vector3(0, 0.88, 0), Vector3(0.5, 0.32, 0.04), Color("1a1f26"))
	Kit.box(b, Vector3(0, 0.88, 0.025), Vector3(0.44, 0.26, 0.01), Color("7fb6d8"), 0.0, 0.4, 0.7)
	Kit.box(b, Vector3(0, 0.79, 0), Vector3(0.1, 0.08, 0.08), Color("1a1f26"))
	Kit.box(b, Vector3(0, 0.78, 0.3), Vector3(0.4, 0.02, 0.14), Color("2a2f3a"))

static func _shelf(root: Node3D, p: Vector3, w: float, double_sided: bool) -> void:
	var cols: Array[Color] = [Pal.TOMATO, Pal.TARP_BLUE, Pal.JASMINE, Pal.AUTO_GREEN, Color("8a5a7a"), Pal.CAMPUS_WHITE_SHADE]
	for ci in cols.size():
		cols[ci] = _soft(cols[ci])
	Kit.box(root, p + Vector3(0, 1.1, 0), Vector3(w, 2.2, 0.55 if double_sided else 0.4), Pal.WEATHERED_WOOD)
	for row in 5:
		var y := 0.35 + float(row) * 0.42
		for side in ([-1.0, 1.0] if double_sided else [1.0]):
			for k in int(w / 0.9):
				Kit.box(root, p + Vector3(-w * 0.5 + 0.5 + float(k) * 0.9, y, side * (0.29 if double_sided else 0.21)), Vector3(0.8, 0.32, 0.05), cols[(k + row + (1 if side > 0.0 else 0)) % cols.size()])
	Kit.collider(root, p + Vector3(0, 1.1, 0), Vector3(w, 2.2, 0.6))

static func _board_white(root: Node3D, p: Vector3, w: float, facing_pos_z: bool = true) -> void:
	var bf := _k("board_frame")
	var bface := _k("board_face")
	var yaw := 0.0 if facing_pos_z else PI
	if bf != null and bface != null:
		var f := Kit.mesh(root, bf, p, Pal.TIN_SHEET, yaw, 0.35)
		f.scale = Vector3(w / 4.2, 1.0, 1.0)
		var fc := Kit.mesh(root, bface, p, Color("f1f3f0"), yaw, 0.25)
		fc.scale = Vector3(w / 4.2, 1.0, 1.0)
		for k in 3:   # markers on the tray
			Kit.box(root, p + Vector3(-0.3 + float(k) * 0.12, -0.66, 0.1 if facing_pos_z else -0.1), Vector3(0.1, 0.02, 0.02), [Pal.TARP_BLUE, Pal.SIGNBOARD_RED, Pal.DEEP_SHADOW][k])
		return
	Kit.box(root, p, Vector3(w + 0.14, 1.34, 0.05), Pal.SHUTTER_GREY)
	Kit.box(root, p + Vector3(0, 0, 0.03 if facing_pos_z else -0.03), Vector3(w, 1.2, 0.03), Color("eef1ee"))
	Kit.box(root, p + Vector3(0, -0.72, 0.1 if facing_pos_z else -0.1), Vector3(w * 0.8, 0.05, 0.12), Pal.SHUTTER_GREY)

static func _lockers(root: Node3D, p: Vector3, n: int) -> void:
	var cols: Array[Color] = [_soft(Pal.TARP_BLUE), _soft(Pal.AUTO_GREEN), _soft(Pal.TOMATO), _soft(Pal.JASMINE)]
	for i in n:
		Kit.box(root, p + Vector3(float(i) * 0.46, 0.95, 0), Vector3(0.44, 1.9, 0.5), cols[i % cols.size()])
		Kit.box(root, p + Vector3(float(i) * 0.46, 1.1, -0.26), Vector3(0.06, 0.18, 0.02), Pal.SHUTTER_GREY)
	Kit.collider(root, p + Vector3(float(n) * 0.23 - 0.23, 0.95, 0), Vector3(float(n) * 0.46, 1.9, 0.5))

static func _plant(root: Node3D, p: Vector3) -> void:
	Kit.cyl(root, p + Vector3(0, 0.25, 0), 0.26, 0.5, Pal.TOMATO.darkened(0.3), 0.2, 14)
	Kit.sphere(root, p + Vector3(0, 0.85, 0), 0.5, Pal.LEAFY, 1.1, 14)
	Kit.collider(root, p + Vector3(0, 0.6, 0), Vector3(0.6, 1.2, 0.6))

static func _wall_clock(root: Node3D, p: Vector3, facing_pos_z: bool) -> void:
	var c := Kit.cyl(root, p, 0.28, 0.05, Pal.CAMPUS_WHITE, -1.0, 14)
	c.rotation.x = PI / 2.0
	Kit.box(root, p + Vector3(0, 0.07, 0.03 if facing_pos_z else -0.03), Vector3(0.03, 0.2, 0.02), Pal.DEEP_SHADOW)

# ---- the rooms ---------------------------------------------------------------------------------------------
## A corridor along the south wall and three classrooms to the north of it.
static func _classrooms(root: Node3D, o: Vector3) -> void:
	var part_z := 3.0
	var gaps: Array[float] = [-10.0, 0.0, 10.0]
	var edge := -15.0
	for g in gaps:
		var seg_w := (g - 1.1) - edge
		Kit.box(root, o + Vector3(edge + seg_w * 0.5, H * 0.5, part_z), Vector3(seg_w, H, 0.2), Pal.LIMEWASH.lightened(0.18))
		Kit.collider(root, o + Vector3(edge + seg_w * 0.5, H * 0.5, part_z), Vector3(seg_w, H, 0.2))
		edge = g + 1.1
	var last := 15.0 - edge
	Kit.box(root, o + Vector3(edge + last * 0.5, H * 0.5, part_z), Vector3(last, H, 0.2), Pal.LIMEWASH.lightened(0.18))
	Kit.collider(root, o + Vector3(edge + last * 0.5, H * 0.5, part_z), Vector3(last, H, 0.2))
	for dx in [-5.0, 5.0]:
		Kit.box(root, o + Vector3(dx, H * 0.5, -2.5), Vector3(0.2, H, 11.0), Pal.LIMEWASH.lightened(0.18))
		Kit.collider(root, o + Vector3(dx, H * 0.5, -2.5), Vector3(0.2, H, 11.0))
	for g in gaps:   # door frames in the partition
		for s in [-1.0, 1.0]:
			Kit.box(root, o + Vector3(g + s * 1.15, 1.2, part_z), Vector3(0.12, 2.4, 0.3), Pal.WEATHERED_WOOD)
		Kit.box(root, o + Vector3(g, 2.45, part_z), Vector3(2.4, 0.12, 0.3), Pal.WEATHERED_WOOD)
	for ri in 3:
		var rc := gaps[ri]
		if ri != 1:
			_board_white(root, o + Vector3(rc, 1.7, -7.82), 4.2)
		for row in 3:
			for col in 4:
				_desk(root, o + Vector3(rc - 3.0 + float(col) * 2.0, 0.0, -4.6 + float(row) * 2.1))
		_table(root, o + Vector3(rc + 3.0, 0.0, -6.5), Vector2(1.4, 0.7), Pal.DARK_WOOD)
		_wall_clock(root, o + Vector3(rc, 3.1, -7.82), true)
		_plant(root, o + Vector3(rc - 4.1, 0.0, -7.0))
	# the corridor: lockers along the south wall (beside the way out), a bench, a plant
	_lockers(root, o + Vector3(-14.4, 0.0, 7.6), 9)
	_lockers(root, o + Vector3(4.0, 0.0, 7.6), 10)
	for bx in [-3.5, 7.0]:
		Kit.box(root, o + Vector3(bx, 0.45, 4.1), Vector3(1.8, 0.07, 0.45), Pal.WEATHERED_WOOD)
		Kit.box(root, o + Vector3(bx, 0.22, 4.1), Vector3(1.7, 0.44, 0.4), Pal.SHUTTER_GREY)
		Kit.collider(root, o + Vector3(bx, 0.25, 4.1), Vector3(1.8, 0.5, 0.45))
	_plant(root, o + Vector3(13.8, 0.0, 4.2))
	_plant(root, o + Vector3(-13.8, 0.0, 4.2))

static func _labs(root: Node3D, o: Vector3) -> void:
	# a half-height glass partition between the computer lab (west) and the makerspace (east)
	Kit.box(root, o + Vector3(0, 0.55, -4.0), Vector3(0.1, 1.1, 8.0), Pal.CAMPUS_GLASS, 0.0, 0.2)
	Kit.box(root, o + Vector3(0, 1.12, -4.0), Vector3(0.14, 0.06, 8.0), Pal.SHUTTER_GREY)
	Kit.collider(root, o + Vector3(0, 0.6, -4.0), Vector3(0.2, 1.2, 8.0))
	# the computer lab: three long benches of monitors
	for r in 3:
		var z := -5.8 + float(r) * 2.7
		_table(root, o + Vector3(-7.0, 0.0, z), Vector2(9.0, 0.9), Pal.CAMPUS_WHITE_SHADE)
		for k in 5:
			_monitor(root, o + Vector3(-10.4 + float(k) * 1.7, 0.0, z - 0.1), 0.0)
			_chair(root, o + Vector3(-10.4 + float(k) * 1.7, 0.0, z + 0.95), 0.0, Pal.SHUTTER_GREY)
	Kit.box(root, o + Vector3(-7.0, 1.6, -7.85), Vector3(5.0, 1.6, 0.05), Color("11151b"))
	Kit.box(root, o + Vector3(-7.0, 1.6, -7.82), Vector3(4.8, 1.45, 0.02), Color("5f96b8"), 0.0, 0.4, 0.5)
	# the makerspace: workbenches, a 3D printer, a tool wall
	for r in 2:
		_table(root, o + Vector3(7.0, 0.0, -5.5 + float(r) * 3.6), Vector2(5.0, 1.1), Pal.WEATHERED_WOOD)
	for k in 3:
		Kit.box(root, o + Vector3(5.4 + float(k) * 1.6, 1.0, -5.5), Vector3(0.5, 0.5, 0.5), Pal.SHUTTER_GREY)
		Kit.box(root, o + Vector3(5.4 + float(k) * 1.6, 1.0, -5.25), Vector3(0.36, 0.34, 0.02), Color("7fb6d8"), 0.0, 0.4, 0.6)
	Kit.box(root, o + Vector3(8.6, 1.3, -1.9), Vector3(0.6, 0.6, 0.6), Pal.AUTO_YELLOW)
	for k in 8:   # the tool wall
		Kit.box(root, o + Vector3(2.6 + float(k) * 1.3, 1.7, -7.82), Vector3(0.14, 0.9, 0.04), Pal.SHUTTER_GREY, 0.0, 0.5)
		Kit.box(root, o + Vector3(2.6 + float(k) * 1.3, 2.4, -7.82), Vector3(0.9, 0.08, 0.05), Pal.WEATHERED_WOOD)
	for sx in [11.0, 12.6]:
		Kit.box(root, o + Vector3(sx, 0.9, 5.4), Vector3(1.4, 1.8, 0.7), Pal.SHUTTER_GREY)   # parts cabinets
	Kit.collider(root, o + Vector3(11.8, 0.9, 5.4), Vector3(3.0, 1.8, 0.7))
	_plant(root, o + Vector3(-12.8, 0.0, 6.2))

static func _seminar(root: Node3D, o: Vector3) -> void:
	# a low stage with a big screen and a lectern
	Kit.box(root, o + Vector3(0, 0.15, -6.2), Vector3(18.0, 0.3, 3.2), Pal.WEATHERED_WOOD)
	Kit.collider(root, o + Vector3(0, 0.15, -6.2), Vector3(18.0, 0.3, 3.2))
	Kit.box(root, o + Vector3(0, 2.3, -7.85), Vector3(10.0, 2.8, 0.06), Color("11151b"))
	Kit.box(root, o + Vector3(0, 2.3, -7.81), Vector3(9.7, 2.6, 0.02), Color("a9c4d6"), 0.0, 0.4, 0.5)
	Kit.box(root, o + Vector3(-4.5, 0.85, -6.0), Vector3(0.8, 1.1, 0.6), Pal.DARK_WOOD)
	for s in [-1.0, 1.0]:   # curtains
		Kit.box(root, o + Vector3(s * 5.9, 1.9, -7.8), Vector3(1.4, 3.6, 0.2), Pal.TOMATO.darkened(0.25))
	# five rows of chairs in two blocks with an aisle
	for row in 5:
		for blk in [-1.0, 1.0]:
			for k in 6:
				var x: float = blk * (1.5 + float(k) * 0.85)
				_chair(root, o + Vector3(x, 0.0, -2.0 + float(row) * 1.5), 0.0, Pal.TARP_BLUE, false)   # the back is on +z: the sitter faces the stage
			Kit.collider(root, o + Vector3(blk * 4.1, 0.45, -2.0 + float(row) * 1.5), Vector3(5.4, 0.9, 0.5))
	_plant(root, o + Vector3(-9.6, 0.0, -7.0))
	_plant(root, o + Vector3(9.6, 0.0, -7.0))

static func _library(root: Node3D, o: Vector3) -> void:
	# stacks along the north half
	for r in 2:
		for c in 2:
			_shelf(root, o + Vector3(-6.5 + float(c) * 9.5, 0.0, -6.2 + float(r) * 2.8), 8.0, true)
	_shelf(root, o + Vector3(-12.7, 0.0, 0.5), 0.5 + 6.0, false)
	# reading tables with chairs
	for i in 3:
		var tp := o + Vector3(-9.5 + float(i) * 3.6, 0.0, 2.0)
		_table(root, tp, Vector2(2.2, 1.0), Pal.WEATHERED_WOOD)
		for s in [-1.0, 1.0]:
			_chair(root, tp + Vector3(-0.6, 0.0, s * 0.95), PI if s < 0.0 else 0.0, Pal.TARP_BLUE)
			_chair(root, tp + Vector3(0.6, 0.0, s * 0.95), PI if s < 0.0 else 0.0, Pal.TARP_BLUE)
	# the issue counter by the east wall, and a sofa corner
	Kit.box(root, o + Vector3(9.5, 0.55, 2.5), Vector3(0.9, 1.1, 5.0), Pal.WEATHERED_WOOD)
	Kit.box(root, o + Vector3(9.5, 1.12, 2.5), Vector3(1.0, 0.06, 5.1), Pal.CAMPUS_WHITE_SHADE)
	Kit.collider(root, o + Vector3(9.5, 0.55, 2.5), Vector3(0.9, 1.1, 5.0))
	for sx in [-1.0, 1.0]:
		Kit.box(root, o + Vector3(10.5 + sx * 0.0, 0.0, 0.0) + Vector3(0, 0.3, -5.6 + sx * 1.0), Vector3(2.2, 0.6, 0.8), _soft(Pal.TOMATO.darkened(0.2)))
		Kit.collider(root, o + Vector3(10.5, 0.3, -5.6 + sx * 1.0), Vector3(2.2, 0.6, 0.8))
	_plant(root, o + Vector3(12.0, 0.0, 6.4))
	_plant(root, o + Vector3(-12.2, 0.0, 6.4))

static func _cafeteria(root: Node3D, o: Vector3) -> void:
	# the serving counter along the north wall, with steel trays and a hanging menu panel
	Kit.box(root, o + Vector3(-3.0, 0.55, -6.2), Vector3(14.0, 1.1, 1.0), Pal.SHUTTER_GREY)
	Kit.box(root, o + Vector3(-3.0, 1.12, -6.2), Vector3(14.2, 0.06, 1.1), Pal.TIN_SHEET, 0.0, 0.4)
	Kit.collider(root, o + Vector3(-3.0, 0.55, -6.2), Vector3(14.0, 1.1, 1.0))
	for k in 6:
		Kit.box(root, o + Vector3(-8.5 + float(k) * 2.2, 1.22, -6.2), Vector3(1.4, 0.14, 0.7), Pal.TIN_SHEET, 0.0, 0.3)
	# the menu: one dark board with a wooden frame and the text on it, hung on the wall behind the counter
	Kit.box(root, o + Vector3(-3.0, 2.85, -7.78), Vector3(7.0, 1.1, 0.06), Pal.DARK_WOOD)
	Kit.box(root, o + Vector3(-3.0, 2.85, -7.74), Vector3(6.8, 0.9, 0.03), Color("2b3430"))
	# tables with stools
	for r in 3:
		for c in 4:
			var tp := o + Vector3(-8.0 + float(c) * 5.0, 0.0, -2.0 + float(r) * 3.2)
			_table(root, tp, Vector2(1.8, 0.9), Pal.CAMPUS_WHITE_SHADE)
			for s in [-1.0, 1.0]:
				Kit.cyl(root, tp + Vector3(s * 1.2, 0.22, 0.0), 0.2, 0.44, _soft([Pal.TOMATO, Pal.TARP_BLUE, Pal.AUTO_YELLOW][(r + c) % 3]), 0.17, 14)
				Kit.collider(root, tp + Vector3(s * 1.2, 0.22, 0.0), Vector3(0.4, 0.44, 0.4))
	# a vending machine, a water cooler and a wash basin by the east wall
	Kit.box(root, o + Vector3(11.6, 1.0, -4.0), Vector3(1.1, 2.0, 0.8), Pal.TOMATO)
	Kit.box(root, o + Vector3(11.6, 1.2, -3.58), Vector3(0.8, 1.1, 0.03), Color("9ad7ff"), 0.0, 0.4, 0.6)
	Kit.collider(root, o + Vector3(11.6, 1.0, -4.0), Vector3(1.1, 2.0, 0.8))
	Kit.cyl(root, o + Vector3(11.6, 0.55, -1.8), 0.25, 1.1, Pal.CAMPUS_WHITE, -1.0, 8)
	Kit.cyl(root, o + Vector3(11.6, 1.3, -1.8), 0.22, 0.5, Pal.TARP_BLUE, -1.0, 8, 0.3)
	Kit.collider(root, o + Vector3(11.6, 0.9, -1.8), Vector3(0.6, 1.8, 0.6))
	_plant(root, o + Vector3(12.0, 0.0, 6.4))
	_plant(root, o + Vector3(-12.2, 0.0, 6.4))

# ---- the story props that used to stand on the road --------------------------------------------------------
## Places the timetable, the lecture screen, the library terminal and the lab bench in their rooms, registers the labels
## the weather code changes, and returns the station positions for the level scene.
static func story_props(root: Node3D, refs: Dictionary, level_id: String) -> Dictionary:
	var stations: Dictionary = {}
	var first := root.get_child_count()
	if level_id == "cmr_l1":
		var oc := origin("classrooms")
		# timetable board on the corridor's south wall, facing north
		var bp := oc + Vector3(-8.0, 1.5, 7.8)
		Kit.box(root, bp, Vector3(2.4, 1.3, 0.06), Color("1f2a44"))
		refs["timetable_label"] = Kit.label3d(root, bp + Vector3(0, 0, -0.04), "TIMETABLE\nPERIOD 3 ENDS 10:50\nBLOCKS A  B  C  LABS", 22, Color("fff4d9"), PI, 0.011)
		var lamp := Kit.box(root, bp + Vector3(0, 0.9, -0.02), Vector3(0.5, 0.18, 0.08), Color("45e08a"), 0.0, 0.5, 1.4)
		lamp.visible = false
		refs["fix_timetable"] = lamp
		stations["timetable_board"] = {"pos": oc + Vector3(-8.0, 0.0, 6.3)}
		# the lecture screen that is stuck, in the middle classroom
		Kit.box(root, oc + Vector3(0, 1.8, -7.82), Vector3(3.6, 1.9, 0.05), Color("0f1218"))
		refs["projector_label"] = Kit.label3d(root, oc + Vector3(0, 1.8, -7.78), "LECTURE HALL 2\nWELCOME", 26, Color("9ad7ff"), 0.0, 0.012)
		# the library terminal
		var ol := origin("library")
		var kp := ol + Vector3(-12.0, 0.0, 3.6)
		Kit.box(root, kp + Vector3(0, 0.55, 0), Vector3(0.9, 1.1, 0.5), Color("3b4251"))
		var scr := Kit.box(root, kp + Vector3(0.1, 1.25, 0), Vector3(0.8, 0.5, 0.06), Color("3fd0c0"), 0.0, 0.5, 0.9)
		scr.rotation.x = -0.25
		Kit.collider(root, kp + Vector3(0, 0.55, 0), Vector3(0.9, 1.1, 0.5))
		stations["library_terminal"] = {"pos": kp + Vector3(1.4, 0.0, 0.0)}
		var warn1 := Kit.label3d(root, kp + Vector3(0, 2.3, 0), "PORTAL SLOW", 40, Color("ff6b5a"), 0.0, 0.012)
		warn1.visible = false
		# the lab bench with the overloaded power strip, and the e-waste bin
		var ob := origin("labs")
		var sp := ob + Vector3(9.5, 0.0, 3.2)
		Kit.box(root, sp + Vector3(0, 0.45, 0), Vector3(1.7, 0.9, 0.8), Color("4a4f5c"))
		Kit.box(root, sp + Vector3(0, 0.95, 0), Vector3(1.8, 0.08, 0.9), Color("b9b2a0"))
		for k in 6:
			Kit.box(root, sp + Vector3(-0.7 + float(k) * 0.28, 0.99, 0.2), Vector3(0.18, 0.02, 0.5), [Color("1f1f24"), Color("c0392b"), Color("d8a02a")][k % 3], 0.4 * float(k % 3 - 1))
		Kit.box(root, sp + Vector3(0, 1.04, -0.1), Vector3(0.9, 0.06, 0.14), Color("f2f4f8"))
		Kit.cyl(root, sp + Vector3(1.3, 0.45, 0.3), 0.3, 0.9, Color("2f7a3a"), -1.0, 10)
		Kit.collider(root, sp + Vector3(0.4, 0.45, 0), Vector3(3.2, 0.9, 0.9))
		stations["lab_power_strip"] = {"pos": sp + Vector3(0, 0.0, 1.5)}
		var warn2 := Kit.label3d(root, sp + Vector3(0, 2.0, 0), "PORTAL SLOW", 40, Color("ff6b5a"), 0.0, 0.012)
		warn2.visible = false
		refs["net_warn"] = [warn1, warn2]
	elif level_id == "cmr_l3":
		_story_cmr_l3(root, refs, stations)
	elif level_id == "cmr_l2":
		var oc2 := origin("cafeteria")
		Kit.box(root, oc2 + Vector3(5.5, 1.4, -7.82), Vector3(1.8, 1.1, 0.06), Color("2a2f3a"))
		Kit.label3d(root, oc2 + Vector3(5.5, 1.4, -7.78), "WATER TODAY:\nCANS ONLY", 34, Color("fff4d9"), 0.0, 0.012)
	for ci in range(first, root.get_child_count()):
		_set_layer(root.get_child(ci), LAYER)   # the timetable, screen, terminal and bench sit in rooms, so the sun must not light them
	return {"stations": stations}

# ---- case A: the classroom PC that gets hot (cmr_l3) -----------------------------------------------------
const VIDEO_SHADER := """
shader_type spatial;
render_mode unshaded;
uniform float jitter = 1.0;   // 1 = the PC is struggling: the picture moves in jerks; 0 = smooth
void fragment() {
	float tt = mix(TIME, floor(TIME * 2.5) / 2.5, jitter);
	vec2 uv = UV;
	vec3 sky = mix(vec3(0.16, 0.36, 0.62), vec3(0.82, 0.88, 0.96), uv.y);
	float hill = 0.32 + 0.06 * sin(uv.x * 9.0 + tt * 1.4);
	vec3 col = mix(sky, vec3(0.26, 0.5, 0.27), step(uv.y, hill));
	float cx = fract(tt * 0.18);
	float body = step(abs(uv.x - cx), 0.05) * step(abs(uv.y - 0.5), 0.09);
	col = mix(col, vec3(0.95, 0.78, 0.2), body);
	col = mix(col, col * 0.85, step(0.97, fract(uv.y * 40.0)));
	ALBEDO = col;
}
"""

## The classroom in cmr_l3: the teacher's old PC with dusty vents, the stalled lecture video, and the Purchase desk in the corridor.
static func _story_cmr_l3(root: Node3D, refs: Dictionary, stations: Dictionary) -> void:
	var o := origin("classrooms")   # the middle classroom: x 295..305, z -8..3
	var table := o + Vector3(3.0, 0.78, -6.5)   # the teacher's table (built by _classrooms)
	# the lecture screen with the video
	Kit.box(root, o + Vector3(0, 1.8, -7.84), Vector3(3.7, 2.0, 0.05), Color("0f1218"))
	var scr := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(3.5, 1.85)
	scr.mesh = q
	var sh := Shader.new()
	sh.code = VIDEO_SHADER
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("jitter", 1.0)
	scr.material_override = sm
	scr.position = o + Vector3(0, 1.8, -7.80)
	scr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scr.set_meta("no_merge", true)
	root.add_child(scr)
	refs["video_screen"] = scr
	refs["video_label"] = Kit.label3d(root, o + Vector3(0, 2.95, -7.78), "VIDEO   9 fps   (game data)", 22, Color("ff9a7a"), 0.0, 0.012)
	var cap := Kit.label3d(root, o + Vector3(0, 1.8, -7.76), "", 44, Color("ffffff"), 0.0, 0.012)
	cap.visible = false
	refs["video_caption"] = cap
	# a projector on the ceiling
	Kit.box(root, o + Vector3(0, 3.55, -2.0), Vector3(0.45, 0.14, 0.32), Pal.CAMPUS_WHITE_SHADE, 0.0, 0.5)
	Kit.cyl(root, o + Vector3(0, 3.5, -2.18), 0.05, 0.08, Pal.DEEP_SHADOW, -1.0, 10)
	# the badge that appears once hardware decoding is on
	var badge := WorldFx.group(root, refs, "hw_decode_badge")
	Kit.box(badge, o + Vector3(1.35, 2.5, -7.74), Vector3(0.95, 0.2, 0.03), Color("1f6f4a"), 0.0, 0.4, 0.8)
	Kit.label3d(badge, o + Vector3(1.35, 2.5, -7.715), "HW DECODE ON", 18, Color("eafff2"), 0.0, 0.01)
	# the teacher's PC on the table: a beige tower with slotted vents on the front
	var pc := table + Vector3(-0.35, 0.0, 0.0)
	var old_pc := WorldFx.group(root, refs, "old_office_pc")
	Kit.box(old_pc, pc + Vector3(0, 0.22, 0), Vector3(0.2, 0.44, 0.45), Pal.LIMEWASH.darkened(0.14), 0.0, 0.6)
	Kit.box(old_pc, pc + Vector3(0, 0.38, 0.228), Vector3(0.05, 0.02, 0.01), Pal.SHUTTER_GREY)
	Kit.cyl(old_pc, pc + Vector3(0.05, 0.37, 0.232), 0.012, 0.012, Color("45e08a"), -1.0, 8, 0.4, 1.4).rotation.x = PI / 2.0
	for k in 6:   # the vent slots
		Kit.box(old_pc, pc + Vector3(0, 0.1 + float(k) * 0.03, 0.228), Vector3(0.14, 0.012, 0.01), Pal.DEEP_SHADOW)
	var dust := WorldFx.group(root, refs, "dusty_vents")
	for k in 9:   # grey lumps of dust caught in the slots
		Kit.sphere(dust, pc + Vector3(-0.07 + float(k % 5) * 0.035, 0.09 + float(k % 4) * 0.036, 0.24), 0.036 + 0.006 * float(k % 3), Color("8a8478"), 0.8, 8)
	var clean := WorldFx.group(root, refs, "clean_vents")
	for k in 6:
		Kit.box(clean, pc + Vector3(0, 0.1 + float(k) * 0.03, 0.234), Vector3(0.14, 0.012, 0.006), Color("1a1814"))
	refs["pc_vent_pos"] = pc + Vector3(0, 0.2, 0.26)
	refs["raghu_work_spot"] = pc + Vector3(-0.65, -0.78, 1.0)   # where the technician stands to open the PC
	refs["pc_fan_snd"] = Sfx.spawn_3d(root, pc + Vector3(0, 0.3, 0.1), "fan_hot", -9.0, true, 10.0, 1.5)   # the fan, working flat out
	refs["pc_temp_label"] = Kit.label3d(root, pc + Vector3(0.0, 0.62, 0.26), "CPU 95 C   (game data)", 16, Color("ff9a7a"), 0.0, 0.01)
	# the new machine: a compact Intel Core Ultra PC, shown when the replacement need is met
	var intel := WorldFx.group(root, refs, "intel_pc")
	Kit.box(intel, pc + Vector3(0, 0.05, 0.0), Vector3(0.22, 0.1, 0.22), Pal.CAMPUS_WHITE, 0.0, 0.4)
	Kit.box(intel, pc + Vector3(0, 0.05, 0.111), Vector3(0.12, 0.012, 0.004), Pal.TARP_BLUE, 0.0, 0.4, 0.5)
	Kit.label3d(intel, pc + Vector3(0, 0.18, 0.12), "Intel Core Ultra", 14, Color("2a3a5a"), 0.0, 0.008)
	# a monitor and keyboard that stay
	Kit.box(root, table + Vector3(0.35, 0.3, 0.0), Vector3(0.5, 0.32, 0.04), Color("1a1f26"))
	Kit.box(root, table + Vector3(0.35, 0.3, 0.025), Vector3(0.44, 0.26, 0.01), Color("5f96b8"), 0.0, 0.4, 0.4)
	Kit.box(root, table + Vector3(0.35, 0.02, 0.28), Vector3(0.38, 0.02, 0.13), Color("2a2f3a"))
	stations["pc_log"] = {"pos": o + Vector3(3.2, 0.0, -5.3)}
	# the Purchase desk in the corridor, on the south side of the partition
	var dk := o + Vector3(12.2, 0.0, 5.0)
	Kit.box(root, dk + Vector3(0, 0.74, 0), Vector3(1.6, 0.06, 0.8), Pal.WEATHERED_WOOD, 0.0, 0.5)
	for sx in [-0.72, 0.72]:
		for sz in [-0.34, 0.34]:
			Kit.box(root, dk + Vector3(sx, 0.37, sz), Vector3(0.06, 0.74, 0.06), Pal.SHUTTER_GREY)
	Kit.box(root, dk + Vector3(0.5, 0.55, 0.0), Vector3(0.5, 0.35, 0.7), Pal.WEATHERED_WOOD.darkened(0.15))   # drawers
	Kit.collider(root, dk + Vector3(0, 0.45, 0), Vector3(1.6, 0.9, 0.8))
	for k in 3:   # the three quotes, laid out
		Kit.box(root, dk + Vector3(-0.5 + float(k) * 0.42, 0.775, 0.1), Vector3(0.3, 0.01, 0.4), Pal.CAMPUS_WHITE, 0.0, 0.7)
	Kit.label3d(root, o + Vector3(12.2, 3.0, 3.12), "PURCHASE OFFICE", 26, Pal.DARK_WOOD, 0.0, 0.012)
	var boxed := intel   # the same group: the new machine and its box appear together
	Kit.box(boxed, dk + Vector3(-0.55, 0.9, -0.1), Vector3(0.45, 0.3, 0.32), Color("c9b48a"), 0.0, 0.8)
	Kit.label3d(boxed, o + Vector3(11.65, 1.35, 5.07), "Intel\nCore Ultra", 16, Color("2a3a5a"), 0.0, 0.01)
	stations["purchase_quotes"] = {"pos": o + Vector3(12.2, 0.0, 6.6)}

## The students of cmr_l3: a class sitting at its desks in the middle classroom, a couple chatting at the back, and a murmur.
## They are the same rigged models as Raghu and Anita, posed at their chairs, skinned once into static meshes and merged by
## material, so a whole class is a handful of draw calls (see seated_student.gd). Four of them exist in two poses (writing, hand
## up): the room shows one set or the other as the video stutters or plays well (Weather.video_mode).
static func class_students(root: Node3D, refs: Dictionary, _looks: Array) -> void:
	var q: int = Settings.quality
	var o := origin("classrooms")
	var models: Array[String] = ["female_casual", "male_casual_2", "female_formal", "male_casual_hoodie", "male_casual_2", "female_casual", "male_casual_hoodie", "female_formal"]
	var skins: Array[Color] = [Color("b07850"), Color("a06b46"), Color("8a5a38"), Color("c08a62"), Color("96613c"), Color("b98258"), Color("7a4c30")]
	var hairs: Array[Color] = [Color("15110e"), Color("1a1410"), Color("2a2420"), Color("15110e"), Color("3b2a1e")]
	var tops: Array[Color] = [Color("6e8790"), Color("a8556a"), Color("c9c1b0"), Color("3a8a7a"), Color("a08a6c"), Color("6b5a8a"), Color("4a5f7a"), Color("c0867a"), Color("7e7a72"), Color("b5a58c")]
	var bottoms: Array[Color] = [Color("2d3a5a"), Color("30343c"), Color("3a4a6a"), Color("55504a")]
	var stat := Node3D.new()      # students who just sit (merged into a few meshes)
	var down := Node3D.new()      # the four who react, writing
	var up := Node3D.new()        # the same four with a hand up
	for g in [stat, down, up]:
		g.set_meta("no_merge", true)   # the level-wide merge leaves them alone (scenery gets wall grime; people do not)
		root.add_child(g)
	var n_seated: int = [6, 10, 11][q]
	var order: Array[int] = [1, 6, 2, 9, 5, 0, 10, 7, 4, 8, 3, 11]   # which desks fill first: a mix of rows; one desk stays empty on High
	for k in n_seated:
		var di: int = order[k]
		var dp := o + Vector3(-3.0 + float(di % 4) * 2.0, 0.0, -4.6 + float(di / 4) * 2.1)   # the desk (see _classrooms)
		var tint := {"skin": skins[(k * 3 + 1) % skins.size()], "hair": hairs[(k * 2) % hairs.size()], "top": tops[(k * 7 + 2) % tops.size()], "bottom": bottoms[(k * 5 + 1) % bottoms.size()]}
		var model: String = models[(k * 3 + 1) % models.size()]
		var at := dp + Vector3(0.0, 0.0, 0.66)           # on the chair behind the desk
		var yaw := (float((k * 37) % 11) - 5.0) * 0.02
		if k < 4:
			SeatedStudent.make(down, root, model, tint, "write", at, yaw)
			SeatedStudent.make(up, root, model, tint, "hand_up", at, yaw)
		else:
			SeatedStudent.make(stat, root, model, tint, "write", at, yaw)
		# something on the desk: a notebook, and now and then a water bottle
		Kit.box(root, dp + Vector3(0.1 - float(k % 3) * 0.08, 0.755, 0.02), Vector3(0.22, 0.012, 0.16), [Pal.CAMPUS_WHITE, Pal.JASMINE, Pal.TARP_BLUE.lightened(0.3)][k % 3], 0.05 * float(k % 5))
		if k % 3 == 0:
			Kit.cyl(root, dp + Vector3(0.34, 0.8, -0.12), 0.03, 0.12, Pal.TARP_BLUE.lightened(0.2), -1.0, 8)
	# two students chatting by the partition wall at the back, on High and Medium
	var standing: int = [0, 1, 2][q]
	var back: Array = [[-3.6, 1.55, 0.7], [-2.7, 1.6, -0.6]]
	for k in standing:
		var spot: Array = back[k]
		var t2 := {"skin": skins[(k * 2 + 4) % skins.size()], "hair": hairs[(k + 1) % hairs.size()], "top": tops[(k * 4 + 5) % tops.size()], "bottom": bottoms[(k + 2) % bottoms.size()]}
		SeatedStudent.make(stat, root, "male_casual_2" if k == 0 else "female_casual", t2, "stand", o + Vector3(float(spot[0]), 0.0, float(spot[1])), float(spot[2]))
	Batcher.merge_direct(stat)
	Batcher.merge_direct(down)
	Batcher.merge_direct(up)
	up.visible = false
	for g in [stat, down, up]:
		_set_layer(g, LAYER)   # lit by the room's lamps like everything inside
		for c in g.get_children():
			if c is GeometryInstance3D:
				(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # the rooms have no sun shadows
	refs["class_static"] = stat
	refs["class_hands_down"] = down
	refs["class_hands_up"] = up
	# the murmur of a restless class, quiet, only heard in and near this room
	Sfx.spawn_3d(root, o + Vector3(0.0, 1.6, -1.5), "murmur", -17.0, true, 13.0, 4.0)

# ---- people ------------------------------------------------------------------------------------------------
## Students and staff standing about in the rooms, and players on the sports ground. `looks` is Layouts.BG_LOOKS.
static func add_people(root: Node3D, refs: Dictionary, looks: Array, corridor_walkers: bool = true) -> void:
	var q: int = Settings.quality
	var list: Array = refs.get("walkers", [])
	# standing people inside: id, local x, local z, yaw
	var spots: Array = [
		["classrooms", -10.0, -7.0, 0.0], ["classrooms", 10.2, -6.0, 0.4], ["classrooms", -2.0, 5.2, 0.0], ["classrooms", 8.5, 5.2, PI],
		["labs", -7.0, -1.4, PI], ["labs", 7.0, -1.0, 0.5], ["labs", 4.0, 5.0, 3.0],
		["seminar", 0.0, -6.0, PI], ["seminar", -3.0, 6.0, 0.0],
		["library", -3.0, -0.2, 0.3], ["library", 8.2, 2.8, PI * 0.5], ["library", 2.0, 2.0, PI],
		["cafeteria", -4.5, -4.4, PI], ["cafeteria", -1.5, -4.4, PI], ["cafeteria", 1.5, -4.4, PI], ["cafeteria", 6.0, 1.0, 2.0],
	]
	var n: int = [6, 11, spots.size()][q]
	for i in n:
		var s: Array = spots[i]
		var p := Person.new()
		root.add_child(p)
		p.build(looks[(i * 5 + 1) % looks.size()])
		var o := origin(str(s[0]))
		p.position = o + Vector3(float(s[1]), 0.3 if (str(s[0]) == "seminar" and float(s[2]) < -4.6) else 0.0, float(s[2]))   # on the stage, not in it
		p.rotation.y = float(s[3])
		p.walk_amount = 0.0
		p.freeze()
		_room_person(p)
	# a few students walking the classroom corridor, and a game of football on the field
	var oc := origin("classrooms")
	var runners: int = [1, 2, 3][q] if corridor_walkers else 0
	for i in runners:
		var w := Person.new()
		root.add_child(w)
		w.build(looks[(i + 2) % looks.size()])
		var z := oc.z + 5.5 + float(i) * 0.5
		w.position = Vector3(oc.x - 12.0 + float(i) * 8.0, 0.0, z)
		w.walk_amount = 1.0
		_room_person(w)
		list.append({"node": w, "speed": (1.1 if i % 2 == 0 else -1.2), "z": z, "x0": oc.x - 13.0, "x1": oc.x + 13.0})
	var players: int = [4, 7, 10][q]
	for i in players:
		var w2 := Person.new()
		root.add_child(w2)
		var look: Dictionary = (looks[(i * 3) % looks.size()] as Dictionary).duplicate(true)
		look["top"] = Color("c0392b") if i % 2 == 0 else Color("2563b8")
		look["outfit"] = "shirt"
		w2.build(look)
		var lane_z := -16.0 + float(i) * 3.4
		w2.position = Vector3(-60.0 + float(i % 5) * 7.0, 0.0, lane_z)
		w2.walk_amount = 1.0
		list.append({"node": w2, "speed": (2.1 if i % 2 == 0 else -2.4), "z": lane_z, "x0": -95.0, "x1": -37.0})
	var hoopers: int = [2, 4, 6][q]   # a game on the covered court (z is the court's centre line, 34)
	for i in hoopers:
		var w3 := Person.new()
		root.add_child(w3)
		var look3: Dictionary = (looks[(i * 2 + 1) % looks.size()] as Dictionary).duplicate(true)
		look3["top"] = Color("e8873a") if i % 2 == 0 else Color("2f7a8f")
		look3["outfit"] = "shirt"
		w3.build(look3)
		var cz := 30.5 + float(i) * 1.4
		w3.position = Vector3(-66.0 + float(i) * 3.0, 0.0, cz)
		w3.walk_amount = 1.0
		list.append({"node": w3, "speed": (1.8 if i % 2 == 0 else -2.0), "z": cz, "x0": -70.5, "x1": -49.5})
	refs["walkers"] = list
