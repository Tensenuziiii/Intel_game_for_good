extends Camera3D
## The camera for the boss level. Two modes:
##   follow  = over the player's shoulder, always looking toward the boss, kept inside the street
##   shots   = cut_to() / move_to() for the cutscenes
## It only moves and looks; it never touches the fight.

var follow: bool = false
var player = null
var boss = null
var bounds: Rect2 = Rect2(-2.0, -4.8, 24.0, 9.6)    # x, z, width, depth the camera may be in

var _look: Vector3 = Vector3.ZERO
var _shake_t: float = 0.0
var _shake_amp: float = 0.0
var _motion: Tween

func _process(delta: float) -> void:
	if _shake_t > 0.0:
		_shake_t -= delta
		h_offset = randf_range(-1.0, 1.0) * _shake_amp * clampf(_shake_t * 4.0, 0.0, 1.0)
		v_offset = randf_range(-1.0, 1.0) * _shake_amp * clampf(_shake_t * 4.0, 0.0, 1.0)
	elif h_offset != 0.0 or v_offset != 0.0:
		h_offset = 0.0
		v_offset = 0.0
	if not follow or player == null or boss == null:
		return
	var pa: Vector3 = player.global_position
	var pb: Vector3 = boss.global_position
	var fwd: Vector3 = pb - pa
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.05 else Vector3(1, 0, 0)
	var right: Vector3 = fwd.cross(Vector3.UP)
	var want: Vector3 = pa - fwd * 4.3 + right * 0.9 + Vector3(0, 2.2, 0)
	want.x = clampf(want.x, bounds.position.x, bounds.position.x + bounds.size.x)
	want.z = clampf(want.z, bounds.position.y, bounds.position.y + bounds.size.y)
	var look_pt: Vector3 = (pa + pb) * 0.5 + Vector3(0, 1.2, 0)
	var k: float = 1.0 - exp(-6.0 * delta)
	global_position = global_position.lerp(want, k)
	_look = _look.lerp(look_pt, k)
	look_at(_look)

func shake(amount: float, secs: float) -> void:
	_shake_amp = amount
	_shake_t = secs

## Jump straight to a shot.
func cut_to(pos: Vector3, look_pt: Vector3, fov_deg: float = 60.0) -> void:
	_stop_motion()
	follow = false
	fov = fov_deg
	global_position = pos
	_look = look_pt
	look_at(look_pt)

## Glide to a shot over `secs`.
func move_to(pos: Vector3, look_pt: Vector3, secs: float) -> void:
	_stop_motion()
	follow = false
	var p0: Vector3 = global_position
	var l0: Vector3 = _look
	_motion = create_tween()
	_motion.tween_method(func(t: float) -> void:
		global_position = p0.lerp(pos, t)
		_look = l0.lerp(look_pt, t)
		look_at(_look), 0.0, 1.0, secs).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

## Start following the fight from wherever the camera is now.
func start_follow(p, b) -> void:
	_stop_motion()
	player = p
	boss = b
	follow = true
	fov = 62.0

func _stop_motion() -> void:
	if _motion != null:
		_motion.kill()
		_motion = null
