extends SceneTree
## Checks the 3-second "thinking" pause and the Hint button, on any level.
## Run: xvfb-run -a godot --path game --rendering-method gl_compatibility -s res://tests/hint_test.gd -- <level_id>
## Prints PASS / FAIL lines and exits with the number of failures.

const FlowMode := preload("res://scripts/logic/flow_mode.gd")

var _fails := 0

func _check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		_fails += 1

func _no_spoilers(text: String, level: Dictionary) -> bool:
	var low := text.to_lower()
	for c in level["solution"]["cards"]:
		if str(c["label"]).to_lower().split(" (")[0] in low:
			return false
	for z in level["solution"]["zones"]:
		if str(z).replace("_", " ") in low:
			return false
	for cause in level["diagnosis"]["causes"]:
		if bool(cause["correct"]) and str(cause["label"]).to_lower() in low:
			return false
	return true

func _initialize() -> void:
	await process_frame
	await process_frame
	FlowMode.force_classic = true   # these are the classic-flow hints; the Field Days hints are tested in fd_flow_test.gd and logic_test.gd
	var args := OS.get_cmdline_user_args()
	var level_id: String = args[0] if args.size() > 0 else "krm_l1"
	var settings: Node = root.get_node("Settings")
	var gs: Node = root.get_node("GameState")
	settings.tutorial_done = true
	settings.ai_enabled = false   # scripted citizens: fast and predictable
	settings.min_reply_seconds = 3.0
	var level: Dictionary = root.get_node("ContentDB").get_level(level_id)
	gs.start_level(level_id)
	var scene: Node = load("res://scenes/level_scene.tscn").instantiate()
	root.add_child(scene)
	for i in 30:
		await process_frame
	scene._intro.queue_free()

	var first_npc: Dictionary = level["npcs"][0]
	var h := String(scene.show_hint())
	print("  hint: ", h)
	_check(h.begins_with("Talk to %s" % first_npc["name"]), "first hint sends you to the first citizen")
	_check(_no_spoilers(h, level), "hint gives nothing away")

	# the 3 s thinking pause
	var id: String = first_npc["id"]
	scene._open_dialogue(id)
	await process_frame
	var t0 := Time.get_ticks_msec()
	await scene._ask(id, "What has been bothering you lately?")
	var took := float(Time.get_ticks_msec() - t0) / 1000.0
	_check(took >= 3.0, "a reply takes at least 3 s (took %.2f s)" % took)
	_check(took < 4.5, "but not much longer when the answer is ready (took %.2f s)" % took)
	scene._close_panel()

	# everyone talked to, but clues still missing: go back to someone
	for nid in scene.npcs.keys():
		scene.npcs[nid]["talked"] = true
	gs.clues_found.clear()
	h = String(scene.show_hint())
	print("  hint: ", h)
	_check(h.find("knows more") != -1, "then it tells you who still knows something")
	_check(_no_spoilers(h, level), "hint gives nothing away")

	# all talk clues found, event not yet: keep watching
	for npc in level["npcs"]:
		for shard in npc["knowledge_shards"]:
			if shard.get("reveals_clue", "") != "" and not (shard["reveals_clue"] in gs.clues_found):
				gs.clues_found.append(shard["reveals_clue"])
	# stations come before events: with a station still uninspected, the hint says to inspect it
	var stn_missing := false
	for st in level.get("stations", []):
		if str(st["reveals_clue"]) in level["diagnosis"]["required_clues"] and not (str(st["reveals_clue"]) in gs.clues_found):
			stn_missing = true
	if stn_missing:
		h = String(scene.show_hint())
		print("  hint: ", h)
		_check(h.find("press E") != -1, "then it tells you to inspect a board or screen")
		_check(_no_spoilers(h, level), "hint gives nothing away")
		for st in level.get("stations", []):
			if not (str(st["reveals_clue"]) in gs.clues_found):
				gs.clues_found.append(str(st["reveals_clue"]))
	var waiting := false
	for ev in scene.events:
		if str(ev["clue"]) != "" and not (str(ev["clue"]) in gs.clues_found):
			waiting = true
	if waiting:
		h = String(scene.show_hint())
		print("  hint: ", h)
		_check(h.begins_with("Keep watching the street") or h.begins_with("Something is going to happen indoors") or h.begins_with("It is time. Be in the room"), "then it tells you to watch for the event")

	# every required clue: open the notebook
	for c in level["diagnosis"]["required_clues"]:
		if not (c in gs.clues_found):
			gs.clues_found.append(c)
	for ev in scene.events:
		ev["fired"] = true
	h = String(scene.show_hint())
	print("  hint: ", h)
	_check(h.find("notebook") != -1, "with every clue it sends you to the notebook")

	# planning
	scene.diagnosed = true
	h = String(scene.show_hint())
	print("  hint: ", h)
	_check(h.begins_with("Fix the cause"), "on the planning board it gives a planning hint")
	_check(_no_spoilers(h, level), "hint gives nothing away")
	print("failures: ", _fails)
	quit(_fails)
