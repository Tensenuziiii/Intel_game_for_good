extends "res://scripts/boss/combat_character.gd"
## The player in the boss fight. The fighter always faces the boss; W moves toward him, S away,
## A / D circle around. Shift runs. J or left click: punch. K or right click: kick (slower, harder).
## Hold L, Space or middle mouse to block: hits from the front barely hurt and cannot knock you down, but each one
## wears down your guard, and if it breaks you fall. An attack pressed a moment early is remembered, so mashing works.

const LIGHT_L: Dictionary = {"anim": "Punch_Left", "anim_speed": 1.7, "windup": 0.13, "total": 0.30, "recovery": 0.16,
	"damage": 6, "poise": 9.0, "range": 2.0, "knockdown": false, "lunge": 0.5}
const LIGHT_R: Dictionary = {"anim": "Punch_Right", "anim_speed": 1.7, "windup": 0.13, "total": 0.30, "recovery": 0.16,
	"damage": 6, "poise": 9.0, "range": 2.0, "knockdown": false, "lunge": 0.5}
const HEAVY: Dictionary = {"anim": "Kick_Right", "anim_speed": 1.3, "windup": 0.30, "total": 0.58, "recovery": 0.36,
	"damage": 12, "poise": 24.0, "range": 2.2, "knockdown": false, "lunge": 0.7}

var _left_next: bool = false
var _queued: String = ""
var _queued_t: float = 0.0

func _init() -> void:
	display_name = "You"
	max_hp = 100
	walk_speed = 3.4
	run_speed = 5.2
	max_poise = 45.0
	fall_time = 1.6
	getup_time = 0.9
	grace_time = 0.7
	person_spec = {"model": "male_adventurer"}

func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_queue("light")
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_queue("heavy")
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_J:
			_queue("light")
		elif event.physical_keycode == KEY_K:
			_queue("heavy")

func _queue(kind: String) -> void:
	_queued = kind
	_queued_t = 0.3

func _think(delta: float) -> void:
	_queued_t = maxf(0.0, _queued_t - delta)
	if target != null:
		face_point(target.global_position, delta, 14.0)
	var dir: Vector3 = _input_dir()
	var guard: bool = Input.is_key_pressed(KEY_L) or Input.is_key_pressed(KEY_SPACE) \
		or Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE)
	if guard != blocking:
		blocking = guard
		_loco_now = ""
	if blocking:
		_queued = ""
		_move(dir, walk_speed * 0.45, delta)             # slow while guarding
		_set_state(State.IDLE)
		_play_loop("Idle_Sword", 1.0)                    # arms up
		return
	var running: bool = Input.is_key_pressed(KEY_SHIFT)
	_move(dir, run_speed if running else walk_speed, delta)
	_set_state(State.CHASE if dir.length() > 0.1 else State.IDLE)
	_loco()
	if _queued != "" and _queued_t > 0.0:
		var kind: String = _queued
		_queued = ""
		if kind == "heavy":
			start_attack(HEAVY)
		else:
			_left_next = not _left_next
			start_attack(LIGHT_L if _left_next else LIGHT_R)

## Movement relative to the boss, so "forward" always means toward him (the camera sits behind the player).
func _input_dir() -> Vector3:
	var fwd_in: float = 0.0
	var side_in: float = 0.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		fwd_in += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		fwd_in -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		side_in += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		side_in -= 1.0
	if fwd_in == 0.0 and side_in == 0.0:
		return Vector3.ZERO
	var fwd: Vector3 = Vector3(0, 0, -1)
	if target != null:
		fwd = target.global_position - global_position
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3(0, 0, -1)
	var right: Vector3 = fwd.cross(Vector3.UP)
	return (fwd * fwd_in + right * side_in).normalized()
