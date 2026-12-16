extends SceneTree
## Field Days playthrough of krm_l1 (iteration 1): schedules, time units, the hint, the event window, the end of the run.
## Run: xvfb-run ... godot --path game -s res://tests/fd_flow_test.gd
## Needs the level data synced: python tools/sync_content.py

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
	var gs: Node = root.get_node("GameState")
	var settings: Node = root.get_node("Settings")
	settings.tutorial_done = true
	settings.min_reply_seconds = 0.0
	gs.unlocked_levels.assign(["krm_l1"])
	gs.start_level("krm_l1")
	var level: Dictionary = root.get_node("ContentDB").get_level("krm_l1")
	_check(str(level.get("flow", "")) == "field_days", "krm_l1 opts in to Field Days (run tools/sync_content.py if not)")
	var scene: Node = load("res://scenes/level_scene.tscn").instantiate()
	root.add_child(scene)
	await _wait(30)
	if is_instance_valid(scene._intro):
		scene._intro.queue_free()
	_check(scene.fd != null, "the Field Days runner is running")
	var fd: Node = scene.fd
	var clock = fd.clock
	_check(clock.day == 1 and clock.slot_name() == "morning" and clock.units_left == 2, "the run starts on day 1, morning, with 2 time units")
	_check(scene.events.is_empty(), "no real-time event timers run in Field Days")

	# --- who is where --------------------------------------------------------------------------------
	_check(scene.npcs["flower_seller"]["node"].visible, "Lakshmi is at her stall in the morning")
	_check(not scene.npcs["auto_driver"]["node"].visible, "Ravi is away in the morning")
	_check(scene.npcs["vegetable_vendor"]["node"].visible, "Suresh is at his stall in the morning")
	scene.player.global_position = scene.npcs["flower_seller"]["node"].global_position + Vector3(0, 0, -2.6)
	await _wait(3)
	scene._update_npcs(0.1)
	_check(scene._near_npc == "flower_seller", "Lakshmi is in talking range")
	scene.player.global_position = Vector3(0.9, 0.1, 1.0)
	await _wait(3)
	scene._update_npcs(0.1)
	_check(scene._near_npc == "", "an absent citizen cannot be talked to, even standing at their stand")

	# --- the hint ---------------------------------------------------------------------------------------
	var h1: String = scene.show_hint()
	_check(not ("Lakshmi" in h1 or "Ravi" in h1 or "Suresh" in h1), "the hint does not name a citizen")
	_check(h1.length() > 10, "the hint says something")

	# --- time passes by doing things -----------------------------------------------------------------
	scene._open_dialogue("flower_seller")
	await _wait(2)
	_check(clock.units_left == 2, "a time unit is not spent in the middle of a conversation")
	scene._close_panel()
	await _wait(3)
	_check(clock.units_left == 1, "after the conversation one time unit is spent")
	scene._open_dialogue("flower_seller")
	scene._close_panel()
	await _wait(3)
	_check(clock.units_left == 1, "talking to the same person again in the same slot is free")
	scene._open_dialogue("vegetable_vendor")
	scene._close_panel()
	await _wait(60)
	_check(clock.slot_name() == "noon" and clock.day == 1, "the second action moves on to noon")
	_check(scene.npcs["auto_driver"]["node"].visible, "Ravi turns up at noon")
	var ravi_noon: Vector3 = scene.npcs["auto_driver"]["node"].position
	_check(absf(ravi_noon.x - 0.9) < 0.01 and absf(ravi_noon.z - 3.5) < 0.01, "Ravi is at the auto stand at noon")
	scene._open_dialogue("auto_driver")
	scene._close_panel()
	await _wait(3)
	fd.pass_time()
	await _wait(60)
	_check(clock.slot_name() == "evening", "pass the time moves to the evening")
	_check(not scene.npcs["flower_seller"]["node"].visible, "Lakshmi has gone by the evening")
	var ravi_eve: Vector3 = scene.npcs["auto_driver"]["node"].position
	_check(absf(ravi_eve.x - 9.0) < 0.01, "Ravi is stuck at the corner in the evening")
	_check(not fd.fired("drizzle"), "the drizzle has not come on day 1")

	# --- the event window --------------------------------------------------------------------------------
	scene.player.global_position = Vector3(23.0, 0.1, 0.5)    # far from the market, as at the start
	for i in 3:
		fd.pass_time()
		await _wait(60)
	_check(clock.day == 2 and clock.slot_name() == "evening", "now it is day 2, evening")
	_check(fd.fired("drizzle"), "the drizzle came on day 2 in the evening")
	_check(not ("clue_road_floods" in gs.clues_found), "a player who was away did not see it happen")
	var h2: String = scene.show_hint()
	_check("while you were away" in h2, "the hint tells you something happened while you were away")
	scene.player.global_position = Vector3(-4.0, 0.1, 0.0)
	await _wait(10)
	_check("clue_road_floods" in gs.clues_found, "walking up to the aftermath still gives the clue")

	# --- a player who is there sees it at once (second run, with the debug skip) ---------------------------------------
	scene.queue_free()
	await _wait(5)
	gs.start_level("krm_l1")
	var scene2: Node = load("res://scenes/level_scene.tscn").instantiate()
	root.add_child(scene2)
	await _wait(30)
	if is_instance_valid(scene2._intro):
		scene2._intro.queue_free()
	scene2.debug_skip_event()
	await _wait(60)
	_check(scene2.fd.fired("drizzle") and "clue_road_floods" in gs.clues_found, "standing in the market when it comes, you see it at once")

	# --- the end of the run ----------------------------------------------------------------------------------------
	for i in 20:
		scene2.fd.pass_time()
		await _wait(40)
	_check(scene2.fd.run_over and scene2.fd.clock.over, "the run ends after the last evening")
	await create_timer(1.6).timeout
	_check(scene2.mode == scene2.Mode.PAUSED, "with too little evidence the player is offered a fresh start")

	# --- the evidence board ------------------------------------------------------------------------------------------
	scene2.queue_free()
	await _wait(5)
	gs.start_level("krm_l1")
	var scene3: Node = load("res://scenes/level_scene.tscn").instantiate()
	root.add_child(scene3)
	await _wait(30)
	if is_instance_valid(scene3._intro):
		scene3._intro.queue_free()
	var ev = scene3.fd.evidence
	scene3._reveal_clue("clue_customers_gone", "flower_seller", false)
	scene3._reveal_clue("clue_traffic_corner", "auto_driver", false)
	scene3._reveal_clue("clue_waste_near_drains", "vegetable_vendor", false)
	scene3._reveal_clue("clue_road_floods", "", true)
	scene3._reveal_clue("clue_rumour_police", "auto_driver", false)
	_check(ev.state("clue_road_floods") == "confirmed" and ev.state("clue_customers_gone") == "heard", "what you saw is confirmed, what you were told is heard once")
	_check(ev.state("clue_rumour_police") == "rumour", "hearsay shows up as a rumour")
	scene3._reveal_clue("clue_customers_gone", "auto_driver", false)
	_check(ev.state("clue_customers_gone") == "confirmed", "a second source confirms a clue you only heard")
	scene3._open_notebook()
	await _wait(3)
	_check(scene3.mode == scene3.Mode.NOTEBOOK, "the notebook opens")
	scene3._close_panel()
	scene3._on_diagnose_requested()
	await _wait(5)
	var board: Control = scene3._panel
	_check(board.has_method("check") and scene3.mode == scene3.Mode.DIAGNOSE, "in Field Days the diagnosis step is the evidence board")
	board.select("clue_customers_gone")
	board.select("clue_waste_near_drains")
	_check(board.links().size() == 1, "two clicks draw an arrow")
	board.select("clue_customers_gone")
	board.select("clue_waste_near_drains")
	_check(board.links().size() == 1, "the same arrow is not drawn twice")
	board.link("clue_traffic_corner", "clue_road_floods")
	board.link("clue_road_floods", "clue_rumour_police")
	var r1: Dictionary = board.check()
	_check(r1["checked"] == 3 and r1["right"] == 0 and not r1["complete"], "a wrong guess: three checked, none right, and not which")
	_check(ev.checks_left() == 5 and not scene3.diagnosed, "a check was spent and nothing is accepted yet")
	board.unlink(2)
	board.unlink(1)
	board.unlink(0)
	board.link("clue_waste_near_drains", "clue_road_floods")
	board.link("clue_road_floods", "clue_traffic_corner")
	board.link("clue_traffic_corner", "clue_rumour_police")
	var r2: Dictionary = board.check()
	_check(r2["right"] == 2 and not r2["complete"], "two right links and a rumour: two of three")
	board.unlink(2)
	board.link("clue_traffic_corner", "clue_customers_gone")
	var r3: Dictionary = board.check()
	_check(r3["right"] == 3 and r3["complete"], "the true chain is accepted")
	await create_timer(2.8).timeout
	_check(scene3.diagnosed and scene3.mode == scene3.Mode.PLAN, "completing the chain opens the planning board")
	# more checks come from new days and the end of the run
	var ev2 = scene3.fd.evidence
	var before: int = ev2.checks_left()
	scene3.fd.clock.advance_slot()
	scene3.fd.clock.advance_slot()
	scene3.fd.clock.advance_slot()
	await _wait(5)
	_check(ev2.checks_left() == before + 2, "a new day gives two more checks")
	print("failures: ", _fails)
	quit(1 if _fails > 0 else 0)
