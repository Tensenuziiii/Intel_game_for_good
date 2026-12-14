extends Node
## Loads a KR Market level, poses the three debug cameras, waits ~60 frames each, saves PNGs and prints
## average FPS, draw calls, primitives (triangles) and video memory, then quits.
##
##   <godot> --path game res://tools/capture.tscn -- --label baseline [--tier medium] [--weather dry|rain]
##                                                   [--level krm_l1] [--layout baseline] [--wait 12]
## Output: docs/shots/<label>/<CAM>_<weather>_<tier>.png and docs/shots/<label>/metrics.json
## Renderer comes from Godot's own flags, e.g.  --rendering-method forward_plus|mobile  --rendering-driver vulkan

const Rig := preload("res://tools/capture_rig.gd")
const LEVEL_SCENE := "res://scenes/level_scene.tscn"
const TIERS := {"low": 0, "medium": 1, "high": 2}

func _ready() -> void:
	var opt := {"label": "baseline", "tier": "medium", "weather": "dry", "level": "krm_l1", "layout": "baseline", "wait": "12"}
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		var a: String = args[i]
		if a.begins_with("--") and i + 1 < args.size():
			opt[a.substr(2)] = args[i + 1]
			i += 1
		i += 1
	Rig.layout = str(opt["layout"])
	Settings.quality = int(TIERS.get(str(opt["tier"]), 1))   # set directly: do not save to user settings
	GameState.start_level(str(opt["level"]))
	var scene := (load(LEVEL_SCENE) as PackedScene).instantiate()
	add_child(scene)
	await get_tree().process_frame
	await get_tree().process_frame
	Rig.prepare_scene(scene)
	if str(opt["weather"]) == "rain":
		for ev in scene.events:
			scene._fire_event(ev)
		await get_tree().create_timer(float(opt["wait"])).timeout
	var suffix := "%s_%s" % [opt["weather"], opt["tier"]]
	var rm := RenderingServer.get_current_rendering_method()
	if rm != "forward_plus":
		suffix += "_" + rm   # forward_plus keeps the plain name; other renderers get a suffix so files never collide
	var rows: Array = await Rig.shoot_all(scene, str(opt["label"]), suffix)
	for r in rows:
		r["level"] = str(opt["level"])
		r["layout"] = str(opt["layout"])
		r["tier"] = str(opt["tier"])
		r["weather"] = str(opt["weather"])
		print("CAPTURE ", JSON.stringify(r))
	Rig.append_metrics(str(opt["label"]), rows)
	get_tree().quit(0)
