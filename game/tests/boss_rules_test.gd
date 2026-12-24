extends SceneTree
## The boss fight's rules, checked without playing it: nobody can be hurt while down or standing up, the gunda
## never swings at someone who is down, every attack is followed by a recovery stop, and the map lists the level.
## Run: xvfb-run -a godot --headless --rendering-method gl_compatibility --path game -s res://tests/boss_rules_test.gd

const PlayerFighter := preload("res://scripts/boss/player_fighter.gd")
const BossAI := preload("res://scripts/boss/boss_ai.gd")
const DT: float = 1.0 / 60.0
var _fails := 0

func _check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		_fails += 1

func _step(f, seconds: float) -> void:
	var n: int = int(seconds / DT)
	for i in n:
		f._physics_process(DT)

func _initialize() -> void:
	await process_frame
	await process_frame
	var p = PlayerFighter.new()
	var b = BossAI.new()
	root.add_child(p)
	root.add_child(b)
	p.position = Vector3(0, 0, 0)
	b.position = Vector3(1.2, 0, 0)
	p.target = b
	b.target = p
	p.clamp_arena = false
	b.clamp_arena = false
	await process_frame
	p.enabled = true
	b.enabled = true
	Input.action_press("move_forward")
	_check(p._input_dir().length() > 0.9, "boss movement reads the same virtual-stick actions as the mobile controls")
	Input.action_release("move_forward")
	p.mobile_attack("light")
	_check(p._queued == "light", "mobile punch queues the regular attack")
	p.mobile_attack("heavy")
	_check(p._queued == "heavy", "mobile kick queues the heavy attack")
	p._queued = ""

	# a normal hit hurts
	var before: int = p.hp
	_check(p.take_damage(8, 5.0, false, b.global_position), "a normal hit lands on a standing fighter")
	_check(p.hp == before - 8, "and takes 8 HP")

	# a knockdown makes the fighter untouchable until well after standing up
	_check(p.take_damage(14, 30.0, true, b.global_position), "a knockdown hit lands")
	_check(p.state == p.State.FALLEN_INVULNERABLE, "the fighter is now on the floor")
	var hp_down: int = p.hp
	_check(not p.take_damage(50, 50.0, true, b.global_position), "a hit on a fighter on the floor does nothing")
	_check(p.hp == hp_down, "no HP was lost on the floor")
	_step(p, p.fall_time + 0.05)
	_check(p.state == p.State.GETTING_UP, "after the fall time the fighter starts to get up")
	_check(not p.take_damage(50, 50.0, true, b.global_position), "a hit while getting up does nothing")
	_step(p, p.getup_time + 0.05)
	_check(p.state == p.State.IDLE, "then he is standing again")
	_check(p.is_invulnerable(), "and still protected for a moment")
	_step(p, p.grace_time + 0.05)
	_check(not p.is_invulnerable(), "then he can be hit again")

	# the gunda does not attack someone who is down
	p.take_damage(1, 0.0, true, b.global_position)
	var attacked := false
	for i in 300:
		b._physics_process(DT)
		p._physics_process(DT)
		if b.state == b.State.ATTACK:
			attacked = true
		if p.state == p.State.GETTING_UP:
			break
	_check(not attacked, "the gunda never started an attack while the player was down")

	# every attack ends in a recovery stop
	_step(p, 3.0)
	p.hp = p.max_hp
	b.position = Vector3(1.2, 0, 0)
	var saw_attack := false
	var saw_recovery := false
	for i in 1200:
		b._physics_process(DT)
		p.hp = p.max_hp
		if b.state == b.State.ATTACK:
			saw_attack = true
		if saw_attack and b.state == b.State.RECOVERY_STOP:
			saw_recovery = true
			break
		if p.is_downed():
			_step(p, 0.1)
	_check(saw_attack, "the gunda attacks when the player is standing next to him")
	_check(saw_recovery, "and stops for a recovery after the attack")

	# the map lists the level after level 1, and it is open from the start
	var gs: Node = root.get_node("GameState")
	var ids: Array = []
	for lv in gs.society_levels("markets_general"):
		ids.append(str(lv["id"]))
	_check(ids.size() >= 2 and ids[0] == "krm_l1" and ids[1] == "krm_boss", "KR Market lists krm_l1, then krm_boss: %s" % [ids])
	gs.unlocked_levels.assign(["krm_l1"])
	gs.best_scores.clear()
	_check(gs.is_unlocked("krm_boss"), "the boss level is open without finishing level 1")
	gs.complete_action_level("krm_boss")
	_check(gs.best_score("krm_boss") > 0, "beating it marks it cleared")

	# blocking: a guarded hit costs little and never floors a fighter with poise left
	p.hp = p.max_hp
	p.poise = p.max_poise
	p.rotation.y = 0.0
	p.blocking = true
	var from: Vector3 = p.global_position + Vector3(0, 0, -1.5)   # in front of him (his front is -Z)
	var hp0: int = p.hp
	_check(p.take_damage(14, 30.0, true, from), "a blocked hit is still registered")
	_check(p.hp == hp0 - 2 and p.state != p.State.FALLEN_INVULNERABLE, "but it costs 2 HP and does not knock him down (HP %d)" % p.hp)
	var behind: Vector3 = p.global_position + Vector3(0, 0, 1.5)
	p.hp = p.max_hp
	p.take_damage(8, 5.0, false, behind)
	_check(p.hp == p.max_hp - 8, "a hit from behind ignores the block")
	gs.reset_progress()
	print("RESULT fails=", _fails)
	quit(_fails)
