extends SceneTree
## The new task-loop mechanics, driven through the level scene's own methods (no AI service: this is the
## offline path, which must work on its own):
##  1. Cross-examination: showing a clue you hold gets the citizen's written reaction and its link clue;
##     a clue with no reaction gets a fixed non-answer; a clue you do not hold cannot be shown.
##  2. Civic Observation Lens: nothing to see before the event, vectors wake with it, you can tag one into
##     the notebook once, and it costs nothing when off.
##  3. Before/after: every prop group a level names exists, a perfect plan changes exactly the props the
##     level file names, a worse plan puts them back, and the score never moves.
## Run: xvfb-run -a godot --headless --rendering-method gl_compatibility --path game -s res://tests/mechanics_test.gd -- <level_id>

var WorldFx: GDScript   # loaded at run time: the autoloads it names are not known when this script compiles
var _fails := 0

func _check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		_fails += 1

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

const FlowMode := preload("res://scripts/logic/flow_mode.gd")

func _initialize() -> void:
	FlowMode.force_classic = true   # this test covers the classic timers and the lens; Field Days has its own tests
	await process_frame
	await process_frame
	WorldFx = load("res://scripts/world/world_fx.gd")
	var args := OS.get_cmdline_user_args()
	var level_id: String = args[0] if args.size() > 0 else "krm_l1"
	var gs: Node = root.get_node("GameState")
	var settings: Node = root.get_node("Settings")
	var cdb: Node = root.get_node("ContentDB")
	settings.tutorial_done = true
	settings.min_reply_seconds = 0.0
	gs.unlocked_levels.assign(["krm_l1"])
	var level: Dictionary = cdb.get_level(level_id)
	gs.start_level(level_id)
	var scene: Node = load("res://scenes/level_scene.tscn").instantiate()
	root.add_child(scene)
	await _wait(30)
	scene._intro.queue_free()

	# ---- 1. cross-examination ------------------------------------------------------------
	var shown_ok := 0
	var total := 0
	for npc in level["npcs"]:
		var id: String = npc["id"]
		scene.player.global_position = scene.npcs[id]["node"].global_position + Vector3(0, 0, 2.6 if scene.npcs[id]["node"].global_position.z < 0.0 else -2.6)
		await _wait(2)
		scene._update_npcs(0.1)
		scene._open_dialogue(id)
		await _wait(2)
		var panel: Control = scene._panel
		_check(panel.has_signal("presented"), "%s: the dialogue has a Show a clue button" % id)
		for r in npc["clue_reactions"]:
			total += 1
			var clue: String = r["when_presented"]
			var link: String = r.get("reveals_clue", "")
			# a clue you do not hold cannot be shown: the picker only lists notebook clues
			gs.clues_found.erase(clue)
			gs.clues_found.erase(link)
			var listed := false
			for c in scene._notebook_clues():
				if c["id"] == clue:
					listed = true
			_check(not listed, "%s: a clue you have not found is not offered (%s)" % [id, clue])
			gs.add_clue(clue)
			listed = false
			for c in scene._notebook_clues():
				if c["id"] == clue:
					listed = true
			_check(listed, "%s: ...and is offered once you have it" % id)
			await scene._ask(id, "What do you make of this?", clue)
			_check(gs.clues_found.has(link), "%s: showing %s gives the link clue %s" % [id, clue, link])
			var info: Dictionary = scene.clue_info.get(link, {})
			_check(str(info.get("text", "")) == r["says"], "%s: the link clue's notebook text is the citizen's own words" % id)
			shown_ok += 1
			gs.clues_found.erase(link)
		# a clue this citizen has nothing to say about
		var other := ""
		for c in level["npcs"]:
			for s in c["knowledge_shards"]:
				var cid: String = s.get("reveals_clue", "")
				var has_reaction := false
				for r in npc["clue_reactions"]:
					if r["when_presented"] == cid:
						has_reaction = true
				if cid != "" and not has_reaction and other == "":
					other = cid
		if other != "":
			gs.add_clue(other)
			var before: int = gs.clues_found.size()
			var res: Dictionary = scene.LocalRules.presented_chat(npc, gs.clues_found, [], other)
			_check(res["presented_matched"] == false and res["reveals_clues"].is_empty(), "%s: no reaction to %s gives a fixed answer and no clue" % [id, other])
			_check(res["reply"] in scene.LocalRules.NO_REACTION_LINES, "%s: ...from the fixed list" % id)
			_check(gs.clues_found.size() == before, "%s: ...and nothing changes in the notebook" % id)
		scene._close_panel()
		await _wait(2)
	_check(total >= 3, "%d reactions exercised (every citizen has at least one)" % total)

	# ---- 2. the lens ----------------------------------------------------------------------
	var lens: Node3D = scene.lens
	_check(lens != null and lens.vectors.size() == level["lens"].size(), "the level's %d lens vectors were built" % level["lens"].size())
	lens.set_on(true)
	_check(not lens.any_active(), "before any event nothing is live")
	for v in lens.vectors.values():
		_check(not (v["node"] as Node3D).visible, "a vector is not drawn before its event")
	var first_vec: Dictionary = level["lens"][0]
	var ev_id: String = first_vec["event"]
	scene.elapsed = 1000.0
	for ev in scene.events:
		if ev["id"] == ev_id:
			scene._fire_event(ev)
	_check(lens.is_active(first_vec["id"]), "the event wakes its vector")
	_check((lens.vectors[first_vec["id"]]["node"] as Node3D).visible, "...and it is drawn while the lens is on")
	var p0: Array = first_vec["path"][0]
	scene.player.global_position = Vector3(float(p0[0]), 0.1, float(p0[1]))
	await _wait(2)
	scene._update_npcs(0.1)
	_check(scene._near_vector == first_vec["id"] or scene._near_npc != "" or scene._near_station != "", "standing on a vector offers to tag it")
	gs.clues_found.erase(first_vec["reveals_tag"])
	scene.tag_vector(first_vec["id"])
	_check(gs.clues_found.has(first_vec["reveals_tag"]), "tagging puts %s in the notebook" % first_vec["reveals_tag"])
	var n_clues: int = gs.clues_found.size()
	scene.tag_vector(first_vec["id"])
	_check(gs.clues_found.size() == n_clues, "a vector can only be tagged once")
	lens.set_on(false)
	var drawn := 0
	for v in lens.vectors.values():
		if (v["node"] as Node3D).visible:
			drawn += 1
	_check(drawn == 0, "with the lens off no vector is drawn (zero extra draw calls)")
	_check(lens.nearest(scene.player.global_position).is_empty(), "...and nothing can be tagged")

	# ---- 3. before / after ------------------------------------------------------------------
	var props: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://../contracts/world_props.json"))
	var refs: Dictionary = scene.refs
	for name in props.get(level_id, []):
		_check(WorldFx.is_known(refs, str(name)), "prop group '%s' exists in the built world" % name)
	var all_met: Array = []
	for r in level["solution"]["requirements"]:
		all_met.append(r["id"])
	# shown groups start hidden, hidden groups start shown (those that exist before any event)
	for e in level["world_effects"]:
		for name in e["show_props"]:
			for n in WorldFx.nodes(refs, str(name)):
				_check(not (n as Node3D).visible, "'%s' is hidden before the plan" % name)
	# a perfect plan, played for real (sped up in headless)
	var placements: Array = []
	for r in level["solution"]["requirements"]:
		placements.append({"card": r["rule"]["card"], "zone": r["rule"]["zone"]})
	var local: Dictionary = scene.LocalRules.evaluate(level, placements)
	var score_before: int = int(local["points"])
	await WorldFx.play(scene, level, refs, all_met)
	for e in level["world_effects"]:
		for name in e["show_props"]:
			var ns: Array = WorldFx.nodes(refs, str(name))
			_check(ns.size() > 0 and (ns[0] as Node3D).visible, "'%s' is shown after a perfect plan" % name)
		for name in e["hide_props"]:
			for n in WorldFx.nodes(refs, str(name)):
				_check(not (n as Node3D).visible, "'%s' is hidden after a perfect plan" % name)
	_check(scene.player.cam.current, "the player's camera is back after the sweep")
	# a plan that meets nothing puts the street back
	await WorldFx.play(scene, level, refs, [])
	for e in level["world_effects"]:
		for name in e["show_props"]:
			for n in WorldFx.nodes(refs, str(name)):
				_check(not (n as Node3D).visible, "'%s' is hidden again after a plan that meets nothing" % name)
	_check(int(scene.LocalRules.evaluate(level, placements)["points"]) == score_before, "the sweep did not change the score")
	# the same thing, instantly, for screenshots and tests
	WorldFx.apply_instant(level_id, refs, ["r1"])
	var first_effect: Dictionary = level["world_effects"][0]
	for name in first_effect["show_props"]:
		for n in WorldFx.nodes(refs, str(name)):
			_check((n as Node3D).visible, "apply_instant shows '%s'" % name)
	print("RESULT fails=%d" % _fails)
	quit(_fails)
