extends Control
## "What is the real problem?" Pick one cause. A wrong pick sends the player back to the clues.

signal chosen(cause_id: String)
signal closed

const NOT_QUITE := "Not quite. Look at your clues again: which one explains the others?"

var _buttons: Dictionary = {}
var _selected := ""
var _confirm: Button
var _feedback: Label

## causes: Array of {"id","label"}. Order is shuffled by the caller so position gives nothing away.
func setup(causes: Array) -> void:
	UI.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.09, 0.78)
	UI.fill(dim)
	add_child(dim)
	var centre := CenterContainer.new()
	UI.fill(centre)
	add_child(centre)
	var panel := UI.panel(UI.NIGHT, UI.SAFFRON, 18, 2, 28)
	panel.custom_minimum_size = Vector2(700, 0)
	centre.add_child(panel)
	var v := UI.vbox(14)
	panel.add_child(v)
	v.add_child(UI.label("What is the real problem?", 32, UI.SAFFRON, true))
	var sub := UI.label("Choose the cause that explains what you have heard and seen.", 17, UI.MIST)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(sub)
	for c in causes:
		var b := UI.button(str(c["label"]), "ghost", 20)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 54)
		b.toggle_mode = true
		var id := str(c["id"])
		b.pressed.connect(func() -> void: _select(id))
		v.add_child(b)
		_buttons[id] = b
	_feedback = UI.label("", 17, UI.BRICK)
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_feedback)
	var row := UI.hbox(10)
	v.add_child(row)
	var back := UI.button("Keep investigating", "ghost")
	back.pressed.connect(func() -> void: request_close())
	row.add_child(back)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	_confirm = UI.button("This is it", "primary")
	_confirm.disabled = true
	_confirm.pressed.connect(func() -> void:
		if _selected != "":
			chosen.emit(_selected))
	row.add_child(_confirm)
	UI.fade_in(panel, 0.18)

func _select(id: String) -> void:
	Sfx.play("click")
	_selected = id
	for k in _buttons.keys():
		(_buttons[k] as Button).button_pressed = (k == id)
	_confirm.disabled = false
	_feedback.text = ""

## Called by the level after it has checked the pick.
func show_verdict(correct: bool) -> void:
	if correct:
		_feedback.add_theme_color_override("font_color", UI.TEAL)
		_feedback.text = "Yes. That fits everything you found."
		_confirm.disabled = true
		for k in _buttons.keys():
			(_buttons[k] as Button).disabled = true
	else:
		_feedback.add_theme_color_override("font_color", UI.BRICK)
		_feedback.text = NOT_QUITE
		var b: Button = _buttons[_selected]
		b.disabled = true
		b.button_pressed = false
		_selected = ""
		_confirm.disabled = true
		Sfx.play("error")

func request_close() -> void:
	closed.emit()
