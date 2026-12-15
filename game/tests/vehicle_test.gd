extends SceneTree
## Nobody walks through a vehicle (or any other solid prop).
##  1. every vehicle's solid box covers what you see, so the player cannot step into it;
##  2. the street's walkers, the crowd and the people an event brings in (students, queues, workers)
##     never enter a solid box, not in the quiet street and not after the level's events have put the
##     jam, the van, the bus or the tanker on the road;
##  3. people who stand still are not inside a vehicle, body and all (a vendor may stand behind a stall counter);
##  4. every vehicle an event brings is solid once it has arrived;
##  5. the helper (walk_clear.gd) cuts lines and routes round boxes correctly.
## It plays 60 s of street life, then every event of the level at once for 90 s, and checks each person on
## every frame (the line between two frames too, so a fast step cannot jump over a box).
## Run: xvfb-run -a godot --headless --rendering-method gl_compatibility --path game -s res://tests/vehicle_test.gd -- <level_id>

const PERSON_PATH := "world/person.gd"
const MOVE_R := 0.3         # a walking person: how close its centre may come to a solid box (its body is about 0.6 m across)
const STAND_R := 0.3        # a person standing still: its body must be outside every vehicle (a vendor may stand behind a counter)
const QUIET_S := 60.0       # seconds of street life before the events
const EVENTS_S := 90.0      # seconds the events run
const SCALE := 20.0         # game seconds per real second
var _fails := 0
var _scene: Node
var _prev: Dictionary = {}          # person id -> last position (Vector3)
var _moved: Dictionary = {}         # person id -> true once seen moving
var _hits: Dictionary = {}          # "phase|who|box" -> text, so one bad spot is reported once
var _boxes: Array = []              # every tall solid box of the level
var _walker_ids: Dictionary = {}
var _people_cache: Array = []

func _check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		_fails += 1

# ---- the boxes ---------------------------------------------------------------------------------
func _collect(node: Node, out: Array) -> void:
	for body in node.find_children("*", "StaticBody3D", true, false):
		for c in body.get_children():
			if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
				var cs := c as CollisionShape3D
				var half: Vector3 = (cs.shape as BoxShape3D).size * 0.5
				var gt: Transform3D = cs.global_transform
				if gt.origin.y + half.y < 0.5:
					continue                                  # a floor plate or a low kerb
				if half.x > 30.0 or half.z > 30.0:
					continue                                  # the edge-of-the-world walls
				var par := body.get_parent()
				out.append({"cs": cs, "half": half, "veh": par != null and par.has_meta("half_len")})

func _active(b: Dictionary) -> bool:
	var cs := b["cs"] as CollisionShape3D
	return is_instance_valid(cs) and not cs.disabled and cs.is_visible_in_tree()

func _box_name(b: Dictionary) -> String:
	var cs := b["cs"] as CollisionShape3D
	var half: Vector3 = b["half"]
	return "%s at (%.1f, %.1f) %.1f x %.1f" % ["VEHICLE" if bool(b["veh"]) else "prop", cs.global_position.x, cs.global_position.z, half.x * 2.0, half.z * 2.0]

## The boxes that are solid right now, with what the quick tests need.
func _live_boxes() -> Array:
	var out: Array = []
	for b in _boxes:
		if _active(b):
			var cs := b["cs"] as CollisionShape3D
			var gt: Transform3D = cs.global_transform
			var half: Vector3 = b["half"]
			out.append({"b": b, "inv": gt.affine_inverse(), "half": half, "cx": gt.origin.x, "cz": gt.origin.z,
				"rad2": (half.x * half.x + half.z * half.z), "y0": gt.origin.y - half.y, "y1": gt.origin.y + half.y})
	return out

func _inside(lb: Dictionary, p: Vector3, r: float) -> bool:
	var dx: float = p.x - float(lb["cx"])
	var dz: float = p.z - float(lb["cz"])
	var reach: float = sqrt(float(lb["rad2"])) + r + 0.1
	if dx * dx + dz * dz > reach * reach:
		return false
	if float(lb["y1"]) <= p.y + 0.1 or float(lb["y0"]) >= p.y + 1.6:
		return false
	var l: Vector3 = (lb["inv"] as Transform3D) * p
	var half: Vector3 = lb["half"]
	return absf(l.x) < half.x + r and absf(l.z) < half.z + r

# ---- the people --------------------------------------------------------------------------------
func _people(node: Node, out: Array) -> void:
	var s: Variant = node.get_script()
	if s != null and str((s as Script).resource_path).ends_with(PERSON_PATH):
		out.append(node)
	for c in node.get_children():
		_people(c, out)

## One look at everybody: Person nodes, plus the blank crowd figures if the level has them.
func _sweep(phase: String, live: Array) -> void:
	var seen: Array = []   # [id, label, position]
	for p in _people_cache:
		var pn := p as Node3D
		if is_instance_valid(pn) and pn.is_visible_in_tree() and not (pn.get_parent() is CharacterBody3D):   # the player is stopped by physics
			seen.append([pn.get_instance_id(), "walker" if _walker_ids.has(pn.get_instance_id()) else "person", pn.global_position])
	var crowd: Dictionary = _scene.refs.get("crowd", {})
	if not crowd.is_empty():
		var k := 0
		for pp in crowd["ppl"]:
			if int(pp["kind"]) == 0:
				var q: Vector2 = (pp["base"] as Vector2) + (pp["off"] as Vector2)
				seen.append([-1 - k, "crowd", Vector3(q.x, 0.0, q.y)])
			k += 1
	for e in seen:
		var id: int = e[0]
		var pos: Vector3 = e[2]
		var was: Variant = _prev.get(id)
		_prev[id] = pos
		var moving := was != null and (was as Vector3).distance_to(pos) > 0.002
		if moving:
			_moved[id] = true
		if moving and (was as Vector3).distance_to(pos) < 6.0:
			# the line between the two frames, every 10 cm
			var a: Vector3 = was
			var n := int(ceil(a.distance_to(pos) / 0.1))
			for s in range(1, n + 1):
				_test_point(phase, id, str(e[1]), a.lerp(pos, float(s) / float(n)), MOVE_R, live)
		else:
			# someone standing (or who has stopped) may be behind a counter, but never inside a vehicle
			_test_point(phase, id, str(e[1]) + (" (standing)" if not _moved.has(id) else " (stopped)"), pos, MOVE_R if moving else STAND_R, live, true)

func _test_point(phase: String, id: int, who: String, p: Vector3, r: float, live: Array, vehicles_only: bool = false) -> void:
	for lb in live:
		if vehicles_only and not bool((lb["b"] as Dictionary)["veh"]):
			continue
		if _inside(lb, p, r):
			var key := "%s|%d|%s" % [phase, id, _box_name(lb["b"])]
			if not _hits.has(key):
				_hits[key] = "%s at (%.1f, %.1f) is inside %s" % [who, p.x, p.z, _box_name(lb["b"])]

func _report(phase: String) -> Dictionary:
	var veh := 0
	var prop := 0
	var groups: Dictionary = {}    # "who -> box" -> [count, first text]
	var keys: Array = _hits.keys()
	keys.sort()
	for k in keys:
		if str(k).begins_with(phase + "|"):
			var text := str(_hits[k])
			if text.contains("VEHICLE"):
				veh += 1
			else:
				prop += 1
			var g := text.substr(text.find(" is inside ") + 11)
			var who := text.split(" at (")[0]
			var gk := who + " -> " + g
			if not groups.has(gk):
				groups[gk] = [0, text]
			groups[gk][0] = int(groups[gk][0]) + 1
	var shown := 0
	for gk in groups.keys():
		if shown < 14:
			print("   HIT  [%s] %dx  e.g. %s" % [phase, groups[gk][0], groups[gk][1]])
		shown += 1
	if shown > 14:
		print("   ... and %d more kinds of hit" % (shown - 14))
	return {"veh": veh, "prop": prop}

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run(phase: String, seconds: float) -> void:
	var t := 0.0
	var step := 0
	var xmin := {}
	var xmax := {}
	while t < seconds:
		await process_frame
		t += _scene.get_process_delta_time()   # already scaled by Engine.time_scale
		step += 1
		if step % 20 == 1:
			_people_cache.clear()
			_people(_scene, _people_cache)
			_boxes.clear()
			_collect(_scene, _boxes)     # a van or a tanker may have arrived
		_sweep(phase, _live_boxes())
		for w in _scene.refs.get("walkers", []):
			var id: int = (w["node"] as Node).get_instance_id()
			var x: float = (w["node"] as Node3D).position.x
			xmin[id] = minf(float(xmin.get(id, 1e9)), x)
			xmax[id] = maxf(float(xmax.get(id, -1e9)), x)
	var span := 0.0
	for id in xmin.keys():
		span = maxf(span, float(xmax[id]) - float(xmin[id]))
	print("   [%s] %.0f game seconds in %d frames; the widest walk of any walker covered %.1f m" % [phase, t, step, span])

## The ground footprint of everything you can see (meshes below head height) under `n`.
func _visual_xz(n: Node3D) -> Rect2:
	var r := Rect2()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree():
			continue
		var bb: AABB = m.global_transform * m.get_aabb()
		if bb.end.y < 0.25 or bb.position.y > 1.7:
			continue                                   # shadows and decals; the umbrella over a cart
		var rr := Rect2(bb.position.x, bb.position.z, bb.size.x, bb.size.z)
		r = rr if first else r.merge(rr)
		first = false
	return r

func _initialize() -> void:
	await process_frame
	await process_frame
	var level_id: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "krm_l1"
	var gs: Node = root.get_node("GameState")
	var level: Dictionary = root.get_node("ContentDB").get_level(level_id)
	root.get_node("Settings").tutorial_done = true
	gs.unlocked_levels.assign(["krm_l1"])
	gs.start_level(level_id)

	# ---- 1. every vehicle: the solid box covers what you see -------------------------------------
	var Props: GDScript = load("res://scripts/world/props.gd")
	var holder := Node3D.new()
	root.add_child(holder)
	var makers: Dictionary = {
		"auto": func(n: Node3D) -> Node3D: return Props.auto(n, Vector3.ZERO, 0.0),
		"scooter": func(n: Node3D) -> Node3D: return Props.scooter(n, Vector3.ZERO, 0.0),
		"van": func(n: Node3D) -> Node3D: return Props.van(n, Vector3.ZERO, 0.0),
		"truck": func(n: Node3D) -> Node3D: return Props.truck(n, Vector3.ZERO, 0.0),
		"tanker": func(n: Node3D) -> Node3D: return Props.water_tanker(n, Vector3.ZERO, 0.0),
		"bus": func(n: Node3D) -> Node3D: return Props.bus(n, Vector3.ZERO, 0.0),
		"tempo": func(n: Node3D) -> Node3D: return Props.tempo(n, Vector3.ZERO, 0.0),
		"cart": func(n: Node3D) -> Node3D: return Props.cart(n, Vector3.ZERO, 0.0),
	}
	if level_id == "krm_l1":
		for name in makers.keys():
			var v: Node3D = (makers[name] as Callable).call(holder)
			var vis := _visual_xz(v)
			var cov := Rect2()
			var got := false
			for body in v.get_children():
				if body is StaticBody3D:
					for c in body.get_children():
						if c is CollisionShape3D:
							var h: Vector3 = ((c as CollisionShape3D).shape as BoxShape3D).size * 0.5
							var o: Vector3 = (c as CollisionShape3D).global_position
							var rr := Rect2(o.x - h.x, o.z - h.z, h.x * 2.0, h.z * 2.0)
							cov = rr if not got else cov.merge(rr)
							got = true
			var over := 0.0
			if got:
				over = maxf(maxf(cov.position.x - vis.position.x, vis.end.x - cov.end.x), maxf(cov.position.y - vis.position.y, vis.end.y - cov.end.y))
			print("   %-8s you see x %.2f..%.2f z %.2f..%.2f | solid x %.2f..%.2f z %.2f..%.2f | not covered: %.2f m" % [name, vis.position.x, vis.end.x, vis.position.y, vis.end.y, cov.position.x, cov.end.x, cov.position.y, cov.end.y, maxf(over, 0.0)])
			_check(got and over <= 0.3, "%s: the solid box covers what you see (%.2f m not covered, limit 0.30)" % [name, maxf(over, 0.0)])
	holder.queue_free()

	# ---- 5. the helper -------------------------------------------------------------------------------
	var WC: GDScript = load("res://scripts/world/walk_clear.gd")
	var yawed: Dictionary = WC.from_shape(Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3(0.0, 1.0, 0.0)), Vector3(1.0, 1.0, 0.5))
	var plain: Dictionary = WC.from_shape(Transform3D(Basis.IDENTITY, Vector3(10.0, 1.0, 0.0)), Vector3(1.0, 1.0, 1.0))
	var kerb: Dictionary = WC.from_shape(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 0.0)), Vector3(5.0, 0.1, 5.0))
	_check(kerb.is_empty(), "helper: a low kerb is not an obstacle")
	var bx: Array = [plain]
	var cut: Vector2 = WC.blocked_x(plain, 0.0, 0.4)
	_check(absf(cut.x - 8.6) < 0.01 and absf(cut.y - 11.4) < 0.01, "helper: a line through a box is cut %.2f..%.2f (8.6..11.4)" % [cut.x, cut.y])
	_check(WC.blocked_x(plain, 3.0, 0.4).x > WC.blocked_x(plain, 3.0, 0.4).y, "helper: a line beside the box is not cut")
	var span: Vector2 = WC.free_span(bx, 0.0, -5.0, 25.0, 0.0)
	_check(absf(span.x + 5.0) < 0.01 and absf(span.y - 8.6) < 0.01, "helper: the free stretch holding the walker ends short of the box")
	var span2: Vector2 = WC.free_span(bx, 0.0, -5.0, 25.0, 20.0)
	_check(absf(span2.x - 11.4) < 0.01 and absf(span2.y - 25.0) < 0.01, "helper: the stretch on the far side starts after the box")
	var yb: Array = [yawed]
	var ycut: Vector2 = WC.blocked_x(yawed, 0.0, 0.0)
	_check(ycut.x < -0.5 and ycut.y > 0.5, "helper: a turned box cuts a line too (%.2f..%.2f)" % [ycut.x, ycut.y])
	var route: Array = WC.route(bx, Vector2(0.0, 0.0), Vector2(20.0, 0.0))
	var ok := true
	var prev := Vector2(0.0, 0.0)
	for q in route:
		if WC._seg_hit(plain, prev, q, 0.3) >= 0.0:
			ok = false
		prev = q
	_check(route.size() >= 2 and ok and route[route.size() - 1] == Vector2(20.0, 0.0), "helper: the route round a box has %d legs, none through it" % route.size())
	var pushed: Vector2 = WC.push_out(bx, Vector2(10.2, 0.1))
	_check(not WC.inside(bx, pushed, 0.39), "helper: someone inside a box is moved out to (%.2f, %.2f)" % [pushed.x, pushed.y])
	var route2: Array = WC.route(yb, Vector2(-4.0, -4.0), Vector2(4.0, 4.0))
	var ok2 := true
	prev = Vector2(-4.0, -4.0)
	for q in route2:
		if WC._seg_hit(yawed, prev, q, 0.3) >= 0.0:
			ok2 = false
		prev = q
	_check(ok2, "helper: the route round a turned box has %d legs, none through it" % route2.size())

	# ---- the level ------------------------------------------------------------------------------
	_scene = load("res://scenes/level_scene.tscn").instantiate()
	root.add_child(_scene)
	await _frames(30)
	_scene._intro.queue_free()
	_scene._hud_root.visible = false
	_scene.tutorial.visible = false
	_scene.player.enabled = false
	var refs: Dictionary = _scene.refs
	_collect(_scene, _boxes)
	var n_veh := 0
	for b in _boxes:
		if bool(b["veh"]):
			n_veh += 1
	print("   %d solid boxes (%d of them vehicles), %d background walkers, %d crowd figures" % [_boxes.size(), n_veh, (refs.get("walkers", []) as Array).size(), (refs.get("crowd", {"ppl": []})["ppl"] as Array).size()])
	for w in refs.get("walkers", []):
		_walker_ids[(w["node"] as Node).get_instance_id()] = true

	Engine.max_fps = 60
	Engine.time_scale = SCALE
	# 2. the quiet street
	_people_cache.clear()
	_people(_scene, _people_cache)
	_sweep("start", _live_boxes())
	var r0 := _report("start")
	_check(r0["veh"] + r0["prop"] == 0, "%s: at the start nobody stands inside a solid box (%d)" % [level_id, r0["veh"] + r0["prop"]])
	await _run("quiet", QUIET_S)
	var r1 := _report("quiet")
	_check(r1["veh"] == 0, "%s: walkers keep out of vehicles in the quiet street (%d bad spots)" % [level_id, r1["veh"]])
	_check(r1["prop"] == 0, "%s: walkers keep out of stalls and other props in the quiet street (%d bad spots)" % [level_id, r1["prop"]])

	# 3. the level's own events: its clock fires them (we jump the clock to just before the first one)
	var evs: Array = _scene.events
	var first_at := 1.0e9
	var last_at := 0.0
	for ev in evs:
		first_at = minf(first_at, float(ev["at"]))
		last_at = maxf(last_at, float(ev["at"]))
	if _scene.elapsed < first_at - 1.0:
		_scene.elapsed = first_at - 1.0
	print("   events at %s s" % str(evs.map(func(e: Dictionary) -> String: return "%s@%d" % [e["effect"], int(e["at"])])))
	await _run("events", (last_at - first_at) + 80.0)
	var r2 := _report("events")
	_check(r2["veh"] == 0, "%s: nobody walks through a vehicle while the events play (%d bad spots)" % [level_id, r2["veh"]])
	_check(r2["prop"] == 0, "%s: nobody walks through a stall or other prop while the events play (%d bad spots)" % [level_id, r2["prop"]])
	var fired := 0
	for ev in evs:
		if bool(ev["fired"]):
			fired += 1
	_check(fired == evs.size(), "%s: every event of the level happened (%d of %d)" % [level_id, fired, evs.size()])
	Engine.time_scale = 1.0

	# 4. what arrived is solid
	for key in ["jam", "van", "college_bus", "tanker"]:
		var node: Variant = refs.get(key)
		if node == null or not is_instance_valid(node):
			continue
		var cnt := 0
		var on := 0
		for b in _boxes:
			var cs := b["cs"] as CollisionShape3D
			if is_instance_valid(cs) and (node as Node).is_ancestor_of(cs):
				cnt += 1
				if not cs.disabled:
					on += 1
		print("   %s: %d solid boxes of %d" % [key, on, cnt])
		_check(cnt > 0 and on == cnt, "%s: every box of the %s is solid once it has arrived (%d of %d)" % [level_id, key, on, cnt])
	print("RESULT fails=%d" % _fails)
	quit(1 if _fails > 0 else 0)
