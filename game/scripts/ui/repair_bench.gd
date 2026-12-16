extends Control
## The hands-on repair: for every need the plan met, the player holds E (or the button) to do that step at the machine.
## Each step shows what is inside the machine and why the step matters, then the real fix appears in the room.
## It changes nothing about the score. Space finishes the rest at once.

signal finished

const HOLD := 1.6   # seconds to hold for one step

var _steps: Array = []
var _apply: Callable
var _i := 0
var _held := 0.0
var _mouse_down := false
var _bar: ProgressBar
var _title: Label
var _callout: Label
var _count: Label
var _flash := 0.0

func setup(steps: Array, apply: Callable) -> void:
	_steps = steps
	_apply = apply
	UI.fill(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := UI.panel(Color(0.04, 0.07, 0.13, 0.92), UI.TEAL, 16, 2, 18)
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = -420
	box.offset_right = 420
	box.offset_top = -250
	box.offset_bottom = -30
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(box)
	var v := UI.vbox(8)
	box.add_child(v)
	_count = UI.label("", 14, UI.MIST)
	v.add_child(_count)
	_title = UI.label("", 24, UI.TEAL, true)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_title)
	_callout = UI.label("", 16, UI.JASMINE)
	_callout.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_callout.custom_minimum_size = Vector2(780, 0)
	v.add_child(_callout)
	_bar = UI.progress(0.0, HOLD, 14.0, UI.TEAL)
	v.add_child(_bar)
	var row := UI.hbox(10)
	v.add_child(row)
	var btn := UI.button("Hold E or hold this button", "good")
	btn.button_down.connect(func() -> void: _mouse_down = true)
	btn.button_up.connect(func() -> void: _mouse_down = false)
	row.add_child(btn)
	row.add_child(UI.label("Space: finish the repair", 14, UI.MIST))
	_show_step()

func _show_step() -> void:
	if _i >= _steps.size():
		return
	var st: Dictionary = _steps[_i]
	_count.text = "Repair  %d of %d" % [_i + 1, _steps.size()]
	_title.text = str(st.get("label", ""))
	_callout.text = str(st.get("callout", ""))
	_held = 0.0
	_bar.value = 0.0

func _process(delta: float) -> void:
	if _i >= _steps.size():
		return
	var down := _mouse_down or Input.is_physical_key_pressed(KEY_E)
	_held = minf(HOLD, _held + delta) if down else maxf(0.0, _held - delta * 1.5)
	_bar.value = _held
	if _held >= HOLD:
		_complete_step()

func _complete_step() -> void:
	_apply.call(_steps[_i])
	Sfx.play("success", -12.0)
	_i += 1
	if _i >= _steps.size():
		_finish()
	else:
		_show_step()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE and _i < _steps.size():
		get_viewport().set_input_as_handled()
		while _i < _steps.size():
			_apply.call(_steps[_i])
			_i += 1
		_finish()

func _finish() -> void:
	set_process(false)
	await get_tree().create_timer(0.5).timeout
	finished.emit()
