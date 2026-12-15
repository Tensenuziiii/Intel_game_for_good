extends CharacterBody3D
## Shared base for every fighter: the player and the boss.
## Holds HP, poise (how much a fighter can take before being floored), the state machine and the
## timers. The state machine is the same for both, so the rules cannot drift apart:
##
##   IDLE / CHASE            free to move; subclasses decide what to do in _think()
##   ATTACK                  wind-up, one hit test at the hit frame, follow-through
##   RECOVERY_STOP           stands still after an attack. This is the opening the other side gets.
##   FALLEN_INVULNERABLE     on the floor. Cannot be hurt, cannot act.
##   GETTING_UP              standing back up. Still cannot be hurt.
##   DEAD                    HP is zero.
##
## THE KNOCKDOWN RULE: while a fighter is FALLEN_INVULNERABLE, GETTING_UP or DEAD (or for a short grace
## time after standing up), is_invulnerable() is true, so take_damage() does nothing and returns false.
## That is what stops "wake-up" chains: nobody can be hit while down or while getting up.
##
## Hits are tested once, at the hit frame, with a distance and facing check (no physics queries per frame),
## which is cheap on an integrated GPU/CPU and easy to reason about.

const Person := preload("res://scripts/world/person.gd")

enum State { IDLE, CHASE, ATTACK, RECOVERY_STOP, FALLEN_INVULNERABLE, GETTING_UP, DEAD }

signal hp_changed(hp: int, max_hp: int)
signal state_changed(new_state: int)
signal hit_landed(amount: int, knocked_down: bool)
signal fell
signal died

const GRAVITY: float = 18.0

var display_name: String = "Fighter"
var person_spec: Dictionary = {}          # passed to Person.build (set before add_child)
var max_hp: int = 100
var hp: int = 100
var walk_speed: float = 3.2
var run_speed: float = 5.0
var max_poise: float = 40.0               # a fighter is floored when poise reaches zero (or by a knockdown hit)
var poise: float = 40.0
var fall_time: float = 1.7                # seconds lying on the floor
var getup_time: float = 1.0               # seconds standing back up
var grace_time: float = 0.6               # seconds of protection right after standing up
var arena: Rect2 = Rect2(2.0, -3.6, 13.0, 7.2)   # x, z, width, depth: fighters are kept inside
var target = null                         # the other fighter (untyped on purpose: it is a CombatCharacter)
var person                                # the rigged Person that is drawn (untyped: it has its own animation API)
var state: int = State.IDLE
var enabled: bool = false                 # false = frozen (cutscenes, before FIGHT!, after the end)
var cutscene: bool = false                # true = the level manager moves and animates this fighter; the state machine sleeps
var blocking: bool = false                # guard up: hits from the front are mostly absorbed (see take_damage)
var clamp_arena: bool = true              # false while the fighter walks in from outside the arena

var _state_t: float = 0.0                 # seconds spent in the current state
var _attack: Dictionary = {}
var _hit_done: bool = false
var _recovery: float = 0.5
var _grace: float = 0.0
var _flinch: float = 0.0
var _knock_v: Vector3 = Vector3.ZERO
var _loco_now: String = ""

func _ready() -> void:
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.75
	shape.shape = cap
	shape.position = Vector3(0, 0.88, 0)
	add_child(shape)
	floor_snap_length = 0.3
	hp = max_hp
	poise = max_poise
	var spec: Dictionary = person_spec.duplicate()
	spec["priority"] = true                # fighters always get a model, the extra-people budget does not apply
	person = Person.new()
	add_child(person)
	person.build(spec)
	person.action_lock = true              # this script drives the animation, not the idle/walk logic
	_play_loop("Idle_Neutral", 1.0)

# ---- the rule everything hangs on ---------------------------------------------------------------
func is_downed() -> bool:
	return state == State.FALLEN_INVULNERABLE or state == State.GETTING_UP or state == State.DEAD

func is_invulnerable() -> bool:
	return is_downed() or _grace > 0.0

func is_dead() -> bool:
	return state == State.DEAD

## Apply a hit. Returns false (and changes nothing) if this fighter cannot be hurt right now.
func take_damage(amount: int, poise_damage: float, knockdown: bool, from_pos: Vector3) -> bool:
	if is_invulnerable():
		return false
	if blocking and _guards_against(from_pos):
		# a guarded hit: a sliver of damage, half the poise damage, and it can never knock the fighter down
		# unless the guard breaks (poise runs out)
		amount = int(ceil(float(amount) * 0.15))
		poise_damage *= 0.5
		knockdown = false
		Sfx.play("click", -9.0, 0.7)
		hp = maxi(0, hp - amount)
		hp_changed.emit(hp, max_hp)
		if hp <= 0:
			_die()
			return true
		poise -= poise_damage
		if poise <= 0.0:
			blocking = false
			_fall(from_pos)
		return true
	hp = maxi(0, hp - amount)
	hp_changed.emit(hp, max_hp)
	if hp <= 0:
		_die()
		return true
	poise -= poise_damage
	if knockdown or poise <= 0.0:
		_fall(from_pos)
	else:
		_flinch = 0.22
		if state != State.ATTACK:
			_loco_now = ""
			person.play_action("HitRecieve", 1.4)
		Sfx.play("hit", -10.0, randf_range(0.9, 1.1))
	return true

## True if a hit coming from `from_pos` is in front of this fighter (within 100 degrees of where he faces).
func _guards_against(from_pos: Vector3) -> bool:
	var to: Vector3 = from_pos - global_position
	to.y = 0.0
	if to.length() < 0.05:
		return true
	var fwd: Vector3 = -global_transform.basis.z
	fwd.y = 0.0
	return fwd.normalized().dot(to.normalized()) > cos(deg_to_rad(100.0))

# ---- state machine ------------------------------------------------------------------------------
func _set_state(s: int) -> void:
	if state == s:
		return
	state = s
	_state_t = 0.0
	state_changed.emit(s)

func _physics_process(delta: float) -> void:
	if cutscene:
		return
	_state_t += delta
	_grace = maxf(0.0, _grace - delta)
	_flinch = maxf(0.0, _flinch - delta)
	match state:
		State.IDLE, State.CHASE:
			if _flinch > 0.0 or not enabled:
				_stand_still(delta)
			else:
				_think(delta)
		State.ATTACK:
			_tick_attack(delta)
		State.RECOVERY_STOP:
			_stand_still(delta)
			if _state_t >= _recovery:
				_set_state(State.IDLE)
		State.FALLEN_INVULNERABLE:
			velocity.x = _knock_v.x
			velocity.z = _knock_v.z
			_knock_v = _knock_v.move_toward(Vector3.ZERO, 9.0 * delta)
			_apply_gravity(delta)
			move_and_slide()
			if _state_t >= fall_time:
				_begin_getting_up()
		State.GETTING_UP:
			_stand_still(delta)
			if _state_t >= getup_time:
				_finish_getting_up()
		State.DEAD:
			_stand_still(delta)
	_clamp_to_arena()

## What a fighter does when it is free to act. The player and the boss override this.
func _think(delta: float) -> void:
	_stand_still(delta)

# ---- attacking ----------------------------------------------------------------------------------
func can_start_attack() -> bool:
	return (state == State.IDLE or state == State.CHASE) and enabled and _flinch <= 0.0

## `def` keys: anim, anim_speed, windup, total, recovery, damage, poise, range, knockdown, lunge
func start_attack(def: Dictionary) -> bool:
	if not can_start_attack():
		return false
	_attack = def
	_hit_done = false
	_recovery = float(def.get("recovery", 0.5))
	_set_state(State.ATTACK)
	_loco_now = ""
	person.play_action(str(def.get("anim", "Punch_Right")), float(def.get("anim_speed", 1.0)))
	Sfx.play("whoosh", -16.0, randf_range(0.9, 1.15))
	return true

func _tick_attack(delta: float) -> void:
	var windup: float = float(_attack.get("windup", 0.3))
	var lunge: float = float(_attack.get("lunge", 0.0))
	if target != null and _state_t < windup:
		face_point(target.global_position, delta, 9.0)
	if _state_t < windup and lunge > 0.0:
		var fwd: Vector3 = -global_transform.basis.z
		fwd.y = 0.0
		_move(fwd.normalized() * (lunge / windup), 1.0, delta)
	else:
		_stand_still(delta)
	if not _hit_done and _state_t >= windup:
		_hit_done = true
		_do_hit()
	if _state_t >= float(_attack.get("total", 0.5)):
		_set_state(State.RECOVERY_STOP)
		_loco_now = ""
		_play_loop("Idle_Neutral", 1.0)

func _do_hit() -> void:
	if target == null or target.is_invulnerable():
		return                                   # nobody swings at someone who is down: the hit is simply wasted
	var to: Vector3 = target.global_position - global_position
	to.y = 0.0
	var d: float = to.length()
	if d > float(_attack.get("range", 1.8)):
		return
	var fwd: Vector3 = -global_transform.basis.z
	fwd.y = 0.0
	if d > 0.05 and fwd.normalized().dot(to.normalized()) < cos(deg_to_rad(75.0)):
		return
	var kd: bool = bool(_attack.get("knockdown", false))
	var landed: bool = target.take_damage(int(_attack.get("damage", 5)), float(_attack.get("poise", 8.0)), kd, global_position)
	if landed:
		hit_landed.emit(int(_attack.get("damage", 5)), kd)
		if not kd:
			Sfx.play("hit", -7.0, randf_range(0.9, 1.1))

# ---- falling, getting up, dying -----------------------------------------------------------------
func _fall(from_pos: Vector3) -> void:
	blocking = false
	_attack = {}
	_set_state(State.FALLEN_INVULNERABLE)
	poise = max_poise
	var away: Vector3 = global_position - from_pos
	away.y = 0.0
	_knock_v = (away.normalized() if away.length() > 0.01 else Vector3.BACK) * 4.5
	_loco_now = ""
	person.play_action("Death", 1.6)
	Sfx.play("hit_heavy", -4.0, randf_range(0.92, 1.05))
	fell.emit()

func _begin_getting_up() -> void:
	_set_state(State.GETTING_UP)
	_knock_v = Vector3.ZERO
	person.play_action_backwards("Death", 1.3)

func _finish_getting_up() -> void:
	_grace = grace_time
	_loco_now = ""
	_play_loop("Idle_Neutral", 1.0)
	_set_state(State.IDLE)

func _die() -> void:
	blocking = false
	_attack = {}
	_set_state(State.DEAD)
	_loco_now = ""
	person.play_action("Death", 1.2)
	Sfx.play("hit_heavy", -2.0, 0.8)
	died.emit()

# ---- movement helpers ---------------------------------------------------------------------------
func _apply_gravity(delta: float) -> void:
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= GRAVITY * delta

func _move(dir: Vector3, speed: float, delta: float) -> void:
	velocity.x = move_toward(velocity.x, dir.x * speed, 40.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * speed, 40.0 * delta)
	_apply_gravity(delta)
	move_and_slide()

func _stand_still(delta: float) -> void:
	_move(Vector3.ZERO, 0.0, delta)
	if state == State.IDLE or state == State.CHASE or state == State.RECOVERY_STOP:
		_loco()

## Idle / walk / run animation from how fast the fighter is really moving.
func _loco() -> void:
	if _flinch > 0.0:
		return                                    # let the "hit" animation play out
	var planar: float = Vector2(velocity.x, velocity.z).length()
	var want: String = "Idle_Neutral"
	if planar > run_speed * 0.8:
		want = "Run"
	elif planar > 0.4:
		want = "Walk"
	_play_loop(want, 1.0 if want != "Walk" else clampf(planar / walk_speed, 0.7, 1.3))

func _play_loop(anim_name: String, speed: float) -> void:
	if _loco_now == anim_name:
		return
	_loco_now = anim_name
	person.play_action(anim_name, speed, true, 0.15)

func face_point(p: Vector3, delta: float, rate: float = 12.0) -> void:
	var dx: float = p.x - global_position.x
	var dz: float = p.z - global_position.z
	if absf(dx) + absf(dz) < 0.001:
		return
	rotation.y = lerp_angle(rotation.y, atan2(-dx, -dz), 1.0 - exp(-rate * delta))

func distance_to_target() -> float:
	if target == null:
		return 999.0
	var d: Vector3 = target.global_position - global_position
	d.y = 0.0
	return d.length()

func _clamp_to_arena() -> void:
	if not clamp_arena:
		return
	var p: Vector3 = global_position
	var cx: float = clampf(p.x, arena.position.x, arena.position.x + arena.size.x)
	var cz: float = clampf(p.z, arena.position.y, arena.position.y + arena.size.y)
	if cx != p.x or cz != p.z:
		global_position = Vector3(cx, p.y, cz)

# ---- cutscene helpers (used by the level manager) -------------------------------------------------
func cs_play(anim_name: String, speed: float = 1.0, loop: bool = true) -> float:
	_loco_now = ""
	return person.play_action(anim_name, speed, loop, 0.12)

func cs_face(p: Vector3) -> void:
	var dx: float = p.x - global_position.x
	var dz: float = p.z - global_position.z
	if absf(dx) + absf(dz) > 0.001:
		rotation.y = atan2(-dx, -dz)

## Back to a clean standing fighter (after a cutscene, or when restarting).
func reset_for_fight() -> void:
	cutscene = false
	hp = max_hp
	poise = max_poise
	_grace = 0.0
	_flinch = 0.0
	_attack = {}
	_knock_v = Vector3.ZERO
	velocity = Vector3.ZERO
	state = State.IDLE
	_state_t = 0.0
	_loco_now = ""
	hp_changed.emit(hp, max_hp)
	_play_loop("Idle_Neutral", 1.0)
