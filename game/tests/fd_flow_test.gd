extends SceneTree
## Field Days playthrough of krm_l1 (iteration 1): schedules, time units, the hint, the event window, the end of the run.
## Run: xvfb-run ... godot --path game -s res://tests/fd_flow_test.gd
## Needs the level data synced: python tools/sync_content.py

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
	var gs: Node = root.get_node("GameState")
	var settings: Node = root.get_node("Settings")
	settings.tutorial_done = true
	settings.min_reply_seconds = 0.0
	gs.unlocked_levels.assign(["krm_l1"])
	root.get_node("SaveGame").save_path = "user://test_save.json"   # never touch a real save
	gs.best_scores.clear()
	gs.patterns.clear()   # a fresh player: what was learned in an earlier run must not change this one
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
	# --- the plan and the stress test --------------------------------------------------------------------------------
	var pb: Control = scene3._panel
	pb.place("widen_road", "junction")
	pb.place("more_police", "market_street")
	pb.submit()
	await _wait(5)
	var sp: Control = scene3._panel
	_check(sp.has_signal("patch_requested") and scene3.mode == scene3.Mode.PLAN, "submitting a plan opens the stress test first")
	_check(int(sp._result["held"]) == 0, "a plan of decoys breaks under every shock")
	sp.patch_requested.emit()
	await _wait(5)
	var pb2: Control = scene3._panel
	_check(pb2.has_method("place") and pb2.placements.size() == 2, "patching goes back to the board with the cards still in place")
	pb2.remove("widen_road")
	pb2.remove("more_police")
	pb2.place("clear_drains", "market_street")
	pb2.place("vendor_waste_plan", "vendor_area")
	pb2.place("monsoon_plan", "market_street")
	pb2.submit()
	await _wait(5)
	var sp2: Control = scene3._panel
	_check(bool(sp2._result["all_ok"]), "the root-cause plan holds and keeps everyone content")
	sp2.accepted.emit()
	await _wait(5)
	var wm: Control = scene3._panel
	_check(wm.has_method("submit_answer") and scene3.mode == scene3.Mode.PLAN, "accepting the plan opens the ward meeting")
	var mem: Array = level["ward_meeting"]["members"]
	var answers_cited := [["clue_road_floods"], ["clue_waste_near_drains"], ["clue_rumour_police", "clue_customers_gone"]]
	var shares: Array = []
	for k in 3:
		for c in answers_cited[k]:
			wm.toggle(c)
		var verdict: Dictionary = MeetingRules.verdict(mem[k], answers_cited[k], scene3.fd.evidence)
		shares.append(verdict["share"])
		var said: String = await wm.submit_answer()
		_check(said == mem[k]["replies"][verdict["verdict"]], "member %d reacts with the written reply for a %s answer (AI off)" % [k + 1, verdict["verdict"]])
		wm.next()
	_check(shares == [1.0, 0.6, 0.0], "a confirmed answer, a heard-once answer, and one tainted by hearsay")
	var waited := 0.0
	while scene3.mode != scene3.Mode.RESULTS and waited < 90.0:
		await create_timer(0.5).timeout
		waited += 0.5
	_check(scene3.mode == scene3.Mode.RESULTS, "accepting the plan goes on to the results")
	var ins_pts: int = int(FieldScore.insight(scene3.fd.evidence, level["diagnosis"]["chain_links"], true)["points"])
	var def_pts := MeetingRules.points(shares)
	_check(def_pts == 53, "the meeting was worth 53 of 100")
	_check(gs.best_score("krm_l1") == 500 + 100 + ins_pts + def_pts, "the full plan scores plan 500 + resilience 100 + insight %d + defence %d" % [ins_pts, def_pts])
	_check(scene3._panel.find_child("ScoreBreakdown", true, false) != null, "the results show how the score adds up")
	_check(gs.is_unlocked("krm_l2"), "500 plan points unlock the next level")
	# --- aftermath and patterns -------------------------------------------------------------------------------------------
	_check("pattern_trace_back" in gs.patterns and "pattern_relief_fades" in gs.patterns and "pattern_everyone_pays" in gs.patterns, "the player learned three patterns from this run")
	_check(not ("pattern_prove_it" in gs.patterns), "one strong answer did not earn the meeting pattern")
	_check(scene3._panel.find_child("PatternsLearned", true, false) != null, "the results show what was learned")
	var months: Button = null
	for b in scene3._panel.find_children("*", "Button", true, false):
		if str((b as Button).text).begins_with("Months later"):
			months = b
	_check(months != null, "the results offer 'Months later'")
	months.pressed.emit()
	await _wait(3)
	var epi: Control = null
	for ch in scene3._ui.get_children():
		if ch.has_signal("closed") and ch.get_script() != null and str(ch.get_script().resource_path).ends_with("epilogue_panel.gd"):
			epi = ch
	_check(epi != null and not scene3._panel.visible, "the epilogue opens over the results")
	epi.closed.emit()
	await _wait(3)
	_check(scene3._panel.visible, "and closing it brings the results back")
	scene3._open_notebook()
	await _wait(3)
	var found_lesson := false
	for l in scene3._panel.find_children("*", "Label", true, false):
		if str((l as Label).text).begins_with("Trace it back"):
			found_lesson = true
	_check(found_lesson, "the notebook lists what you have learned")
	scene3._close_panel()
	# more checks come from new days and the end of the run
	var ev2 = scene3.fd.evidence
	var before: int = ev2.checks_left()
	scene3.fd.clock.advance_slot()
	scene3.fd.clock.advance_slot()
	scene3.fd.clock.advance_slot()
	await _wait(5)
	_check(ev2.checks_left() == before + 2, "a new day gives two more checks")

	# --- trust and showing evidence ----------------------------------------------------------------------------------
	scene3.queue_free()
	await _wait(5)
	gs.start_level("krm_l1")
	var s4: Node = load("res://scenes/level_scene.tscn").instantiate()
	root.add_child(s4)
	await _wait(30)
	if is_instance_valid(s4._intro):
		s4._intro.queue_free()
	var tr = s4.fd.trust
	_check(tr.value("vegetable_vendor") == 25 and tr.value("flower_seller") == 45, "citizens start with the trust the level file gives them")
	s4._open_dialogue("vegetable_vendor")
	await _wait(3)
	_check("s1" in s4.fd.withheld_for("vegetable_vendor"), "Suresh holds back the fact about the drain at first")
	await s4._ask("vegetable_vendor", "Where do the leftovers go?")
	await s4._ask("vegetable_vendor", "Where do the leftovers go?")
	_check(not ("clue_waste_near_drains" in gs.clues_found), "asking plainly does not get it out of him")
	await s4._ask("vegetable_vendor", "You are lying, it is your fault")
	_check(tr.value("vegetable_vendor") == 10, "accusing him lowers his trust")
	s4._close_panel()
	await _wait(3)
	s4._open_dialogue("flower_seller")   # meet everyone who is here, so the hint can be about Suresh
	s4._close_panel()
	await _wait(3)
	s4.fd._talked_ever["auto_driver"] = true   # the two talks above moved the day on to noon, when Ravi is about too
	var hguard: String = s4.show_hint()
	_check("holding something back" in hguard, "the hint tells you someone is holding something back")
	# evidence: show him what you saw
	s4._reveal_clue("clue_road_floods", "", true)
	s4._open_dialogue("vegetable_vendor")
	await _wait(3)
	await s4._ask("vegetable_vendor", "I want to show you something: the road floods. What do you make of this?", "clue_road_floods")
	_check("s1" not in s4.fd.withheld_for("vegetable_vendor"), "showing him the flooded road unlocks what he was holding back")
	await s4._ask("vegetable_vendor", "Where do the leftovers go?")
	_check("clue_waste_near_drains" in gs.clues_found, "then he tells you about the drain")
	s4._close_panel()
	# patience: polite questions and coming back also work
	s4.queue_free()
	await _wait(5)
	gs.start_level("krm_l1")
	var s5: Node = load("res://scenes/level_scene.tscn").instantiate()
	root.add_child(s5)
	await _wait(30)
	if is_instance_valid(s5._intro):
		s5._intro.queue_free()
	s5._open_dialogue("vegetable_vendor")
	await _wait(3)
	for i in 4:
		await s5._ask("vegetable_vendor", "Could you please tell me how your day was?")
	_check(s5.fd.trust.value("vegetable_vendor") == 41, "four polite questions raise trust from 25 to 41")
	_check("s1" in s5.fd.withheld_for("vegetable_vendor"), "not enough yet")
	s5._close_panel()
	await _wait(3)
	for i in 3:
		s5.fd.pass_time()
		await _wait(60)
	s5._open_dialogue("vegetable_vendor")
	await _wait(3)
	_check(s5.fd.trust.value("vegetable_vendor") == 44, "coming back on another day adds a little trust")
	await s5._ask("vegetable_vendor", "Please, may I ask where the leftovers go?")
	_check("s1" not in s5.fd.withheld_for("vegetable_vendor"), "enough trust: he is ready to say it")
	await s5._ask("vegetable_vendor", "Where do the leftovers go?")
	_check("clue_waste_near_drains" in gs.clues_found, "patience got the clue without any evidence")
	# --- what you learned carries on --------------------------------------------------------------------------------
	s5.queue_free()
	await _wait(5)
	gs.start_level("krm_l1")
	var s6: Node = load("res://scenes/level_scene.tscn").instantiate()
	root.add_child(s6)
	await _wait(30)
	if is_instance_valid(s6._intro):
		s6._intro.queue_free()
	_check(s6.fd.evidence.max_checks == 7, "three patterns learned: one more check on the evidence board (6 + 1)")
	print("failures: ", _fails)
	quit(1 if _fails > 0 else 0)
