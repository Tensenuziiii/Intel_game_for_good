extends RefCounted
## Screenshot helper: stand the player at a spot and look somewhere.
## Env: POSE="x,z,yaw_deg,pitch_deg,dist"  (dist < 0.5 = first person)
## Optional: HIDE_UI=1 removes the HUD, FIRE=1 fires every timer event first.

static func setup(scene: Node, tree: SceneTree) -> void:
	var pose := OS.get_environment("POSE").split(",")
	var p = scene.player
	if pose.size() >= 5:
		p.global_position = Vector3(float(pose[0]), 0.2, float(pose[1]))
		p._yaw = deg_to_rad(float(pose[2]))
		p._pitch = deg_to_rad(float(pose[3]))
		var d := float(pose[4])
		p.first_person = d < 0.5
		p._apply_view()
		if d >= 0.5:
			p._spring.spring_length = d
	p.enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if is_instance_valid(scene._intro):
		scene._intro.queue_free()
	if OS.get_environment("FIRE") == "1":
		for ev in scene.events:
			scene._fire_event(ev)
		await tree.create_timer(float(OS.get_environment("FIRE_WAIT") if OS.get_environment("FIRE_WAIT") != "" else "8")).timeout
	if OS.get_environment("HIDE_UI") == "1":
		scene._hud_root.visible = false
		scene.tutorial.visible = false
