extends Node
## Field Days for one level scene: the day and slot clock, the day panel, who is where in each slot, events tied to a
## day and slot, and the end of the run. The level scene calls into this only when the level uses the Field Days flow
## (`FlowMode.is_field_days(level)`); every other level never creates it.
##
## Time passes by actions: a conversation (once per person per slot), an inspection of something new, or "pass the time".
## The rules are in scripts/logic/field_days.gd (tested without a screen); this script is the glue to the scene.

const FieldDays := preload("res://scripts/logic/field_days.gd")
const Hints := preload("res://scripts/logic/hints.gd")
const Evidence := preload("res://scripts/logic/evidence.gd")
const Trust := preload("res://scripts/logic/trust.gd")
const Patterns := preload("res://scripts/logic/patterns.gd")
const Kit := preload("res://scripts/world/kit.gd")

const SLOT_SUN := {
	"morning": {"pitch": -17.0, "energy": 0.95, "color": Color("f3d3a4")},
	"noon": {"pitch": -58.0, "energy": 1.3, "color": Color("fff2d6")},
	"evening": {"pitch": -11.0, "energy": 1.0, "color": Color("f2b97d")},
}
const SLOT_WORDS := {"morning": "Morning", "noon": "Noon", "evening": "Evening"}

var scene: Node                      # the level scene
var level: Dictionary
var clock := FieldDays.new()
var trust := Trust.new()              # how much each citizen trusts the player
var evidence := Evidence.new()       # how well each clue is known, and the checks left on the evidence board
var busy := false                    # a slot change is playing
var run_over := false

var _pending := 0                    # time units to spend as soon as the player is back in the street
var _shown: Dictionary = {}          # npc id -> clue ids the player has held up to them
var _last_day_talked: Dictionary = {}   # npc id -> the last day the player spoke to them
var _talked_this_slot: Dictionary = {}
var _talked_ever: Dictionary = {}
var _fired: Dictionary = {}          # event id -> true
var _armed: Array = []               # events whose aftermath can still be witnessed: {"ev", "until"}
var _base_sun_yaw := 60.0
var _day_label: Label
var _slot_label: Label
var _pips: Label
var _pass_btn: Button
var _panel: Control

func setup(scene_: Node) -> void:
	scene = scene_
	level = scene_.level
	clock.setup(level.get("field_days", {}))
	evidence.setup(level.get("diagnosis", {}))
	evidence.grant(Patterns.bonus_checks(GameState.patterns))   # what the player learned on earlier levels
	trust.setup(level.get("npcs", []))
	clock.day_changed.connect(func(_d: int) -> void: evidence.grant(2))
	clock.slot_changed.connect(_on_slot_changed)
	clock.finished.connect(_on_finished)
	var sun: DirectionalLight3D = scene.refs.get("sun")
	if sun != null:
		_base_sun_yaw = sun.rotation_degrees.y
	_build_panel()
	_apply_schedule()
	_apply_sun(true)
	_refresh()

## Text for the opening card: the level's intro and the briefing.
func briefing() -> String:
	var cfg: Dictionary = level.get("field_days", {})
	var b := str(cfg.get("briefing", ""))
	var tail := "You have %d field days. Each day has a morning, a noon and an evening, and each part of the day has room for %d things to do. A conversation, or looking at something new, uses one. People and events are not the same in every part of the day." % [clock.days, clock.units_per_slot]
	return (b + "\n\n" + tail) if b != "" else tail

# ---- what the level scene tells us ---------------------------------------------------------------------------
func on_talk(npc_id: String) -> void:
	# coming back on a later day shows you are serious: a little more trust
	if _last_day_talked.has(npc_id) and int(_last_day_talked[npc_id]) < clock.day:
		trust.change(npc_id, 3)
	_last_day_talked[npc_id] = clock.day
	_talked_ever[npc_id] = true
	if _talked_this_slot.has(npc_id):
		return
	_talked_this_slot[npc_id] = true
	_pending += 1

func on_inspect() -> void:
	_pending += 1

## The player says something to a citizen. Works out the tone, and whether showing a clue counts as evidence
## (it does if the citizen has a reaction to it), and changes trust. Returns {"kind", "before", "after"}.
func on_question(npc_id: String, text: String, presented: String) -> Dictionary:
	var before := trust.value(npc_id)
	var kind := Trust.classify(text)
	if presented != "":
		var list: Array = _shown.get(npc_id, [])
		if not (presented in list):
			list.append(presented)
		_shown[npc_id] = list
		for r in _npc_data(npc_id).get("clue_reactions", []):
			if str((r as Dictionary).get("when_presented", "")) == presented:
				kind = "evidence"
	trust.apply(npc_id, kind)
	return {"kind": kind, "before": before, "after": trust.value(npc_id)}

func _npc_data(npc_id: String) -> Dictionary:
	return (scene.npcs[npc_id]["data"] as Dictionary) if scene.npcs.has(npc_id) else {}

## The shard ids this citizen will not share right now: a `min_trust` above their trust, unless the player has shown
## the clue that unlocks it. Facts the player already has are never withheld.
func withheld_for(npc_id: String) -> Array:
	var out: Array = []
	for shard in _npc_data(npc_id).get("knowledge_shards", []):
		var sd: Dictionary = shard
		# a second-hand telling of an event: the citizen only knows it once the event has happened
		if sd.has("after_event") and not _fired.has(str(sd["after_event"])):
			out.append(str(sd["id"]))
			continue
		if not sd.has("min_trust"):
			continue
		if not trust.would_say(npc_id, sd, _shown.get(npc_id, [])):
			out.append(str(sd["id"]))
	return out

## Ids of the events that have happened (sent to the AI service so it knows which second-hand facts are fair).
func fired_events() -> Array:
	return _fired.keys()

## The citizen as the scripted dialogue should see them: without the facts they are holding back.
func filtered_npc(npc_id: String, data: Dictionary) -> Dictionary:
	var hidden := withheld_for(npc_id)
	if hidden.is_empty():
		return data
	var out := data.duplicate()
	var keep: Array = []
	for shard in data.get("knowledge_shards", []):
		if not (str((shard as Dictionary).get("id", "")) in hidden):
			keep.append(shard)
	out["knowledge_shards"] = keep
	return out

## True if this citizen is holding back something the player does not have yet.
func holding_back(npc_id: String) -> bool:
	for shard in _npc_data(npc_id).get("knowledge_shards", []):
		var c := str((shard as Dictionary).get("reveals_clue", ""))
		if c != "" and not (c in GameState.clues_found) and (shard as Dictionary).has("min_trust") and str(shard["id"]) in withheld_for(npc_id):
			return true
	return false

## A short line about how the citizen took it, or "" if nothing worth saying.
func trust_note(npc_id: String, info: Dictionary) -> String:
	var name := str(_npc_data(npc_id).get("name", "They"))
	var kind := str(info.get("kind", ""))
	var before := int(info.get("before", 0))
	var after := int(info.get("after", 0))
	if kind == "accusing" or kind == "pushy":
		return "%s frowns. That did not help." % name
	if before < 65 and after >= 65:
		return "%s seems to trust you now." % name
	if kind == "evidence":
		return "%s looks at what you showed them." % name
	if before < 45 and after >= 45 and holding_back(npc_id):
		return "%s seems a little more at ease." % name
	return ""

## A clue came in (again). Records where it came from. Returns true if the clue is better known than before.
## A clue found after the first check on the board gives one more check.
func on_clue(clue_id: String, source: String, seen: bool, rumour: bool) -> bool:
	var had := evidence.has(clue_id)
	var improved := evidence.add(clue_id, source, seen)
	if rumour:
		evidence.mark_rumour(clue_id)
	if improved and not had and evidence.checks_used > 0:
		evidence.grant(1)
	return improved

## The cards for the evidence board: every clue the player holds, with how well it is known.
func board_cards(clue_info: Dictionary) -> Array:
	var out: Array = []
	for cid in GameState.clues_found:
		var info: Dictionary = clue_info.get(cid, {})
		out.append({"id": str(cid), "label": str(info.get("label", UI.pretty(str(cid)))), "text": str(info.get("text", "")),
			"source": str(info.get("source", "")), "state": evidence.state(str(cid))})
	return out

func has_talked(npc_id: String) -> bool:
	return _talked_ever.has(npc_id)

func is_present(npc_id: String) -> bool:
	return not _absent(npc_id)

func fired(event_id: String) -> bool:
	return _fired.has(event_id)

# ---- every frame ----------------------------------------------------------------------------------------------
func _process(_delta: float) -> void:
	if run_over or busy or scene == null or scene.player == null:
		return
	# time units are spent once the player is back in the street, never in the middle of a conversation
	if scene.mode == scene.Mode.EXPLORE and _pending > 0:
		var n := _pending
		_pending = 0
		clock.spend(n)
		_refresh()
	_check_witness()

func _unhandled_input(event: InputEvent) -> void:
	if run_over or busy or scene == null or scene.mode != scene.Mode.EXPLORE:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_T:
		pass_time()
		get_viewport().set_input_as_handled()

func pass_time() -> void:
	if run_over or busy:
		return
	_pending = 0
	clock.advance_slot()
	_refresh()

# ---- slots -----------------------------------------------------------------------------------------------------
func _on_slot_changed(day: int, slot: int) -> void:
	_change_slot(day, slot)

func _change_slot(_day: int, _slot: int) -> void:
	busy = true
	_talked_this_slot.clear()
	await scene.fade_then(func() -> void:
		_apply_schedule()
		_apply_sun(false))
	var words: String = "Day %d  ·  %s" % [clock.day, SLOT_WORDS[clock.slot_name()]]
	scene._show_banner(words)
	busy = false
	_refresh()
	_run_due_events()
	_expire_armed()

func _on_finished() -> void:
	run_over = true
	if evidence.checks_left() == 0:
		evidence.grant(3)   # the days are over: a last few checks so nobody is stuck at the board
	_refresh()
	_end_of_run()

## Who is where: every citizen with a schedule is moved to their place for this slot, or hidden if they are away.
func _apply_schedule() -> void:
	for id in scene.npcs.keys():
		var n: Dictionary = scene.npcs[id]
		var sched: Dictionary = (n["data"] as Dictionary).get("schedule", {})
		if sched.is_empty():
			continue
		var node: Node3D = n["node"]
		var place: Dictionary = clock.place_for(sched)
		if bool(place.get("absent", false)):
			node.visible = false
			Kit.set_solid(node, false)
			continue
		node.visible = true
		Kit.set_solid(node, true)
		if place.has("x") and place.has("z"):
			var pos := Vector3(float(place["x"]), 0.0, float(place["z"]))
			node.position = pos
			if place.has("face_x") and place.has("face_z"):
				node.rotation.y = Kit.yaw_to(float(place["face_x"]) - pos.x, float(place["face_z"]) - pos.z)

func _absent(npc_id: String) -> bool:
	if not scene.npcs.has(npc_id):
		return true
	var sched: Dictionary = (scene.npcs[npc_id]["data"] as Dictionary).get("schedule", {})
	return not sched.is_empty() and clock.is_absent(sched)

func _apply_sun(instant: bool) -> void:
	var sun: DirectionalLight3D = scene.refs.get("sun")
	if sun == null:
		return
	var want: Dictionary = SLOT_SUN[clock.slot_name()]
	var rot := Vector3(float(want["pitch"]), _base_sun_yaw, 0.0)
	if instant:
		sun.rotation_degrees = rot
		sun.light_energy = float(want["energy"])
		sun.light_color = want["color"]
		return
	var tw := create_tween().set_parallel(true)
	tw.tween_property(sun, "rotation_degrees", rot, 1.2)
	tw.tween_property(sun, "light_energy", float(want["energy"]), 1.2)
	tw.tween_property(sun, "light_color", want["color"], 1.2)

# ---- events ---------------------------------------------------------------------------------------------------------
## Fire the events that belong to this day and slot. The street changes for everyone; the clue is only seen by a player
## who is close enough. A player who is away can still walk up to the aftermath during the next slot.
func _run_due_events() -> void:
	for ev in level.get("events", []):
		var evd: Dictionary = ev
		if _fired.has(str(evd["id"])) or not clock.event_is_now(evd):
			continue
		_fired[str(evd["id"])] = true
		var info := {"id": str(evd["id"]), "at": 0.0, "effect": str(evd.get("effect", "")), "clue": str(evd.get("reveals_clue", "")), "fired": true}
		var near: Dictionary = evd.get("near", {})
		var here := near.is_empty() or _within(near)
		scene._fire_event(info, here)
		if not here and str(info["clue"]) != "":
			_armed.append({"info": info, "near": near, "until": clock.index() + 1})
			scene._toast("Something happened on the street while you were elsewhere. It may still show.", UI.SAFFRON)

func _within(near: Dictionary) -> bool:
	var p: Vector3 = scene.player.global_position
	return Vector2(p.x - float(near.get("x", 0.0)), p.z - float(near.get("z", 0.0))).length() <= float(near.get("radius", 12.0))

func _check_witness() -> void:
	for a in _armed.duplicate():
		if _within(a["near"]):
			_armed.erase(a)
			scene._reveal_clue(str(a["info"]["clue"]))
			scene._toast("You see what was left behind.", UI.TEAL)

func _expire_armed() -> void:
	for a in _armed.duplicate():
		if clock.index() > int(a["until"]):
			_armed.erase(a)

## Tests and the F9 debug key: jump to the slot of the next event, and stand near it.
func debug_skip_to_event() -> void:
	for ev in level.get("events", []):
		if _fired.has(str(ev["id"])) or not (ev.has("day") or ev.has("slot")):
			continue
		var guard := 0
		while not clock.event_is_now(ev) and not clock.over and guard < 40:
			clock.advance_slot()
			guard += 1
		var near: Dictionary = ev.get("near", {})
		if not near.is_empty():
			scene.player.global_position = Vector3(float(near.get("x", 0.0)), 0.1, float(near.get("z", 0.0)))
		return

# ---- the panel and the hint ----------------------------------------------------------------------------------
func _build_panel() -> void:
	var ui = UI
	_panel = ui.panel(Color(0.04, 0.07, 0.13, 0.78), ui.SLATE, 12, 1, 12)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_panel.position.y = 14
	_panel.custom_minimum_size = Vector2(300, 0)
	_panel.offset_left = -150
	_panel.offset_right = 150
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scene._hud_root.add_child(_panel)
	var v = ui.vbox(2)
	_panel.add_child(v)
	_day_label = ui.label("Day 1 of 3", 13, ui.MIST)
	_day_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_day_label)
	_slot_label = ui.label("Morning", 28, ui.JASMINE, true)
	_slot_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_slot_label)
	_pips = ui.label("", 18, ui.SAFFRON)
	_pips.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_pips)
	_pass_btn = ui.button("Pass the time (T)", "ghost", 14)
	_pass_btn.pressed.connect(pass_time)
	v.add_child(_pass_btn)
	# the monsoon clock is for the classic flow
	var old: Control = scene.get("_clock_panel")
	if old != null:
		old.visible = false

func _refresh() -> void:
	if _day_label == null:
		return
	_day_label.text = "Day %d of %d" % [clock.day, clock.days]
	_slot_label.text = SLOT_WORDS[clock.slot_name()]
	var dots := ""
	for i in clock.units_per_slot:
		dots += ("●  " if i < clock.units_left else "○  ")
	_pips.text = dots.strip_edges()
	_pass_btn.disabled = run_over

func hint() -> String:
	var talked: Dictionary = _talked_ever.duplicate()
	var clue_ids: Array = GameState.clues_found
	var guarded: Array = []
	for id in scene.npcs.keys():
		if _talked_ever.has(id) and holding_back(str(id)):
			guarded.append(str(id))
	return Hints.field_days_hint(level, clock, talked, clue_ids, _fired, scene.diagnosed, GameState.attempts, GameState.best_score(str(level["id"])), guarded, GameState.patterns)

# ---- the end of the run ----------------------------------------------------------------------------------------
func _end_of_run() -> void:
	await get_tree().create_timer(0.8).timeout
	if scene._all_required():
		scene._toast("The field days are over. Open your notebook and name the cause.", UI.SAFFRON)
		scene._show_banner("The field days are over")
		if scene.mode == scene.Mode.EXPLORE:
			scene._open_notebook()
		return
	if scene.mode != scene.Mode.EXPLORE:
		await get_tree().create_timer(0.1).timeout
	_not_enough_panel()

func _not_enough_panel() -> void:
	var ui = UI
	var p = ui.panel(Color(0.04, 0.07, 0.13, 0.96), ui.SAFFRON, 16, 2, 22)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.custom_minimum_size = Vector2(560, 0)
	p.offset_left = -280
	p.offset_right = 280
	p.offset_top = -110
	p.offset_bottom = 110
	var v = ui.vbox(12)
	p.add_child(v)
	v.add_child(ui.label("The field days are over", 28, ui.SAFFRON, true))
	var t = ui.label("You do not have enough evidence yet to name the cause. Not everyone is there all day, and things happen at certain times. Start again and plan your days.", 18, ui.JASMINE)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)
	var row = ui.hbox(10)
	v.add_child(row)
	var again = ui.button("Start the field days again", "primary")
	again.pressed.connect(func() -> void: scene._play_next(str(level["id"])))
	row.add_child(again)
	var back = ui.button("Back to the map", "ghost")
	back.pressed.connect(func() -> void: scene._leave())
	row.add_child(back)
	scene._set_panel(p, scene.Mode.PAUSED)
