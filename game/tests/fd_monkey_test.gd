extends SceneTree
## Random input on a Field Days level: keys, panels, conversations, the board, the plan. Nothing may raise a script error and the
## level must still be responsive afterwards. Errors show in the log as SCRIPT ERROR lines: run it and grep for them.
## Run: xvfb-run ... godot --path game -s res://tests/fd_monkey_test.gd -- <level_id> [steps]

var _fails := 0

func _check(cond: bool, what: String) -> void:
	if cond:
		print("PASS  ", what)
	else:
		print("FAIL  ", what)
		_fails += 1

func _action(name: String) -> void:
	var e := InputEventAction.new()
	e.action = name
	e.pressed = true
	Input.parse_input_event(e)
	var r := InputEventAction.new()
	r.action = name
	r.pressed = false
	Input.parse_input_event(r)

func _key(code: int) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	var r := InputEventKey.new()
	r.keycode = code
	r.physical_keycode = code
	r.pressed = false
	Input.parse_input_event(r)

func _initialize() -> void:
	await process_frame
	await process_frame
	var args := OS.get_cmdline_user_args()
	var lid: String = args[0] if args.size() > 0 else "krm_l1"
	var steps: int = int(args[1]) if args.size() > 1 else 300
	var gs: Node = root.get_node("GameState")
	var settings: Node = root.get_node("Settings")
	settings.tutorial_done = true
	settings.min_reply_seconds = 0.0
	root.get_node("SaveGame").save_path = "user://test_save.json"   # never touch a real save
	gs.best_scores.clear()
	gs.patterns.clear()
	gs.start_level(lid)
	var scene: Node = load("res://scenes/level_scene.tscn").instantiate()
	root.add_child(scene)
	await _wait(30)
	if is_instance_valid(scene._intro):
		scene._intro.queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var level: Dictionary = scene.level
	var npc_ids: Array = scene.npcs.keys()
	var clue_ids: Array = []
	for n in level["npcs"]:
		for sh in n["knowledge_shards"]:
			if str(sh.get("reveals_clue", "")) != "":
				clue_ids.append(str(sh["reveals_clue"]))
	for i in steps:
		var pick := rng.randi() % 14
		match pick:
			0: _key(KEY_T)
			1: _action("notebook")
			2: _action("hint")
			3: _action("interact")
			4: _action("lens")
			5:
				var id: String = npc_ids[rng.randi() % npc_ids.size()]
				scene.player.global_position = scene.npcs[id]["node"].global_position + Vector3(0, 0, 1.6)
			6:
				if scene.mode == scene.Mode.EXPLORE:
					var id2: String = npc_ids[rng.randi() % npc_ids.size()]
					if scene.npcs[id2]["node"].visible:
						scene._open_dialogue(id2)
			7:
				if scene.mode == scene.Mode.TALK:
					await scene._ask(scene._talk_npc, ["Hello", "Please tell me more", "You are lying", "Tell me now!!"][rng.randi() % 4], "" if rng.randf() < 0.7 else str(clue_ids[rng.randi() % clue_ids.size()]))
			8:
				if scene.mode == scene.Mode.TALK or scene.mode == scene.Mode.NOTEBOOK:
					scene._close_panel()
			9:
				if scene.mode == scene.Mode.EXPLORE and scene.fd != null:
					scene.fd.pass_time()
			10:
				scene._reveal_clue(str(clue_ids[rng.randi() % clue_ids.size()]), "monkey", rng.randf() < 0.5)
			11:
				if scene.mode == scene.Mode.EXPLORE:
					scene.debug_skip_event()
			12: _action("ui_cancel")
			13:
				if scene.mode == scene.Mode.EXPLORE and scene._all_required():
					scene._on_diagnose_requested()
					await _wait(2)
					var b: Control = scene._panel
					if b != null and b.has_method("select"):
						for k in 3:
							b.select(str(clue_ids[rng.randi() % clue_ids.size()]))
						b.check()
					scene._close_panel()
		await _wait(2 + rng.randi() % 4)
	# still alive and responsive: close any panel and press the real keys
	if scene.mode == scene.Mode.PAUSED:
		scene._resume()
	for k in 3:
		scene._close_panel()
	await _wait(5)
	_check(scene.mode == scene.Mode.EXPLORE, "after %d random inputs the level is back in the street and responsive" % steps)
	_check(scene.fd != null and scene.fd.clock.day >= 1, "the Field Days clock is intact")
	print("failures: ", _fails)
	quit(1 if _fails > 0 else 0)

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame
