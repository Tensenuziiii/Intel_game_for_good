extends RefCounted
## Before / after for the street. Everything is built in GDScript from flat-coloured primitives.
##
## A level file lists `world_effects`: for each hidden need, which named prop groups to hide and
## show when that need is MET (names are listed in contracts/world_props.json). This file:
##   * keeps the registry of named groups (`refs["fx_groups"]`; a few come from refs the street and
##     weather code already own, see ALIASES),
##   * builds the "after" groups (clean drain, bins, loading bay...) hidden, merged into a few meshes,
##   * plays the transformation when a plan is submitted: a short camera sweep to each met need, its
##     props swap, traffic eases, the sound changes, and a one-line caption says what changed.
## Nothing here touches the score. It only reads which needs were met.

const Kit := preload("res://scripts/world/kit.gd")
const Props := preload("res://scripts/world/props.gd")
const Batcher := preload("res://scripts/world/batcher.gd")
const Weather := preload("res://scripts/world/weather.gd")
const PERSON := "res://scripts/world/person.gd"

## group name -> key in `refs` that the street / weather code already fills
const ALIASES := {
	"street_flood_water": "flood",
	"evening_jam_corner": "jam",
	"road_spill": "spill",
	"manhole_pool": "pool",
	"period_crowd": "period_crowd",
	"lunch_queue": "lunch_queue",
	"net_warnings": "net_warn",
	"overflow_trash": "overflow_trash",
	"staggered_timetable_lamp": "fix_timetable",
	"campus_access_points": "fix_aps",
	"second_food_counter": "counter2_open",
	"sorting_bins": "fix_bins",
}
## made by events while the level runs, so they may not exist yet when the world is built
const DYNAMIC := ["period_crowd", "lunch_queue"]
## text on a sign that changes when a need is met: level -> requirement -> [refs key, new text]
const LABELS_AFTER := {
	"cmr_l1": {"r1": ["timetable_label", "TIMETABLE\nA 10:50   B 11:00\nC 11:10   LABS 11:20"]},
}

## set by the level scene when the player presses a key or clicks during the sweep
static var skip := false
## tests that want the real timings turn this on; a headless run (no screen) otherwise plays at 1/50 speed
static var real_time := false

static func _k() -> float:
	return 1.0 if (real_time or DisplayServer.get_name() != "headless") else 0.02

# ---- registry ----------------------------------------------------------------------------------
static func group(root: Node, refs: Dictionary, name: String) -> Node3D:
	var g := Node3D.new()
	g.name = "Fx_" + name
	root.add_child(g)
	if not refs.has("fx_groups"):
		refs["fx_groups"] = {}
	(refs["fx_groups"] as Dictionary)[name] = g
	return g

## Every Node3D behind a group name (a group node, a list of people, or a ref the weather code owns).
static func nodes(refs: Dictionary, name: String) -> Array:
	var out: Array = []
	var v: Variant = (refs.get("fx_groups", {}) as Dictionary).get(name)
	if v == null and ALIASES.has(name):
		v = refs.get(ALIASES[name])
	_flatten(v, out)
	return out

static func _flatten(v: Variant, out: Array) -> void:
	if v is Node3D and is_instance_valid(v):
		out.append(v)
	elif v is Array:
		for i in v:
			_flatten(i, out)

## True if the name is a group the level can have (built, owned by weather code, or made by an event).
static func is_known(refs: Dictionary, name: String) -> bool:
	if (refs.get("fx_groups", {}) as Dictionary).has(name):
		return true
	if name in DYNAMIC:
		return true
	return ALIASES.has(name) and refs.has(ALIASES[name])

static func effects_for(level: Dictionary, met_ids: Array) -> Array:
	var out: Array = []
	for e in level.get("world_effects", []):
		if str((e as Dictionary).get("requirement", "")) in met_ids:
			out.append(e)
	return out

# ---- build -------------------------------------------------------------------------------------
## Call after Layouts.build and before Batcher.merge_static(world, refs).
static func build_after(level_id: String, root: Node3D, refs: Dictionary) -> void:
	match level_id:
		"krm_l1": _after_krm_l1(root, refs)
		"krm_l2": _after_krm_l2(root, refs)
		"krm_l3": _after_krm_l3(root, refs)
		"cmr_l2": _after_cmr_l2(root, refs)
		"spr_l1": _after_spr_l1(root, refs)

## Merge each group into a few meshes and hide the ones that only exist "after".
static func seal(level: Dictionary, refs: Dictionary) -> void:
	var after_names: Dictionary = {}
	for e in level.get("world_effects", []):
		for n in (e as Dictionary).get("show_props", []):
			after_names[str(n)] = true
	for name in (refs.get("fx_groups", {}) as Dictionary).keys():
		var g: Node3D = refs["fx_groups"][name]
		Batcher.merge_static(g)
		if after_names.has(name):
			g.visible = false
			Kit.set_solid(g, false)

## Taken lazily, just before a node is first changed, so it is the street as it was when the plan
## was submitted (the flood, jam and crowds the events made are part of it).
static func _remember(n: Node3D) -> void:
	if n == null or n.has_meta("fx_vis0"):
		return
	n.set_meta("fx_vis0", n.visible)
	n.set_meta("fx_pos0", n.position)
	n.set_meta("fx_scale0", n.scale)

## Put every group back the way the level started (before a new submission).
static func reset(level_id: String, refs: Dictionary) -> void:
	var seen: Dictionary = {}
	var all: Array = []
	for name in ALIASES.keys():
		all.append_array(nodes(refs, name))
	for name in (refs.get("fx_groups", {}) as Dictionary).keys():
		all.append(refs["fx_groups"][name])
	var jam: Node3D = refs.get("jam")
	if jam != null:
		all.append_array(jam.get_children())
	for n in all:
		if seen.has(n) or not is_instance_valid(n):
			continue
		seen[n] = true
		var nd := n as Node3D
		if nd.has_meta("fx_vis0"):
			nd.visible = bool(nd.get_meta("fx_vis0"))
			nd.position = nd.get_meta("fx_pos0")
			nd.scale = nd.get_meta("fx_scale0")
			Kit.set_solid(nd, nd.visible)
	for req in (LABELS_AFTER.get(level_id, {}) as Dictionary).keys():
		var pair: Array = LABELS_AFTER[level_id][req]
		var lbl: Label3D = refs.get(pair[0])
		if lbl != null and lbl.has_meta("fx_text0"):
			lbl.text = str(lbl.get_meta("fx_text0"))

# ---- applying -----------------------------------------------------------------------------------
## Every met need's changes at once, no animation (tests, screenshots).
static func apply_instant(level_id: String, refs: Dictionary, met_ids: Array) -> void:
	var level: Dictionary = ContentDB.get_level(level_id)
	reset(level_id, refs)
	for e in effects_for(level, met_ids):
		_apply(null, level_id, refs, e as Dictionary, true)

static func _apply(scene: Node, level_id: String, refs: Dictionary, e: Dictionary, instant: bool) -> void:
	for name in e.get("hide_props", []):
		for n in nodes(refs, str(name)):
			_hide(scene, n as Node3D, instant)
	for name in e.get("show_props", []):
		for n in nodes(refs, str(name)):
			_show(scene, n as Node3D, instant)
	_traffic(scene, refs, str(e.get("traffic_flow", "unchanged")), instant)
	var pair: Variant = (LABELS_AFTER.get(level_id, {}) as Dictionary).get(str(e.get("requirement", "")))
	if pair is Array:
		var lbl: Label3D = refs.get(pair[0])
		if lbl != null:
			if not lbl.has_meta("fx_text0"):
				lbl.set_meta("fx_text0", lbl.text)
			lbl.text = str(pair[1])

static func _hide(scene: Node, n: Node3D, instant: bool) -> void:
	_remember(n)
	if not n.visible:
		return
	Kit.set_solid(n, false)
	if instant or scene == null or _is_person(n):
		n.visible = false
		return
	var tw := scene.create_tween()
	tw.tween_property(n, "scale", n.scale * 0.05, 0.5 * _k()).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: n.visible = false)

static func _show(scene: Node, n: Node3D, instant: bool) -> void:
	_remember(n)
	if n.visible and not instant:
		return
	var target: Vector3 = n.get_meta("fx_scale0", Vector3.ONE) if n.has_meta("fx_scale0") else Vector3.ONE
	n.visible = true
	Kit.set_solid(n, true)
	if instant or scene == null:
		n.scale = target
		return
	n.scale = target * 0.05
	var tw := scene.create_tween()
	tw.tween_property(n, "scale", target, 0.6 * _k()).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

static func _is_person(n: Node) -> bool:
	var sc: Script = n.get_script()
	return sc != null and sc.resource_path == PERSON

static func _traffic(scene: Node, refs: Dictionary, flow: String, instant: bool) -> void:
	var jam: Node3D = refs.get("jam")
	if jam == null or not jam.visible or flow == "unchanged":
		return
	_remember(jam)
	for c in jam.get_children():
		_remember(c as Node3D)
	if flow == "easing":
		var i := 0
		for c in jam.get_children():
			if i % 2 == 1 and c is Node3D:
				(c as Node3D).visible = false
			i += 1
		return
	# smooth: the queue drives off down the road
	Kit.set_solid(jam, false)
	if instant or scene == null:
		jam.visible = false
		return
	var tw := scene.create_tween()
	tw.tween_property(jam, "position:x", jam.position.x + 45.0, 1.6 * _k()).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: jam.visible = false)

## The sound after a need is met. `horns_muted` is read by the level scene's horn timer.
static func _audio(scene: Node, refs: Dictionary, mood: String) -> void:
	match mood:
		"horns_off":
			if scene != null:
				scene.set("horns_muted", true)
		"rain_off":
			if scene != null:
				Weather.rain_on(scene, refs, false, 3.0)
		"murmur_up":
			Sfx.market(true, -10.0)
		"chime_up":
			Sfx.play("success", -10.0)

# ---- the sweep ----------------------------------------------------------------------------------
## Camera pose that looks at world point `focus` (x, z) from the street side.
static func vantage(focus: Vector2) -> Dictionary:
	var side := 1.0 if focus.y < 0.0 else -1.0
	return {"pos": Vector3(focus.x - 2.5, 3.8, focus.y + side * 8.5), "target": Vector3(focus.x, 0.9, focus.y)}

static func _wait(scene: Node, seconds: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not skip and float(Time.get_ticks_msec() - t0) / 1000.0 < seconds * _k():
		await scene.get_tree().process_frame

static func _sweep(scene: Node, cam: Camera3D, from_pos: Vector3, from_target: Vector3, to: Dictionary, seconds: float) -> void:
	if skip:
		cam.look_at_from_position(to["pos"], to["target"], Vector3.UP)
		return
	var step := func(t: float) -> void:
		cam.look_at_from_position(from_pos.lerp(to["pos"], t), from_target.lerp(to["target"], t), Vector3.UP)
	var tw := scene.create_tween()
	var mt := tw.tween_method(step, 0.0, 1.0, seconds * _k())
	mt.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	while tw.is_running() and not skip:
		await scene.get_tree().process_frame
	if skip:
		tw.custom_step(100.0)
		cam.look_at_from_position(to["pos"], to["target"], Vector3.UP)

## Plays the whole transformation for the needs this plan met. Returns when it is over.
static func play(scene: Node3D, level: Dictionary, refs: Dictionary, met_ids: Array) -> void:
	skip = false
	var level_id := str(level.get("id", ""))
	reset(level_id, refs)
	var effects := effects_for(level, met_ids)
	if effects.is_empty():
		return
	var player: Node = scene.get("player")
	var prev: Camera3D = player.get("cam") if player != null else null
	var cam := Camera3D.new()
	cam.fov = 62.0
	scene.add_child(cam)
	var pos: Vector3 = prev.global_position if prev != null else Vector3(-20, 2.5, 6)
	var target: Vector3 = pos + (-prev.global_transform.basis.z * 10.0 if prev != null else Vector3(10, 0, 0))
	cam.look_at_from_position(pos, target, Vector3.UP)
	cam.make_current()

	var layer := CanvasLayer.new()
	layer.layer = 30
	scene.add_child(layer)
	var caption := UI.panel(Color(0.04, 0.07, 0.13, 0.9), UI.TEAL, 14, 2, 14)
	caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	caption.offset_left = -380
	caption.offset_right = 380
	caption.offset_top = -150
	caption.offset_bottom = -60
	caption.grow_vertical = Control.GROW_DIRECTION_BEGIN
	caption.modulate.a = 0.0
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cap_label := UI.label("", 21, UI.JASMINE, true)
	cap_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.add_child(cap_label)
	layer.add_child(caption)
	var hint := UI.label("Press any key to skip", 14, Color(1, 1, 1, 0.6))
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.position = Vector2(-220, -34)
	layer.add_child(hint)

	for e in effects:
		var ed := e as Dictionary
		var f: Array = ed.get("focus", [0.0, 0.0])
		await _sweep(scene, cam, cam.global_position, cam.global_position + (-cam.global_transform.basis.z * 10.0),
			vantage(Vector2(float(f[0]), float(f[1]))), 0.9)
		cap_label.text = str(ed.get("caption", ""))
		var tin := scene.create_tween()
		tin.tween_property(caption, "modulate:a", 1.0, 0.25 * _k())
		_apply(scene, level_id, refs, ed, false)
		_audio(scene, refs, str(ed.get("audio", "")))
		await _wait(scene, 1.8)
		var tout := scene.create_tween()
		tout.tween_property(caption, "modulate:a", 0.0, 0.2 * _k())
	# back to where the player stands
	if prev != null:
		var back := {"pos": prev.global_position, "target": prev.global_position + (-prev.global_transform.basis.z * 10.0)}
		await _sweep(scene, cam, cam.global_position, cam.global_position + (-cam.global_transform.basis.z * 10.0), back, 0.7)
		prev.make_current()
	cam.queue_free()
	layer.queue_free()
	skip = false

# ---- the "after" groups ------------------------------------------------------------------------
static func _sign(parent: Node, pos: Vector3, size: Vector2, text: String, font: int, back: Color, fore: Color, yaw: float, posts: bool = true) -> void:
	if posts:
		for sx in [-1.0, 1.0]:
			Kit.box(parent, Vector3(pos.x + sx * (size.x * 0.5 - 0.08), pos.y * 0.5, pos.z), Vector3(0.06, pos.y, 0.06), Color("5a606c"))
	Kit.box(parent, pos, Vector3(size.x, size.y, 0.06), back, yaw)
	var face := 0.04 if yaw == 0.0 else -0.04
	Kit.label3d(parent, Vector3(pos.x, pos.y, pos.z + face), text, font, fore, yaw, 0.011)

static func _outline(parent: Node, centre: Vector3, size: Vector2, c: Color) -> void:
	var t := 0.1
	Kit.box(parent, centre + Vector3(0, 0, -size.y * 0.5), Vector3(size.x, 0.012, t), c)
	Kit.box(parent, centre + Vector3(0, 0, size.y * 0.5), Vector3(size.x, 0.012, t), c)
	Kit.box(parent, centre + Vector3(-size.x * 0.5, 0, 0), Vector3(t, 0.012, size.y), c)
	Kit.box(parent, centre + Vector3(size.x * 0.5, 0, 0), Vector3(t, 0.012, size.y), c)

static func _after_krm_l1(root: Node3D, refs: Dictionary) -> void:
	Props.drain_grate(group(root, refs, "cleared_wall_drain"), Vector3(-12.2, 0.005, -9.3), 1.3, 0.0, false)
	var bins := group(root, refs, "vendor_bin_row")
	var cols: Array[Color] = [Color("2f8f5f"), Color("2f6fb0"), Color("b8452f")]
	for i in 3:
		Props.bin(bins, Vector3(-8.4 + float(i) * 0.9, 0.0, -9.0), 0.0, cols[i])
	_sign(bins, Vector3(-7.5, 2.1, -9.6), Vector2(2.2, 0.7), "WASTE PICKUP\n7 PM DAILY", 30, Color("1f5f48"), Color("fff4d9"), 0.0, false)
	var board := group(root, refs, "monsoon_check_board")
	_sign(board, Vector3(-6.0, 2.1, -8.6), Vector2(2.6, 1.0), "DRAINS CHECKED\nMONSOON READY", 34, Color("1f4f8f"), Color("fff4d9"), 0.0)

static func _after_krm_l2(root: Node3D, refs: Dictionary) -> void:
	var bay := group(root, refs, "loading_bay_markings")
	_outline(bay, Vector3(-8.0, 0.14, -5.3), Vector2(4.2, 2.2), Color("f2c230"))
	Kit.box(bay, Vector3(-8.0, 0.14, -5.3), Vector3(3.9, 0.01, 1.9), Color("5a6a82"))
	_sign(bay, Vector3(-10.3, 2.2, -4.4), Vector2(1.8, 0.8), "LOADING BAY\nOFF THE ROAD", 28, Color("1f4f8f"), Color("fff4d9"), 0.0)
	var hours := group(root, refs, "unloading_hours_board")
	_sign(hours, Vector3(4.5, 2.2, -4.9), Vector2(2.4, 1.0), "GOODS UNLOADING\n10 AM - 4 PM ONLY", 32, Color("8f2f2f"), Color("fff4d9"), 0.0)
	var gate := group(root, refs, "parking_gate_open")
	Kit.box(gate, Vector3(13.0, 2.85, 7.6), Vector3(3.8, 0.3, 0.12), Color("5a5f68"))   # shutter rolled up
	_sign(gate, Vector3(13.0, 3.55, 7.55), Vector2(3.0, 0.6), "PARKING OPEN  -  RATES ON BOARD", 22, Color("1f5f48"), Color("fff4d9"), PI, false)

static func _after_krm_l3(root: Node3D, refs: Dictionary) -> void:
	var bins := group(root, refs, "wet_dry_bin_pairs")
	for x in [-8.6, -0.4, 15.2]:
		Props.bin(bins, Vector3(x, 0.12, 5.0), 0.0, Color("2f8f5f"))
		Props.bin(bins, Vector3(x + 0.8, 0.12, 5.0), 0.0, Color("2f6fb0"))
		Kit.label3d(bins, Vector3(x + 0.4, 1.35, 5.0), "WET   DRY", 22, Color("fff4d9"), PI, 0.01)
	var unit := group(root, refs, "wet_waste_unit")
	Kit.box(unit, Vector3(8.5, 1.1, -6.7), Vector3(3.2, 2.2, 1.6), Color("b9b2a0"))
	Kit.box(unit, Vector3(8.5, 2.3, -6.7), Vector3(3.4, 0.12, 1.8), Color("6a5a4a"))
	Kit.cyl(unit, Vector3(7.5, 1.2, -5.5), 0.7, 2.4, Color("3f9a5a"), -1.0, 12)
	Kit.cyl(unit, Vector3(9.5, 1.2, -5.5), 0.7, 2.4, Color("3f9a5a"), -1.0, 12)
	Kit.cyl(unit, Vector3(8.5, 2.6, -5.5), 0.06, 1.0, Color("9aa0ac"), -1.0, 6)
	Kit.label3d(unit, Vector3(8.5, 1.6, -5.88), "WET WASTE UNIT\nCOMPOST + BIOGAS", 26, Color("1f2329"), 0.0, 0.011)
	var pick := group(root, refs, "post_rush_pickup_truck")
	Props.truck(pick, Vector3(-5.5, 0.0, -3.2), PI / 2.0)
	_sign(pick, Vector3(-1.2, 2.1, -4.9), Vector2(2.2, 0.9), "PICKUP\n8:30 AM", 36, Color("1f4f8f"), Color("fff4d9"), 0.0)

static func _after_cmr_l2(root: Node3D, refs: Dictionary) -> void:
	var pits := group(root, refs, "recharge_pits")
	for i in 3:
		var x := 15.2 + float(i) * 1.5
		Kit.cyl(pits, Vector3(x, 0.14, -2.6), 0.62, 0.02, Color("8f8672"), -1.0, 12)
		Kit.cyl(pits, Vector3(x, 0.155, -2.6), 0.42, 0.02, Color("14161c"), -1.0, 12)
	Kit.cyl(pits, Vector3(14.2, 1.1, -3.6), 0.07, 2.2, Color("9aa0ac"), -1.0, 6)
	Kit.box(pits, Vector3(14.9, 0.15, -3.1), Vector3(1.6, 0.03, 0.2), Color("3a6a90"))
	_sign(pits, Vector3(17.0, 1.5, -1.4), Vector2(2.4, 0.6), "RAIN RECHARGE PITS", 28, Color("1f4f8f"), Color("fff4d9"), 0.0)
	var valve := group(root, refs, "tank_valve_and_meter")
	Kit.box(valve, Vector3(0.1, 0.9, -6.5), Vector3(0.5, 0.45, 0.3), Color("2a2f3a"))
	Kit.box(valve, Vector3(0.1, 0.9, -6.33), Vector3(0.36, 0.3, 0.03), Color("9ad7ff"), 0.0, 0.5, 0.6)
	Kit.cyl(valve, Vector3(0.1, 1.5, -7.2), 0.12, 0.18, Color("c0392b"), -1.0, 8)
	Kit.label3d(valve, Vector3(0.1, 1.35, -6.3), "METER", 22, Color("fff4d9"), 0.0, 0.01)
	var grey := group(root, refs, "greywater_unit")
	Kit.cyl(grey, Vector3(15.4, 0.9, 6.6), 0.7, 1.8, Color("3f9a5a"), -1.0, 12)
	Kit.cyl(grey, Vector3(13.8, 0.4, 6.8), 0.06, 0.8, Color("9aa0ac"), -1.0, 6)
	Kit.label3d(grey, Vector3(15.4, 1.3, 5.88), "WASH-WATER\nTREATMENT", 24, Color("fff4d9"), PI, 0.011)
	var garden := group(root, refs, "campus_garden")
	for i in 4:
		var x := 17.2 + float(i) * 0.9
		Kit.box(garden, Vector3(x, 0.2, 6.3), Vector3(0.7, 0.16, 0.7), Color("5a4030"))
		Kit.sphere(garden, Vector3(x, 0.55, 6.3), 0.34, Color("4aa648") if i % 2 == 0 else Color("6fbf4f"), 0.9, 7)

static func _after_spr_l1(root: Node3D, refs: Dictionary) -> void:
	var drains := group(root, refs, "shoulder_drain_grates")
	for side in [-1.0, 1.0]:
		for i in 10:
			Props.drain_grate(drains, Vector3(-18.0 + float(i) * 4.0, 0.03, side * 4.2), 2.4, 0.0, false)
	var covers := group(root, refs, "sealed_sewer_covers")
	for p in [Vector3(-6.0, 0.0, 1.2), Vector3(4.5, 0.0, -1.2), Vector3(14.0, 0.0, 0.9)]:
		Kit.cyl(covers, p + Vector3(0, 0.075, 0), 0.56, 0.03, Color("2a7ab8"), -1.0, 14, 0.4)
		for k in 4:
			var a := float(k) * TAU / 4.0 + 0.4
			Kit.cyl(covers, p + Vector3(cos(a) * 0.4, 0.1, sin(a) * 0.4), 0.04, 0.03, Color("d9d6cc"), -1.0, 6)
	var flat := Kit.label3d(covers, Vector3(4.5, 0.1, -0.35), "SEWER", 30, Color("fff4d9"), 0.0, 0.012)
	flat.rotation_degrees = Vector3(-90, 0, 0)
	var works := group(root, refs, "night_works_barriers")
	for i in 5:
		Kit.box(works, Vector3(2.8 + float(i) * 0.9, 0.7, 4.7), Vector3(0.85, 0.22, 0.05), Color("e8873a") if i % 2 == 0 else Color("f1ece0"))
	for x in [2.3, 7.3]:
		Kit.cyl(works, Vector3(x, 0.45, 4.7), 0.2, 0.9, Color("e8873a"), 0.04, 8)
	_sign(works, Vector3(5.0, 2.0, 4.1), Vector2(2.8, 0.9), "WORK 11 PM - 5 AM\nSHOPS OPEN BY DAY", 26, Color("8f2f2f"), Color("fff4d9"), PI)
	var open := group(root, refs, "shop_open_signs")
	for x in [-12.0, 1.0, 12.0]:
		Kit.box(open, Vector3(x, 2.6, 5.45), Vector3(0.9, 0.4, 0.05), Color("3fd07a"), 0.0, 0.4, 0.9)
		Kit.label3d(open, Vector3(x, 2.6, 5.41), "OPEN", 30, Color("0b2a18"), PI, 0.011)
