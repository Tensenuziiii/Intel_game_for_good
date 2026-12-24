extends CharacterBody3D
## The player: WASD to walk (Shift to run), mouse to look, V to switch first / third person.
## The 3D camera is part of this node.

const Person := preload("res://scripts/world/person.gd")
const Layouts := preload("res://scripts/world/layouts.gd")

const WALK_SPEED := 3.6
const RUN_SPEED := 6.0
const GRAVITY := 18.0

var enabled := true : set = _set_enabled
var first_person := false
var cam: Camera3D
var person: Node3D

var _yaw := 0.0
var _pitch := -0.18
var _spring: SpringArm3D
var _pivot: Node3D
var _face_yaw := 0.0
var _mouse_sens := 0.0028
var _arm_len := 4.4   # third-person camera distance: shorter indoors, where the walls are close

func _ready() -> void:
	# collision shape
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.7
	shape.shape = cap
	shape.position = Vector3(0, 0.85, 0)
	add_child(shape)
	floor_snap_length = 0.3
	floor_max_angle = deg_to_rad(50.0)
	# visible body
	person = Person.new()
	add_child(person)
	person.build(Layouts.PLAYER_LOOK)
	# camera rig
	_pivot = Node3D.new()
	_pivot.position = Vector3(0, 1.6, 0)
	add_child(_pivot)
	_spring = SpringArm3D.new()
	_spring.spring_length = 4.4
	_spring.margin = 0.25
	var sphere := SphereShape3D.new()
	sphere.radius = 0.2
	_spring.shape = sphere
	_pivot.add_child(_spring)
	cam = Camera3D.new()
	cam.fov = 68.0
	cam.near = 0.06
	cam.far = 140.0
	_spring.add_child(cam)
	cam.current = true
	_apply_view()

var _ease_tw: Tween
var _step_t := 0.0

## Eases the third-person camera in while talking and back out afterwards (first person is left alone).
func ease_dialogue(on: bool) -> void:
	if first_person or _spring == null:
		return
	if _ease_tw != null:
		_ease_tw.kill()
	var t := 0.2 if Settings.quality == 0 else 0.35
	_ease_tw = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_ease_tw.tween_property(_spring, "spring_length", minf(2.6, _arm_len) if on else _arm_len, t)
	_ease_tw.tween_property(cam, "fov", 60.0 if on else 68.0, t)

## In a room the camera arm is shorter, so it is never squeezed against a wall or the exit door.
func set_indoor(on: bool) -> void:
	_arm_len = 2.5 if on else 4.4
	_apply_view()

func look_by(relative: Vector2) -> void:
	_yaw -= relative.x * _mouse_sens * 3.2
	_pitch = clampf(_pitch - relative.y * _mouse_sens * 3.2, -1.25, 0.6)

func toggle_view() -> void:
	first_person = not first_person
	_apply_view()

func place(pos: Vector3, face: Vector3) -> void:
	global_position = pos
	_yaw = atan2(-face.x, -face.z)
	_face_yaw = _yaw
	person.rotation.y = _yaw
	_apply_view()

func _set_enabled(v: bool) -> void:
	enabled = v
	if v:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m := event as InputEventMouseMotion
		_yaw -= m.relative.x * _mouse_sens
		_pitch = clampf(_pitch - m.relative.y * _mouse_sens, -1.25, 0.6)
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("toggle_view"):
		toggle_view()

func _apply_view() -> void:
	if _spring == null:
		return
	_spring.spring_length = 0.02 if first_person else _arm_len
	person.visible = not first_person
	_pivot.position = Vector3(0, 1.62 if first_person else 1.55, 0)

func _physics_process(delta: float) -> void:
	_pivot.rotation = Vector3(_pitch, _yaw, 0)
	if not first_person and _arm_len < 3.0:
		# indoors, against a wall the arm gets very short: hide the body rather than film its back from 20 cm away
		person.visible = _spring.get_hit_length() > 0.8
	if not enabled:
		velocity.x = move_toward(velocity.x, 0, 20 * delta)
		velocity.z = move_toward(velocity.z, 0, 20 * delta)
		person.walk_amount = 0.0
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		move_and_slide()
		return
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var basis := Basis(Vector3.UP, _yaw)
	var dir := (basis * Vector3(input.x, 0, input.y))
	var speed := RUN_SPEED if Input.is_action_pressed("run") else WALK_SPEED
	if dir.length() > 0.01:
		dir = dir.normalized()
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
		_face_yaw = atan2(-dir.x, -dir.z)
	else:
		velocity.x = move_toward(velocity.x, 0, 25 * delta)
		velocity.z = move_toward(velocity.z, 0, 25 * delta)
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()
	person.rotation.y = lerp_angle(person.rotation.y, _face_yaw, 0.18)
	var planar := Vector2(velocity.x, velocity.z).length()
	person.walk_amount = clampf(planar / WALK_SPEED, 0.0, 1.4)
	# footsteps: a tap every stride while walking on the floor; the surface decides the sound
	if planar > 0.5 and is_on_floor():
		_step_t -= delta
		if _step_t <= 0.0:
			_step_t = 0.33 if speed > WALK_SPEED + 0.1 else 0.5
			Sfx.step(absf(global_position.z) > 4.5)
	else:
		_step_t = 0.15
