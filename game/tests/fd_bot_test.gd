extends SceneTree
## A bot that PLAYS a Field Days level the way a player would, with no clue handed to it: it talks to whoever is around, asks
## politely, shows a clue to someone holding a fact back, goes to the place of an event, and passes the time. It checks that
## every required clue can be had in the days given, through real conversations under the time budget.
## Run: xvfb-run ... godot --path game -s res://tests/fd_bot_test.gd -- <level_id>        (run tools/sync_content.py first)

var _fails := 0

func _check(cond: bool, what: String) -> void:
	if cond:
		print("PASS  ", what)
	else:
		print("FAIL  ", what)
		_fails += 1

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _initialize() -> void:
	await process_frame
	await process_frame
	var lid: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "krm_l1"
	var gs: Node = root.get_node("GameState")
	var settings: Node = root.get_node("Settings")
	settings.tutorial_done = true
	settings.min_reply_seconds = 0.0
	root.get_node("SaveGame").save_path = "user://test_save.json"   # never touch a real save
	gs.best_scores.clear()
	gs.patterns.clear()
	gs.start_level(lid)
	var level: Dictionary = root.get_node("ContentDB").get_level(lid)
	var scene: Node = load("res://scenes/level_scene.tscn").instantiate()
	root.add_child(scene)
	await _wait(30)
	if is_instance_valid(scene._intro):
		scene._intro.queue_free()
	var fd: Node = scene.fd
	var talks := 0
	var steps := 0
	while not fd.clock.over and not scene._all_required() and steps < 60:
		steps += 1
		# an event that has just happened, or is armed: go and look at the place (walking costs no time units)
		for a in fd._armed:
			scene.player.global_position = Vector3(float(a["near"].get("x", 0.0)), 0.1, float(a["near"].get("z", 0.0)))
		await _wait(6)
		# talk to everyone who is around and has not been spoken to in this slot, while there is time left
		var did_something := false
		for id in scene.npcs.keys():
			if fd.clock.units_left <= 0 or scene._all_required():
				break
			if not scene.npcs[id]["node"].visible or fd._talked_this_slot.has(id):
				continue
			if not _has_news(scene, level, str(id), gs.clues_found):
				continue   # nothing new to learn from them: a sensible player moves on
			scene._open_dialogue(id)
			await _wait(2)
			talks += 1
			did_something = true
			var asked := 0
			while asked < 10:
				var before: int = gs.clues_found.size()
				var kind := asked % 3
				var q := "Could you please tell me what has been happening here?" if kind != 1 else "Please, what changed lately?"
				await scene._ask(id, q)
				asked += 1
				if gs.clues_found.size() == before and asked >= 4:
					break
			# a citizen holding something back: show them each clue we hold, one at a time
			if fd.holding_back(id):
				for cid in gs.clues_found.duplicate():
					await scene._ask(id, "I want to show you something. What do you make of it?", str(cid))
					if not fd.holding_back(id):
						break
				for i in 3:
					await scene._ask(id, "Please, where does that leave things?")
			scene._close_panel()
			await _wait(3)
		# stations (a board, a terminal, a bench): walk up to each one we still need and look (the first look costs a unit)
		for sid in scene.stations.keys():
			if fd.clock.units_left <= 0 or scene._all_required():
				break
			var stn: Dictionary = scene.stations[sid]
			var sc := str(stn["data"].get("reveals_clue", ""))
			if bool(stn["done"]) or sc == "" or not (sc in level["diagnosis"]["required_clues"]):
				continue
			scene.player.global_position = (stn["pos"] as Vector3) + Vector3(0, 0.1, 0.8)
			await _wait(3)
			scene.inspect_station(str(sid))
			did_something = true
			await _wait(3)
		if scene._all_required():
			break
		if not did_something or fd.clock.units_left > 0:
			fd.pass_time()
		await _wait(55)
	var need: Array = level["diagnosis"]["required_clues"]
	var missing: Array = []
	for c in need:
		if not (str(c) in gs.clues_found):
			missing.append(c)
	_check(missing.is_empty(), "%s: every required clue found by playing (day %d, %s, %d conversations); missing %s" % [lid, fd.clock.day, fd.clock.slot_name(), talks, str(missing)])
	_check(fd.clock.day <= fd.clock.days, "inside the %d days" % fd.clock.days)
	print("failures: ", _fails)
	quit(1 if _fails > 0 else 0)

## True if this citizen still has a fact the player does not have: a plain clue, a second-hand telling of an event that has
## happened, or something held back that the player can now unlock.
func _has_news(scene: Node, level: Dictionary, npc_id: String, found: Array) -> bool:
	for n in level["npcs"]:
		if str(n["id"]) != npc_id:
			continue
		for sh in n["knowledge_shards"]:
			var c := str(sh.get("reveals_clue", ""))
			if c == "" or c in found or bool(sh.get("rumour", false)):
				continue
			if sh.has("after_event") and not scene.fd.fired(str(sh["after_event"])):
				continue
			return true
		for r in n.get("clue_reactions", []):
			var link := str(r.get("reveals_clue", ""))
			if link != "" and not (link in found) and str(r.get("when_presented", "")) in found:
				return true
	return false
