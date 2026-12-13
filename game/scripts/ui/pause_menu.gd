extends Control
## Esc menu while playing.

signal resume
signal open_options
signal leave

func setup() -> void:
	UI.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.09, 0.7)
	UI.fill(dim)
	add_child(dim)
	var centre := CenterContainer.new()
	UI.fill(centre)
	add_child(centre)
	var panel := UI.panel(UI.NIGHT, UI.SAFFRON, 18, 2, 28)
	panel.custom_minimum_size = Vector2(380, 0)
	centre.add_child(panel)
	var v := UI.vbox(12)
	panel.add_child(v)
	v.add_child(UI.label("Paused", 30, UI.SAFFRON, true))
	var r := UI.button("Resume", "primary", 20)
	r.pressed.connect(func() -> void: resume.emit())
	v.add_child(r)
	var o := UI.button("Options", "ghost", 20)
	o.pressed.connect(func() -> void: open_options.emit())
	v.add_child(o)
	var l := UI.button("Back to the map", "ghost", 20)
	l.pressed.connect(func() -> void: leave.emit())
	v.add_child(l)
	v.add_child(UI.label("W A S D  walk     Shift  run     Mouse  look\nE  talk     N  notebook     V  first / third person\nF3  demo overlay", 14, UI.MIST))

func request_close() -> void:
	resume.emit()
