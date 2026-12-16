extends SceneTree
## A Field Days playthrough of any ported level, driven by the level's own data: schedules, an event window, the
## trust gate, the evidence board, the stress test, the ward meeting, the score and the epilogue.
## Run: xvfb-run ... godot --path game -s res://tests/fd_level_test.gd -- <level_id>      (run tools/sync_content.py first)

const FieldScore := preload("res://scripts/logic/field_score.gd")
const MeetingRules := preload("res://scripts/logic/meeting_rules.gd")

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
	var lid: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "krm_l2"
	var gs: Node = root.get_node("GameState")
	var settings: Node = root.get_node("Settings")
	settings.tutorial_done = true
	settings.min_reply_seconds = 0.0
	root.get_node("SaveGame").save_path = "user://test_save.json"   # never touch a real save
	gs.best_scores.clear()
	gs.patterns.clear()
	gs.unlocked_levels.assign([lid])
	gs.start_level(lid)
	var level: Dictionary = root.get_node("ContentDB").get_level(lid)
	_check(str(level.get("flow", "")) == "field_days", "%s opts in to Field Days" % lid)
	var scene: Node = load("res://scenes/level_scene.tscn").instantiate()
	root.add_child(scene)
	await _wait(30)
	if is_instance_valid(scene._intro):
		scene._intro.queue_free()
	var fd: Node = scene.fd
	_check(fd != null and fd.clock.days == 3, "the runner is running with 3 days")
	_check(scene.events.is_empty(), "no real-time timers")
	# --- schedules: someone is away at some time, and everyone is somewhere at some time ----------------------------------
	var seen_present: Dictionary = {}
	var someone_away := false
	for k in 9:
		for id in scene.npcs.keys():
			if scene.npcs[id]["node"].visible:
				seen_present[id] = true
			else:
				someone_away = true
		fd.pass_time()
		await _wait(50)
		if fd.clock.over:
			break
	_check(someone_away, "someone is away at some part of the day")
	_check(seen_present.size() == scene.npcs.size(), "everyone is around at some part of the day")
	# --- trust gate ---------------------------------------------------------------------------------------------------------
	scene.queue_free()
	await _wait(5)
	gs.start_level(lid)
	var s2: Node = load("res://scenes/level_scene.tscn").instantiate()
	root.add_child(s2)
	await _wait(30)
	if is_instance_valid(s2._intro):
		s2._intro.queue_free()
	var gated_npc := ""
	var gated_shard: Dictionary = {}
	for n in level["npcs"]:
		for sh in n["knowledge_shards"]:
			if sh.has("min_trust"):
				gated_npc = str(n["id"])
				gated_shard = sh
	_check(gated_npc != "" and str(gated_shard["id"]) in s2.fd.withheld_for(gated_npc), "one citizen holds a fact back at first")
	s2.fd._shown[gated_npc] = [str(gated_shard["unlocked_by"])]
	_check(not (str(gated_shard["id"]) in s2.fd.withheld_for(gated_npc)), "showing the right clue unlocks it")
	s2.fd._shown.clear()
	var t0: int = s2.fd.trust.value(gated_npc)
	var polite := 0
	while str(gated_shard["id"]) in s2.fd.withheld_for(gated_npc) and polite < 12:
		s2.fd.trust.apply(gated_npc, "polite")
		polite += 1
	_check(not (str(gated_shard["id"]) in s2.fd.withheld_for(gated_npc)) and polite <= 8, "patience also opens it (%d polite questions from %d)" % [polite, t0])
	# --- a missed event is never lost for good: a second-hand telling covers it ------------------------------------------
	var late_shard: Dictionary = {}
	var late_npc := ""
	var late_event: Dictionary = {}
	for n in level["npcs"]:
		for sh in n["knowledge_shards"]:
			if sh.has("after_event"):
				for ev in level["events"]:
					if str(ev["id"]) == str(sh["after_event"]) and str(ev.get("reveals_clue", "")) in level["diagnosis"]["required_clues"] and late_shard.is_empty():
						late_shard = sh
						late_npc = str(n["id"])
						late_event = ev
	_check(not late_shard.is_empty(), "an event clue has a second-hand telling (after_event)")
	_check(str(late_shard["id"]) in s2.fd.withheld_for(late_npc), "the second-hand telling is not told before the event")
	s2.player.global_position = Vector3(-60.0, 0.1, 40.0)   # far from every event place
	var guard := 0
	while not s2.fd.fired(str(late_event["id"])) and guard < 12:
		s2.fd.pass_time()
		await _wait(50)
		guard += 1
	_check(s2.fd.fired(str(late_event["id"])), "the event happened while the player was elsewhere")
	for k in 3:
		s2.fd.pass_time()
		await _wait(50)
	_check(not (str(late_event["reveals_clue"]) in gs.clues_found), "the player did not see it, and its aftermath has passed")
	_check(not (str(late_shard["id"]) in s2.fd.withheld_for(late_npc)), "but now the citizen can tell it second-hand")
	s2._open_dialogue(late_npc)
	await _wait(3)
	var asks := 0
	while not (str(late_event["reveals_clue"]) in gs.clues_found) and asks < 8:
		await s2._ask(late_npc, "What has been happening?")
		asks += 1
	_check(str(late_event["reveals_clue"]) in gs.clues_found, "asking gets the clue after %d question(s)" % asks)
	_check(s2.fd.evidence.state(str(late_event["reveals_clue"])) == "heard", "it is only heard once, not confirmed")
	s2._close_panel()
	await _wait(3)
	# the run goes on from a fresh scene for the rest of the checks
	s2.queue_free()
	await _wait(5)
	gs.start_level(lid)
	s2 = load("res://scenes/level_scene.tscn").instantiate()
	root.add_child(s2)
	await _wait(30)
	if is_instance_valid(s2._intro):
		s2._intro.queue_free()
	# --- the event window ---------------------------------------------------------------------------------------------------
	var ev_clue := ""
	for ev in level["events"]:
		if ev.has("day") and str(ev.get("reveals_clue", "")) in level["diagnosis"]["required_clues"]:
			ev_clue = str(ev["reveals_clue"])
	s2.debug_skip_event()
	await _wait(60)
	var first_ev: Dictionary = {}
	for ev in level["events"]:
		if ev.has("day"):
			first_ev = ev
			break
	_check(s2.fd.fired(str(first_ev["id"])), "the first event fires in its own day and slot")
	# --- all the required clues (every source), then the board ------------------------------------------------------------
	for n in level["npcs"]:
		for sh in n["knowledge_shards"]:
			var c := str(sh.get("reveals_clue", ""))
			if c != "" and not bool(sh.get("rumour", false)):
				s2._reveal_clue(c, str(n["id"]), false)
	for st in level.get("stations", []):
		if str(st.get("reveals_clue", "")) != "":
			s2._reveal_clue(str(st["reveals_clue"]), str(st["id"]), true)
	for ev in level["events"]:
		if str(ev.get("reveals_clue", "")) != "":
			s2._reveal_clue(str(ev["reveals_clue"]), "", true)
	for n in level["npcs"]:
		for sh in n["knowledge_shards"]:
			if bool(sh.get("rumour", false)):
				s2._reveal_clue(str(sh["reveals_clue"]), str(n["id"]), false)
	_check(s2._all_required(), "every required clue can be had")
	var truth: Array = level["diagnosis"]["chain_links"]
	s2._on_diagnose_requested()
	await _wait(5)
	var board: Control = s2._panel
	_check(board.has_method("check"), "diagnosis is the evidence board")
	var rumour_id := ""
	for n in level["npcs"]:
		for sh in n["knowledge_shards"]:
			if bool(sh.get("rumour", false)):
				rumour_id = str(sh["reveals_clue"])
	board.link(str(truth[0]["from"]), rumour_id)
	var r0: Dictionary = board.check()
	_check(int(r0["right"]) == 0, "a link through the rumour is never right")
	board.unlink(0)
	for l in truth:
		board.link(str(l["from"]), str(l["to"]))
	var done := false
	for i in 3:
		var r: Dictionary = board.check()
		if bool(r.get("complete", false)):
			done = true
			break
		for k in (r["checked"] if r.has("checked") else 3):
			pass
		break
	if not done:
		# a chain of more than three links is checked in batches: drop the verified ones from the front and re-check
		board.unlink(0)
		board.unlink(0)
		board.unlink(0)
		for l in truth:
			board.link(str(l["from"]), str(l["to"]))
	# the first three links are checked each time, so a long chain is completed by checking the full list once the evidence allows it
	var res: Dictionary = board.check()
	_check(bool(res.get("complete", false)) or done, "the true chain completes the board")
	await create_timer(2.8).timeout
	_check(s2.diagnosed and s2.mode == s2.Mode.PLAN, "completing the chain opens the planning board")
	# --- plan, stress test, meeting, results --------------------------------------------------------------------------------
	var pb: Control = s2._panel
	for r in level["solution"]["requirements"]:
		pb.place(str(r["rule"]["card"]), str(r["rule"]["zone"]))
	pb.submit()
	await _wait(5)
	var sp: Control = s2._panel
	_check(sp.has_signal("patch_requested") and bool(sp._result["all_ok"]), "the root-cause plan holds every shock and keeps every group content")
	sp.accepted.emit()
	await _wait(5)
	var wm: Control = s2._panel
	_check(wm.has_method("submit_answer"), "the ward meeting opens")
	var shares: Array = []
	for m in level["ward_meeting"]["members"]:
		var cite: String = str(m["expects"][0])
		wm.toggle(cite)
		shares.append(MeetingRules.verdict(m, [cite], s2.fd.evidence)["share"])
		await wm.submit_answer()
		wm.next()
	var waited := 0.0
	while s2.mode != s2.Mode.RESULTS and waited < 90.0:
		await create_timer(0.5).timeout
		waited += 0.5
		for ch in s2._ui.get_children():
			if ch.get_script() != null and str(ch.get_script().resource_path).ends_with("repair_bench.gd"):
				var key := InputEventKey.new()
				key.keycode = KEY_SPACE
				key.pressed = true
				ch._unhandled_input(key)
	_check(s2.mode == s2.Mode.RESULTS, "the results open")
	var ins_pts: int = int(FieldScore.insight(s2.fd.evidence, truth, true)["points"])
	var plan_max: int = int(level["scoring"]["x"]) + int(level["scoring"]["y"]) + int(level["scoring"]["z"])
	var expect: int = plan_max + 100 + ins_pts + MeetingRules.points(shares)
	_check(gs.best_score(lid) == expect, "score = plan %d + resilience 100 + insight %d + defence %d = %d (got %d)" % [plan_max, ins_pts, MeetingRules.points(shares), expect, gs.best_score(lid)])
	_check(s2._panel.find_child("ScoreBreakdown", true, false) != null, "the results show how the score adds up")
	var nxt := ""
	for target in gs.UNLOCK_AFTER.keys():
		if gs.UNLOCK_AFTER[target] == lid:
			nxt = str(target)
	if nxt != "":
		_check(gs.is_unlocked(nxt), "the next level (%s) unlocks" % nxt)
	var months := false
	for b in s2._panel.find_children("*", "Button", true, false):
		if str((b as Button).text).begins_with("Months later"):
			months = true
	_check(months, "the results offer 'Months later'")
	_check(gs.patterns.size() >= 2, "the player learned patterns (%s)" % str(gs.patterns))
	print("failures: ", _fails)
	quit(1 if _fails > 0 else 0)
