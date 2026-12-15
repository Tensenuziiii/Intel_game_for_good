extends "res://scripts/boss/combat_character.gd"
## The goonda. A readable, fair melee AI:
##   approach (CHASE) -> swing (ATTACK) -> stand still for a moment (RECOVERY_STOP) -> think again (IDLE) ...
## After every attack he STOPS, so the player always gets a window to hit back.
## He never swings at someone who is down or just standing up: he backs off and waits instead
## (and if the player goes down mid-swing, the hit is wasted, see CombatCharacter._do_hit).

const JAB: Dictionary = {"anim": "Punch_Right", "anim_speed": 1.2, "windup": 0.42, "total": 0.70, "recovery": 1.05,
	"damage": 8, "poise": 10.0, "range": 1.9, "knockdown": false, "lunge": 0.7}
const SWING: Dictionary = {"anim": "Kick_Left", "anim_speed": 0.95, "windup": 0.62, "total": 0.95, "recovery": 1.45,
	"damage": 14, "poise": 30.0, "range": 2.2, "knockdown": true, "lunge": 1.1}

var _think_wait: float = 0.6        # a short hesitation before each decision
var _last_was_swing: bool = false

func _init() -> void:
	display_name = "The Goonda"
	max_hp = 120
	walk_speed = 2.7
	run_speed = 4.4
	max_poise = 42.0
	fall_time = 1.9
	getup_time = 1.1
	grace_time = 0.5
	person_spec = {"model": "male_punk"}

func _think(delta: float) -> void:
	if target == null or target.is_dead():
		_stand_still(delta)
		return
	var d: float = distance_to_target()
	face_point(target.global_position, delta, 9.0)
	# THE RULE: no attacking a player who is down, getting up or still protected. Back off and wait.
	if target.is_invulnerable():
		_set_state(State.IDLE)
		if d < 3.4:
			var away: Vector3 = global_position - target.global_position
			away.y = 0.0
			_move(away.normalized(), walk_speed * 0.55, delta)
			_loco()
		else:
			_stand_still(delta)
		_think_wait = maxf(_think_wait, 0.45)
		return
	var reach: float = 1.55
	if d > reach:
		_set_state(State.CHASE)
		var toward: Vector3 = target.global_position - global_position
		toward.y = 0.0
		var spd: float = run_speed if d > 5.0 else walk_speed
		_move(toward.normalized(), spd, delta)
		_loco()
		return
	# close enough: hesitate a moment, then attack
	_set_state(State.IDLE)
	_stand_still(delta)
	_think_wait -= delta
	if _think_wait > 0.0:
		return
	_think_wait = randf_range(0.25, 0.6)
	var use_swing: bool = randf() < (0.2 if _last_was_swing else 0.4)
	_last_was_swing = use_swing
	start_attack(SWING if use_swing else JAB)
