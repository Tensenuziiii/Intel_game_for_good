extends RefCounted
## The solution cutscene: 5 to 8 seconds in the street between "Check my plan" and the results.
##
## For every need the level has, in the order the level lists them:
##   MET     the camera goes to that need and the real fix appears (the level's `world_effects`:
##           the drain is cleared, the bay opens, the bins arrive...), traffic eases, the sound changes.
##   MISSED  the camera goes to that zone (`Layouts.CAM_BOOKMARKS`) and a red ring marks the
##           problem that is still there.
## A decoy card the player placed stands in its zone as a grey prop that does nothing.
## A top line says which need is on screen and whether it is MET or still open; a bottom line says
## what changed. [Skip (Space)], any key or any click finishes it at once.
##
## Nothing here touches the score. It only shows which needs the plan met, which `game_state` /
## `LocalRules` already decided. `cleanup()` puts everything back for "Try again".

const WorldFx := preload("res://scripts/world/world_fx.gd")
const Layouts := preload("res://scripts/world/layouts.gd")
const Weather := preload("res://scripts/world/weather.gd")

const SWEEP := 0.6            # seconds to fly to a stop (and back)
const BUDGET := 7.2           # most seconds the stops should take, before the camera returns
const MAX_STOPS := 5          # never more stops than this (decoy-only zones are dropped first), so it stays under 8 s
const EXTRAS := "CutsceneExtras"

# ---- what to show -----------------------------------------------------------------------------------
## The stops of the cutscene, in order: met needs, then missed needs, then zones that only hold a decoy.
## Pure data; no nodes. Each stop:
##   {"kind": "met"|"missed"|"decoy", "zone", "pose": {"pos","target"}, "req": requirement or {},
##    "effect": world effect or {}, "near": bool, "decoys": [card dicts]}
static func plan_stops(level: Dictionary, met_ids: Array, placements: Array) -> Array:
	var level_id := str(level.get("id", ""))
	var sol: Dictionary = level.get("solution", {})
	var cards: Dictionary = {}
	for c in sol.get("cards", []):
		cards[str(c["id"])] = c
	var placed_at: Dictionary = {}                      # card id -> zone id
	for p in placements:
		placed_at[str((p as Dictionary).get("card", ""))] = str((p as Dictionary).get("zone", ""))
	var effects: Dictionary = {}
	for e in level.get("world_effects", []):
		effects[str((e as Dictionary).get("requirement", ""))] = e
	var met_stops: Array = []
	var missed_stops: Array = []
	for r in sol.get("requirements", []):
		var req: Dictionary = r
		var rule: Dictionary = req.get("rule", {})
		var zone := str(rule.get("zone", ""))
		var eff: Dictionary = effects.get(str(req.get("id", "")), {})
		var is_met: bool = str(req.get("id", "")) in met_ids
		var pose: Dictionary = Layouts.bookmark(level_id, zone, str(req.get("id", "")))
		if pose.is_empty() and eff.has("focus"):
			var f: Array = eff["focus"]
			pose = WorldFx.vantage(Vector2(float(f[0]), float(f[1])))
		var placed_zone: String = str(placed_at.get(str(rule.get("card", "")), ""))
		var stop := {"kind": "met" if is_met else "missed", "zone": zone, "pose": pose, "req": req, "effect": eff,
			"near": (not is_met) and placed_zone != "" and placed_zone != zone, "decoys": []}
		(met_stops if is_met else missed_stops).append(stop)
	var stops: Array = met_stops + missed_stops
	# decoys: shown in the zone they were placed in
	var decoy_zones: Dictionary = {}                    # zone -> [card dicts]
	for card_id in placed_at.keys():
		var card: Dictionary = cards.get(card_id, {})
		if bool(card.get("decoy", false)):
			var z: String = placed_at[card_id]
			if not decoy_zones.has(z):
				decoy_zones[z] = []
			(decoy_zones[z] as Array).append(card)
	for z in decoy_zones.keys():
		var attached := false
		for st in stops:
			var sd: Dictionary = st
			# a missed need already uses the zone's own bookmark, so the decoy is in frame
			if sd["kind"] == "missed" and sd["zone"] == z and not Layouts.bookmark(level_id, z).is_empty():
				(sd["decoys"] as Array).append_array(decoy_zones[z])
				attached = true
				break
		if not attached:
			var pose: Dictionary = Layouts.bookmark(level_id, z)
			if pose.is_empty() or stops.size() >= MAX_STOPS:
				continue
			stops.append({"kind": "decoy", "zone": z, "pose": pose, "req": {}, "effect": {}, "near": false, "decoys": decoy_zones[z]})
	return stops

## Seconds each stop holds so the whole thing stays within BUDGET (never under 0.6 s, never over 1.5 s).
static func hold_for(stop_count: int) -> float:
	if stop_count <= 0:
		return 0.0
	return clampf((BUDGET - SWEEP - float(stop_count) * SWEEP) / float(stop_count), 0.6, 1.5)

## The most seconds the cutscene can take for this many stops at real speed.
static func duration_for(stop_count: int) -> float:
	return SWEEP + float(stop_count) * (SWEEP + hold_for(stop_count)) + SWEEP

static func top_line(stop: Dictionary, _index: int, total_needs: int) -> String:
	var zone := UI.pretty(str(stop.get("zone", "")))
	match str(stop.get("kind", "")):
		"met":
			return "Need %d of %d  ·  MET  ·  %s" % [_need_number(stop), total_needs, zone]
		"missed":
			return "Need %d of %d  ·  STILL OPEN  ·  %s" % [_need_number(stop), total_needs, zone]
	return "Your plan  ·  %s" % zone

static func _need_number(stop: Dictionary) -> int:
	var id := str((stop.get("req", {}) as Dictionary).get("id", "r1"))
	return int(id.substr(1)) if id.length() > 1 and id.substr(1).is_valid_int() else 1

static func bottom_line(stop: Dictionary) -> String:
	match str(stop.get("kind", "")):
		"met":
			var cap := str((stop.get("effect", {}) as Dictionary).get("caption", ""))
			return cap if cap != "" else str((stop.get("req", {}) as Dictionary).get("text", ""))
		"missed":
			var t := "Still open: %s." % str((stop.get("req", {}) as Dictionary).get("text", "")).trim_suffix(".")
			if bool(stop.get("near", false)):
				t += " Part of your plan points here, but from the wrong place."
			return t
	var names: Array = []
	for c in stop.get("decoys", []):
		names.append(str((c as Dictionary).get("label", "")))
	return "%s: built, but it changes nothing the people here need." % " and ".join(names)

# ---- playing it -----------------------------------------------------------------------------------------
## Plays the cutscene. Returns when it is over (or skipped) and the player's camera is back.
## `placements` is optional: without it no decoy is shown.
static func play(scene: Node3D, level: Dictionary, refs: Dictionary, met_ids: Array, placements: Array = []) -> void:
	WorldFx.skip = false
	var level_id := str(level.get("id", ""))
	cleanup(scene, level, refs)
	var stops := plan_stops(level, met_ids, placements)
	if stops.is_empty():
		return
	_remember_rain(scene, refs)
	if WorldFx.instant:
		for st in stops:
			var sd: Dictionary = st
			if sd["kind"] == "met" and not (sd["effect"] as Dictionary).is_empty():
				WorldFx._apply(null, level_id, refs, sd["effect"], true)
			_decoy_props(scene, level_id, sd)
			_ring(scene, sd)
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

	var hud := _build_hud(scene)
	var layer: CanvasLayer = hud["layer"]
	var hold := hold_for(stops.size())
	var total_needs: int = (level.get("solution", {}).get("requirements", []) as Array).size()
	var i := 0
	for st in stops:
		var sd: Dictionary = st
		await WorldFx._sweep(scene, cam, cam.global_position, cam.global_position + (-cam.global_transform.basis.z * 10.0),
			sd["pose"], SWEEP)
		(hud["top_label"] as Label).text = top_line(sd, i, total_needs)
		(hud["top_label"] as Label).add_theme_color_override("font_color", _colour_for(sd))
		(hud["cap_label"] as Label).text = bottom_line(sd)
		var tin := scene.create_tween()
		tin.set_parallel(true)
		tin.tween_property(hud["top"], "modulate:a", 1.0, 0.25 * WorldFx._k())
		tin.tween_property(hud["caption"], "modulate:a", 1.0, 0.25 * WorldFx._k())
		if sd["kind"] == "met":
			WorldFx._apply(scene, level_id, refs, sd["effect"], false)
			WorldFx._audio(scene, refs, str((sd["effect"] as Dictionary).get("audio", "")))
		else:
			_ring(scene, sd)
		_decoy_props(scene, level_id, sd)
		await WorldFx._wait(scene, hold)
		var tout := scene.create_tween()
		tout.set_parallel(true)
		tout.tween_property(hud["top"], "modulate:a", 0.0, 0.2 * WorldFx._k())
		tout.tween_property(hud["caption"], "modulate:a", 0.0, 0.2 * WorldFx._k())
		i += 1
	# every need met: the street goes back to normal (water gone, traffic moving, everyone back to work)
	var met_count: int = 0
	for st in stops:
		if str((st as Dictionary).get("kind", "")) == "met":
			met_count += 1
	if total_needs > 0 and met_count >= total_needs and not WorldFx.skip:
		await _epilogue(scene, refs, cam, prev, hud)
	# back to where the player stands
	if prev != null:
		var back := {"pos": prev.global_position, "target": prev.global_position + (-prev.global_transform.basis.z * 10.0)}
		await WorldFx._sweep(scene, cam, cam.global_position, cam.global_position + (-cam.global_transform.basis.z * 10.0), back, SWEEP)
		prev.make_current()
	scene.remove_child(cam)
	cam.queue_free()
	scene.remove_child(layer)
	layer.queue_free()
	WorldFx.skip = false

## The finale when the plan met every need: the water drains away, the rain stops and the sun comes back, the queue of
## vehicles drives off, and everyone gets back to work. About 7 s, skippable like the rest. Nothing here touches the score.
const EPILOGUE_CAPTIONS: Array = [
	"The water drains away.",
	"The rain stops and the road clears.",
	"The market gets back to work.",
]

static func _epilogue(scene: Node3D, refs: Dictionary, cam: Camera3D, prev: Camera3D, hud: Dictionary) -> void:
	var fwd: Vector3 = (-prev.global_transform.basis.z) if prev != null else Vector3(1, 0, 0)
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.05 else Vector3(1, 0, 0)
	var base: Vector3 = prev.global_position if prev != null else Vector3(-20, 1.6, 6)
	var pose := {"pos": base + Vector3(0, 3.4, 0) - fwd * 4.0, "target": base + fwd * 14.0 + Vector3(0, 0.5, 0)}
	await WorldFx._sweep(scene, cam, cam.global_position, cam.global_position + (-cam.global_transform.basis.z * 10.0), pose, SWEEP)
	(hud["top_label"] as Label).text = "ALL CLEAR"
	(hud["top_label"] as Label).add_theme_color_override("font_color", UI.TEAL)
	var tin := scene.create_tween()
	tin.tween_property(hud["top"], "modulate:a", 1.0, 0.25 * WorldFx._k())
	tin.parallel().tween_property(hud["caption"], "modulate:a", 1.0, 0.25 * WorldFx._k())
	# 1. the water goes down
	(hud["cap_label"] as Label).text = EPILOGUE_CAPTIONS[0]
	var flood: Node3D = refs.get("flood")
	if flood != null and flood.visible:
		WorldFx._remember(flood)
		var tw := scene.create_tween()
		tw.tween_property(flood, "position:y", flood.position.y - 0.45, 1.8 * WorldFx._k()).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(func() -> void: flood.visible = false)
	await WorldFx._wait(scene, 2.0)
	# 2. the rain stops, the sky clears, the queue drives off
	(hud["cap_label"] as Label).text = EPILOGUE_CAPTIONS[1]
	Weather.rain_on(scene, refs, false, 4.0)
	WorldFx._traffic(scene, refs, "smooth", false)
	if scene.get("horns_muted") != null:
		scene.set("horns_muted", true)
	await WorldFx._wait(scene, 2.2)
	# 3. everyone back to work: the walkers pick up the pace, the market gets louder
	(hud["cap_label"] as Label).text = EPILOGUE_CAPTIONS[2]
	for w in refs.get("walkers", []):
		var wd: Dictionary = w
		wd["speed"] = float(wd.get("speed", 1.0)) * 1.5
	Sfx.market(true, -16.0)
	Sfx.play("chime", -8.0, 1.0)
	await WorldFx._wait(scene, 2.4)
	var tout := scene.create_tween()
	tout.tween_property(hud["top"], "modulate:a", 0.0, 0.2 * WorldFx._k())
	tout.parallel().tween_property(hud["caption"], "modulate:a", 0.0, 0.2 * WorldFx._k())

static func _colour_for(stop: Dictionary) -> Color:
	match str(stop.get("kind", "")):
		"met":
			return UI.TEAL
		"missed":
			return UI.BRICK
	return UI.SAFFRON

static func _build_hud(scene: Node) -> Dictionary:
	var layer := CanvasLayer.new()
	layer.layer = 30
	layer.name = "CutsceneHud"
	scene.add_child(layer)
	# top line: which need is on screen
	var top := UI.panel(Color(0.04, 0.07, 0.13, 0.88), UI.SLATE, 12, 2, 10)
	top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	top.offset_left = -300
	top.offset_right = 300
	top.offset_top = 18
	top.offset_bottom = 62
	top.modulate.a = 0.0
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top_label := UI.label("", 19, UI.JASMINE, true)
	top_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(top_label)
	layer.add_child(top)
	# bottom line: what changed, or what is still open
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
	# [Skip (Space)]
	var skip_btn := UI.button("Skip (Space)", "ghost", 16)
	skip_btn.name = "SkipButton"
	skip_btn.focus_mode = Control.FOCUS_NONE
	skip_btn.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	skip_btn.offset_left = -190
	skip_btn.offset_top = -64
	skip_btn.offset_right = -24
	skip_btn.offset_bottom = -22
	skip_btn.pressed.connect(func() -> void: WorldFx.skip = true)
	layer.add_child(skip_btn)
	return {"layer": layer, "top": top, "top_label": top_label, "caption": caption, "cap_label": cap_label}

# ---- the things the cutscene adds to the street ------------------------------------------------------------
static func _extras(scene: Node) -> Node3D:
	var n: Node3D = scene.get_node_or_null(EXTRAS)
	if n == null:
		n = Node3D.new()
		n.name = EXTRAS
		scene.add_child(n)
	return n

## A red ring on the ground at the unresolved need.
static func _ring(scene: Node, stop: Dictionary) -> void:
	if str(stop.get("kind", "")) != "missed":
		return
	var pose: Dictionary = stop.get("pose", {})
	if pose.is_empty():
		return
	var t: Vector3 = pose["target"]
	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.5
	torus.outer_radius = 1.8
	torus.rings = 24
	torus.ring_segments = 6
	mi.mesh = torus
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.88, 0.38, 0.29, 0.9)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(t.x, 0.1, t.z)
	mi.scale = Vector3(1, 0.05, 1)
	mi.name = "UnresolvedRing"
	_extras(scene).add_child(mi)
	if scene.is_inside_tree():
		var tw := scene.create_tween().set_loops(3)
		tw.tween_property(mi, "scale", Vector3(1.25, 0.05, 1.25), 0.45 * WorldFx._k()).set_trans(Tween.TRANS_SINE)
		tw.tween_property(mi, "scale", Vector3(1.0, 0.05, 1.0), 0.45 * WorldFx._k()).set_trans(Tween.TRANS_SINE)

## A dull grey stand with the card's name, in the zone the decoy was placed in. It does nothing.
static func _decoy_props(scene: Node, _level_id: String, stop: Dictionary) -> void:
	var decoys: Array = stop.get("decoys", [])
	if decoys.is_empty():
		return
	var pose: Dictionary = stop.get("pose", {})
	if pose.is_empty():
		return
	var t: Vector3 = pose["target"]
	var n := 0
	for c in decoys:
		var root := Node3D.new()
		root.name = "IdleDecoy"
		root.position = Vector3(t.x + 2.2 + 1.8 * n, 0.0, t.z + (1.0 if t.z < 0.0 else -1.0))
		var grey := StandardMaterial3D.new()
		grey.albedo_color = Color(0.5, 0.52, 0.56)
		grey.roughness = 1.0
		var body := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(0.7, 0.9, 0.7)
		body.mesh = cm
		body.material_override = grey
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.position.y = 0.45
		root.add_child(body)
		var tape := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(0.76, 0.12, 0.76)
		tape.mesh = tm
		var red := StandardMaterial3D.new()
		red.albedo_color = Color(0.7, 0.28, 0.22)
		tape.material_override = red
		tape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tape.position.y = 0.5
		root.add_child(tape)
		var lbl := Label3D.new()
		lbl.text = "%s\n(no effect)" % str((c as Dictionary).get("label", ""))
		lbl.font_size = 34
		lbl.pixel_size = 0.006
		lbl.width = 420.0
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.modulate = Color(0.92, 0.92, 0.94)
		lbl.outline_modulate = Color(0.08, 0.08, 0.1)
		lbl.outline_size = 10
		lbl.position.y = 1.6
		root.add_child(lbl)
		_extras(scene).add_child(root)
		n += 1

static func _remember_rain(scene: Node, refs: Dictionary) -> void:
	if scene.has_meta("cs_rain0"):
		return
	var rain: GPUParticles3D = refs.get("rain")
	scene.set_meta("cs_rain0", {"on": rain != null and rain.emitting, "ratio": rain.amount_ratio if rain != null else 1.0})

# ---- putting it all back ------------------------------------------------------------------------------------
## "Try again" (and the start of every cutscene): the street, the sound, the rain and the player's camera
## go back to how they were when the plan was submitted.
static func cleanup(scene: Node, level: Dictionary, refs: Dictionary) -> void:
	WorldFx.skip = false
	WorldFx.reset(str(level.get("id", "")), refs)
	var extras: Node = scene.get_node_or_null(EXTRAS)
	if extras != null:
		scene.remove_child(extras)
		extras.queue_free()
	var leftover: Node = scene.get_node_or_null("CutsceneHud")
	if leftover != null:
		scene.remove_child(leftover)
		leftover.queue_free()
	if scene.get("horns_muted") != null:
		scene.set("horns_muted", false)
	var flood: Node3D = refs.get("flood")
	if flood != null and flood.has_meta("fx_vis0"):
		flood.visible = bool(flood.get_meta("fx_vis0"))
		flood.position = flood.get_meta("fx_pos0")
	if scene.has_meta("cs_rain0"):
		var r: Dictionary = scene.get_meta("cs_rain0")
		scene.remove_meta("cs_rain0")
		var rain: GPUParticles3D = refs.get("rain")
		if rain != null and bool(r.get("on", false)) and not rain.emitting:
			Weather.rain_on(scene, refs, true, 1.0, float(r.get("ratio", 1.0)))
	var player: Node = scene.get("player")
	var pcam: Camera3D = player.get("cam") if player != null else null
	if pcam != null and is_instance_valid(pcam) and not pcam.current:
		pcam.make_current()
