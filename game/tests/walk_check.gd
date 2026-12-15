extends SceneTree
## Walk check: can the player reach every part of a level?
## Run: xvfb-run -a godot --path game --rendering-method gl_compatibility -s res://tests/walk_check.gd -- <level_id> [out.png]
##
## Tests the player's own capsule (radius 0.32 m, height 1.7 m) at every spot on a 0.2 m
## grid inside the street block, then flood-fills from the spawn point. It prints:
##   - spots where the player fits but can't get to (closed-off pockets),
##   - citizens the player can't walk up to,
## and can save a top-down map: green = reachable, red = fits but can't reach,
## dark = blocked, blue = citizen, white = spawn. Exits with the number of problems.

const STEP := 0.2
var X0 := -26.4
var X1 := 26.4
var Z0 := -7.6
var Z1 := 7.6   # the redesigned KR Market is bigger: set per level below
const MIN_POCKET_CELLS := 6   # ignore specks smaller than ~0.24 m2

var _problems := 0

func _initialize() -> void:
	await process_frame
	await process_frame
	var args := OS.get_cmdline_user_args()
	var level_id: String = args[0] if args.size() > 0 else "krm_l1"
	var out_png: String = args[1] if args.size() > 1 else ""
	if level_id.begins_with("krm_"):
		X0 = -48.0
		X1 = 27.0
		Z0 = -12.0
		Z1 = 23.0
	root.get_node("Settings").tutorial_done = true
	root.get_node("GameState").start_level(level_id)
	var scene: Node = load("res://scenes/level_scene.tscn").instantiate()
	root.add_child(scene)
	for i in 30:
		await process_frame
	if is_instance_valid(scene._intro):
		scene._intro.queue_free()
	for i in 4:
		await physics_frame

	var space: PhysicsDirectSpaceState3D = scene.player.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.7
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.exclude = [scene.player.get_rid()]

	var nx := int((X1 - X0) / STEP) + 1
	var nz := int((Z1 - Z0) / STEP) + 1
	var free := PackedByteArray()
	free.resize(nx * nz)
	for iz in nz:
		for ix in nx:
			var x := X0 + ix * STEP
			var z := Z0 + iz * STEP
			# capsule bottom 0.16 m up: clears the road (0.0) and pavement (0.12), like a step
			q.transform = Transform3D(Basis(), Vector3(x, 0.16 + 0.85, z))
			free[iz * nx + ix] = 1 if space.intersect_shape(q, 1).is_empty() else 0

	var spawn: Vector3 = scene.player.global_position
	var reach := _flood(free, nx, nz, _cell(spawn, nx, nz))
	print("level ", level_id, ": ", _count(free), " free cells, ", _count(reach), " reachable")

	# closed-off pockets
	var seen := PackedByteArray()
	seen.resize(nx * nz)
	for i in nx * nz:
		if free[i] == 1 and reach[i] == 0 and seen[i] == 0:
			var pocket := _flood(free, nx, nz, i)
			var cells := 0
			var lo := Vector2(INF, INF)
			var hi := Vector2(-INF, -INF)
			for k in nx * nz:
				if pocket[k] == 1:
					seen[k] = 1
					cells += 1
					var p := Vector2(X0 + (k % nx) * STEP, Z0 + (k / nx) * STEP)
					lo = lo.min(p)
					hi = hi.max(p)
			if cells >= MIN_POCKET_CELLS:
				_problems += 1
				print("PROBLEM  closed-off area of %.1f m2 at x %.1f..%.1f, z %.1f..%.1f" % [cells * STEP * STEP, lo.x, hi.x, lo.y, hi.y])

	# citizens: is there a reachable spot within talking range (2.2 m) of each one?
	for id in scene.npcs.keys():
		var pos: Vector3 = scene.npcs[id]["node"].global_position
		var ok := false
		if pos.x > 200.0:
			# a citizen inside a campus room (the grid above covers only the street): the room needs an entrance door and the
			# player needs somewhere to stand within talking range
			var has_door2 := false
			for did2 in scene.doors.keys():
				var dd2: Dictionary = scene.doors[did2]["data"]
				if str(dd2.get("room", "")) != "" and absf((dd2["dest"] as Vector3).x - pos.x) < 20.0:
					has_door2 = true
			var standing2 := false
			for ang2 in 12:
				var a2 := TAU * float(ang2) / 12.0
				q.transform = Transform3D(Basis(), pos + Vector3(cos(a2) * 1.5, 0.16 + 0.85, sin(a2) * 1.5))
				if space.intersect_shape(q, 1).is_empty():
					standing2 = true
			if has_door2 and standing2:
				print("ok       citizen ", id, " is inside a room with a door")
			else:
				_problems += 1
				print("PROBLEM  citizen ", id, " in a room: door=", has_door2, " standing room=", standing2)
			continue
		for k in nx * nz:
			if reach[k] == 1 and Vector2(X0 + (k % nx) * STEP - pos.x, Z0 + (k / nx) * STEP - pos.z).length() < 2.2:
				ok = true
				break
		if not ok:
			_problems += 1
			print("PROBLEM  can't walk up to citizen ", id, " at ", pos)
		else:
			print("ok       citizen ", id, " can be reached")

	# stations (E to inspect): is there a reachable spot within inspect range (2.4 m) of each one?
	for sid in scene.stations.keys():
		var sp: Vector3 = scene.stations[sid]["pos"]
		var sok := false
		if sp.x > 200.0:
			# inside a campus room: there must be an entrance door to that room, and standing room beside the station
			var has_door := false
			for did in scene.doors.keys():
				var dd: Dictionary = scene.doors[did]["data"]
				if str(dd.get("room", "")) != "" and absf((dd["dest"] as Vector3).x - sp.x) < 20.0:
					has_door = true
			var standing := false
			for ang in 8:
				var a := TAU * float(ang) / 8.0
				q.transform = Transform3D(Basis(), sp + Vector3(cos(a) * 1.4, 0.16 + 0.85, sin(a) * 1.4))
				if space.intersect_shape(q, 1).is_empty():
					standing = true
			if has_door and standing:
				print("ok       station ", sid, " is inside a room with a door")
			else:
				_problems += 1
				print("PROBLEM  station ", sid, " in a room: door=", has_door, " standing room=", standing)
			continue
		for k in nx * nz:
			if reach[k] == 1 and Vector2(X0 + (k % nx) * STEP - sp.x, Z0 + (k / nx) * STEP - sp.z).length() < 2.4:
				sok = true
				break
		if not sok:
			_problems += 1
			print("PROBLEM  can't walk up to station ", sid, " at ", sp)
		else:
			print("ok       station ", sid, " can be reached")

	if out_png != "":
		var scale := 4
		var img := Image.create(nx * scale, nz * scale, false, Image.FORMAT_RGB8)
		for k in nx * nz:
			var c := Color("1b1b22")
			if reach[k] == 1:
				c = Color("3fa34d")
			elif free[k] == 1:
				c = Color("d23c3c")
			img.fill_rect(Rect2i((k % nx) * scale, (k / nx) * scale, scale, scale), c)
		for id in scene.npcs.keys():
			_dot(img, scene.npcs[id]["node"].global_position, Color("4aa3ff"), nx, nz, scale)
		_dot(img, spawn, Color.WHITE, nx, nz, scale)
		img.save_png(out_png)
		print("map saved to ", out_png)
	print("problems: ", _problems)
	quit(_problems)

func _cell(p: Vector3, nx: int, nz: int) -> int:
	var ix := clampi(int(round((p.x - X0) / STEP)), 0, nx - 1)
	var iz := clampi(int(round((p.z - Z0) / STEP)), 0, nz - 1)
	return iz * nx + ix

func _flood(free: PackedByteArray, nx: int, nz: int, start: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(nx * nz)
	if free[start] == 0:
		return out
	var stack: Array[int] = [start]
	out[start] = 1
	while not stack.is_empty():
		var k: int = stack.pop_back()
		var ix := k % nx
		var iz := k / nx
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var jx: int = ix + d.x
			var jz: int = iz + d.y
			if jx < 0 or jz < 0 or jx >= nx or jz >= nz:
				continue
			var j := jz * nx + jx
			if free[j] == 1 and out[j] == 0:
				out[j] = 1
				stack.append(j)
	return out

func _count(a: PackedByteArray) -> int:
	var n := 0
	for v in a:
		n += v
	return n

func _dot(img: Image, p: Vector3, c: Color, nx: int, nz: int, scale: int) -> void:
	var k := _cell(p, nx, nz)
	img.fill_rect(Rect2i((k % nx) * scale - 4, (k / nx) * scale - 4, 9, 9), c)
