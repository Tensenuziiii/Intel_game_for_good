extends Node3D
## One playable level, built entirely from the level file: the street, the citizens, the
## monsoon clock, and the flow  explore -> notebook -> name the cause -> plan -> results.
## Works with the AI service up, slow or down: every AI call has a local fallback.

const Kit := preload("res://scripts/world/kit.gd")
const Street := preload("res://scripts/world/street.gd")
const KrmWorld := preload("res://scripts/world/krm_world.gd")
const CmrWorld := preload("res://scripts/world/cmr_world.gd")
const Aftermath := preload("res://scripts/logic/aftermath.gd")
const Patterns := preload("res://scripts/logic/patterns.gd")
const EpiloguePanel := preload("res://scripts/ui/epilogue_panel.gd")
const WardMeeting := preload("res://scripts/ui/ward_meeting.gd")
const FieldScore := preload("res://scripts/logic/field_score.gd")
const StressPanel := preload("res://scripts/ui/stress_panel.gd")
const StressTest := preload("res://scripts/logic/stress_test.gd")
const EvidenceBoard := preload("res://scripts/ui/evidence_board.gd")
const FlowMode := preload("res://scripts/logic/flow_mode.gd")
const FieldDaysRunner := preload("res://scripts/world/field_days_runner.gd")
const CmrInteriorScript := preload("res://scripts/world/cmr_interiors.gd")
const Surface := preload("res://scripts/world/surface_shader.gd")
const Layouts := preload("res://scripts/world/layouts.gd")
const Weather := preload("res://scripts/world/weather.gd")
const Batcher := preload("res://scripts/world/batcher.gd")
const Person := preload("res://scripts/world/person.gd")
const Props := preload("res://scripts/world/props.gd")
const Crowd := preload("res://scripts/world/crowd.gd")
const CaptureRig := preload("res://tools/capture_rig.gd")
const PlayerScript := preload("res://scripts/world/player.gd")
const LocalRules := preload("res://scripts/logic/local_rules.gd")
const NpcVoice := preload("res://scripts/world/npc_voice.gd")
const DialoguePanel := preload("res://scripts/ui/dialogue_panel.gd")
const NotebookPanel := preload("res://scripts/ui/notebook_panel.gd")
const DiagnosisPanel := preload("res://scripts/ui/diagnosis_panel.gd")
const PlanningBoard := preload("res://scripts/ui/planning_board.gd")
const ResultsScreen := preload("res://scripts/ui/results_screen.gd")
const TutorialGuide := preload("res://scripts/ui/tutorial_guide.gd")
const PauseMenu := preload("res://scripts/ui/pause_menu.gd")
const OptionsPanel := preload("res://scripts/ui/options_panel.gd")
const Hints := preload("res://scripts/logic/hints.gd")
const PerfChartPanel := preload("res://scripts/ui/perf_chart_panel.gd")
const SpecSheetPanel := preload("res://scripts/ui/spec_sheet_panel.gd")
const RepairBench := preload("res://scripts/ui/repair_bench.gd")
const WorldFx := preload("res://scripts/world/world_fx.gd")
const CivicLens := preload("res://scripts/world/civic_lens.gd")
const MobileControls := preload("res://scripts/ui/mobile_controls.gd")

const MAP_SCENE := "res://scenes/map_screen.tscn"
const LEVEL_SCENE := "res://scenes/level_scene.tscn"
const STATION_RANGE := 2.6
const TALK_RANGE := 3.7

enum Mode { EXPLORE, TALK, NOTEBOOK, DIAGNOSE, PLAN, RESULTS, PAUSED }

var level: Dictionary = {}
var mode: int = Mode.EXPLORE
var refs: Dictionary = {}
var player: CharacterBody3D
var npcs: Dictionary = {}        # npc_id -> {"data", "node", "marker", "talked"}
var clue_info: Dictionary = {}
var lens: Node3D                 # Civic Observation Lens (Q / right-click)
var stations: Dictionary = {}    # station_id -> {"data", "pos", "marker", "done"}  (things you inspect with E)
var elapsed := 0.0
var events: Array = []
var histories: Dictionary = {}
var diagnosed := false
var tutorial: CanvasLayer
var mobile_controls: CanvasLayer

var _ui: CanvasLayer
var _hud_root: Control
var _panel: Control
var _prompt: Label
var _toasts: VBoxContainer
var _clock_title: Label
var _clock_time: Label
var _clock_bar: ProgressBar
var _clue_btn: Button
var _hint_popup: Control
var _banner: Label
var _intro: PanelContainer
var _talk_npc := ""
var _chat_token := 0
var _near_npc := ""
var _near_station := ""
var _near_door := ""
var fd: Node = null               # the Field Days runner, only when the level uses that flow
var _clock_panel: Control
var _fd_plan: Dictionary = {}       # card id -> zone of the plan the player accepted (Field Days)
var _fd_decoy_failed := false       # a plan with a decoy was stress-tested at some point this level
var _fd_defence: Dictionary = {}    # the ward meeting of the accepted plan: {points, max, answers}
var _fd_stress: Dictionary = {}     # the stress test of the plan the player accepted (Field Days)
var rumour_clues: Dictionary = {}   # clue id -> true: the shard is hearsay (Field Days evidence board)
var _door_busy := false
var doors: Dictionary = {}       # door_id -> {"data", "marker"}   (campus entrances and exits, used with E)
var _fade: ColorRect
var _near_vector := ""
var _lens_label: Label
var _lens_hinted := false
var _note: PanelContainer
var _bob_t := 0.0
var _board: Control
var _last_event_at := 0.0
var _causes_order: Array = []
var _pause: Control
var _near_seen := false
var _prompt3d: Label3D      # "E  Talk" floating over the NPC you are facing
var _focus_ring: MeshInstance3D   # soft ring on the ground under that NPC (Medium/High)
var _focus_t := 0.0

# ---- set up ---------------------------------------------------------------------------------
func _ready() -> void:
	level = ContentDB.get_level(GameState.current_level_id)
	if level.is_empty():
		get_tree().change_scene_to_file.call_deferred(MAP_SCENE)
		return
	Settings.apply_quality(get_viewport())
	_build_world()
	mobile_controls = MobileControls.new()
	add_child(mobile_controls)
	mobile_controls.setup_level(self, player)
	mobile_controls.set_gameplay_visible(false)
	_build_ui()
	_prepare_clues()
	_prepare_events()
	if FlowMode.is_field_days(level):
		fd = FieldDaysRunner.new()
		add_child(fd)
		fd.setup(self)
	Sfx.market(true, -26.0)   # the global murmur is now only a quiet bed; the stalls carry the rest
	Sfx.rain(false)
	_build_soundscape()
	AiClient.check_health()
	Settings.quality_changed.connect(func(_q: int) -> void:
		Settings.apply_quality(get_viewport())
		Street.apply_quality(refs))
	_show_intro()

func _build_world() -> void:
	Person.reset_rig_budget()
	var world := Node3D.new()
	world.name = "World"
	add_child(world)
	var level_id := str(level["id"])
	if level_id.begins_with("krm_"):
		refs = KrmWorld.build_street(world, level_id)
	elif level_id.begins_with("cmr_"):
		refs = CmrWorld.build_street(world, level_id)
	else:
		refs = Street.build(level_id, world)
	Surface.set_clean(0.25 if level_id.begins_with("cmr_") else 1.0)   # the campus is newer and cleaner than the market
	Weather.hide_beyond = not level_id.begins_with("cmr_")   # on the campus the public road beyond the gate is in view, so vehicles are never hidden
	refs["world"] = world
	var lay: Dictionary = Layouts.build(level_id, world, refs)
	WorldFx.build_after(level_id, world, refs)
	WorldFx.seal(level, refs)
	Batcher.merge_static(world, refs)
	# Nobody walks through a vehicle or a prop: the walkers keep to the free part of their lane, and the crowd and the
	# events' people (weather.gd) use the same boxes. The vans and tankers events bring are not built yet, so their spots are reserved.
	var event_effects: Array = []
	for ev in level.get("events", []):
		event_effects.append(str((ev as Dictionary).get("effect", "")))
	Layouts.keep_walkers_clear(world, refs, Weather.reserved(event_effects, refs))
	# The blank, faceless background crowd is left out of every level (the KR and CMR campuses, and SP Road): only real
	# characters (named citizens, students, vendors, the street's walkers) stand there. Crowd.update() does nothing when it
	# is not built. Crowd.build(world, refs, level_id) still works if a level ever wants its crowd back.
	var rain := Weather.make_rain(Settings.density())
	add_child(rain)
	refs["rain"] = rain
	var splashes := Weather.make_splashes()
	for sp in splashes:
		add_child(sp)
	refs["splashes"] = splashes
	var spots: Dictionary = lay.get("npc_spots", {})
	var i := 0
	for npc in level.get("npcs", []):
		var id := str(npc["id"])
		var spot: Dictionary = spots.get(id, {"pos": Vector3(-14.0 + i * 7.0, 0.12, 6.9), "face": Vector3(-14.0 + i * 7.0, 0, 0)})
		_spawn_npc(world, npc, spot)
		i += 1
	var st_spots: Dictionary = lay.get("station_spots", {})
	for st in level.get("stations", []):
		var sid := str(st["id"])
		if not st_spots.has(sid):
			continue
		var sp: Vector3 = (st_spots[sid] as Dictionary)["pos"]
		var mk := Kit.sphere(world, sp + Vector3(0, 2.7, 0), 0.085, Color("3fd0c0"), 1.0, 8, 0.3, 2.5)
		stations[sid] = {"data": st, "pos": sp, "marker": mk, "done": false}
	for dr in refs.get("doors", []):
		var dd: Dictionary = dr
		var dmk: Node3D = null
		if str(dd["id"]).begins_with("enter_"):
			dmk = Kit.sphere(world, (dd["pos"] as Vector3) + Vector3(0, 3.9, 0), 0.085, Color("3fd0c0"), 1.0, 8, 0.3, 2.5)
		doors[str(dd["id"])] = {"data": dd, "marker": dmk}
	lens = CivicLens.new()
	lens.setup(level)
	add_child(lens)
	player = PlayerScript.new()
	add_child(player)
	player.place(lay.get("spawn", Vector3(-20, 0, 0.5)), lay.get("spawn_face", Vector3(1, 0, 0)))
	_build_focus_fx()

## Positional sound: murmur and awning-patter loops placed over stalls, plus distant horns from the road.
## Low: 2 murmurs. Medium: 4 murmurs, 2 awnings, horns. High: 6, 3, horns. (Max 9 positional voices.)
var _horn_in := 8.0
var horns_muted := false   # set by WorldFx once a need that clears the traffic is met

func _build_soundscape() -> void:
	var pts: Array[Vector3] = Props.stall_points
	var q := Settings.quality
	if pts.is_empty():
		return
	var n_m: int = [2, 4, 6][q]
	var n_t: int = [0, 2, 3][q]
	for i in n_m:
		var p: Vector3 = pts[int(i * pts.size() / float(n_m)) % pts.size()]
		Sfx.spawn_3d(self, p + Vector3(0, 1.6, 0), "murmur", -12.0)
	var tarps: Array = []
	for i in n_t:
		var p2: Vector3 = pts[(int(i * pts.size() / float(n_t)) + 1) % pts.size()]
		var t := Sfx.spawn_3d(self, p2 + Vector3(0, 2.3, 0), "tarp", -60.0, false)
		if t != null:
			tarps.append(t)
	Sfx.set_tarps(tarps)

## The distant auto horn: every 6-14 s from somewhere along the road (not on Low, not while talking).
func _update_horns(delta: float) -> void:
	_horn_in -= delta
	if _horn_in > 0.0:
		return
	_horn_in = randf_range(6.0, 14.0)
	if Settings.quality > 0 and mode == Mode.EXPLORE and not horns_muted:
		var side := -1.0 if randf() < 0.5 else 1.0
		Sfx.play_at(self, Vector3(side * 22.0, 1.5, randf_range(-2.5, 2.5)), "honk", -9.0, randf_range(0.9, 1.1))

## The in-world cue for the NPC you can talk to: a floating prompt, plus a ground ring on Medium/High.
func _build_focus_fx() -> void:
	_prompt3d = Label3D.new()
	_prompt3d.text = "E   Talk"
	_prompt3d.font_size = 40
	_prompt3d.pixel_size = 0.006
	_prompt3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt3d.modulate = Color("fff4d9")
	_prompt3d.outline_size = 12
	_prompt3d.outline_modulate = Color(0.05, 0.07, 0.12, 0.95)
	_prompt3d.no_depth_test = true
	_prompt3d.visible = false
	add_child(_prompt3d)
	if Settings.quality > 0:
		var q := QuadMesh.new()
		q.size = Vector2(1.2, 1.2)
		q.orientation = PlaneMesh.FACE_Y
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_texture = Weather._ring_tex()
		m.albedo_color = Color(1.0, 0.8, 0.45, 0.6)
		q.material = m
		_focus_ring = MeshInstance3D.new()
		_focus_ring.mesh = q
		_focus_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_focus_ring.visible = false
		add_child(_focus_ring)

## Quick pop on the prompt and ring when E is pressed, so the press is acknowledged at once.
func _pulse_focus() -> void:
	var tw := create_tween().set_parallel(true)
	_prompt3d.scale = Vector3.ONE * 1.35
	tw.tween_property(_prompt3d, "scale", Vector3.ONE, 0.12)
	if _focus_ring != null:
		_focus_ring.scale = Vector3.ONE * 1.35
		tw.tween_property(_focus_ring, "scale", Vector3.ONE, 0.12)

func _spawn_npc(world: Node3D, npc: Dictionary, spot: Dictionary) -> void:
	var id := str(npc["id"])
	var p := Person.new()
	world.add_child(p)
	var look: Dictionary = Layouts.look_for(id).duplicate()
	look["priority"] = true      # named citizens always get the full model
	p.build(look)
	var pos: Vector3 = spot["pos"]
	var face: Vector3 = spot["face"]
	p.position = pos
	p.rotation.y = Kit.yaw_to(face.x - pos.x, face.z - pos.z)
	NpcVoice.attach(p, npc, Settings.quality)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.8
	shape.shape = cap
	shape.position = Vector3(0, 0.9, 0)
	body.add_child(shape)
	p.add_child(body)
	var tag := Label3D.new()
	tag.text = str(npc.get("name", id))
	tag.font_size = 44
	tag.pixel_size = 0.0055
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.modulate = Color("fff4d9")
	tag.outline_size = 12
	tag.outline_modulate = Color(0.05, 0.07, 0.12, 0.95)
	tag.no_depth_test = true
	tag.position = Vector3(0, 2.02, 0)
	p.add_child(tag)
	var marker := Kit.sphere(p, Vector3(0, 2.4, 0), 0.075, Color("ffb347"), 1.0, 8, 0.3, 2.5)
	npcs[id] = {"data": npc, "node": p, "marker": marker, "talked": false}
	histories[id] = []

func _prepare_clues() -> void:
	for npc in level.get("npcs", []):
		for shard in npc.get("knowledge_shards", []):
			var cid := str(shard.get("reveals_clue", ""))
			if cid != "" and bool(shard.get("rumour", false)):
				rumour_clues[cid] = true
			if cid != "":
				clue_info[cid] = {"id": cid, "label": UI.pretty(cid), "text": str(shard["text"]), "source": str(npc.get("name", ""))}
	for st in level.get("stations", []):
		var cid4 := str(st.get("reveals_clue", ""))
		if cid4 != "":
			clue_info[cid4] = {"id": cid4, "label": UI.pretty(cid4), "text": str(st.get("text", "")), "source": str(st.get("name", "What you saw"))}
	for ev in level.get("events", []):
		var cid2 := str(ev.get("reveals_clue", ""))
		if cid2 != "":
			var seen: Dictionary = Weather.DESCRIPTIONS.get(str(ev.get("effect", "")), {})
			clue_info[cid2] = {"id": cid2, "label": UI.pretty(cid2), "text": str(seen.get("seen", UI.pretty(cid2))), "source": "What you saw"}
	for npc2 in level.get("npcs", []):
		for r in npc2.get("clue_reactions", []):
			var link := str(r.get("reveals_clue", ""))
			if link != "":
				clue_info[link] = {"id": link, "label": "Connection: " + UI.pretty(link.substr(5)).to_lower(), "text": str(r["says"]), "source": str(npc2.get("name", ""))}
	for v in level.get("lens", []):
		var tag := str(v.get("reveals_tag", ""))
		if tag != "":
			clue_info[tag] = {"id": tag, "label": "Tagged: " + str(v.get("label", UI.pretty(tag))).to_lower(), "text": str(v.get("note", "")), "source": "What you saw"}
	var every_required: Array = (level.get("diagnosis", {}).get("required_clues", []) as Array).duplicate()
	for grp in level.get("diagnosis", {}).get("required_any_of", []):
		every_required.append_array(grp)
	for cid3 in every_required:
		if not clue_info.has(str(cid3)):
			clue_info[str(cid3)] = {"id": str(cid3), "label": UI.pretty(str(cid3)), "text": UI.pretty(str(cid3)), "source": "What you saw"}

func _prepare_events() -> void:
	events.clear()
	if FlowMode.is_field_days(level):
		return   # events belong to a day and a slot, run by the Field Days clock
	for ev in level.get("events", []):
		var trig: Dictionary = ev.get("trigger", {})
		if str(trig.get("type", "")) == "timer":
			events.append({"id": str(ev["id"]), "at": float(trig.get("seconds", 60)), "effect": str(ev.get("effect", "")), "clue": str(ev.get("reveals_clue", "")), "fired": false,
				"room": str(ev.get("room", "")), "clue_delay": float(ev.get("clue_delay", 0.0))})
	events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["at"]) < float(b["at"]))
	if Settings.vary_rain and Settings.ai_enabled:
		_apply_seed()

## Optional: ask the service for a seeded schedule. Any failure just keeps the level's own timings.
func _apply_seed() -> void:
	await AiClient.check_health()
	if not AiClient.service_up:
		return
	var res: Dictionary = await AiClient.post_json("/scenario/seed", {"level_id": str(level["id"]), "seed": randi() % 100000}, AiClient.OTHER_TIMEOUT)
	if not res.get("ok", false):
		return
	var over: Variant = res.get("event_seconds", {})
	if over is Dictionary:
		for ev in events:
			if (over as Dictionary).has(ev["id"]):
				ev["at"] = float((over as Dictionary)[ev["id"]])
		events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["at"]) < float(b["at"]))

# ---- HUD --------------------------------------------------------------------------------------
func _build_ui() -> void:
	var hud := CanvasLayer.new()
	hud.layer = 10
	add_child(hud)
	_hud_root = Control.new()
	UI.fill(_hud_root)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_hud_root)
	_ui = CanvasLayer.new()
	_ui.layer = 20
	add_child(_ui)
	tutorial = TutorialGuide.new()
	add_child(tutorial)
	tutorial.configure(str(level["id"]) == "krm_l1")

	# top-left: where am I, how many clues
	var tl := UI.panel(Color(0.04, 0.07, 0.13, 0.74), UI.SLATE, 12, 1, 12)
	tl.position = Vector2(16, 14)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(tl)
	var tlv := UI.vbox(2)
	tl.add_child(tlv)
	tlv.add_child(UI.label(str(level.get("title", "")), 20, UI.SAFFRON, true))
	_clue_btn = UI.button("", "ghost", 15)
	_clue_btn.pressed.connect(func() -> void:
		if mode == Mode.EXPLORE:
			_open_notebook())
	tlv.add_child(_clue_btn)
	_update_clue_chip()
	var hint_btn := UI.button("Hint (H)", "ghost", 15)
	hint_btn.pressed.connect(show_hint)
	tlv.add_child(hint_btn)

	# top-centre: the monsoon clock
	var clock := UI.panel(Color(0.04, 0.07, 0.13, 0.74), UI.SLATE, 12, 1, 12)
	clock.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	clock.position.y = 14
	clock.custom_minimum_size = Vector2(260, 0)
	clock.offset_left = -130
	clock.offset_right = 130
	clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(clock)
	_clock_panel = clock
	var cv := UI.vbox(3)
	clock.add_child(cv)
	_clock_title = UI.label("Monsoon clock", 13, UI.MIST)
	_clock_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(_clock_title)
	_clock_time = UI.label("0:00", 26, UI.JASMINE, true)
	_clock_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(_clock_time)
	_clock_bar = UI.progress(0.0, 1.0, 8.0, UI.SAFFRON)
	cv.add_child(_clock_bar)

	# toasts under the clock
	_toasts = UI.vbox(6)
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toasts.position.y = 112
	_toasts.offset_left = -260
	_toasts.offset_right = 260
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_toasts)

	# big banner for events
	_banner = UI.label("", 34, UI.JASMINE, true)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner.position.y = 190
	_banner.offset_left = -400
	_banner.offset_right = 400
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_banner.add_theme_constant_override("outline_size", 8)
	_banner.modulate.a = 0.0
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_banner)

	# interaction prompt
	_prompt = UI.label("", 24, UI.JASMINE, true)
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.position.y = -150
	_prompt.offset_left = -300
	_prompt.offset_right = 300
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_prompt.add_theme_constant_override("outline_size", 10)
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.visible = false   # the prompt now floats over the NPC (_prompt3d); the text is still kept up to date
	_hud_root.add_child(_prompt)

	_lens_label = UI.label("Civic Lens ON   Q or right-click to turn it off.   Walk up to a glowing line and press E to tag it.", 16, Color("9fe8dc"), true)
	_lens_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_lens_label.position.y = -86   # between the interaction prompt and the key hints
	_lens_label.offset_left = -430
	_lens_label.offset_right = 430
	_lens_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lens_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_lens_label.add_theme_constant_override("outline_size", 6)
	_lens_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lens_label.visible = false
	_hud_root.add_child(_lens_label)

	# key hints
	var hints := UI.label("WASD walk   Shift run   Mouse look   E talk / inspect   N notebook   Q lens   H hint   V view   Esc menu", 13, Color(1, 1, 1, 0.55))
	hints.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	hints.position = Vector2(16, -30)
	hints.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if mobile_controls == null or not mobile_controls.is_mobile_layout():
		_hud_root.add_child(hints)

func _update_clue_chip() -> void:
	var n: int = GameState.clues_found.size()
	var ready := _all_required()
	var text := "Notebook (N)  ·  %d clue%s" % [n, "" if n == 1 else "s"]
	if ready and not diagnosed:
		text += "  ·  ready to name the cause"
	_clue_btn.text = text

func _show_intro() -> void:
	_intro = UI.panel(Color(0.04, 0.07, 0.13, 0.86), UI.SAFFRON, 16, 2, 20)
	_intro.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_intro.offset_left = -400
	_intro.offset_right = 400
	_intro.offset_top = -270
	_intro.offset_bottom = -150
	_intro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_intro)
	var v := UI.vbox(6)
	_intro.add_child(v)
	var intro_text := str(level.get("intro_text", ""))
	if fd != null:
		intro_text += "\n\n" + str(fd.briefing())
		_intro.offset_top = -330
	var t := UI.label(intro_text, 20, UI.JASMINE)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)
	_intro.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_intro, "modulate:a", 1.0, 0.8)
	tw.tween_interval(9.0 if fd == null else 16.0)
	tw.tween_property(_intro, "modulate:a", 0.0, 1.2)
	tw.tween_callback(_dismiss_intro)

func _dismiss_intro() -> void:
	if not is_instance_valid(_intro):
		return
	_intro.queue_free()
	_intro = null
	tutorial.trigger("T1")
	if mobile_controls != null:
		mobile_controls.set_gameplay_visible(true)

# ---- every frame ---------------------------------------------------------------------------------
func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if _clock_running():
		elapsed += delta
		_check_events()
	_update_clock()
	Layouts.update_walkers(refs, delta)
	if player != null:
		Crowd.update(refs, delta, player.global_position)
	_update_horns(delta)
	var rain: GPUParticles3D = refs.get("rain")
	if rain != null and player != null:
		rain.global_position = player.global_position + Vector3(0, 11, 0)
		var sp: Array = refs.get("splashes", [])
		if sp.size() == 2:
			var pp := player.global_position
			(sp[0] as GPUParticles3D).global_position = Vector3(pp.x, 0.02, 0.0)
			(sp[1] as GPUParticles3D).global_position = Vector3(pp.x, 0.135, signf(pp.z) * 6.25 if pp.z != 0.0 else 6.25)
	_update_npcs(delta)
	_animate_water(delta)

func _clock_running() -> bool:
	return mode == Mode.EXPLORE or mode == Mode.TALK or mode == Mode.NOTEBOOK

func _check_events() -> void:
	for ev in events:
		if not ev["fired"] and elapsed >= float(ev["at"]):
			# an event tied to a room waits (armed) until the player is inside it, so they always see it
			if str(ev.get("room", "")) != "" and not _player_in_room(str(ev["room"])):
				ev["armed_hint"] = true
				continue
			_fire_event(ev)

## True when the player stands inside the footprint of an interior room (see CmrInteriorScript.ROOMS).
func _player_in_room(room_id: String) -> bool:
	if player == null or not CmrInteriorScript.ROOMS.has(room_id):
		return false
	var o: Vector3 = CmrInteriorScript.origin(room_id)
	var sz: Vector2 = CmrInteriorScript.ROOMS[room_id]["size"]
	var d: Vector3 = player.global_position - o
	return absf(d.x) < sz.x * 0.5 and absf(d.z) < sz.y * 0.5

func _fire_event(ev: Dictionary, reveal: bool = true) -> void:
	ev["fired"] = true
	_last_event_at = float(ev["at"])
	var info: Dictionary = Weather.run(str(ev["effect"]), refs, self)
	_show_banner(str(info.get("banner", "")))
	tutorial.trigger("T4")
	if reveal and str(ev["clue"]) != "":
		var delay := float(ev.get("clue_delay", 0.0))
		if delay > 0.0:
			var cid_later := str(ev["clue"])
			get_tree().create_timer(delay * (0.02 if DisplayServer.get_name() == "headless" else 1.0)).timeout.connect(func() -> void: _reveal_clue(cid_later, "", true))
		else:
			_reveal_clue(str(ev["clue"]), "", true)
	if lens != null and lens.activate_event(str(ev["id"])) > 0 and not _lens_hinted and not lens.on:
		_lens_hinted = true
		_toast("Something is moving out there. Press Q (or right-click) for the Civic Lens.", UI.TEAL)

func _update_clock() -> void:
	var next: Dictionary = {}
	for ev in events:
		if not ev["fired"]:
			next = ev
			break
	if next.is_empty():
		var last_words: Array = _clock_words(str(events[-1]["effect"]) if not events.is_empty() else "")
		_clock_title.text = last_words[1]
		_clock_time.text = last_words[2] if not events.is_empty() else "Dry spell"
		_clock_bar.value = 1.0
		return
	var remaining := maxf(0.0, float(next["at"]) - elapsed)
	_clock_title.text = _clock_words(str(next["effect"]))[0]
	_clock_time.text = "%d:%02d" % [int(remaining) / 60, int(remaining) % 60]
	var span := maxf(1.0, float(next["at"]) - _last_event_at)
	_clock_bar.value = clampf((elapsed - _last_event_at) / span, 0.0, 1.0)

## [counting down, title once it happened, text once it happened] for an event effect.
func _clock_words(effect: String) -> Array:
	if effect == "tanker_at_canteen":
		return ["Lunch bell in", "Lunch time", "The tanker is here"]
	if effect == "period_bell_crush":
		return ["Period bell in", "Period change", "The bell has rung"]
	if effect == "lunch_rush_overflow":
		return ["Lunch break in", "Lunch break", "The courtyard is full"]
	if effect == "vents_cleaned_retry":
		return ["Raghu tries again at", "Retry", "The video stuttered again"]
	if effect == "class_rush_at_gate":
		return ["Nine o'clock rush in", "Class time", "The rush has come"]
	return ["Rain expected in", "Monsoon clock", "The rain has come"]

func _animate_water(delta: float) -> void:
	var flood: MeshInstance3D = refs.get("flood")
	if flood != null and flood.visible:
		var m := flood.material_override as StandardMaterial3D
		m.uv1_offset.x += delta * 0.02

func _update_npcs(delta: float) -> void:
	_bob_t += delta
	var best := ""
	var best_d := TALK_RANGE
	for id in npcs.keys():
		var n: Dictionary = npcs[id]
		var node: Node3D = n["node"]
		if not node.visible:   # away in this part of the day (Field Days)
			continue
		var d: float = node.global_position.distance_to(player.global_position)
		(n["marker"] as Node3D).position.y = 2.42 + sin(_bob_t * 3.0 + float(hash(id) % 7)) * 0.05
		(n["marker"] as Node3D).visible = not bool(n["talked"])
		if d < 7.5:
			(node as Person).look_at_point = player.global_position + Vector3(0, 1.5, 0)
		else:
			(node as Person).look_at_point = null
		if d < best_d:
			best_d = d
			best = str(id)
	_near_npc = best if mode == Mode.EXPLORE else ""
	_near_station = ""
	var best_sd := STATION_RANGE
	for sid in stations.keys():
		var stn: Dictionary = stations[sid]
		(stn["marker"] as Node3D).position.y = 2.7 + sin(_bob_t * 3.0 + float(hash(sid) % 5)) * 0.05
		(stn["marker"] as Node3D).visible = not bool(stn["done"])
		var sd := Vector2((stn["pos"] as Vector3).x - player.global_position.x, (stn["pos"] as Vector3).z - player.global_position.z).length()
		if sd < best_sd and mode == Mode.EXPLORE:
			best_sd = sd
			_near_station = str(sid)
	_near_door = ""
	var best_dd := 1.5
	for did in doors.keys():
		var dpos: Vector3 = (doors[did]["data"]["pos"] as Vector3)
		var dm: Variant = doors[did]["marker"]
		if dm != null:
			(dm as Node3D).position.y = 3.9 + sin(_bob_t * 3.0 + float(hash(did) % 5)) * 0.05
			(dm as Node3D).visible = _door_has_open_clue(str(doors[did]["data"].get("room", "")))
		var ddist := Vector2(dpos.x - player.global_position.x, dpos.z - player.global_position.z).length()
		if ddist < best_dd and mode == Mode.EXPLORE and not _door_busy:
			best_dd = ddist
			_near_door = str(did)
	if _near_door != "" and (_near_station != "" or _near_npc != ""):
		_near_door = ""
	if _near_station != "" and _near_npc != "":
		# whichever is closer wins
		var nd := (npcs[_near_npc]["node"] as Node3D).global_position.distance_to(player.global_position)
		if best_sd < nd:
			_near_npc = ""
		else:
			_near_station = ""
	_near_vector = ""
	if lens != null and lens.on and mode == Mode.EXPLORE and _near_npc == "" and _near_station == "":
		var nv: Dictionary = lens.nearest(player.global_position)
		if not nv.is_empty():
			_near_vector = str(nv["id"])
			var vtxt := "E   Tag: %s" % str(lens.vectors[_near_vector]["data"].get("label", ""))
			_prompt.text = vtxt
			_prompt3d.text = vtxt
			_prompt3d.visible = true
			_prompt3d.global_position = (nv["point"] as Vector3) + Vector3(0, 1.9 + sin(_focus_t * 3.0) * 0.03, 0)
			_focus_t += delta
			if _focus_ring != null:
				_focus_ring.visible = false
			return
	if _near_door != "" and _near_npc == "":
		var dlabel := "E   %s" % str(doors[_near_door]["data"].get("label", "Open the door"))
		_prompt.text = dlabel
		_prompt3d.text = dlabel
		_prompt3d.visible = true
		_prompt3d.global_position = (doors[_near_door]["data"]["pos"] as Vector3) + Vector3(0, 2.3 + sin(_focus_t * 3.0) * 0.03, 0)
		_focus_t += delta
		if _focus_ring != null:
			_focus_ring.visible = false
		return
	if _near_station != "":
		_prompt.text = "E   %s" % str(stations[_near_station]["data"].get("prompt", "Inspect"))
		_prompt3d.text = "E   %s" % str(stations[_near_station]["data"].get("prompt", "Inspect"))
		_prompt3d.visible = true
		_prompt3d.global_position = (stations[_near_station]["pos"] as Vector3) + Vector3(0, 2.3 + sin(_focus_t * 3.0) * 0.03, 0)
		_focus_t += delta
		if _focus_ring != null:
			_focus_ring.visible = false
		return
	_prompt3d.text = "E   Talk"
	if _near_npc != "":
		_prompt.text = "E   Talk to %s" % str(npcs[_near_npc]["data"].get("name", ""))
		if not _near_seen:
			_near_seen = true
			tutorial.trigger("T2")
	else:
		_prompt.text = ""
	_focus_t += delta
	if _near_npc != "":
		var np: Vector3 = (npcs[_near_npc]["node"] as Node3D).global_position
		_prompt3d.visible = true
		_prompt3d.global_position = np + Vector3(0, 2.8 + sin(_focus_t * 3.0) * 0.03, 0)
		if _focus_ring != null:
			_focus_ring.visible = true
			_focus_ring.global_position = np + Vector3(0, 0.04, 0)
			((_focus_ring.mesh as QuadMesh).material as StandardMaterial3D).albedo_color.a = 0.5 + 0.25 * sin(_focus_t * 4.0)
	else:
		_prompt3d.visible = false
		if _focus_ring != null:
			_focus_ring.visible = false

# ---- input -----------------------------------------------------------------------------------------
func _unhandled_input(event: InputEvent) -> void:
	if _sweeping:
		if (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed) \
				or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed):
			WorldFx.skip = true
			get_viewport().set_input_as_handled()
		return
	if (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed) \
			or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed):
		if mode == Mode.EXPLORE and is_instance_valid(_intro):
			_dismiss_intro()
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("interact") and mode == Mode.EXPLORE:
		if _near_npc != "":
			_pulse_focus()
			_open_dialogue(_near_npc)
			get_viewport().set_input_as_handled()
		elif _near_station != "":
			inspect_station(_near_station)
			get_viewport().set_input_as_handled()
		elif _near_door != "":
			use_door(_near_door)
			get_viewport().set_input_as_handled()
		elif _near_vector != "":
			tag_vector(_near_vector)
			get_viewport().set_input_as_handled()
		elif is_instance_valid(_note):
			_note.queue_free()
	elif event.is_action_pressed("lens") and mode == Mode.EXPLORE and lens != null:
		toggle_lens()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("notebook"):
		if mode == Mode.EXPLORE:
			_open_notebook()
			get_viewport().set_input_as_handled()
		elif mode == Mode.NOTEBOOK:
			_close_panel()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("hint") and mode != Mode.PAUSED:
		show_hint()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("capture_shots") and OS.has_feature("editor"):
		_capture_shots()
	elif event.is_action_pressed("debug_skip_event"):
		debug_skip_event()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_on_escape()
		get_viewport().set_input_as_handled()

## F10 (editor builds): save CAM_GATE / CAM_FLOWERS / CAM_STREET to docs/shots/play_<time>/ with the HUD hidden.
func _capture_shots() -> void:
	var label := "play_%d" % int(Time.get_unix_time_from_system())
	var weather := "rain" if float(refs.get("wet", 0.0)) > 0.5 else "dry"
	_hud_root.visible = false
	var rows: Array = await CaptureRig.shoot_all(self, label, "%s_%s" % [weather, Settings.QUALITY_NAMES[Settings.quality].to_lower()], 30)
	CaptureRig.append_metrics(label, rows)
	_hud_root.visible = true
	_toast("Saved %d shots to docs/shots/%s/" % [rows.size(), label])

func _on_escape() -> void:
	match mode:
		Mode.EXPLORE:
			_open_pause()
		Mode.PAUSED:
			_resume()
		Mode.RESULTS:
			pass
		_:
			if is_instance_valid(_panel) and _panel.has_method("request_close"):
				_panel.call("request_close")

## F9 in a build for demos: jump the monsoon clock to the next event.
func debug_skip_event() -> void:
	if fd != null:
		fd.debug_skip_to_event()
		return
	for ev in events:
		if not ev["fired"]:
			elapsed = maxf(elapsed, float(ev["at"]))
			return

# ---- panels ------------------------------------------------------------------------------------------
func _set_panel(p: Control, new_mode: int) -> void:
	if is_instance_valid(_panel):
		_panel.queue_free()
	_panel = p
	mode = new_mode
	_ui.add_child(p)
	player.enabled = false
	if mobile_controls != null:
		mobile_controls.set_gameplay_visible(false)
	_prompt.text = ""
	_hud_root.visible = new_mode == Mode.TALK or new_mode == Mode.NOTEBOOK

func _close_panel() -> void:
	if is_instance_valid(_panel):
		_panel.queue_free()
	_panel = null
	mode = Mode.EXPLORE
	_chat_token += 1
	_end_talking()
	_hud_root.visible = true
	player.enabled = true
	if mobile_controls != null:
		mobile_controls.set_gameplay_visible(true)

func mobile_action(action: String) -> void:
	if action == "toggle_view":
		player.toggle_view()
		return
	if action == "escape":
		_on_escape()
		return
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	_unhandled_input(event)

func _end_talking() -> void:
	if _talk_npc != "":
		player.ease_dialogue(false)
	if _talk_npc != "" and npcs.has(_talk_npc):
		((npcs[_talk_npc]["node"]) as Person).talking = false
	_talk_npc = ""

# ---- conversation -----------------------------------------------------------------------------------------
func _open_dialogue(npc_id: String) -> void:
	var n: Dictionary = npcs[npc_id]
	var data: Dictionary = n["data"]
	_talk_npc = npc_id
	n["talked"] = true
	if fd != null:
		fd.on_talk(npc_id)
	var panel := DialoguePanel.new()
	panel.setup(str(data.get("name", "")), "", Layouts.look_for(npc_id), str(level.get("id", "")))
	panel.said.connect(func(t: String) -> void: _on_said(npc_id, t))
	panel.presented.connect(func(cid: String, lbl: String) -> void: _on_presented(npc_id, cid, lbl))
	panel.set_clues(_notebook_clues())
	panel.closed.connect(_close_panel)
	_set_panel(panel, Mode.TALK)
	player.ease_dialogue(true)
	var lines: Array = data.get("scripted_lines", [])
	if lines.size() > 0:
		panel.add_npc_line(str(lines[0]))
	panel.add_note("Ask anything, in your own words, or pick a question.")
	Sfx.play("click")

## A copy of a citizen without the facts that are only said after an event (those belong to Field Days).
func _without_after_event(data: Dictionary) -> Dictionary:
	var keep: Array = []
	var changed := false
	for shard in data.get("knowledge_shards", []):
		if (shard as Dictionary).has("after_event"):
			changed = true
		else:
			keep.append(shard)
	if not changed:
		return data
	var out := data.duplicate()
	out["knowledge_shards"] = keep
	return out

func _on_said(npc_id: String, text: String) -> void:
	_ask(npc_id, text)

func _on_presented(npc_id: String, clue_id: String, label: String) -> void:
	_ask(npc_id, "I want to show you something: %s. What do you make of it?" % label, clue_id)

## What the player can show a citizen: every clue in the notebook ({"id", "label"}).
func _notebook_clues() -> Array:
	var out: Array = []
	for cid in GameState.clues_found:
		var info: Dictionary = clue_info.get(cid, {})
		out.append({"id": str(cid), "label": str(info.get("label", UI.pretty(str(cid))))})
	return out

func _ask(npc_id: String, text: String, presented: String = "") -> void:
	var panel := _panel as DialoguePanel
	var n: Dictionary = npcs[npc_id]
	var data: Dictionary = n["data"]
	var hist: Array = histories[npc_id]
	_chat_token += 1
	var token := _chat_token
	var asked_at := Time.get_ticks_msec()
	panel.set_thinking(true)
	var person := n["node"] as Person
	person.talking = true
	var res: Dictionary = {}
	var used_ai := false
	var tinfo: Dictionary = {}
	var data_use: Dictionary = data
	if fd != null:   # Field Days: tone changes trust; a citizen who does not trust you yet holds some facts back
		tinfo = fd.on_question(npc_id, text, presented)
		data_use = fd.filtered_npc(npc_id, data)
	else:   # the classic flow: facts that are only told after an event (Field Days second-hand tellings) are never said
		data_use = _without_after_event(data)
	if Settings.ai_enabled and AiClient.service_up:
		var recent: Array = hist.slice(maxi(0, hist.size() - 6))
		var body := {
			"level_id": str(level["id"]),
			"npc_id": npc_id,
			"player_text": text,
			"history": recent,
			"clues_found": GameState.clues_found,
		}
		if presented != "":
			body["presented_clue_id"] = presented
		if fd != null:
			body["withheld_shards"] = fd.withheld_for(npc_id)
			body["trust"] = fd.trust.value(npc_id)
			body["fired_events"] = fd.fired_events()
		res = await AiClient.post_json("/npc/chat", body, AiClient.CHAT_TIMEOUT)
		used_ai = bool(res.get("ok", false)) and str(res.get("reply", "")).strip_edges() != ""
		if not bool(res.get("ok", false)):
			AiClient.service_up = false   # the health check will bring it back when it recovers
	if not used_ai:
		if Settings.ai_enabled == false or not AiClient.service_up:
			tutorial.trigger("T11")
		if presented != "" and presented in GameState.clues_found:
			res = LocalRules.presented_chat(data, GameState.clues_found, hist, presented)
		else:
			res = LocalRules.scripted_chat(data_use, GameState.clues_found, hist, text)
	# think for at least Settings.min_reply_seconds, even when the answer came back faster.
	# Checked against the real clock: a SceneTreeTimer can fire up to a frame early.
	while float(Time.get_ticks_msec() - asked_at) / 1000.0 < Settings.min_reply_seconds:
		await get_tree().process_frame
	# the player may have walked away while we waited
	if token != _chat_token or not is_instance_valid(panel) or mode != Mode.TALK or _talk_npc != npc_id:
		return
	var reply := str(res.get("reply", "..."))
	hist.append({"role": "player", "text": text})
	hist.append({"role": "npc", "text": reply})
	panel.set_thinking(false)
	panel.add_npc_line(reply)
	panel.set_status(str(res.get("source", "scripted")))
	if fd != null:
		var tnote: String = fd.trust_note(npc_id, tinfo)
		if tnote != "":
			panel.add_note(tnote)
	var cl: Variant = res.get("reveals_clues", [])
	if cl is Array:
		for c in cl:
			if clue_info.has(str(c)):
				_reveal_clue(str(c), npc_id, false)
	panel.set_clues(_notebook_clues())

# ---- clues -----------------------------------------------------------------------------------------------------
func _all_required() -> bool:
	return Hints.missing_clues(level, GameState.clues_found).is_empty()

func _reveal_clue(clue_id: String, source: String = "", seen: bool = false) -> void:
	var better := false
	if fd != null:
		better = fd.on_clue(clue_id, source, seen, rumour_clues.has(clue_id))
	if not GameState.add_clue(clue_id):
		if better and fd != null and fd.evidence.state(clue_id) == "confirmed":
			_toast("Now confirmed: %s" % str(clue_info.get(clue_id, {}).get("label", UI.pretty(clue_id))), UI.TEAL)
		return
	var label := str(clue_info.get(clue_id, {}).get("label", UI.pretty(clue_id)))
	_toast("New clue: %s" % label, UI.TEAL)
	Sfx.play("chime")
	_update_clue_chip()
	tutorial.trigger("T3")
	if _all_required():
		_toast("You can name the cause now. Open your notebook (N).", UI.SAFFRON)
		tutorial.trigger("T5")
		var tw := create_tween().set_loops(6)
		tw.tween_property(_clue_btn, "modulate", Color(1.5, 1.3, 0.8), 0.45)
		tw.tween_property(_clue_btn, "modulate", Color.WHITE, 0.45)

func toggle_lens() -> void:
	var now: bool = lens.toggle()
	_lens_label.visible = now
	Sfx.play("click", -8.0, 1.2 if now else 0.9)

## Tag a live stress vector into the notebook (E while the lens is on and you stand by it).
func tag_vector(vector_id: String) -> void:
	var data: Dictionary = lens.tag(vector_id)
	if data.is_empty():
		return
	Sfx.play("pop")
	_reveal_clue(str(data.get("reveals_tag", "")), "", true)
	_toast("Tagged: %s" % str(data.get("label", "")), UI.TEAL)

## True while a clue station in the room behind a door has not been inspected yet (the door shows the teal marker).
func _door_has_open_clue(room: String) -> bool:
	if room == "":
		return false
	var rx: float = (CmrInteriorScript.origin(room) as Vector3).x
	for sid in stations.keys():
		var stn: Dictionary = stations[sid]
		if absf((stn["pos"] as Vector3).x - rx) < 20.0 and not bool(stn["done"]):
			return true
	return false

func _ensure_fade() -> void:
	if _fade != null:
		return
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.05, 0.05, 0.06, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)

## Fade to dark, run `mid` while the screen is dark, then fade back. Awaitable.
func fade_then(mid: Callable) -> void:
	_ensure_fade()
	var instant := WorldFx.instant or DisplayServer.get_name() == "headless"
	var t := 0.0 if instant else 0.3
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, t)
	tw.tween_callback(mid)
	tw.tween_property(_fade, "color:a", 0.0, t * 1.5)
	await tw.finished

## E at a door: a quick fade, then the player stands on the other side.
func use_door(door_id: String) -> void:
	if _door_busy or not doors.has(door_id):
		return
	_door_busy = true
	var d: Dictionary = doors[door_id]["data"]
	_ensure_fade()
	var instant := WorldFx.instant or DisplayServer.get_name() == "headless"
	var t := 0.0 if instant else 0.18
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, t)
	tw.tween_callback(func() -> void:
		player.velocity = Vector3.ZERO
		player.place(d["dest"], d["face"])
		player.set_indoor(str(d.get("room", "")) != ""))
	tw.tween_property(_fade, "color:a", 0.0, t * 1.4)
	tw.tween_callback(func() -> void: _door_busy = false)

## Inspect a station (E): show what it says, and add its clue to the notebook.
func inspect_station(station_id: String) -> void:
	if not stations.has(station_id):
		return
	var stn: Dictionary = stations[station_id]
	var data: Dictionary = stn["data"]
	if fd != null and not bool(stn["done"]):
		fd.on_inspect()
	stn["done"] = true
	Sfx.play("click")
	if data.has("chart") or data.has("sheets"):
		# a station with its own screen: a chart of what the machine says about itself, or the spec sheets side by side
		var cid_panel := str(data.get("reveals_clue", ""))
		if cid_panel != "":
			_reveal_clue(cid_panel)
		if data.has("chart"):
			_open_chart(data)
		else:
			_open_sheets(data)
		return
	if is_instance_valid(_note):
		_note.queue_free()
	var p := UI.panel(Color(0.04, 0.07, 0.13, 0.94), UI.TEAL, 14, 2, 16)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	p.offset_left = -380
	p.offset_right = 380
	p.offset_top = -300
	p.offset_bottom = -170
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var v := UI.vbox(6)
	p.add_child(v)
	v.add_child(UI.label(str(data.get("name", "")), 22, UI.TEAL, true))
	var t := UI.label(str(data.get("text", "")), 18, UI.JASMINE)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)
	_ui.add_child(p)
	_note = p
	var tw := p.create_tween()
	tw.tween_interval(10.0)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(p.queue_free)
	var cid := str(data.get("reveals_clue", ""))
	if cid != "":
		_reveal_clue(cid, station_id, true)

## Needs the player's plan has met in this visit (used for the chart's "After your plan" tab).
var _met_ever: Array[String] = []

func _open_chart(data: Dictionary) -> void:
	var chart: Dictionary = data["chart"]
	var states: Array = []
	for st in chart.get("states", []):
		var ok := true
		var ne := str(st.get("needs_event", ""))
		if ne != "":
			ok = false
			for ev in events:
				if str(ev["id"]) == ne and bool(ev["fired"]):
					ok = true
		var nr := str(st.get("needs_requirement", ""))
		if nr != "" and not (nr in _met_ever):
			ok = false
		if ok:
			states.append(st)
	var replay_id := str(chart.get("replay_event", ""))
	var replay_ev: Dictionary = {}
	for ev2 in events:
		if str(ev2["id"]) == replay_id and bool(ev2["fired"]):
			replay_ev = ev2
	var pc := PerfChartPanel.new()
	pc.setup(chart, states, not replay_ev.is_empty())
	pc.closed.connect(_close_panel)
	pc.replay_requested.connect(func() -> void:
		_close_panel()
		var info: Dictionary = Weather.run(str(replay_ev["effect"]), refs, self)   # the scene again; the clue is already in the notebook
		_show_banner(str(info.get("banner", ""))))
	_set_panel(pc, Mode.NOTEBOOK)

func _open_sheets(data: Dictionary) -> void:
	var sp := SpecSheetPanel.new()
	sp.setup(data.get("sheets", []), str(data.get("name", "Specification sheets")))
	sp.closed.connect(_close_panel)
	_set_panel(sp, Mode.NOTEBOOK)
	_fill_live_line(sp)

## Only what is really measured on this laptop right now: the same values as the F3 demo overlay. Nothing is invented, and a
## missing value is left out rather than guessed.
func _fill_live_line(panel: Control) -> void:
	var tele: Dictionary = {}
	if AiClient.service_up:
		var res: Dictionary = await AiClient.get_json("/telemetry", AiClient.OTHER_TIMEOUT)
		if res.get("ok", false):
			tele = res
	var parts: Array[String] = ["game %d fps" % Engine.get_frames_per_second()]
	var h: Dictionary = AiClient.last_health if AiClient.service_up else {}
	if h.has("device"):
		parts.append("the citizens' AI is running on %s" % str(h["device"]))
	var tps := float(tele.get("tokens_per_sec", 0.0))
	if tps > 0.0:
		parts.append("%.1f tokens per second" % tps)
	if not AiClient.service_up:
		parts.append("AI service not running, so no AI reading")
	if is_instance_valid(panel):
		panel.call("set_live", "This laptop, measured now:  " + "  ·  ".join(parts))

func _toast(msg: String, accent: Color = UI.SAFFRON) -> void:
	var p := UI.panel(Color(0.04, 0.07, 0.13, 0.9), accent, 12, 2, 12)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(UI.label(msg, 18, UI.JASMINE, true))
	_toasts.add_child(p)
	var tw := create_tween()
	tw.tween_interval(4.0)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(p.queue_free)

## The Hint button: what to do next, never the answer (see scripts/logic/hints.gd).
func show_hint() -> String:
	var talked: Dictionary = {}
	for id in npcs.keys():
		talked[id] = bool(npcs[id]["talked"])
	var text := ""
	if fd != null:
		text = str(fd.hint())
	else:
		text = Hints.next_hint(level, talked, GameState.clues_found, events, elapsed, diagnosed,
			GameState.attempts, GameState.best_score(str(level["id"])))
	if is_instance_valid(_hint_popup):
		_hint_popup.queue_free()
	var p := UI.panel(Color(0.04, 0.07, 0.13, 0.94), UI.TEAL, 12, 2, 14)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	p.offset_left = -340
	p.offset_right = 340
	p.offset_top = -160
	p.offset_bottom = -64
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var l := UI.label("Hint: " + text, 18, UI.JASMINE, true)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_child(l)
	_ui.add_child(p)
	_hint_popup = p
	var tw := p.create_tween()
	tw.tween_interval(7.0)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(p.queue_free)
	Sfx.play("click")
	return text

func _show_banner(msg: String) -> void:
	_banner.text = msg
	var tw := create_tween()
	tw.tween_property(_banner, "modulate:a", 1.0, 0.5)
	tw.tween_interval(3.2)
	tw.tween_property(_banner, "modulate:a", 0.0, 1.2)

# ---- notebook, diagnosis ------------------------------------------------------------------------------------
func _open_notebook() -> void:
	var clues: Array = []
	for cid in GameState.clues_found:
		var entry: Dictionary = (clue_info.get(cid, {"id": cid, "label": UI.pretty(cid), "text": "", "source": ""}) as Dictionary).duplicate()
		if fd != null:
			entry["state"] = fd.evidence.state(str(cid))
		clues.append(entry)
	var nb := NotebookPanel.new()
	var learned: Array = []
	if fd != null:
		for pid in GameState.patterns:
			var info: Dictionary = Patterns.info(str(pid), ContentDB.levels.values())
			if not info.is_empty():
				learned.append(info)
	nb.setup(clues, _all_required(), diagnosed, learned)
	nb.closed.connect(_close_panel)
	nb.diagnose_requested.connect(_on_diagnose_requested)
	_set_panel(nb, Mode.NOTEBOOK)
	Sfx.play("click")

func _on_diagnose_requested() -> void:
	if diagnosed:
		_open_board()
		return
	if fd != null and not (level.get("diagnosis", {}).get("chain_links", []) as Array).is_empty():
		_open_evidence_board()
		return
	var causes: Array = (level.get("diagnosis", {}).get("causes", []) as Array).duplicate()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in range(causes.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = causes[i]
		causes[i] = causes[j]
		causes[j] = tmp
	var found: Array = []
	for cid in GameState.clues_found:
		var info: Dictionary = clue_info.get(cid, {})
		found.append({"id": cid, "label": str(info.get("label", UI.pretty(cid)))})
	var dp := DiagnosisPanel.new()
	dp.setup(causes, level.get("diagnosis", {}).get("chain_builder", {}), found)
	dp.closed.connect(_close_panel)
	dp.chosen.connect(func(id: String) -> void: _on_cause_chosen(dp, id))
	dp.completed.connect(func() -> void: _on_chain_completed(dp))
	_set_panel(dp, Mode.DIAGNOSE)

## Field Days: instead of picking the cause from a list, the player links their clues into the chain.
func _open_evidence_board() -> void:
	var board := EvidenceBoard.new()
	board.setup(fd.board_cards(clue_info), level["diagnosis"]["chain_links"], fd.evidence)
	board.closed.connect(_close_panel)
	board.completed.connect(_finish_diagnosis)
	_set_panel(board, Mode.DIAGNOSE)
	Sfx.play("click")

func _on_cause_chosen(dp: DiagnosisPanel, cause_id: String) -> void:
	var correct := false
	for c in level.get("diagnosis", {}).get("causes", []):
		if str(c["id"]) == cause_id and bool(c.get("correct", false)):
			correct = true
	dp.show_verdict(correct)
	if correct and not dp.has_chain():
		_finish_diagnosis()
	# with a cause chain, the panel carries on with the bottleneck and the symptom; completed() ends it

func _on_chain_completed(_dp: DiagnosisPanel) -> void:
	_finish_diagnosis()

func _finish_diagnosis() -> void:
	diagnosed = true
	_update_clue_chip()
	Sfx.play("success")
	var tw := create_tween()
	tw.tween_interval(1.3)
	tw.tween_callback(func() -> void:
		if mode == Mode.DIAGNOSE:
			_open_board())

# ---- planning board and results ------------------------------------------------------------------------------
func _open_board() -> void:
	_fd_defence = {}
	_fd_stress = {}
	var board := PlanningBoard.new()
	board.setup(level)
	board.closed.connect(_close_panel)
	if fd != null and StressTest.has_shocks(level):
		board.submitted.connect(_fd_review_plan)   # Field Days: the plan is stress-tested before it goes to the real check
	else:
		board.submitted.connect(_on_plan_submitted)
	board.first_card_placed.connect(func() -> void: tutorial.trigger("T8"))
	board.rationale_focused.connect(func() -> void: tutorial.trigger("T9"))
	_set_panel(board, Mode.PLAN)
	tutorial.trigger("T7")

## Field Days: show how the plan holds up against the shocks, then either patch it or accept it.
func _fd_review_plan(placements: Array, rationale: String) -> void:
	var map: Dictionary = {}
	for p in placements:
		map[str((p as Dictionary)["card"])] = str((p as Dictionary)["zone"])
	var result: Dictionary = StressTest.run(level, map)
	if not result.is_empty() and _has_decoy(map) and int(result["held"]) < (result["shocks"] as Array).size():
		_fd_decoy_failed = true   # they have seen a decoy plan fail
	if result.is_empty():
		_on_plan_submitted(placements, rationale)
		return
	var sp := StressPanel.new()
	sp.setup(result, func(z: String) -> String: return UI.pretty(z))
	sp.patch_requested.connect(func() -> void:
		_open_board()
		var b := _panel as PlanningBoard
		for p in placements:
			b.place(str((p as Dictionary)["card"]), str((p as Dictionary)["zone"])))
	sp.accepted.connect(func() -> void:
		sp.visible = false
		_fd_stress = result
		_fd_plan = map
		if (level.get("ward_meeting", {}).get("members", []) as Array).is_empty():
			_on_plan_submitted(placements, rationale)
		else:
			_open_meeting(placements, rationale))
	_set_panel(sp, Mode.PLAN)
	Sfx.play("click")

func _has_decoy(map: Dictionary) -> bool:
	for c in level.get("solution", {}).get("cards", []):
		if bool((c as Dictionary).get("decoy", false)) and map.has(str(c["id"])):
			return true
	return false

## What the player did, as facts the patterns are earned from (see scripts/logic/patterns.gd).
func _fd_facts() -> Dictionary:
	var strong := 0
	for a in _fd_defence.get("answers", []):
		if str((a as Dictionary).get("verdict", "")) == "strong":
			strong += 1
	return {"chain_complete": diagnosed, "strong_answers": strong, "decoy_patched": _fd_decoy_failed and not _has_decoy(_fd_plan),
		"stakeholders_ok": bool(_fd_stress.get("meters_ok", false)), "shocks_held": int(_fd_stress.get("held", 0))}

## Field Days: the ward meeting. Three people question the plan; the player answers with evidence from the board.
func _open_meeting(placements: Array, rationale: String) -> void:
	_fd_defence = {}
	var wm := WardMeeting.new()
	wm.setup(level["ward_meeting"], fd.board_cards(clue_info), fd.evidence, Callable(self, "_meeting_reply"))
	wm.finished.connect(func(res: Dictionary) -> void:
		_fd_defence = res
		wm.visible = false
		_on_plan_submitted(placements, rationale))
	_set_panel(wm, Mode.PLAN)
	Sfx.play("click")

## A panel member's reaction to an answer. The verdict was decided in code; the AI service only words it, and the written
## reply in the level file is used when it is off or fails.
func _meeting_reply(member: Dictionary, verdict: String, cited_labels: Array, player_text: String) -> Dictionary:
	if Settings.ai_enabled and AiClient.service_up:
		var body := {"level_id": str(level["id"]), "member_id": str(member["id"]), "verdict": verdict, "cited": cited_labels, "player_text": player_text}
		var res: Dictionary = await AiClient.post_json("/meeting/reply", body, AiClient.CHAT_TIMEOUT)
		if bool(res.get("ok", false)) and str(res.get("reply", "")).strip_edges() != "":
			return {"reply": str(res["reply"]), "source": "llm"}
		if not bool(res.get("ok", false)):
			AiClient.service_up = false
	return {"reply": str((member.get("replies", {}) as Dictionary).get(verdict, "...")), "source": "scripted"}

signal _evaluation_ready
var _eval_res: Dictionary = {}
var _eval_pending := false
var _sweeping := false

func _on_plan_submitted(placements: Array, rationale: String) -> void:
	var board := _panel as PlanningBoard
	# local result first: always available, and what we fall back on
	var result: Dictionary = LocalRules.evaluate(level, placements)
	var decoy_used: bool = bool(result.get("decoy_used", false))
	for mid in _met_ids(result):
		if not (str(mid) in _met_ever):
			_met_ever.append(str(mid))
	var use_ai: bool = Settings.ai_enabled and AiClient.service_up
	if use_ai:
		var body := {"level_id": str(level["id"]), "placements": placements}
		if rationale != "":
			body["rationale"] = rationale
		if board != null:
			board.set_busy(true)
		_eval_res = {}
		_eval_pending = true
		_fetch_evaluation(body)   # keeps running while the camera sweep plays
	# The street changes for every need this plan meets (what the plan met comes from the same
	# deterministic rules; the sweep only shows it). It runs before the results and the advisor's note.
	if bool(result.get("valid", false)):
		if is_instance_valid(board):
			board.visible = false
		_sweeping = true
		if mobile_controls != null:
			mobile_controls.set_gameplay_visible(false)
		await _run_repair(result)
		await WorldFx.play(self, level, refs, _met_ids(result), placements)
		_sweeping = false
		if mobile_controls != null:
			mobile_controls.set_gameplay_visible(true)
	if use_ai and _eval_pending:
		await _evaluation_ready
	if use_ai:
		var res: Dictionary = _eval_res
		if bool(res.get("ok", false)) and res.has("requirements") and res.has("points"):
			result = res
		elif not bool(res.get("ok", false)):
			AiClient.service_up = false
	if not is_instance_valid(_panel) or mode != Mode.PLAN:
		return
	_show_results(result, decoy_used)

## The hands-on repair, for levels that list `repair_steps`: the camera goes to the machine and the player does one step for every
## need the plan met. Skipped when there is no screen (tests) and when the level has no repair.
func _run_repair(result: Dictionary) -> void:
	var met := _met_ids(result)
	var steps: Array = []
	for st in level.get("repair_steps", []):
		if str((st as Dictionary).get("requirement", "")) in met:
			steps.append(st)
	if steps.is_empty() or WorldFx.instant or DisplayServer.get_name() == "headless":
		return
	var pose: Dictionary = Layouts.bookmark(str(level["id"]), "teacher_pc")
	if pose.is_empty():
		return
	var prev: Camera3D = player.cam if player != null else null
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 58.0
	cam.look_at_from_position(pose["pos"], pose["target"], Vector3.UP)
	cam.current = true
	var rb := RepairBench.new()
	rb.setup(steps, Callable(self, "_repair_apply"))
	_ui.add_child(rb)
	await rb.finished
	rb.queue_free()
	cam.queue_free()
	if prev != null and is_instance_valid(prev):
		prev.current = true

func _repair_apply(step: Dictionary) -> void:
	for e in WorldFx.effects_for(level, [str(step.get("requirement", ""))]):
		WorldFx._apply(self, str(level["id"]), refs, e as Dictionary, false)

func _fetch_evaluation(body: Dictionary) -> void:
	_eval_res = await AiClient.post_json("/solution/evaluate", body, AiClient.OTHER_TIMEOUT)
	_eval_pending = false
	_evaluation_ready.emit()

func _met_ids(result: Dictionary) -> Array:
	var met_ids: Array = []
	for r in result.get("requirements", []):
		if bool((r as Dictionary).get("met", false)):
			met_ids.append(str((r as Dictionary).get("id", "")))
	return met_ids

## Field Days: Plan + Resilience + Insight for the attempt that was just evaluated (see scripts/logic/field_score.gd).
func fd_score_extra(result: Dictionary) -> Dictionary:
	var plan := int(result.get("points", 0))
	var met := int(result.get("met_count", 0))
	var ins: Dictionary = FieldScore.insight(fd.evidence, level.get("diagnosis", {}).get("chain_links", []), diagnosed)
	var res: Dictionary = FieldScore.resilience(_fd_stress)
	var def_max := 100 if not (level.get("ward_meeting", {}).get("members", []) as Array).is_empty() else 0
	var defence := {"points": int(_fd_defence.get("points", 0)), "max": def_max, "answers": _fd_defence.get("answers", [])}
	return {"plan_points": plan, "met_count": met, "insight": ins, "resilience": res, "defence": defence,
		"total": FieldScore.total(plan, met, int(ins["points"]), int(res["points"]), int(defence["points"]))}

func _show_results(result: Dictionary, decoy_used: bool) -> void:
	var id := str(level["id"])
	var valid: bool = bool(result.get("valid", false))
	var newly: Array[String] = []
	var extra: Dictionary = {}
	if valid:
		GameState.attempts += 1
		if fd != null:
			extra = fd_score_extra(result)
			if int(extra["met_count"]) >= 1:
				var fresh: Array = GameState.learn_patterns(Patterns.new_ones(level, _fd_facts(), GameState.patterns))
				var shown: Array = []
				for pid in fresh:
					shown.append(Patterns.info(str(pid), [level]))
				extra["patterns_new"] = shown
			extra["has_epilogue"] = not (level.get("epilogue", {}) as Dictionary).is_empty()
			result = result.duplicate()
			result["plan_points"] = extra["plan_points"]
			result["points"] = extra["total"]   # the screen and the saved best show the whole attempt
			newly = GameState.record_score(id, int(extra["total"]), int(extra["plan_points"]))
		else:
			newly = GameState.record_score(id, int(result.get("points", 0)))
	var rs := ResultsScreen.new()
	rs.setup(level, result, GameState.best_score(id), newly, GameState.attempts <= 1, decoy_used, extra)
	rs.epilogue_requested.connect(func() -> void:
		var sections: Array = Aftermath.build(level, _fd_plan, _fd_stress, int(result.get("met_count", 0)))
		var ep := EpiloguePanel.new()
		ep.setup(sections)
		rs.visible = false
		_ui.add_child(ep)
		ep.closed.connect(func() -> void:
			ep.queue_free()
			rs.visible = true))
	rs.retry.connect(_try_again)
	rs.back_to_map.connect(_leave)
	rs.play_next.connect(_play_next)
	_set_panel(rs, Mode.RESULTS)
	tutorial.trigger("T10")

## "Try again": put the street, the camera and the sound back the way the level started.
func _try_again() -> void:
	WorldFx.cleanup(self, level, refs)
	_open_board()

func _play_next(level_id: String) -> void:
	GameState.start_level(level_id)
	Sfx.rain(false)
	if GameState.is_action_level(level_id):
		get_tree().change_scene_to_file(str(GameState.ACTION_LEVELS[level_id]["scene"]))
		return
	get_tree().change_scene_to_file(LEVEL_SCENE)

# ---- pause ---------------------------------------------------------------------------------------------------------
func _open_pause() -> void:
	_pause = PauseMenu.new()
	_pause.setup()
	_pause.resume.connect(_resume)
	_pause.leave.connect(_leave)
	_pause.open_options.connect(func() -> void:
		var o := OptionsPanel.new()
		_ui.add_child(o))
	_ui.add_child(_pause)
	mode = Mode.PAUSED
	player.enabled = false
	if mobile_controls != null:
		mobile_controls.set_gameplay_visible(false)
	get_tree().paused = true

func _resume() -> void:
	get_tree().paused = false
	if is_instance_valid(_pause):
		_pause.queue_free()
	mode = Mode.EXPLORE
	player.enabled = true
	if mobile_controls != null:
		mobile_controls.set_gameplay_visible(true)

func _leave() -> void:
	get_tree().paused = false
	Sfx.rain(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(MAP_SCENE)
