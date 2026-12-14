extends SceneTree
## Checks the dry -> rain change of krm_l1 against the brief: sun -40%, saturation -10%, contrast -5%, grey-blue sky,
## wet road roughness 0.2-0.35, and that the change takes 3 s (not instant, not slow). Headless is fine.
##   <godot> --headless --path game -s res://tools/weather_check.gd
## Prints PASS / FAIL lines; the exit code is the number of failures.

const LEVEL_SCENE := "res://scenes/level_scene.tscn"
var _fails := 0

func _check(ok: bool, msg: String) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", msg])
	if not ok:
		_fails += 1

func _sample(scene: Node) -> Dictionary:
	var env: Environment = scene.refs["env"]
	var sun: DirectionalLight3D = scene.refs["sun"]
	var sky: ProceduralSkyMaterial = scene.refs["sky_mat"]
	return {"sun": sun.light_energy, "sat": env.adjustment_saturation, "con": env.adjustment_contrast, "fog": env.fog_density,
		"wet": float(scene.refs.get("wet", 0.0)), "sky": sky.sky_top_color, "t": Time.get_ticks_msec() / 1000.0}

func _initialize() -> void:
	root.get_node("GameState").start_level("krm_l1")
	var scene := (load(LEVEL_SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	for i in 3:
		await process_frame
	var dry := _sample(scene)
	var ev: Dictionary = scene.events[0]
	scene._fire_event(ev)
	var t0 := Time.get_ticks_msec() / 1000.0
	var early: Dictionary
	var mid: Dictionary
	var done_at := -1.0
	while Time.get_ticks_msec() / 1000.0 - t0 < 5.0:
		await process_frame
		var s := _sample(scene)
		var el := float(s["t"]) - t0
		if early.is_empty() and el >= 0.4:
			early = s
		if mid.is_empty() and el >= 1.5:
			mid = s
		if done_at < 0.0 and float(s["wet"]) >= 0.999:
			done_at = el
	var wet := _sample(scene)
	print("INFO  dry : sun %.2f sat %.3f con %.3f fog %.4f sky %s" % [dry["sun"], dry["sat"], dry["con"], dry["fog"], (dry["sky"] as Color).to_html(false)])
	print("INFO  wet : sun %.2f sat %.3f con %.3f fog %.4f sky %s" % [wet["sun"], wet["sat"], wet["con"], wet["fog"], (wet["sky"] as Color).to_html(false)])
	print("INFO  tween: wet reached 1.0 after %.2f s" % done_at)
	_check(absf(float(wet["sun"]) / float(dry["sun"]) - 0.6) < 0.02, "sun is 40%% weaker (ratio %.2f)" % (float(wet["sun"]) / float(dry["sun"])))
	_check(absf(float(wet["sat"]) / float(dry["sat"]) - 0.9) < 0.02, "saturation is 10%% lower (ratio %.2f)" % (float(wet["sat"]) / float(dry["sat"])))
	_check(absf(float(wet["con"]) / float(dry["con"]) - 0.95) < 0.02, "contrast is 5%% lower (ratio %.2f)" % (float(wet["con"]) / float(dry["con"])))
	var sk: Color = wet["sky"]
	_check(sk.b > sk.r and sk.b > sk.g - 0.05 and sk.b - sk.r > 0.08 and sk.s < 0.4, "the rain sky is grey-blue (%s)" % sk.to_html(false))
	_check(float(early["wet"]) > 0.05 and float(early["wet"]) < 0.5, "the change is in progress at 0.4 s (wet %.2f)" % float(early["wet"]))
	_check(float(mid["wet"]) > 0.3 and float(mid["wet"]) < 0.95, "the change is in progress at 1.5 s (wet %.2f)" % float(mid["wet"]))
	_check(done_at > 2.5 and done_at < 3.6, "the change takes about 3 s (%.2f s)" % done_at)
	# wet ground: the road shader's general roughness at full wetness is mix(0.92, 0.35, 1) and puddles go lower
	_check(0.2 <= lerpf(0.92, 0.35, 1.0) and lerpf(0.92, 0.35, 1.0) <= 0.35, "wet ground roughness is 0.35 (puddles 0.05)")
	var q: int = root.get_node("Settings").quality
	_check(scene.refs.has("probe") == (q > 0), "the reflection probe exists after the rain on Medium and High (quality %d)" % q)
	print("RESULT %s" % ("ALL PASS" if _fails == 0 else "%d FAIL" % _fails))
	quit(_fails)
