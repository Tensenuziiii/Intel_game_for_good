extends SceneTree
## The solution cutscene: which stops it makes, how long it takes, the skip, the idle decoy, the
## "still open" ring, and the reset for "Try again". Score code is checked to be untouched.
## Run: xvfb-run -a godot --headless --rendering-method gl_compatibility --path game -s res://tests/cutscene_test.gd -- <level_id>

var WorldFx: GDScript
var Cut: GDScript
var Layouts: GDScript
var _fails := 0

func _check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		_fails += 1

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _initialize() -> void:
	await process_frame
	await process_frame
	WorldFx = load("res://scripts/world/world_fx.gd")
	Cut = load("res://scripts/world/cutscene_controller.gd")
	Layouts = load("res://scripts/world/layouts.gd")
	var level_id: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "krm_l1"
	var gs: Node = root.get_node("GameState")
	var settings: Node = root.get_node("Settings")
	var level: Dictionary = root.get_node("ContentDB").get_level(level_id)
	settings.tutorial_done = true
	gs.unlocked_levels.assign(["krm_l1"])
	gs.start_level(level_id)
	var sol: Dictionary = level["solution"]
	var reqs: Array = sol["requirements"]
	var all_ids: Array = []
	var perfect: Array = []
	for r in reqs:
		all_ids.append(r["id"])
		perfect.append({"card": r["rule"]["card"], "zone": r["rule"]["zone"]})
	var decoys: Array = []
	for c in sol["cards"]:
		if c.get("decoy", false):
			decoys.append(c)

	# ---- pure planning: no scene needed ------------------------------------------------------------
	# every zone of the level has a camera bookmark
	for z in sol["zones"]:
		_check(not Layouts.bookmark(level_id, z).is_empty(), "zone %s has a camera bookmark" % z)
	var stops: Array = Cut.plan_stops(level, all_ids, perfect)
	_check(stops.size() == reqs.size(), "a perfect plan has one stop per need (%d)" % stops.size())
	_check(stops.all(func(s: Dictionary) -> bool: return s["kind"] == "met"), "a perfect plan shows only MET stops")
	var none: Array = Cut.plan_stops(level, [], [])
	_check(none.size() == reqs.size() and none.all(func(s: Dictionary) -> bool: return s["kind"] == "missed"), "an empty plan shows every need as still open")
	# one met, two missed: met first
	var mixed: Array = Cut.plan_stops(level, [all_ids[1]], [perfect[1]])
	_check(mixed[0]["kind"] == "met" and mixed[0]["req"]["id"] == all_ids[1] and mixed[1]["kind"] == "missed" and mixed[2]["kind"] == "missed", "met needs come first, then the open ones")
	# a decoy is shown where it was placed
	var d_card: String = decoys[0]["id"]
	var d_zone: String = sol["zones"][sol["zones"].size() - 1]
	var with_decoy: Array = Cut.plan_stops(level, all_ids, perfect + [{"card": d_card, "zone": d_zone}])
	var seen_decoy := false
	for st in with_decoy:
		for c in st["decoys"]:
			if c["id"] == d_card:
				seen_decoy = true
	_check(seen_decoy, "a placed decoy is shown in the zone it was placed in")
	# the length is 5 to 8 seconds for any number of stops from 3 to the cap
	for n in range(reqs.size(), Cut.MAX_STOPS + 1):
		var dur: float = Cut.duration_for(n)
		_check(dur >= 5.0 and dur <= 8.0, "%d stops take %.1f s (5 to 8)" % [n, dur])
	# every plan, even a silly one, stays within the cap
	var every: Array = []
	for c in sol["cards"]:
		every.append({"card": c["id"], "zone": sol["zones"][0]})
	_check(Cut.plan_stops(level, [], every).size() <= Cut.MAX_STOPS, "the stops never exceed %d" % Cut.MAX_STOPS)
	# the text
	for st in stops:
		_check(Cut.top_line(st, 0, reqs.size()).contains("MET") and Cut.bottom_line(st) != "", "a MET stop has a top and a bottom line")
	for st in none:
		_check(Cut.top_line(st, 0, reqs.size()).contains("STILL OPEN") and Cut.bottom_line(st).begins_with("Still open"), "an open stop says it is still open")
	var cap_text := ""
	for st in with_decoy:
		cap_text += Cut.bottom_line(st) + " "
	for r in reqs:
		_check(not Cut.bottom_line(none[0]).to_lower().contains(str(r["rule"]["card"]).replace("_", " ")), "the open line does not name the card %s" % r["rule"]["card"])

	# ---- in the real scene ----------------------------------------------------------------------------
	var scene: Node3D = load("res://scenes/level_scene.tscn").instantiate()
	root.add_child(scene)
	await _wait(30)
	scene._intro.queue_free()
	var refs: Dictionary = scene.refs
	var lr: GDScript = load("res://scripts/logic/local_rules.gd")
	var score_before: int = int(lr.evaluate(level, perfect)["points"])
	var rain_node = refs.get("rain")
	var rain_was: bool = rain_node != null and rain_node.emitting

	# a mixed plan: one need met, the rest open, and a decoy: ring, idle prop, then cleanup
	WorldFx.real_time = true
	var t0 := Time.get_ticks_msec()
	var placements: Array = [perfect[0], {"card": d_card, "zone": d_zone}]
	await WorldFx.play(scene, level, refs, [all_ids[0]], placements)
	var took := float(Time.get_ticks_msec() - t0) / 1000.0
	_check(took >= 4.5 and took <= 8.6, "the cutscene took %.1f s at real speed (5 to 8)" % took)
	_check(scene.get_node_or_null("CutsceneExtras") != null, "the extras (ring, idle decoy) stay for the results")
	_check(scene.find_child("UnresolvedRing", true, false) != null, "an open need has a ring")
	_check(scene.find_child("IdleDecoy", true, false) != null, "the placed decoy stands idle in the street")
	_check(scene.get_node_or_null("CutsceneHud") == null, "the cutscene HUD is gone when it ends")
	_check(scene.player.cam.current, "the player's camera is back")
	var first_effect: Dictionary = level["world_effects"][0]
	for name in first_effect["show_props"]:
		for n in WorldFx.nodes(refs, str(name)):
			_check((n as Node3D).visible, "met need: '%s' is shown" % name)
	# the second effect belongs to a need that was NOT met: its props stay as they were
	var second_effect: Dictionary = level["world_effects"][1]
	for name in second_effect["show_props"]:
		for n in WorldFx.nodes(refs, str(name)):
			_check(not (n as Node3D).visible, "open need: '%s' stays hidden" % name)

	# Try again
	WorldFx.cleanup(scene, level, refs)
	_check(scene.get_node_or_null("CutsceneExtras") == null, "Try again removes the ring and the idle decoy")
	for e in level["world_effects"]:
		for name in e["show_props"]:
			for n in WorldFx.nodes(refs, str(name)):
				_check(not (n as Node3D).visible, "Try again: '%s' is hidden again" % name)
	_check(scene.player.cam.current, "Try again: the player's camera is current")
	_check(not bool(scene.horns_muted), "Try again: the horns are back")
	var rain_now = refs.get("rain")
	_check((rain_now != null and rain_now.emitting) == rain_was, "Try again: the rain is as it was")

	# skip: a press mid-way ends it at once
	var t1 := Time.get_ticks_msec()
	var timer := create_timer(1.2)
	timer.timeout.connect(func() -> void: WorldFx.skip = true)
	await WorldFx.play(scene, level, refs, all_ids, perfect)
	var skipped := float(Time.get_ticks_msec() - t1) / 1000.0
	_check(skipped < 2.6, "Skip ends the cutscene at once (%.1f s)" % skipped)
	_check(scene.player.cam.current and scene.get_node_or_null("CutsceneHud") == null, "after Skip the camera is back and the HUD is gone")
	for e in level["world_effects"]:
		for name in e["show_props"]:
			for n in WorldFx.nodes(refs, str(name)):
				_check((n as Node3D).visible, "after Skip every fix is in place ('%s')" % name)
	WorldFx.cleanup(scene, level, refs)
	WorldFx.real_time = false
	_check(int(lr.evaluate(level, perfect)["points"]) == score_before, "the cutscene never changes the score")
	print("RESULT fails=%d" % _fails)
	quit(_fails)
