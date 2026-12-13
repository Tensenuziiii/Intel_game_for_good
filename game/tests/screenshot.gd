extends SceneTree
## Dev tool: open a scene, let it run a few frames, save a PNG, quit.
## Usage (after `godot --headless --import`):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path game \
##     --rendering-method gl_compatibility --rendering-driver opengl3 \
##     -s res://tests/screenshot.gd -- res://scenes/map_screen.tscn out.png 20
## Set SHOT_LEVEL=krm_l1 to start a level before the scene loads.
## Optional 4th argument: a script path with `static func setup(scene: Node, tree: SceneTree)`
## that is called after the scene loads (used to pose the camera, open panels, etc.).

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var scene_path: String = args[0] if args.size() > 0 else "res://scenes/map_screen.tscn"
	var out: String = args[1] if args.size() > 1 else "user://shot.png"
	var frames: int = int(args[2]) if args.size() > 2 else 20
	var setup_path: String = args[3] if args.size() > 3 else ""
	var lvl := OS.get_environment("SHOT_LEVEL")
	if lvl != "":
		root.get_node("GameState").start_level(lvl)
	var packed: PackedScene = load(scene_path)
	if packed == null:
		push_error("Could not load " + scene_path)
		quit(1)
		return
	var scene := packed.instantiate()
	root.add_child(scene)
	current_scene = scene
	if setup_path != "":
		var s: Script = load(setup_path)
		await process_frame
		if s != null:
			await s.setup(scene, self)
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	var err := img.save_png(out)
	print("saved ", out, " ", img.get_size(), " err=", err)
	quit(0)
