extends SceneTree
## Campus check for cmr_l1 / cmr_l2: doors both ways, the walk onto the sports field, people standing inside furniture,
## and the third-person camera arm in tight spots.
## Run: xvfb-run -a godot --path game --rendering-method gl_compatibility -s res://tests/campus_check.gd -- cmr_l1
## Prints one line per problem and "campus_check: N problems"; exits with N.

var _problems := 0

func _fail(msg: String) -> void:
	_problems += 1
	print("PROBLEM ", msg)

func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var level_id: String = args[0] if args.size() > 0 else "cmr_l1"
	root.get_node("Settings").tutorial_done = true
	root.get_node("GameState").start_level(level_id)
	var scene: Node = load("res://scenes/level_scene.tscn").instantiate()
	root.add_child(scene)
	for i in 30:
		await process_frame
	if is_instance_valid(scene._intro):
		scene._intro.queue_free()
	for i in 4:
		await physics_frame
	var player = scene.player
	player.enabled = false

	# 1. every door, in and out
	var Interiors := load("res://scripts/world/cmr_interiors.gd")
	for did in scene.doors.keys():
		var d: Dictionary = scene.doors[did]["data"]
		scene.use_door(did)
		for i in 6:
			await process_frame
		var dist: float = player.global_position.distance_to(d["dest"])
		if dist > 0.5:
			_fail("door %s: player is %.2f m from its destination" % [did, dist])
		var want_indoor: bool = str(d.get("room", "")) != ""
		if (player._arm_len < 3.0) != want_indoor:
			_fail("door %s: camera arm %.1f does not match indoor=%s" % [did, player._arm_len, want_indoor])
		for i in 4:
			await physics_frame
		if player.global_position.y < -0.5:
			_fail("door %s: player fell through the floor" % did)
		scene._door_busy = false
	print("doors checked: ", scene.doors.size())

	# 2. the sports field: walk west from the walkway
	player.set_indoor(false)
	player.global_position = Vector3(-24.0, 0.2, 0.0)
	player.velocity = Vector3.ZERO
	for i in 6:
		await physics_frame
	for i in 900:
		player.velocity.x = -3.6
		await physics_frame
	if player.global_position.x > -45.0:
		_fail("walk onto the field stopped at x = %.1f" % player.global_position.x)
	else:
		print("field walk ok, reached x = %.1f" % player.global_position.x)

	# 3. standing people must not be inside furniture
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.25
	cap.height = 1.6
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.exclude = [player.get_rid()]
	var Person := load("res://scripts/world/person.gd")
	var n := 0
	for c in scene.get_node("World").get_children():
		if c is Node3D and c.get_script() == Person and c.global_position.x > 250.0 and str(c.get("pose")) != "chair":   # a seated student is inside the chair's collider by design
			n += 1
			q.transform = Transform3D(Basis(), c.global_position + Vector3(0, 0.85, 0))
			# a person's own collider (the blocker that stops the player walking through citizens) is not furniture
			var own: Array[RID] = [player.get_rid()]
			var stack: Array[Node] = [c]
			while not stack.is_empty():
				var nd: Node = stack.pop_back()
				if nd is CollisionObject3D:
					own.append((nd as CollisionObject3D).get_rid())
				stack.append_array(nd.get_children())
			q.exclude = own
			var hits := space.intersect_shape(q, 4)
			if not hits.is_empty():
				_fail("person at %s stands inside a collider" % str(c.global_position))
	print("people checked: ", n)

	# 4. camera arm: the shortest arm over a grid of spots and view directions in every room
	var worst := 99.0
	var worst_at := ""
	for id in Interiors.ROOMS.keys():
		var o: Vector3 = Interiors.origin(id)
		var sz: Vector2 = Interiors.ROOMS[id]["size"]
		player.set_indoor(true)
		for gx in range(-int(sz.x * 0.5) + 2, int(sz.x * 0.5) - 1, 3):
			for gz in range(-int(sz.y * 0.5) + 2, int(sz.y * 0.5) - 1, 3):
				var p := o + Vector3(float(gx), 0.0, float(gz))
				q.transform = Transform3D(Basis(), p + Vector3(0, 0.85, 0))
				if not space.intersect_shape(q, 1).is_empty():
					continue
				for yaw in [0.0, PI * 0.5, PI, PI * 1.5]:
					player.global_position = p
					player._yaw = yaw
					player._pitch = -0.18
					player._pivot.rotation = Vector3(player._pitch, player._yaw, 0)
					await physics_frame
					await physics_frame
					var hl: float = player._spring.get_hit_length()
					if hl < worst:
						worst = hl
						worst_at = "%s (%d,%d) yaw %.0f" % [id, gx, gz, rad_to_deg(yaw)]
	print("shortest camera arm indoors: %.2f m at %s" % [worst, worst_at])
	print("campus_check: ", _problems, " problems")
	quit(_problems)
