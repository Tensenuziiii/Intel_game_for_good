extends Control
## Options: graphics quality, volume, Citizens AI / Scripted, fullscreen, progress reset.
## Used from the map and from the pause menu. Frees itself when closed.

signal closed

var _ai_button: Button
var _confirm_reset := false
var _reset_button: Button

func _ready() -> void:
	UI.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.09, 0.78)
	UI.fill(dim)
	add_child(dim)
	var centre := CenterContainer.new()
	UI.fill(centre)
	add_child(centre)
	var panel := UI.panel(UI.NIGHT, UI.SAFFRON, 16, 2, 26)
	panel.custom_minimum_size = Vector2(520, 0)
	centre.add_child(panel)
	var v := UI.vbox(14)
	panel.add_child(v)
	v.add_child(UI.label("Options", 28, UI.SAFFRON, true))

	# Quality
	var q_row := UI.hbox(12)
	q_row.add_child(_row_label("Graphics quality"))
	var q := OptionButton.new()
	for n in Settings.QUALITY_NAMES:
		q.add_item(n)
	q.selected = Settings.quality
	q.item_selected.connect(func(i: int) -> void: Settings.set_quality(i))
	q.custom_minimum_size = Vector2(170, 0)
	q_row.add_child(q)
	v.add_child(q_row)
	v.add_child(UI.label("Lower settings help on older laptops. Takes effect in the next level.", 13, UI.MIST))

	# Volume
	var vol_row := UI.hbox(12)
	vol_row.add_child(_row_label("Volume"))
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = Settings.master_volume
	s.custom_minimum_size = Vector2(250, 24)
	s.value_changed.connect(func(val: float) -> void: Settings.set_volume(val))
	vol_row.add_child(s)
	v.add_child(vol_row)

	# AI toggle
	var ai_row := UI.hbox(12)
	ai_row.add_child(_row_label("Citizens"))
	_ai_button = UI.button("", "ghost")
	_ai_button.custom_minimum_size = Vector2(220, 0)
	_ai_button.pressed.connect(_toggle_ai)
	ai_row.add_child(_ai_button)
	v.add_child(ai_row)
	v.add_child(UI.label("AI: people answer in their own words, using the local model.\nScripted: people speak from their notes. The game works either way.", 13, UI.MIST))

	# Fullscreen
	var fs := CheckButton.new()
	fs.text = "Fullscreen"
	fs.button_pressed = Settings.fullscreen
	fs.toggled.connect(func(on: bool) -> void: Settings.set_fullscreen(on))
	v.add_child(fs)

	# Rain timing
	var vr := CheckButton.new()
	vr.text = "Vary rain timing each visit (needs the AI service)"
	vr.button_pressed = Settings.vary_rain
	vr.toggled.connect(func(on: bool) -> void:
		Settings.vary_rain = on
		Settings.save_settings())
	v.add_child(vr)

	v.add_child(UI.spacer(4))
	var buttons := UI.hbox(10)
	_reset_button = UI.button("Reset progress", "ghost", 16)
	_reset_button.pressed.connect(_reset)
	buttons.add_child(_reset_button)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(spacer)
	var close := UI.button("Done", "primary")
	close.pressed.connect(_close)
	buttons.add_child(close)
	v.add_child(buttons)
	_refresh()

func _row_label(t: String) -> Label:
	var l := UI.label(t, 18, UI.JASMINE)
	l.custom_minimum_size = Vector2(170, 0)
	return l

func _refresh() -> void:
	_ai_button.text = "Citizens: AI" if Settings.ai_enabled else "Citizens: Scripted"

func _toggle_ai() -> void:
	Settings.set_ai_enabled(not Settings.ai_enabled)
	Sfx.play("click")
	_refresh()

func _reset() -> void:
	if not _confirm_reset:
		_confirm_reset = true
		_reset_button.text = "Click again to confirm"
		return
	GameState.reset_progress()
	Settings.tutorial_done = false
	Settings.offline_note_seen = false
	Settings.save_settings()
	_reset_button.text = "Progress cleared"
	_confirm_reset = false

func _close() -> void:
	Sfx.play("click")
	closed.emit()
	queue_free()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_close()
