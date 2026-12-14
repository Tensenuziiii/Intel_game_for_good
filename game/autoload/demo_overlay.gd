extends CanvasLayer
## F3 demo overlay for judges. Shows only values that were really measured:
## fps from the engine, device / latency / tokens per second from the AI service.
## A missing value is shown as "–", never a placeholder number.

const HEALTH_EVERY := 4.0
const TELEMETRY_EVERY := 2.5

var _panel: PanelContainer
var _ai_line: Label
var _sys_line: Label
var _fps_line: Label
var _gfx_line: Label
var _frame_ms := 0.0
var _mode_line: Label
var _telemetry: Dictionary = {}
var _health_timer := 0.0
var _telemetry_timer := 0.0
var _busy_health := false
var _busy_telemetry := false
var _fps_samples: Array[float] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	_build()
	_panel.visible = false
	Settings.ai_mode_changed.connect(func(_on: bool) -> void: _refresh())
	_poll_health()

func _build() -> void:
	_panel = UI.panel(Color(0.04, 0.07, 0.13, 0.88), UI.SAFFRON, 10, 1, 12)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# fixed width, pinned to the top-right corner, so long lines wrap instead of running off screen
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 0.0
	_panel.offset_left = -486.0
	_panel.offset_right = -16.0
	_panel.offset_top = 12.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.custom_minimum_size = Vector2(470, 0)
	add_child(_panel)
	var v := UI.vbox(3)
	_panel.add_child(v)
	v.add_child(UI.label("DEMO OVERLAY  (F3 to hide)", 12, UI.SAFFRON, true))
	_ai_line = UI.label("", 16, UI.JASMINE, true)
	_mode_line = UI.label("", 14, UI.MIST)
	_fps_line = UI.label("", 14, UI.MIST)
	_gfx_line = UI.label("", 14, UI.MIST)
	_sys_line = UI.label("", 13, UI.MIST)
	for l in [_ai_line, _mode_line, _fps_line, _gfx_line, _sys_line]:
		(l as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		(l as Label).custom_minimum_size = Vector2(440, 0)
		v.add_child(l)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("screenshot"):
		_save_screenshot()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("toggle_overlay"):
		_panel.visible = not _panel.visible
		_refresh()
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	_frame_ms = lerpf(_frame_ms, delta * 1000.0, 0.1)   # smoothed, so the number is readable
	_health_timer += delta
	if _health_timer >= HEALTH_EVERY:
		_health_timer = 0.0
		_poll_health()
	if not _panel.visible:
		return
	_telemetry_timer += delta
	if _telemetry_timer >= TELEMETRY_EVERY:
		_telemetry_timer = 0.0
		_poll_telemetry()
	_fps_samples.append(float(Engine.get_frames_per_second()))
	if _fps_samples.size() > 60:
		_fps_samples.pop_front()
	_refresh()

func _poll_health() -> void:
	if _busy_health:
		return
	_busy_health = true
	await AiClient.check_health()
	_busy_health = false

func _poll_telemetry() -> void:
	if _busy_telemetry or not AiClient.service_up:
		if not AiClient.service_up:
			_telemetry = {}
		return
	_busy_telemetry = true
	var res: Dictionary = await AiClient.get_json("/telemetry", AiClient.OTHER_TIMEOUT)
	_busy_telemetry = false
	_telemetry = res if res.get("ok", false) else {}

## "–" for anything missing or not measured (the service sends 0 for "nothing measured yet").
func _num(value: Variant, decimals: int = 0) -> String:
	if value == null:
		return "–"
	var f: float = float(value)
	if f <= 0.0:
		return "–"
	return ("%." + str(decimals) + "f") % f

func _refresh() -> void:
	if not _panel.visible:
		return
	var h: Dictionary = AiClient.last_health if AiClient.service_up else {}
	var device: String = str(h.get("device", "–")) if h.has("device") else "–"
	var model: String = str(h.get("model", "–")) if h.has("model") else "–"
	var mode: String = str(h.get("mode", "–")) if h.has("mode") else "–"
	var latency := _num(_telemetry.get("last_latency_ms", null))
	var tps := _num(_telemetry.get("tokens_per_sec", null), 1)
	var offline := "–"
	if _telemetry.has("offline"):
		offline = "yes" if bool(_telemetry["offline"]) else "no"
	_ai_line.text = "AI running on: %s · reply %s ms · %s tokens/s · offline: %s" % [device, latency, tps, offline]
	var citizens := "AI" if Settings.ai_enabled else "Scripted"
	var svc := "AI service connected" if AiClient.service_up else "AI service not running, using notes and local rules"
	_mode_line.text = "Citizens: %s · mode: %s · model: %s · %s" % [citizens, mode, model, svc]
	var avg := 0.0
	for s in _fps_samples:
		avg += s
	avg = avg / maxf(1.0, float(_fps_samples.size()))
	_fps_line.text = "Game: %d fps (avg %d) · quality %s" % [Engine.get_frames_per_second(), int(avg), Settings.QUALITY_NAMES[Settings.quality]]
	var draws := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	var objs := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME))
	_gfx_line.text = "Frame: %.1f ms · draw calls %d · objects drawn %d" % [_frame_ms, draws, objs]
	_sys_line.text = "%s · %d threads · graphics: %s (%s)" % [
		OS.get_processor_name(), OS.get_processor_count(),
		RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method()]

## F12: save the current view as screenshots/shot_<date>_<time>.png (next to the game folder when run from the
## editor, next to the .exe in a build). The folder is created if it is missing.
func _save_screenshot() -> void:
	await RenderingServer.frame_post_draw   # wait until the frame is fully drawn
	var base := ProjectSettings.globalize_path("res://").path_join("..") if OS.has_feature("editor") else OS.get_executable_path().get_base_dir()
	var dir := base.path_join("screenshots").simplify_path()
	DirAccess.make_dir_recursive_absolute(dir)
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var path := dir.path_join("shot_%s.png" % stamp)
	var err := get_viewport().get_texture().get_image().save_png(path)
	print("screenshot ", path, " err=", err)
