extends Control
## A small line chart of what a machine reports about itself while it works (temperature, clock speed, frame rate), with a tab
## for each state of the machine. Every number comes from the level file and is labelled "game data": nothing here is measured.

signal closed
signal replay_requested

class ChartCanvas extends Control:
	var series: Array = []
	var x_label := ""
	var _font: Font = ThemeDB.fallback_font

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var left := 54.0
		var right := 16.0
		var top := 14.0
		var bottom := 40.0
		var plot := Rect2(left, top, w - left - right, h - top - bottom)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.08, 0.15, 1.0))
		draw_rect(plot, Color(0.07, 0.11, 0.2, 1.0))
		for i in 5:   # grid: 0, 25, 50, 75, 100 per cent of each line's own scale
			var y := plot.position.y + plot.size.y * (1.0 - float(i) / 4.0)
			draw_line(Vector2(plot.position.x, y), Vector2(plot.end.x, y), Color(1, 1, 1, 0.10), 1.0)
			draw_string(_font, Vector2(6, y + 5), "%d%%" % (i * 25), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("aab6d3"))
		var x_max := 1.0
		for s in series:
			for p in s["points"]:
				x_max = maxf(x_max, float(p[0]))
		for k in 7:
			var xv := x_max * float(k) / 6.0
			var x := plot.position.x + plot.size.x * float(k) / 6.0
			draw_line(Vector2(x, plot.position.y), Vector2(x, plot.end.y), Color(1, 1, 1, 0.06), 1.0)
			draw_string(_font, Vector2(x - 8, plot.end.y + 18), "%d" % int(xv), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("aab6d3"))
		draw_string(_font, Vector2(plot.position.x, h - 6), x_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("aab6d3"))
		for s in series:
			var col := Color(str(s.get("color", "ffffff")))
			var mx := float(s.get("max", 100.0))
			var pts := PackedVector2Array()
			for p in s["points"]:
				pts.append(Vector2(plot.position.x + plot.size.x * float(p[0]) / x_max,
					plot.position.y + plot.size.y * (1.0 - clampf(float(p[1]) / mx, 0.0, 1.0))))
			if pts.size() > 1:
				draw_polyline(pts, col, 3.0, true)
			for pt in pts:
				draw_circle(pt, 4.0, col)

var _canvas: ChartCanvas
var _legend: VBoxContainer
var _tabs: HBoxContainer
var _states: Array = []
var _x_label := ""

## chart: {title, x_label}; states: the chart's states that are available now, each {id, label, series}.
func setup(chart: Dictionary, states: Array, can_replay: bool = false) -> void:
	UI.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_states = states
	_x_label = str(chart.get("x_label", ""))
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.09, 0.72)
	UI.fill(dim)
	add_child(dim)
	var centre := CenterContainer.new()
	UI.fill(centre)
	add_child(centre)
	var panel := UI.panel(UI.NIGHT, UI.TEAL, 18, 2, 22)
	panel.custom_minimum_size = Vector2(860, 0)
	centre.add_child(panel)
	var v := UI.vbox(10)
	panel.add_child(v)
	v.add_child(UI.label(str(chart.get("title", "Performance log")), 24, UI.TEAL, true))
	v.add_child(UI.label("All numbers on this chart are game data, made up for the level.", 14, UI.MIST))
	_tabs = UI.hbox(8)
	v.add_child(_tabs)
	_canvas = ChartCanvas.new()
	_canvas.custom_minimum_size = Vector2(800, 300)
	_canvas.x_label = _x_label
	v.add_child(_canvas)
	_legend = UI.vbox(4)
	v.add_child(_legend)
	var row := UI.hbox(8)
	v.add_child(row)
	if can_replay:
		var again := UI.button("Watch Raghu's retry again", "good", 16)
		again.pressed.connect(func() -> void: replay_requested.emit())
		row.add_child(again)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	var back := UI.button("Close (Esc)", "ghost")
	back.pressed.connect(request_close)
	row.add_child(back)
	for i in _states.size():
		var b := UI.button(str(_states[i].get("label", "")), "good" if i == 0 else "ghost", 16)
		b.pressed.connect(_show.bind(i))
		_tabs.add_child(b)
	_show(_states.size() - 1 if _states.size() > 0 else 0)

func _show(i: int) -> void:
	if _states.is_empty():
		return
	for k in _tabs.get_child_count():
		var b := _tabs.get_child(k) as Button
		b.disabled = (k == i)
	var st: Dictionary = _states[i]
	_canvas.series = st["series"]
	_canvas.queue_redraw()
	for c in _legend.get_children():
		c.queue_free()
	for s in st["series"]:
		var pts: Array = s["points"]
		var last: float = float(pts[pts.size() - 1][1])
		var line := UI.label("●  %s: now %s  (%s)" % [str(s.get("label", "")), str(snappedf(last, 0.1)).trim_suffix(".0"), str(s.get("unit", ""))], 15, Color(str(s.get("color", "ffffff"))))
		_legend.add_child(line)

func request_close() -> void:
	closed.emit()
