extends Node
## Player options, saved to user://settings.json (progress lives in save_game.gd).
## Also registers the keyboard actions at start-up so nothing depends on editor setup.

signal quality_changed(level: int)
signal ai_mode_changed(enabled: bool)

const PATH := "user://settings.json"
const QUALITY_NAMES: Array[String] = ["Low", "Medium", "High"]
## Share of rain drops / extras drawn per quality level.
const QUALITY_DENSITY: Array[float] = [0.35, 0.7, 1.0]

var quality: int = 1
var master_volume: float = 0.8
var ai_enabled: bool = true          # "Citizens: AI" (true) or "Citizens: Scripted" (false)
var tutorial_done: bool = false
var offline_note_seen: bool = false  # tutorial line T11 is shown once
var vary_rain: bool = false          # use /scenario/seed to vary the event timing
var fullscreen: bool = false
## Citizens always "think" for at least this long before answering, so even a scripted
## line doesn't pop up instantly. Tests set it to 0.
var min_reply_seconds: float = 3.0

func _ready() -> void:
	_register_inputs()
	load_settings()
	apply_audio()
	apply_window()
	get_window().title = "The City Doesn't Tell You What's Wrong"

# ---- keys ---------------------------------------------------------------------------
func _register_inputs() -> void:
	_key("move_forward", [KEY_W, KEY_UP])
	_key("move_back", [KEY_S, KEY_DOWN])
	_key("move_left", [KEY_A, KEY_LEFT])
	_key("move_right", [KEY_D, KEY_RIGHT])
	_key("run", [KEY_SHIFT])
	_key("interact", [KEY_E])
	_key("notebook", [KEY_N, KEY_TAB])
	_key("toggle_overlay", [KEY_F3])
	_key("debug_skip_event", [KEY_F9])
	_key("screenshot", [KEY_F12])
	_key("toggle_view", [KEY_V])
	_key("hint", [KEY_H])
	_key("lens", [KEY_Q])
	if not InputMap.has_action("block"):
		InputMap.add_action("block")
	if InputMap.has_action("lens"):
		var rc := InputEventMouseButton.new()
		rc.button_index = MOUSE_BUTTON_RIGHT
		var has_rc := false
		for e in InputMap.action_get_events("lens"):
			if e is InputEventMouseButton:
				has_rc = true
		if not has_rc:
			InputMap.action_add_event("lens", rc)
	_key("capture_shots", [KEY_F10])   # dev: save the three debug-camera shots (editor builds only)

func _key(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k as Key
		InputMap.action_add_event(action, ev)

# ---- save / load --------------------------------------------------------------------
func save_settings() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"quality": quality, "master_volume": master_volume, "ai_enabled": ai_enabled,
		"tutorial_done": tutorial_done, "offline_note_seen": offline_note_seen,
		"vary_rain": vary_rain, "fullscreen": fullscreen,
	}, "\t"))

func load_settings() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not (parsed is Dictionary):
		return
	var d: Dictionary = parsed
	quality = clampi(int(d.get("quality", quality)), 0, 2)
	master_volume = clampf(float(d.get("master_volume", master_volume)), 0.0, 1.0)
	ai_enabled = bool(d.get("ai_enabled", ai_enabled))
	tutorial_done = bool(d.get("tutorial_done", tutorial_done))
	offline_note_seen = bool(d.get("offline_note_seen", offline_note_seen))
	vary_rain = bool(d.get("vary_rain", vary_rain))
	fullscreen = bool(d.get("fullscreen", fullscreen))

# ---- setters used by the options UI -----------------------------------------------
func set_quality(level: int) -> void:
	quality = clampi(level, 0, 2)
	save_settings()
	quality_changed.emit(quality)

func set_volume(v: float) -> void:
	master_volume = clampf(v, 0.0, 1.0)
	apply_audio()
	save_settings()

func set_ai_enabled(on: bool) -> void:
	ai_enabled = on
	save_settings()
	ai_mode_changed.emit(on)

func set_fullscreen(on: bool) -> void:
	fullscreen = on
	apply_window()
	save_settings()

func density() -> float:
	return QUALITY_DENSITY[quality]

func apply_audio() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master_volume, 0.0001)))

func apply_window() -> void:
	var w := get_window()
	if w == null:
		return
	if fullscreen:
		w.mode = Window.MODE_FULLSCREEN
	elif w.mode == Window.MODE_FULLSCREEN:
		w.mode = Window.MODE_WINDOWED

## Called by the 3D level so quality changes take effect on the 3D viewport.
func apply_quality(vp: Viewport) -> void:
	match quality:
		0:   # Low: 0.70 scale with FSR, no extra anti-aliasing
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
			vp.scaling_3d_scale = 0.7
		1:   # Medium: 0.85 scale with FSR, FXAA for the thin wires and string lights
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
			vp.scaling_3d_scale = 0.85
		_:   # High: native resolution, MSAA 2x
			vp.msaa_3d = Viewport.MSAA_2X
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			vp.scaling_3d_scale = 1.0
