extends PanelContainer
## "A day with this plan": one strip per place, 6 AM to 10 PM, coloured by how stressed the place is,
## plus an all-places strip and the worst hour before and after. A rough picture, not the score:
## it never says which needs are met.

const Ripple := preload("res://scripts/logic/ripple.gd")

var _level: Dictionary = {}
var _rows: Dictionary = {}       # zone_id -> Array of ColorRect
var _total_row: Array = []
var _summary: Label
var _body: VBoxContainer
var _toggle: Button

func setup(level: Dictionary) -> void:
	_level = level
	add_theme_stylebox_override("panel", UI.box(Color("101a30"), UI.SLATE, 12, 1, 10))
	var v := UI.vbox(3)
	add_child(v)
	var head := UI.hbox(10)
	v.add_child(head)
	head.add_child(UI.label("A day with this plan", 17, UI.JASMINE, true))
	head.add_child(UI.label("6 AM to 10 PM. A rough picture, not your score.", 13, UI.MIST))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	_summary = UI.label("", 14, UI.JASMINE)
	head.add_child(_summary)
	_toggle = UI.button("Hide", "ghost", 12)
	_toggle.pressed.connect(_on_toggle)
	head.add_child(_toggle)

	_body = UI.vbox(2)
	v.add_child(_body)
	var sol: Dictionary = level.get("solution", {})
	var links: Array = sol.get("ripple", {}).get("zone_links", [])
	_body.add_child(_axis())
	_total_row = _strip_row("All places", "", true)
	for z in sol.get("zones", []):
		var zid := str(z)
		var feeds: Array = []
		var tip := ""
		for l in links:
			if str(l["from"]) == zid:
				feeds.append(UI.pretty(str(l["to"])))
				tip += "%s feeds %s: %s\n" % [UI.pretty(zid), UI.pretty(str(l["to"])), str(l["why"])]
		var right := "feeds: " + ", ".join(feeds) if not feeds.is_empty() else ""
		_rows[zid] = _strip_row(UI.pretty(zid), right, false, tip.strip_edges())
	var legend := UI.label("Green is calm, red is overloaded. An arrow-label on the right shows which place a place pushes its stress onto (hover for why).", 12, UI.MIST)
	legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(legend)
	refresh({})

func _axis() -> Control:
	var row := UI.hbox(0)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(130, 0)
	row.add_child(pad)
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 2)
	strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(strip)
	for i in Ripple.hours().size():
		var l := UI.label("", 11, UI.MIST)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = false
		if i in [0, 6, 12, 16]:
			l.text = Ripple.hour_label(Ripple.FIRST_HOUR + i)
		strip.add_child(l)
	var pad2 := Control.new()
	pad2.custom_minimum_size = Vector2(200, 0)
	row.add_child(pad2)
	return row

func _strip_row(title: String, right: String, bold: bool, tip: String = "") -> Array:
	var row := UI.hbox(0)
	_body.add_child(row)
	var name_l := UI.label(title, 14, UI.JASMINE if bold else UI.MIST, bold)
	name_l.custom_minimum_size = Vector2(130, 0)
	row.add_child(name_l)
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 2)
	strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(strip)
	var cells: Array = []
	for i in Ripple.hours().size():
		var r := ColorRect.new()
		r.custom_minimum_size = Vector2(0, 15 if not bold else 11)
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.color = Color("2f9e8f")
		strip.add_child(r)
		cells.append(r)
	var rl := UI.label(right, 12, UI.SKY)
	rl.custom_minimum_size = Vector2(200, 0)
	rl.clip_text = true
	if tip != "":
		rl.tooltip_text = tip
		rl.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_child(rl)
	return cells

static func stress_color(v: float) -> Color:
	var c := Color("2f9e8f").lerp(Color("e8b44a"), clampf(v / 50.0, 0.0, 1.0))
	return c.lerp(Color("c0392b"), clampf((v - 50.0) / 50.0, 0.0, 1.0))

## placements: card_id -> zone_id
func refresh(placements: Dictionary) -> void:
	var sim: Dictionary = Ripple.simulate(_level, placements)
	var hrs := Ripple.hours()
	for zid in _rows.keys():
		var cells: Array = _rows[zid]
		var vals: Array = sim["zones"][zid]
		for i in cells.size():
			(cells[i] as ColorRect).color = stress_color(float(vals[i]))
			(cells[i] as ColorRect).tooltip_text = "%s, %s: stress %d" % [UI.pretty(str(zid)), Ripple.hour_label(int(hrs[i])), int(round(float(vals[i])))]
	for i in _total_row.size():
		(_total_row[i] as ColorRect).color = stress_color(float(sim["total"][i]))
		(_total_row[i] as ColorRect).tooltip_text = "All places, %s: stress %d" % [Ripple.hour_label(int(hrs[i])), int(round(float(sim["total"][i])))]
	if placements.is_empty():
		_summary.text = "Worst hour today: %d" % int(round(float(sim["base_peak"])))
	else:
		_summary.text = "Worst hour: %d now, %d with your plan" % [int(round(float(sim["base_peak"]))), int(round(float(sim["peak"])))]

func _on_toggle() -> void:
	_body.visible = not _body.visible
	_toggle.text = "Hide" if _body.visible else "Show"
