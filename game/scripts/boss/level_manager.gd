extends Node3D
## KR Market boss level: runs the whole thing, from the opening cutscene to the police van or the game-over screen.
##
## Phases: INTRO (cutscene) -> VS_CARD -> COUNTDOWN -> FIGHT -> VICTORY (cutscene) or DEFEAT (game over).
## Fighters are CombatCharacter nodes; the cutscene puts them in "cutscene" mode and moves them with tweens.
## No physics queries run per frame: the only per-frame work is the two fighters' state machines and the camera.

const Kit := preload("res://scripts/world/kit.gd")
const KrmWorld := preload("res://scripts/world/krm_world.gd")
const Layouts := preload("res://scripts/world/layouts.gd")
const Batcher := preload("res://scripts/world/batcher.gd")
const Person := preload("res://scripts/world/person.gd")
const PlayerFighter := preload("res://scripts/boss/player_fighter.gd")
const BossAI := preload("res://scripts/boss/boss_ai.gd")
const FightCamera := preload("res://scripts/boss/fight_camera.gd")
const BossHud := preload("res://scripts/boss/boss_hud.gd")
const PoliceCar := preload("res://scripts/boss/police_car.gd")
const FaceRig := preload("res://scripts/world/face_rig.gd")
const Lines := preload("res://scripts/boss/boss_lines.gd")
const MobileControls := preload("res://scripts/ui/mobile_controls.gd")

const MAP_SCENE := "res://scenes/map_screen.tscn"
const LEVEL_ID := "krm_boss"
## The police car parks along the lane's north side, so the three men are walked to its door and not through it.
const CAR_Z: float = -1.7
const ARENA := Rect2(3.0, -2.4, 14.0, 4.8)       # x, z, width, depth (the lane between the stalls)

enum Phase { INTRO, VS_CARD, COUNTDOWN, FIGHT, VICTORY, DEFEAT }

## Survive a reload (Try Again reloads the scene).
static var skip_intro_on_retry: bool = false
static var tries: int = 0

var phase: int = Phase.INTRO
var world: Node3D
var cam                      # FightCamera (untyped so its own methods can be called)
var hud                      # BossHud
var mobile_controls: CanvasLayer
var player
var boss
var lackeys: Array[Node3D] = []
var vendors: Array[Node3D] = []
var officers: Array[Node3D] = []
var car                      # PoliceCar

var _skip: bool = false
var _gesturing: Dictionary = {}
var _line_count: int = 0
var _tweens: Array[Tween] = []
var _ending: bool = false

func _ready() -> void:
	Settings.apply_quality(get_viewport())
	Person.reset_rig_budget()
	GameState.start_level(LEVEL_ID)
	Sfx.market(true, -30.0)
	Sfx.rain(false)
	_build_world()
	_build_actors()
	hud = BossHud.new()
	add_child(hud)
	mobile_controls = MobileControls.new()
	add_child(mobile_controls)
	mobile_controls.setup_boss(player, self)
	mobile_controls.set_gameplay_visible(false)
	hud.retry_pressed.connect(_on_retry)
	hud.map_pressed.connect(_to_map)
	hud.pause_changed.connect(func(paused: bool) -> void: mobile_controls.set_gameplay_visible(not paused and phase == Phase.FIGHT))
	player.hp_changed.connect(hud.set_player_hp)
	boss.hp_changed.connect(hud.set_boss_hp)
	player.died.connect(_on_player_died)
	boss.died.connect(_on_boss_died)
	player.fell.connect(func() -> void: cam.shake(0.12, 0.35))
	boss.fell.connect(func() -> void: cam.shake(0.14, 0.4))
	player.hit_landed.connect(func(_a: int, _k: bool) -> void: cam.shake(0.05, 0.15))
	boss.hit_landed.connect(func(_a: int, _k: bool) -> void: cam.shake(0.07, 0.2))
	hud.set_player_hp(player.hp, player.max_hp)
	hud.set_boss_hp(boss.hp, boss.max_hp)
	tries += 1
	_run.call_deferred()

func _input(event: InputEvent) -> void:
	if (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_SPACE) \
			or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed):
		if phase == Phase.INTRO or phase == Phase.VICTORY:
			_skip = true

func mobile_pause() -> void:
	if phase == Phase.FIGHT and hud.pause_allowed:
		hud._toggle_pause()

# ---- building ---------------------------------------------------------------------------------------
func _build_world() -> void:
	world = Node3D.new()
	world.name = "World"
	add_child(world)
	var refs: Dictionary = KrmWorld.build_street(world, LEVEL_ID)
	refs["world"] = world
	refs["boss_level"] = true                       # the shared KR layout leaves the lane clear
	Layouts.build(LEVEL_ID, world, refs)
	Batcher.merge_static(world, refs)
	# the extra lamps of the street are fine; only the sun's shadow is cheap to keep
	cam = FightCamera.new()
	cam.name = "FightCamera"
	cam.far = 120.0
	add_child(cam)
	cam.make_current()

func _make_fighter(script: Script, pos: Vector3, face_to: Vector3):
	var f = script.new()
	f.arena = ARENA
	add_child(f)
	f.position = pos
	f.cs_face(face_to)
	return f

func _make_extra(model: String, pos: Vector3, face_to: Vector3, anim: String = "Idle_Neutral") -> Node3D:
	var p := Person.new()
	add_child(p)
	p.build({"model": model, "priority": true})
	p.action_lock = true
	p.position = pos
	var dx: float = face_to.x - pos.x
	var dz: float = face_to.z - pos.z
	p.rotation.y = atan2(-dx, -dz)
	p.play_action(anim, 1.0, true, 0.0)
	return p

func _build_actors() -> void:
	player = _make_fighter(PlayerFighter, Vector3(7.0, 0.0, 0.6), Vector3(12.0, 0.0, 0.0))
	boss = _make_fighter(BossAI, Vector3(-6.0, 0.0, 0.0), Vector3(7.0, 0.0, 0.0))
	player.target = boss
	boss.target = player
	player.cutscene = true
	boss.cutscene = true
	boss.clamp_arena = false
	lackeys.append(_make_extra("male_casual_hoodie", Vector3(-7.5, 0.0, -1.1), Vector3(7.0, 0.0, 0.0)))
	lackeys.append(_make_extra("male_casual_2", Vector3(-7.5, 0.0, 1.2), Vector3(7.0, 0.0, 0.0)))
	var vend: Array = [["male_farmer", Vector3(11.0, 0.0, -2.9)], ["female_casual", Vector3(14.5, 0.0, 2.9)], ["female_worker", Vector3(5.0, 0.0, 2.9)]]
	for v in vend:
		vendors.append(_make_extra(str(v[0]), v[1] as Vector3, Vector3(9.0, 0.0, 0.0)))
	officers.append(_make_extra("male_suit", Vector3(-16.0, 0.0, 1.0), Vector3(5.0, 0.0, 0.0)))
	officers.append(_make_extra("female_suit", Vector3(-16.0, 0.0, -1.0), Vector3(5.0, 0.0, 0.0)))
	for o in officers:
		FaceRig.police_cap((o as Person)._skel)          # a cap, so they read as police and not as more citizens
		o.visible = false
	car = PoliceCar.new()
	add_child(car)
	car.position = Vector3(-24.0, 0.0, CAR_Z)
	car.rotation.y = PI                              # the car's front is -X; turned to face +X
	car.visible = false

# ---- helpers ----------------------------------------------------------------------------------------
func _wait(sec: float) -> void:
	var t: float = 0.0
	while t < sec and not _skip:
		await get_tree().process_frame
		t += get_process_delta_time()

func _tween() -> Tween:
	var tw := create_tween()
	_tweens.append(tw)
	return tw

func _kill_tweens() -> void:
	for tw in _tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_tweens.clear()

func _move_to(n: Node3D, to: Vector3, secs: float, look: bool = true) -> void:
	if look:
		var dx: float = to.x - n.position.x
		var dz: float = to.z - n.position.z
		if absf(dx) + absf(dz) > 0.01:
			n.rotation.y = atan2(-dx, -dz)
	_tween().tween_property(n, "position", to, secs)

func _say(who: String, key: String, secs: float) -> void:
	hud.caption(who, str(Lines.LINES[key]), secs)
	Sfx.blip(who)

func _lie_down(n) -> void:
	if n is Person:
		(n as Person).play_action("Death", 60.0)
	else:
		n.cs_play("Death", 60.0, false)

func _anim(n, a: String, speed: float = 1.0, loop: bool = true) -> void:
	if n is Person:
		(n as Person).play_action(a, speed, loop, 0.1)
	else:
		n.cs_play(a, speed, loop)

# ---- the whole level, top to bottom -----------------------------------------------------------------
func _run() -> void:
	if skip_intro_on_retry and tries > 1:
		_place_after_intro()
	else:
		phase = Phase.INTRO
		hud.letterbox(true)
		await _intro()
		_kill_tweens()
		hud.clear_caption()
		_skip = false
		_place_after_intro()
		hud.letterbox(false)
		await _wait(0.45)
	phase = Phase.VS_CARD
	cam.cut_to(Vector3(2.0, 2.4, 5.0), Vector3(9.5, 1.2, 0.0), 62.0)
	await hud.play_vs({"model": "male_adventurer"}, {"model": "male_punk"}, "YOU", "THE GUNDA")
	phase = Phase.COUNTDOWN
	_fix_stage_for_fight()
	hud.show_bars(true)
	await hud.play_countdown()
	phase = Phase.FIGHT
	player.enabled = true
	boss.enabled = true
	hud.pause_allowed = true
	hud.show_help(true)
	mobile_controls.set_gameplay_visible(true)

## A shot of `n` from the front, so whoever is speaking is never seen from behind.
func _front_shot(n, dist: float = 2.6, height: float = 1.55, side: float = 0.5, fov: float = 42.0) -> void:
	var f: Vector3 = -n.global_transform.basis.z
	f.y = 0.0
	f = f.normalized() if f.length() > 0.05 else Vector3(1, 0, 0)
	var r: Vector3 = f.cross(Vector3.UP)
	var p: Vector3 = n.global_position
	cam.cut_to(p + f * dist + r * side + Vector3(0, height, 0), p + Vector3(0, 1.45, 0), fov)

func _turn_to(n, p: Vector3) -> void:
	var dx: float = p.x - n.global_position.x
	var dz: float = p.z - n.global_position.z
	if absf(dx) + absf(dz) > 0.001:
		n.rotation.y = atan2(-dx, -dz)

## One line of dialogue: the speaker's front shot, the caption, and a pause long enough to read it.
func _line(speaker, who: String, key: String, secs: float, dist: float = 2.6, side: float = 0.5,
		gest: Array = ["Interact"]) -> void:
	_front_shot(speaker, dist, 1.55, side)
	_say(who, key, secs)
	# gestures are for emphasis: only every other line gets one (a single movement), the rest are spoken with the hands still
	_line_count += 1
	var id: int = speaker.get_instance_id()
	var gestured: bool = _line_count % 2 == 0
	if gestured:
		_gesturing[id] = true
		_gesture_loop(speaker, id, gest)
	await _wait(secs + 0.15)
	_gesturing.erase(id)
	if gestured:
		_anim(speaker, "Idle_Neutral")

## Hand movements while someone talks: a gesture, a short rest, the next one, until the line ends.
func _gesture_loop(n, id: int, gest: Array) -> void:
	var i: int = 0
	while _gesturing.has(id) and not _skip:
		var secs: float = 1.2
		if n is Person:
			secs = (n as Person).play_action(str(gest[i % gest.size()]), 1.0, false, 0.15)
		else:
			secs = n.cs_play(str(gest[i % gest.size()]), 1.0, false)
		i += 1
		await _wait(maxf(secs, 0.8) + 0.5)
		_gesturing.erase(id)                             # one movement per line, not a repeating wave

func _intro() -> void:
	# 1. the market in the morning
	cam.cut_to(Vector3(0.5, 3.4, 4.2), Vector3(9.0, 1.1, 0.0), 58.0)
	for v in vendors:
		_anim(v, "Idle_Neutral")
	player.cs_play("Idle_Neutral")
	_say("", "narrator_1", 3.0)
	cam.move_to(Vector3(2.5, 2.6, 3.4), Vector3(8.5, 1.2, 0.0), 3.2)
	await _wait(3.2)
	if _skip: return
	# 2. the gunda walks in with two lackeys
	cam.cut_to(Vector3(12.5, 1.7, -2.0), Vector3(3.0, 1.4, 0.0), 55.0)
	boss.cs_play("Walk", 1.0, true)
	for l in lackeys:
		_anim(l, "Walk")
	_move_to(boss, Vector3(9.4, 0.0, 0.0), 4.2)
	_move_to(lackeys[0], Vector3(8.2, 0.0, -1.3), 4.2)
	_move_to(lackeys[1], Vector3(8.2, 0.0, 1.5), 4.2)
	cam.move_to(Vector3(12.0, 1.7, -2.2), Vector3(6.0, 1.4, 0.0), 4.0)
	await _wait(4.3)
	if _skip: return
	boss.cs_play("Idle_Neutral")
	for l in lackeys:
		_anim(l, "Idle_Neutral")
	_turn_to(boss, player.global_position)
	_turn_to(player, boss.global_position)
	for l in lackeys:
		_turn_to(l, player.global_position)
	# 3. the talk: the gunda, a pleading vendor, then you
	await _line(boss, "The Gunda", "gunda_1", 3.4)
	if _skip: return
	_turn_to(vendors[0], boss.global_position)
	await _line(vendors[0], "Vendor", "vendor_1", 2.6, 2.4, 0.9)
	if _skip: return
	await _line(player, "You", "player_1", 2.6)
	if _skip: return
	await _line(boss, "The Gunda", "gunda_2", 5.0)
	if _skip: return
	await _line(player, "You", "player_2", 5.2)
	if _skip: return
	await _line(boss, "The Gunda", "gunda_3", 2.6)
	if _skip: return
	await _line(player, "You", "player_3", 3.2)
	if _skip: return
	# 4. the lackeys lose their tempers
	_anim(lackeys[0], "Interact", 1.0, false)
	await _line(lackeys[0], "Lackey", "lackey_1", 3.0, 2.2, 0.6)
	if _skip: return
	# 5. close-ups: the first lackey charges and goes down
	var lk0: Node3D = lackeys[0]
	var lk1: Node3D = lackeys[1]
	cam.cut_to(Vector3(6.4, 1.5, 2.9), Vector3(7.3, 1.2, -0.2), 40.0)
	_anim(lk0, "Run")
	_move_to(lk0, Vector3(7.0, 0.0, -0.1), 0.55)
	_turn_to(player, Vector3(7.0, 0.0, -0.1))
	await _wait(0.55)
	if _skip: return
	_anim(lk0, "Punch_Right", 1.5, false)
	await _wait(0.25)
	player.cs_play("Punch_Left", 1.6, false)
	await _wait(0.25)
	if _skip: return
	Sfx.play("hit_heavy", -4.0, 1.0)
	cam.shake(0.1, 0.3)
	_anim(lk0, "Death", 1.5, false)
	_move_to(lk0, Vector3(5.2, 0.0, -1.5), 0.6, false)
	await _wait(0.9)
	if _skip: return
	# the second one comes from the other side
	cam.cut_to(Vector3(8.2, 1.5, -2.7), Vector3(7.3, 1.2, 0.5), 40.0)
	_anim(lk1, "Run")
	_move_to(lk1, Vector3(7.0, 0.0, 1.4), 0.55)
	_turn_to(player, Vector3(7.0, 0.0, 1.4))
	await _wait(0.55)
	if _skip: return
	_anim(lk1, "Punch_Left", 1.5, false)
	await _wait(0.25)
	player.cs_play("Kick_Right", 1.5, false)
	await _wait(0.3)
	if _skip: return
	Sfx.play("hit_heavy", -3.0, 0.9)
	cam.shake(0.12, 0.3)
	_anim(lk1, "Death", 1.5, false)
	_move_to(lk1, Vector3(5.0, 0.0, 2.0), 0.6, false)
	await _wait(1.1)
	if _skip: return
	player.cs_play("Idle_Neutral")
	_turn_to(player, boss.global_position)
	# 6. the gunda loses his temper too
	_turn_to(boss, player.global_position)
	boss.cs_play("Interact", 1.0, false)
	await _line(boss, "The Gunda", "gunda_4", 3.2, 2.2, 0.5)
	if _skip: return
	boss.cs_play("Idle_Neutral")
	await _line(boss, "The Gunda", "gunda_5", 2.4, 1.9, 0.4)

## Everyone where the fight starts (also what a skipped or retried intro lands on).
func _place_after_intro() -> void:
	_kill_tweens()
	boss.position = Vector3(11.0, 0.0, 0.0)
	player.position = Vector3(7.5, 0.0, 0.5)
	boss.cs_face(player.position)
	player.cs_face(boss.position)
	boss.cs_play("Idle_Neutral")
	player.cs_play("Idle_Neutral")
	lackeys[0].position = Vector3(4.6, 0.0, -1.5)
	lackeys[1].position = Vector3(4.4, 0.0, 1.8)
	lackeys[0].rotation.y = 1.2
	lackeys[1].rotation.y = 2.0
	for l in lackeys:
		_lie_down(l)
	boss.clamp_arena = true

func _fix_stage_for_fight() -> void:
	boss.reset_for_fight()
	player.reset_for_fight()
	boss.enabled = false
	player.enabled = false
	boss.cutscene = false
	player.cutscene = false
	boss.position = Vector3(11.0, 0.0, 0.0)
	player.position = Vector3(7.5, 0.0, 0.5)
	hud.set_player_hp(player.hp, player.max_hp)
	hud.set_boss_hp(boss.hp, boss.max_hp)
	cam.global_position = Vector3(2.0, 2.4, 3.0)
	cam.start_follow(player, boss)

# ---- the ending --------------------------------------------------------------------------------------
func _on_boss_died() -> void:
	if _ending:
		return
	_ending = true
	phase = Phase.VICTORY
	hud.pause_allowed = false
	player.enabled = false
	boss.enabled = false
	player.cutscene = true
	boss.cutscene = true
	player.cs_play("Idle_Neutral")
	GameState.complete_action_level(LEVEL_ID)
	await _wait(1.8)
	_victory_cutscene()

func _victory_cutscene() -> void:
	_skip = false
	hud.show_bars(false)
	hud.letterbox(true)
	cam.follow = false
	var bp: Vector3 = boss.global_position
	# the gunda's last words, from the side so his face is in the shot
	cam.cut_to(bp + Vector3(0.9, 1.0, 1.7), bp + Vector3(0, 0.3, 0), 45.0)
	_say("The Gunda", "gunda_6", 4.6)
	await _wait(4.8)
	if not _skip:
		_turn_to(player, bp)
		_front_shot(player, 2.6, 1.55, 0.5)
		_say("You", "player_4", 2.8)
		await _wait(2.9)
	# the car drives along the north side of the lane: step the player to the south side, out of its way
	var out_of_way := Vector3(clampf(player.global_position.x, 4.0, 14.0), 0.0, 2.0)
	player.clamp_arena = false
	player.cs_face(out_of_way)
	player.cs_play("Walk", 1.0, true)
	_move_to(player, out_of_way, 1.0)
	cam.cut_to(Vector3(bp.x - 3.0, 2.2, 3.4), bp + Vector3(0, 0.6, 0), 55.0)
	await _wait(1.0)
	if is_instance_valid(player):
		player.cs_face(Vector3(0.0, 0.0, CAR_Z))
		player.cs_play("Idle_Neutral")
	if not _skip:
		# the police arrive, sirens on
		car.visible = true
		car.position = Vector3(-24.0, 0.0, CAR_Z)
		car.set_flashing(true)
		cam.cut_to(Vector3(-4.0, 2.4, 5.5), Vector3(2.0, 1.0, 0.0), 58.0)
		_tween().tween_property(car, "position:x", 0.5, 3.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		await _wait(3.1)
	if not _skip:
		for o in officers:
			o.visible = true
			o.position = Vector3(0.5, 0.0, 1.0 if o == officers[0] else 1.7)
			_anim(o, "Walk")
		_say("Officer", "officer_1", 2.0)
		_move_to(officers[0], Vector3(bp.x - 1.1, 0.0, bp.z + 0.8), 3.0)
		_move_to(officers[1], Vector3(4.5, 0.0, 0.6), 2.4)
		cam.move_to(Vector3(3.0, 2.3, 4.6), Vector3(6.0, 0.9, 0.0), 3.0)
		await _wait(3.1)
	if not _skip:
		for o in officers:
			_anim(o, "Idle_Neutral")
		_say("Officer", "officer_2", 2.6)
		await _wait(2.4)
	if not _skip:
		# the three are lifted and walked to the car, then driven away
		var group: Array = [boss, lackeys[0], lackeys[1]]
		boss.cs_play("Walk", 0.8, true)
		boss.clamp_arena = false
		_move_to(boss, Vector3(1.0, 0.0, -0.3), 3.0)
		for i in 2:
			var l: Node3D = lackeys[i]
			_anim(l, "Walk", 0.8)
			_move_to(l, Vector3(-0.3 if i == 0 else 2.3, 0.0, -0.3), 3.0)
		_move_to(officers[0], Vector3(0.5, 0.0, 0.7), 3.0)
		_move_to(officers[1], Vector3(1.7, 0.0, 0.7), 3.0)
		cam.move_to(Vector3(4.0, 2.2, 4.6), Vector3(1.0, 1.0, -0.8), 3.0)
		await _wait(3.1)
		# in through the car's side door, one after another (they stop at the door, they never pass through the body)
		for i in group.size():
			var g: Node3D = group[i] as Node3D
			var dest: Vector3 = Vector3(g.position.x, 0.0, -0.95)
			_move_to(g, dest, 0.5)
		await _wait(0.7)
		for g in group:
			(g as Node3D).visible = false
		for o in officers:
			_anim(o, "Idle_Neutral")
		await _wait(0.6)
		for o in officers:
			o.visible = false
	if not _skip:
		var w: Tween = _tween()
		w.tween_property(car, "position:x", 24.0, 3.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		cam.move_to(Vector3(6.0, 2.2, 5.0), Vector3(10.0, 0.8, 0.0), 3.2)
		await _wait(3.0)
	_kill_tweens()
	car.set_flashing(false)
	if not _skip:
		await _thanks()
	_kill_tweens()
	hud.clear_caption()
	hud.letterbox(false)
	hud.show_victory("YOU DID IT", "The market is safe for now. The police have taken him and his two men.", "Back to the map")

## The vendors come over to thank you.
func _thanks() -> void:
	var pp: Vector3 = player.global_position
	var spots: Array = [Vector3(pp.x - 1.5, 0.0, pp.z - 1.4), Vector3(pp.x + 1.5, 0.0, pp.z - 1.4), Vector3(pp.x, 0.0, pp.z - 2.1)]
	for i in vendors.size():
		_anim(vendors[i], "Walk")
		_move_to(vendors[i], spots[i], 2.4)
	_turn_to(player, Vector3(pp.x, 0.0, pp.z - 1.8))
	player.cs_play("Idle_Neutral")
	cam.cut_to(Vector3(pp.x + 3.2, 1.9, pp.z - 4.2), Vector3(pp.x, 1.2, pp.z - 1.2), 50.0)
	await _wait(2.5)
	for i in vendors.size():
		_anim(vendors[i], "Idle_Neutral")
		_turn_to(vendors[i], pp)
	_turn_to(player, vendors[0].global_position)
	await _line(vendors[0], "Vendor", "vendor_2", 3.4, 2.3, 0.9, ["Wave", "Interact"])
	if _skip: return
	await _line(vendors[1], "Vendor", "vendor_3", 3.0, 2.3, 0.9, ["Interact", "Wave"])
	if _skip: return
	_turn_to(player, vendors[2].global_position)
	await _line(vendors[2], "Vendor", "vendor_4", 3.0, 2.3, -0.9)

func _on_player_died() -> void:
	if _ending:
		return
	_ending = true
	phase = Phase.DEFEAT
	hud.pause_allowed = false
	boss.enabled = false
	mobile_controls.set_gameplay_visible(false)
	await get_tree().create_timer(1.6).timeout
	hud.show_game_over(skip_intro_on_retry)

func _on_retry(skip: bool) -> void:
	skip_intro_on_retry = skip
	get_tree().paused = false
	get_tree().reload_current_scene()

func _to_map() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MAP_SCENE)
