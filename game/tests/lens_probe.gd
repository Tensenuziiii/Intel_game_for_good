extends RefCounted
## Screenshot-tool helper: draw calls with the Civic Lens off / on / after the world change, plus a
## picture of the lens. Budget for Intel UHD (16 EUs): about 250-310 draw calls in the worst case.
## Usage: SHOT_LEVEL=krm_l1 xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-method gl_compatibility \
##   --rendering-driver opengl3 -s res://tests/screenshot.gd -- res://scenes/level_scene.tscn out.png 5 res://tests/lens_probe.gd

static func _draws(tree: SceneTree) -> int:
	await tree.create_timer(0.6).timeout
	await tree.process_frame
	await RenderingServer.frame_post_draw
	return int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))

static func setup(scene: Node, tree: SceneTree) -> void:
	var WorldFx: GDScript = load("res://scripts/world/world_fx.gd")
	scene._intro.queue_free()
	for ev in scene.events:
		scene._fire_event(ev)
	var lvl: Dictionary = scene.level
	# stand where the first vector starts, looking along the street
	var p0: Array = lvl["lens"][0]["path"][0]
	scene.player.global_position = Vector3(float(p0[0]), 0.1, float(p0[1]) + 3.0)
	scene.lens.set_on(false)
	var off := await _draws(tree)
	scene.lens.set_on(true)
	var on := await _draws(tree)
	scene.lens.set_on(false)
	var met: Array = []
	for r in lvl["solution"]["requirements"]:
		met.append(r["id"])
	WorldFx.apply_instant(lvl["id"], scene.refs, met)
	var after := await _draws(tree)
	scene.lens.set_on(true)
	var after_on := await _draws(tree)
	print("DRAWS level=", lvl["id"], " lens_off=", off, " lens_on=", on, " after_plan=", after, " after_plan+lens=", after_on)
	WorldFx.apply_instant(lvl["id"], scene.refs, [])
	scene.lens.set_on(true)
	await tree.create_timer(0.8).timeout
