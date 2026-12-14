extends SceneTree
## Walkability + contract check for a level layout (default krm_l1). The project has no navigation mesh, so this
## measures the real thing: it asks the physics engine, cell by cell, where a 0.32 m player capsule fits and where a
## 1.0 m radius body (a 2 m wide lane) fits, floods outward from the spawn, and then checks every contract.
##
##   <godot> --path game -s res://tools/layout_check.gd -- [label] [level]
##   (run it under xvfb + lavapipe or on a GPU: the physics world needs a few real frames)
## Writes docs/shots/<label>/walkgrid.png (green = reachable by a 2 m body, yellow = only the player capsule,
## red = open but cut off, dark = solid; white = spawn, blue = NPCs, magenta = evidence/targets) and prints
## PASS/FAIL lines. Exit code = number of failures.

const LEVEL_SCENE := "res://scenes/level_scene.tscn"
const CELL := 0.5
const X0 := -49.0
const X1 := 28.0
const Z0 := -21.0
const Z1 := 31.0
const TALK_RANGE := 3.7

var _space: PhysicsDirectSpaceState3D
var _nx := 0
var _nz := 0
var _fails := 0
var _exclude: Array[RID] = []

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var label: String = args[0] if args.size() > 0 else "layout"
	var level_id: String = args[1] if args.size() > 1 else "krm_l1"
	root.get_node("GameState").start_level(level_id)
	var scene := (load(LEVEL_SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	for i in 4:
		await physics_frame
	await process_frame
	_space = root.get_world_3d().direct_space_state
	_exclude = [scene.player.get_rid()]   # the player's own body must not block its own spawn test
	_nx = int((X1 - X0) / CELL)
	_nz = int((Z1 - Z0) / CELL)

	var free_player := _free_grid(0.32, 1.7)
	var free_wide := _free_grid(1.0, 2.2)
	var spawn: Vector3 = scene.player.global_position
	var reach_player := _flood(free_player, spawn)
	var reach_wide := _flood(free_wide, spawn)

	print("GRID %dx%d cells of %.1f m; spawn (%.1f, %.1f)" % [_nx, _nz, CELL, spawn.x, spawn.z])
	print("CELLS  free(player)=%d reachable(player)=%d | free(2m)=%d reachable(2m)=%d" % [_count(free_player), _count(reach_player), _count(free_wide), _count(reach_wide)])
	_check(_cell_ok(free_player, spawn), "spawn is on open ground (player capsule)")
	_check(_cell_ok(free_wide, spawn), "spawn has 2 m of room around it")

	# every NPC can be walked up to within talk range
	var targets: Array = []
	for id in scene.npcs.keys():
		var p: Vector3 = (scene.npcs[id]["node"] as Node3D).global_position
		targets.append({"name": "NPC " + str(id), "pos": p, "color": Color(0.2, 0.5, 1.0)})
		_check(_reaches(reach_player, p, TALK_RANGE - 0.3), "NPC %s is reachable and within talk range (%.1f m)" % [id, TALK_RANGE])
	# each level's visible evidence, and the places the demo route must reach with a 2 m wide body
	for e in _evidence(level_id):
		targets.append({"name": e["name"], "pos": e["pos"], "color": Color(1.0, 0.2, 0.9)})
		_check(_reaches(reach_player, e["pos"], 5.0), "evidence '%s' can be reached to within 5 m" % e["name"])
	for r in _route(level_id):
		targets.append({"name": r["name"], "pos": r["pos"], "color": Color(1.0, 0.7, 0.1)})
		_check(_reaches(reach_wide, r["pos"], 1.6), "route: %s is reachable with a 2 m wide body (within 1.6 m of the point)" % r["name"])
	# the world must be closed: no reachable cell near the edge of the grid
	var leak := 0
	for ix in _nx:
		for iz in _nz:
			if reach_player[iz * _nx + ix] and (ix < 2 or iz < 2 or ix >= _nx - 2 or iz >= _nz - 2):
				leak += 1
	_check(leak == 0, "world is closed (%d reachable cells at the grid edge)" % leak)
	# the objects each level's timed events need
	match level_id:
		"krm_l3":
			_check(scene.refs.has("flood") and scene.refs.has("spill"), "the pool box and the hidden spill group exist for the heap events")
		_:
			_check(scene.refs.has("flood") and scene.refs.has("jam"), "flood water and the jam group exist for the road/lane events")
	var open_not_reached := _count(free_player) - _count(reach_player)
	print("INFO   open cells cut off from the spawn: %d (%.1f%% of open space)" % [open_not_reached, 100.0 * open_not_reached / maxf(1.0, _count(free_player))])

	_save_png(label, free_player, free_wide, reach_player, reach_wide, spawn, targets)
	print("RESULT %s" % ("ALL PASS" if _fails == 0 else "%d FAIL" % _fails))
	quit(_fails)

const GATE_X := -14.0

func _evidence(level_id: String) -> Array:
	match level_id:
		"krm_l2":
			return [{"name": "tempo in the service lane", "pos": Vector3(17.5, 0, -2.4)}, {"name": "shut basement parking", "pos": Vector3(13.0, 0, 5.4)}, {"name": "bus stop", "pos": Vector3(0.5, 0, 6.9)}, {"name": "standing queue", "pos": Vector3(19.0, 0, 0.0)}]
		"krm_l3":
			return [{"name": "waste heap", "pos": Vector3(9.0, 0, -4.5)}, {"name": "clogged drain", "pos": Vector3(10.9, 0, -3.0)}, {"name": "garbage truck", "pos": Vector3(18.5, 0, -2.0)}, {"name": "spill area", "pos": Vector3(9.0, 0, -2.4)}]
		_:
			return [{"name": "waste heap", "pos": Vector3(-12.0, 0, -9.2)}, {"name": "clogged drain", "pos": Vector3(-12.2, 0, -9.3)}]

func _route(level_id: String) -> Array:
	var street_x := 6.0 if level_id == "krm_l2" else 12.0   # level 2's queue fills the lane east of x 14 by design
	return [
		{"name": "approach street", "pos": Vector3(street_x, 0, 0.0)},
		{"name": "plaza centre", "pos": Vector3(-8.0, 0, 0.0)},
		{"name": "gate arch (3.6 m)", "pos": Vector3(GATE_X, 0, 0.0)},
		{"name": "hall interior", "pos": Vector3(-32.0, 0, 0.0)},
		{"name": "flower market under the flyover", "pos": Vector3(-20.0, 0, 10.5)},
	]

# ---- grid ------------------------------------------------------------------------------------------------------------
func _free_grid(radius: float, height: float) -> PackedByteArray:
	var g := PackedByteArray()
	g.resize(_nx * _nz)
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = height
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collide_with_bodies = true
	q.collide_with_areas = false
	q.exclude = _exclude
	for iz in _nz:
		for ix in _nx:
			var c := _centre(ix, iz)
			q.transform = Transform3D(Basis(), Vector3(c.x, 0.05 + height * 0.5, c.z))
			g[iz * _nx + ix] = 0 if _space.intersect_shape(q, 1).size() > 0 else 1
	return g

func _centre(ix: int, iz: int) -> Vector3:
	return Vector3(X0 + (ix + 0.5) * CELL, 0.0, Z0 + (iz + 0.5) * CELL)

func _index(p: Vector3) -> Vector2i:
	return Vector2i(int((p.x - X0) / CELL), int((p.z - Z0) / CELL))

func _cell_ok(g: PackedByteArray, p: Vector3) -> bool:
	var c := _index(p)
	return c.x >= 0 and c.y >= 0 and c.x < _nx and c.y < _nz and g[c.y * _nx + c.x] != 0

## Flood fill (4-connected) from the cell nearest the spawn. Returns 1 for reachable cells.
func _flood(free: PackedByteArray, from: Vector3) -> PackedByteArray:
	var seen := PackedByteArray()
	seen.resize(_nx * _nz)
	var start := _index(from)
	# if the exact cell is blocked for this body size, search a small neighbourhood for the nearest free one
	var s := Vector2i(-1, -1)
	for r in 6:
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var c := start + Vector2i(dx, dz)
				if c.x >= 0 and c.y >= 0 and c.x < _nx and c.y < _nz and free[c.y * _nx + c.x] != 0:
					s = c
					break
			if s.x >= 0:
				break
		if s.x >= 0:
			break
	if s.x < 0:
		return seen
	var stack: Array[Vector2i] = [s]
	seen[s.y * _nx + s.x] = 1
	while not stack.is_empty():
		var c: Vector2i = stack.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if n.x < 0 or n.y < 0 or n.x >= _nx or n.y >= _nz:
				continue
			var i := n.y * _nx + n.x
			if seen[i] == 0 and free[i] != 0:
				seen[i] = 1
				stack.append(n)
	return seen

func _reaches(reach: PackedByteArray, p: Vector3, dist: float) -> bool:
	var rc := int(ceil(dist / CELL))
	var c := _index(p)
	for dz in range(-rc, rc + 1):
		for dx in range(-rc, rc + 1):
			var n := c + Vector2i(dx, dz)
			if n.x < 0 or n.y < 0 or n.x >= _nx or n.y >= _nz:
				continue
			if reach[n.y * _nx + n.x] != 0 and _centre(n.x, n.y).distance_to(Vector3(p.x, 0, p.z)) <= dist:
				return true
	return false

func _count(g: PackedByteArray) -> int:
	var n := 0
	for v in g:
		if v != 0:
			n += 1
	return n

func _check(ok: bool, msg: String) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", msg])
	if not ok:
		_fails += 1

func _save_png(label: String, free_p: PackedByteArray, free_w: PackedByteArray, reach_p: PackedByteArray, reach_w: PackedByteArray, spawn: Vector3, targets: Array) -> void:
	var px := 8
	var img := Image.create(_nx * px, _nz * px, false, Image.FORMAT_RGB8)
	img.fill(Color(0.12, 0.12, 0.14))
	for iz in _nz:
		for ix in _nx:
			var i := iz * _nx + ix
			var col := Color(0.12, 0.12, 0.14)
			if reach_w[i] != 0:
				col = Color(0.25, 0.7, 0.35)
			elif reach_p[i] != 0:
				col = Color(0.85, 0.75, 0.2)
			elif free_p[i] != 0:
				col = Color(0.75, 0.2, 0.2)
			img.fill_rect(Rect2i(ix * px, iz * px, px, px), col)
	var mark := func(p: Vector3, c: Color, r: int) -> void:
		var cell := _index(p)
		img.fill_rect(Rect2i(cell.x * px - r, cell.y * px - r, px + 2 * r, px + 2 * r), c)
	mark.call(spawn, Color.WHITE, 4)
	for t in targets:
		mark.call(t["pos"], t["color"], 2)
	var dir := ProjectSettings.globalize_path("res://").path_join("../docs/shots/" + label).simplify_path()
	DirAccess.make_dir_recursive_absolute(dir)
	img.save_png(dir.path_join("walkgrid.png"))
	print("SAVED  %s" % dir.path_join("walkgrid.png"))
