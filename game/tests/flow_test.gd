extends SceneTree
## Automated playthrough of one level, driven through the level scene's own methods.
## Run: xvfb-run ... godot --path game -s res://tests/flow_test.gd -- <level_id> <shots_dir> [perfect|partial]
## Prints PASS / FAIL lines and exits non-zero if anything failed.

const FlowMode := preload("res://scripts/logic/flow_mode.gd")

var _fails := 0
var _shots := ""

func _check(cond: bool, what: String) -> void:
	if cond:
		print("PASS  ", what)
	else:
		print("FAIL  ", what)
		_fails += 1

func _shot(name: String) -> void:
	if _shots == "":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_shots, name])

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _initialize() -> void:
	await process_frame   # let the autoloads finish _ready()
	await process_frame
	var args := OS.get_cmdline_user_args()
	var level_id: String = args[0] if args.size() > 0 else "krm_l1"
	_shots = args[1] if args.size() > 1 else ""
	var mode: String = args[2] if args.size() > 2 else "perfect"
	FlowMode.force_classic = true   # this test covers the classic flow; fd_flow_test.gd covers Field Days
	var gs: Node = root.get_node("GameState")
	var cdb: Node = root.get_node("ContentDB")
	var ai: Node = root.get_node("AiClient")
	var settings: Node = root.get_node("Settings")
	settings.tutorial_done = true
	settings.min_reply_seconds = 0.0   # the 3 s "thinking" pause is checked in hint_test.gd
	gs.unlocked_levels.assign(["krm_l1"])
	gs.best_scores.clear()
	await ai.check_health()
	print("AI service up: ", ai.service_up)
	var level: Dictionary = cdb.get_level(level_id)
	_check(not level.is_empty(), "level %s loads from ContentDB" % level_id)
	gs.start_level(level_id)
	var scene: Node = load("res://scenes/level_scene.tscn").instantiate()
	root.add_child(scene)
	await _wait(30)
	scene._intro.queue_free()
	_check(scene.npcs.size() == level["npcs"].size(), "all %d citizens spawned" % level["npcs"].size())
	await _shot("01_street")

	# --- talk to everyone, as a player would ---------------------------------------------
	var first := true
	for npc in level["npcs"]:
		var id: String = npc["id"]
		var pos: Vector3 = scene.npcs[id]["node"].global_position
		scene.player.global_position = pos + Vector3(0, 0, 2.6 if pos.z < 0.0 else -2.6)
		await _wait(3)
		scene._update_npcs(0.1)
		_check(scene._near_npc == id, "%s is in talking range" % id)
		scene._open_dialogue(id)
		await _wait(3)
		_check(scene.mode == scene.Mode.TALK, "dialogue opens for %s" % id)
		await scene._ask(id, "Hello!")
		for k in 3:
			await scene._ask(id, "What has been bothering you lately?")
		if first:
			await _shot("02_dialogue")
			first = false
		scene._close_panel()
		await _wait(2)
	print("clues after talking: ", gs.clues_found)
	# a fact that is only told after an event (a Field Days second-hand telling) must never be said in the classic flow
	for n in level["npcs"]:
		for sh in n["knowledge_shards"]:
			if sh.has("after_event"):
				_check(not (str(sh["reveals_clue"]) in gs.clues_found), "%s's second-hand telling of %s is not said in the classic flow" % [n["id"], sh["after_event"]])

	# --- stations: walk up and press E, as a player would ---------------------------------
	for sid in scene.stations.keys():
		var sp: Vector3 = scene.stations[sid]["pos"]
		scene.player.global_position = sp + Vector3(0, 0.1, -1.0 if sp.z > 0.0 else 1.0)
		await _wait(3)
		scene._update_npcs(0.1)
		_check(scene._near_station == sid, "station %s is in range" % sid)
		scene.inspect_station(sid)
		await _wait(2)
		_check(str(scene.stations[sid]["data"]["reveals_clue"]) in gs.clues_found, "station %s gave its clue" % sid)
		if scene.mode != scene.Mode.EXPLORE:   # a station with its own screen (a chart, spec sheets): the player closes it
			scene._close_panel()
			await _wait(2)
	if not scene.stations.is_empty():
		await _shot("02b_station")

	# --- the rain ------------------------------------------------------------------------------
	var n_events: int = scene.events.size()
	for i in n_events:
		scene.debug_skip_event()
		await _wait(4)
	_check(scene.events.all(func(e: Dictionary) -> bool: return e["fired"]), "all %d timer events fired" % n_events)
	var clue_wait := 0.0   # an event can hold its clue back until its scene has played (clue_delay)
	for ev_def in level.get("events", []):
		clue_wait = maxf(clue_wait, float((ev_def as Dictionary).get("clue_delay", 0.0)))
	await create_timer(9.0 + clue_wait + 1.0).timeout
	await _shot("03_event")
	for c in level["diagnosis"]["required_clues"]:
		_check(c in gs.clues_found, "clue %s found" % c)

	# --- notebook and diagnosis ------------------------------------------------------------------
	scene.player.global_position = Vector3(-18, 0.2, 0)
	scene._open_notebook()
	await _wait(5)
	await _shot("04_notebook")
	_check(scene._all_required(), "notebook allows naming the cause")
	scene._close_panel()
	scene._on_diagnose_requested()
	await _wait(5)
	await _shot("05_diagnosis")
	var wrong_id := ""
	var right_id := ""
	for c in level["diagnosis"]["causes"]:
		if c["correct"]:
			right_id = c["id"]
		elif wrong_id == "":
			wrong_id = c["id"]
	var dp: Control = scene._panel
	dp._select(wrong_id)
	dp.chosen.emit(wrong_id)
	await _wait(3)
	_check(not scene.diagnosed, "a wrong cause is not accepted")
	await _shot("06_wrong")
	dp._select(right_id)
	dp.chosen.emit(right_id)
	var chain: Dictionary = level["diagnosis"].get("chain_builder", {})
	if dp.has_chain():
		_check(chain.has("bottleneck") and chain.has("symptom"), "the level file carries the cause chain")
		await create_timer(0.3).timeout
		_check(not scene.diagnosed, "the root cause alone does not finish the chain")
		_check(dp.picked("cause").get("id", "") == right_id, "the root cause is on the chain")
		for step in ["bottleneck", "symptom"]:
			var waited := 0.0
			while dp.current_step() != step and waited < 3.0:
				await create_timer(0.1).timeout
				waited += 0.1
			_check(dp.current_step() == step, "the chain moves on to the %s" % step)
			var bad_id := ""
			var good_id := ""
			for o in chain[step]["options"]:
				if o["correct"]:
					good_id = o["id"]
				elif bad_id == "":
					bad_id = o["id"]
			dp.answer(bad_id)
			await _wait(2)
			_check(dp.current_step() == step and dp.picked(step).is_empty(), "a wrong %s link is refused" % step)
			if step == "bottleneck":
				await _shot("06b_chain_wrong")
			dp.answer(good_id)
			await _wait(2)
			_check(not dp.picked(step).is_empty(), "the right %s link is kept" % step)
			if step == "bottleneck":
				await _shot("06c_chain_bottleneck")
		_check(dp.picked("symptom").get("clue", "") in level["diagnosis"]["required_clues"], "the last link cites a clue the player found")
		await create_timer(2.2).timeout
	else:
		await create_timer(1.8).timeout
	_check(scene.diagnosed, "the right cause is accepted")
	_check(scene.mode == scene.Mode.PLAN, "planning board opens")
	await _wait(3)
	await _shot("07_board_empty")

	# --- planning ---------------------------------------------------------------------------------
	var board: Control = scene._panel
	var sol: Dictionary = level["solution"]
	var reqs: Array = sol["requirements"]
	var decoy_card := ""
	for c in sol["cards"]:
		if c.get("decoy", false):
			decoy_card = c["id"]
	# over-budget attempt must be refused
	var spent_before: int = board.spent()
	for c in sol["cards"]:
		board.place(c["id"], sol["zones"][0])
	_check(board.spent() <= sol["budget"], "budget is never exceeded (spent %d of %d)" % [board.spent(), sol["budget"]])
	for c in sol["cards"]:
		board.remove(c["id"])
	# a citizen pushes back on a decoy and on a right card in the wrong place (written lines; the AI is off)
	var lr: GDScript = load("res://scripts/logic/local_rules.gd")
	if decoy_card != "":
		board.place(decoy_card, sol["zones"][0])
		_check(board.last_reaction.get("kind", "") == "decoy" and str(board.last_reaction.get("says", "")) != "",
			"a citizen reacts to the decoy card")
		await _shot("07b_counter_argument")
		board.remove(decoy_card)
		_check(board.last_reaction.is_empty(), "the reaction goes when the card is taken back")
	var wrong_zone := ""
	for z in sol["zones"]:
		if z != reqs[0]["rule"]["zone"]:
			wrong_zone = z
			break
	board.place(reqs[0]["rule"]["card"], wrong_zone)
	_check(board.last_reaction.get("kind", "") == "wrong_zone", "a citizen reacts to a right card in the wrong place")
	var said := str(board.last_reaction.get("says", "")).to_lower()
	for r in reqs:
		_check(said.find(str(r["rule"]["zone"]).replace("_", " ")) == -1, "the reaction does not name the zone of %s" % r["id"])
	board.place(reqs[0]["rule"]["card"], reqs[0]["rule"]["zone"])
	_check(board.last_reaction.is_empty(), "no reaction when a card is in the right place")
	board.remove(reqs[0]["rule"]["card"])
	var plan_n := 3 if mode == "perfect" else 2
	for i in plan_n:
		var rule: Dictionary = reqs[i]["rule"]
		board.place(rule["card"], rule["zone"])
	if mode == "partial" and decoy_card != "":
		board.place(decoy_card, sol["zones"][0])
	await _wait(3)
	await _shot("08_board_filled")
	board.submit()
	# The camera sweep ("the street changes") plays before the results; it takes several seconds, so wait for the
	# results screen to open instead of for a fixed second. (Do not preload world_fx.gd here: autoloads are not
	# compiled yet when this script is.)
	var waited := 0.0
	while scene.mode != scene.Mode.RESULTS and waited < 90.0:
		await create_timer(0.5).timeout
		waited += 0.5
		# a level with a hands-on repair (cmr_l3) waits for the player: press Space, which finishes the repair
		for ch in scene._ui.get_children():
			if ch.get_script() != null and str(ch.get_script().resource_path).ends_with("repair_bench.gd"):
				var key := InputEventKey.new()
				key.keycode = KEY_SPACE
				key.pressed = true
				ch._unhandled_input(key)
	await create_timer(1.0).timeout
	_check(scene.mode == scene.Mode.RESULTS, "results screen opens")
	await create_timer(4.5).timeout
	await _shot("09_results")
	var badge: Node = scene._panel.find_child("ZeroWasteBadge", true, false)
	if mode == "perfect":
		_check(badge != null, "the Zero-Waste badge shows for three needs and no decoy")
	else:
		_check(badge == null, "no Zero-Waste badge for a partial plan with a decoy")
	# "Try again" puts the street back
	var refs_now: Dictionary = scene.refs
	scene._try_again()
	await _wait(3)
	_check(scene.mode == scene.Mode.PLAN, "Try again opens the board")
	_check(scene.player.cam.current, "the player's camera is back after Try again")
	_check(scene.get_node_or_null("CutsceneExtras") == null, "the cutscene's extra props are gone after Try again")
	for e in level["world_effects"]:
		for name in e["show_props"]:
			var wfx: GDScript = load("res://scripts/world/world_fx.gd")
			for n in wfx.nodes(refs_now, str(name)):
				_check(not (n as Node3D).visible, "'%s' is hidden again after Try again" % name)
	var expected := 0
	var sc: Dictionary = level["scoring"]
	if plan_n == 3:
		expected = sc["x"] + sc["y"] + sc["z"]
	else:
		expected = sc["x"] + sc["y"]
	_check(gs.best_score(level_id) == expected, "score recorded: %d (expected %d)" % [gs.best_score(level_id), expected])
	var targets: Array = []
	for t in gs.UNLOCK_AFTER.keys():
		if gs.UNLOCK_AFTER[t] == level_id:
			targets.append(t)
	if targets.is_empty():
		print("note: %s is the last level of its chain, nothing to unlock" % level_id)
	else:
		# the rule comes from the level file: one attempt at or above unlock_next_at opens the next level
		var should: bool = expected >= int(sc["unlock_next_at"])
		var all_open := true
		var any_open := false
		for t in targets:
			all_open = all_open and gs.is_unlocked(t)
			any_open = any_open or gs.is_unlocked(t)
		if should:
			_check(all_open, "%d points (threshold %d) unlocks %s" % [expected, int(sc["unlock_next_at"]), targets])
		else:
			_check(not any_open, "%d points (threshold %d) does not unlock %s" % [expected, int(sc["unlock_next_at"]), targets])
	print("RESULT fails=", _fails)
	quit(_fails)
