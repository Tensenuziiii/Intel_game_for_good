extends SceneTree
## The conversation screen shows the same 3D character the citizen has in the street (no drawn cartoon faces any more).
## For every citizen of a level:
##  1. the portrait holds a rigged Quaternius person, and it is the same model the citizen has in the street;
##  2. only the allowed models are used (the 11 Quaternius modern-outfit characters, none of them medieval);
##  3. `talking` reaches the model, `thinking` turns it away, and the 3D view is transparent and has a real size;
##  4. the portrait stands above the conversation card (its lower edge ends just under the card's top edge);
##  5. the conversation text and the typing box are on the screen.
## And the player is the Male Adventurer, unchanged.
## Run: xvfb-run -a godot --headless --rendering-method gl_compatibility --path game -s res://tests/portrait_test.gd -- <level_id>

const ALLOWED: Array[String] = ["male_adventurer", "male_worker", "female_worker", "male_casual_2", "male_casual_hoodie", "male_farmer", "male_suit", "male_punk", "female_casual", "female_formal", "female_suit"]

var _fails := 0

func _check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		_fails += 1

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _initialize() -> void:
	await process_frame
	await process_frame
	var level_id: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "krm_l1"
	# loaded at run time (not preloaded): the scripts use the autoloads, which a -s script cannot see while it compiles
	var DialoguePanel: GDScript = load("res://scripts/ui/dialogue_panel.gd")
	var Layouts: GDScript = load("res://scripts/world/layouts.gd")
	var gs: Node = root.get_node("GameState")
	root.get_node("Settings").tutorial_done = true
	gs.unlocked_levels.assign(["krm_l1"])
	gs.start_level(level_id)
	var scene: Node = load("res://scenes/level_scene.tscn").instantiate()
	root.add_child(scene)
	await _frames(30)
	scene._intro.queue_free()

	# the player
	var pl: Node3D = scene.player.person
	_check(str(Layouts.PLAYER_LOOK.get("model", "")) == "male_adventurer", "%s: the player's look names the Male Adventurer" % level_id)
	_check(bool(pl._rigged) and pl._rig_name(pl.spec) == "male_adventurer", "%s: the player in the street is the Male Adventurer model (%s)" % [level_id, pl._rig_name(pl.spec)])

	var ids: Array = scene.npcs.keys()
	_check(ids.size() > 0, "%s: the level has citizens (%d)" % [level_id, ids.size()])
	var card_top: float = float(root.get_visible_rect().size.y) - float(DialoguePanel.CARD_HEIGHT + 16)
	for id in ids:
		var street: Node3D = scene.npcs[id]["node"]
		var street_model: String = street._rig_name(street.spec)
		var panel: Control = DialoguePanel.new()
		# the same order as the game (level_scene._open_dialogue): set up first, then put in the tree
		panel.setup(str(scene.npcs[id]["data"].get("name", id)), "", Layouts.look_for(id), level_id)
		root.add_child(panel)
		await _frames(4)
		var screen := Rect2(Vector2.ZERO, root.get_visible_rect().size)
		var typing: Control = panel.get("_input")     # by name: `_input` is also a method of every node
		var talk: Control = panel.get("_log")
		_check(screen.encloses(typing.get_global_rect()) and screen.encloses(talk.get_global_rect()), "%s/%s: the conversation text and the typing box are on the screen (%s)" % [level_id, id, typing.get_global_rect()])
		var por: Control = panel._portrait
		var model: Node3D = por._person
		var shown: String = model._rig_name(model.spec) if model != null else "(none)"
		_check(model != null and bool(model._rigged), "%s/%s: the conversation shows a rigged 3D person" % [level_id, id])
		_check(shown == street_model, "%s/%s: the same model as in the street (%s vs %s)" % [level_id, id, shown, street_model])
		_check(ALLOWED.has(shown), "%s/%s: the model is one of the allowed characters (%s)" % [level_id, id, shown])
		por.talking = true
		_check(bool(model.talking), "%s/%s: talking reaches the model" % [level_id, id])
		por.talking = false
		por.thinking = true
		await _frames(6)
		_check(por._lean > 0.0, "%s/%s: thinking turns the model away" % [level_id, id])
		por.thinking = false
		var sub: SubViewport = por._sub
		_check(sub.transparent_bg and sub.size.x >= 64 and sub.size.y >= 64 and sub.own_world_3d, "%s/%s: a transparent 3D view of its own (%dx%d)" % [level_id, id, sub.size.x, sub.size.y])
		var r: Rect2 = por.get_global_rect()
		_check(r.size.x >= 300.0 and r.size.y >= 300.0 and r.end.y >= card_top and r.end.y <= card_top + 60.0, "%s/%s: the portrait ends just under the card's top edge (bottom %.0f, card top %.0f)" % [level_id, id, r.end.y, card_top])
		panel.queue_free()
		await _frames(2)
	print("RESULT fails=%d" % _fails)
	quit(1 if _fails > 0 else 0)
