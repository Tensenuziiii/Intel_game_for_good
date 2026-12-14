extends RefCounted
## Debug cameras plus the "take three shots and measure" routine.
## Used by tools/capture.tscn (headless-friendly) and by the F10 key while playing (editor builds only).
## Every claim about speed from this routine is only as good as the machine it ran on: software Vulkan
## (lavapipe) gives valid draw calls / primitives / memory but NOT a usable frame rate.

## Camera presets per layout. "baseline" = the original wide street. New layouts add an entry and set `layout`.
const CAMS := {
	"baseline": {
		"CAM_GATE": {"pos": Vector3(9.0, 2.3, -1.8), "look": Vector3(25.0, 3.5, 0.0), "fov": 62.0},
		"CAM_FLOWERS": {"pos": Vector3(-8.0, 1.7, 2.6), "look": Vector3(-8.0, 1.0, 7.0), "fov": 62.0},
		"CAM_STREET": {"pos": Vector3(-21.0, 2.0, 0.5), "look": Vector3(0.0, 2.5, 0.0), "fov": 62.0},
	},
	"krm1_greybox": {
		"CAM_STREET": {"pos": Vector3(24.0, 2.0, 0.5), "look": Vector3(-2.0, 2.5, 0.0), "fov": 62.0},
		"CAM_GATE": {"pos": Vector3(-0.5, 1.9, 1.5), "look": Vector3(-14.0, 6.3, 0.0), "fov": 68.0},
		"CAM_FLOWERS": {"pos": Vector3(-4.0, 1.7, 9.8), "look": Vector3(-4.0, 1.0, 14.6), "fov": 62.0},
		"CAM_MARKET": {"pos": Vector3(-14.0, 1.7, 17.6), "look": Vector3(-30.0, 1.5, 15.5), "fov": 66.0},
		"CAM_TOP": {"pos": Vector3(-10.0, 80.0, 4.0), "look": Vector3(-10.0, 0.0, 4.0), "up": Vector3(0.0, 0.0, -1.0), "ortho": true, "size": 84.0, "fov": 62.0},
	},
	# level 2 starts at the west end and looks east toward the standing queue and the service lane
	"krm2": {
		"CAM_STREET": {"pos": Vector3(3.0, 2.0, 0.6), "look": Vector3(24.0, 2.4, -0.5), "fov": 62.0},
		"CAM_GATE": {"pos": Vector3(-0.5, 1.9, 1.5), "look": Vector3(-14.0, 6.3, 0.0), "fov": 68.0},
		"CAM_FLOWERS": {"pos": Vector3(-4.0, 1.7, 9.8), "look": Vector3(-4.0, 1.0, 14.6), "fov": 62.0},
		"CAM_LANE": {"pos": Vector3(12.0, 1.8, 2.4), "look": Vector3(17.0, 1.2, -2.4), "fov": 64.0},
	},
	# level 3: the heap, the bins and the truck
	"krm3": {
		"CAM_STREET": {"pos": Vector3(24.0, 2.0, 1.0), "look": Vector3(2.0, 2.4, -1.0), "fov": 62.0},
		"CAM_HEAP": {"pos": Vector3(13.0, 1.8, 0.6), "look": Vector3(9.0, 1.0, -4.0), "fov": 66.0},
		"CAM_FLOWERS": {"pos": Vector3(-4.0, 1.7, 9.8), "look": Vector3(-4.0, 1.0, 14.6), "fov": 62.0},
		"CAM_TOP": {"pos": Vector3(-10.0, 80.0, 4.0), "look": Vector3(-10.0, 0.0, 4.0), "up": Vector3(0.0, 0.0, -1.0), "ortho": true, "size": 84.0, "fov": 62.0},
	},
}
static var layout := "baseline"

static func out_dir(label: String) -> String:
	return ProjectSettings.globalize_path("res://").path_join("../docs/shots/" + label).simplify_path()

static func make_cameras(scene: Node3D) -> Dictionary:
	var out := {}
	var set: Dictionary = CAMS.get(layout, CAMS["baseline"])
	for cam_name in set:
		var c: Dictionary = set[cam_name]
		var cam := Camera3D.new()
		cam.name = cam_name
		cam.fov = float(c["fov"])
		cam.near = 0.06
		cam.far = 140.0
		if bool(c.get("ortho", false)):
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = float(c["size"])
		scene.add_child(cam)
		cam.global_position = c["pos"]
		cam.look_at(c["look"], c.get("up", Vector3.UP))
		out[cam_name] = cam
	return out

## Hide everything that is not the 3D world (intro card, HUD, tutorial) and freeze the player.
static func prepare_scene(scene: Node) -> void:
	if is_instance_valid(scene._intro):
		scene._intro.queue_free()
	scene.player.enabled = false
	scene.player.person.visible = false   # the camera is not the player: keep the player body out of shot
	scene._hud_root.visible = false
	scene.tutorial.visible = false

## Saves one PNG per debug camera to docs/shots/<label>/<CAM>_<suffix>.png and returns the metric rows.
static func shoot_all(scene: Node3D, label: String, suffix: String, frames: int = 60) -> Array:
	var tree := scene.get_tree()
	var dir := out_dir(label)
	DirAccess.make_dir_recursive_absolute(dir)
	var prev: Camera3D = scene.get_viewport().get_camera_3d()
	var cams := make_cameras(scene)
	var rows: Array = []
	for cam_name in cams:
		(cams[cam_name] as Camera3D).make_current()
		# a top-down map shot looks through 80 m of fog: switch fog off for it only
		var env: Environment = scene.refs.get("env")
		var fog_was := env != null and env.fog_enabled
		if env != null and (cams[cam_name] as Camera3D).projection == Camera3D.PROJECTION_ORTHOGONAL:
			env.fog_enabled = false
		# the crowd steps aside / fades around the player, so stand the (hidden) player at the camera
		var cp: Vector3 = (cams[cam_name] as Camera3D).global_position
		scene.player.global_position = Vector3(cp.x, 0.0, cp.z)
		for i in 5:
			await tree.process_frame
		var t0 := Time.get_ticks_usec()
		for i in frames:
			await tree.process_frame
		var dt := maxf(float(Time.get_ticks_usec() - t0) / 1e6, 0.0001)
		await RenderingServer.frame_post_draw
		var img := scene.get_viewport().get_texture().get_image()
		var file := "%s_%s.png" % [cam_name, suffix]
		var err := img.save_png(dir.path_join(file))
		if env != null:
			env.fog_enabled = fog_was
		rows.append({
			"camera": cam_name, "file": file, "save_err": err,
			"fps": snappedf(float(frames) / dt, 0.1),
			"draw_calls": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			"primitives": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			"objects": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
			"video_mem_mb": snappedf(float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / 1048576.0, 0.1),
			"renderer": RenderingServer.get_current_rendering_method(),
			"adapter": RenderingServer.get_video_adapter_name(),
		})
	for c in cams.values():
		(c as Node).queue_free()
	if prev != null:
		prev.make_current()
	return rows

## Appends rows to docs/shots/<label>/metrics.json (a JSON array), so several runs share one file.
static func append_metrics(label: String, rows: Array) -> void:
	var path := out_dir(label).path_join("metrics.json")
	var all: Array = []
	if FileAccess.file_exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Array:
			all = parsed
	all.append_array(rows)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(all, "\t"))
