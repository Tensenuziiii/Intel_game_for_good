extends Control
## The stress test screen (Field Days): where the plan held and where it broke, and how three groups of people feel.
## It only shows what the stress test (scripts/logic/stress_test.gd) returned. It never says which card would fix a break.

signal patch_requested      # go back to the board with the cards still in place
signal accepted             # carry on: the plan goes to the real check

var _result: Dictionary = {}

func setup(result: Dictionary, zone_label: Callable) -> void:
	_result = result
	UI.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.09, 0.86)
	UI.fill(dim)
	add_child(dim)
	var centre := CenterContainer.new()
	UI.fill(centre)
	add_child(centre)
	var panel := UI.panel(UI.NIGHT, UI.SAFFRON, 18, 2, 22)
	panel.custom_minimum_size = Vector2(1080, 0)
	centre.add_child(panel)
	var v := UI.vbox(10)
	panel.add_child(v)
	v.add_child(UI.label("Stress test", 30, UI.SAFFRON, true))
	var held: int = int(result["held"])
	var total: int = (result["shocks"] as Array).size()
	var summary := UI.label("Your plan held against %d of %d shocks." % [held, total], 20, UI.TEAL if held == total else UI.JASMINE)
	v.add_child(summary)
	var limit := float(result["limit"])
	for s in result["shocks"]:
		v.add_child(_shock_row(s, limit, zone_label))
	v.add_child(UI.label("How people feel about the plan", 18, UI.JASMINE, true))
	var mrow := UI.hbox(14)
	v.add_child(mrow)
	for m in result["meters"]:
		mrow.add_child(_meter(m))
	var note := UI.label("The stress test shows where it breaks, not what would fix it. You can patch the plan and test again as often as you like, or accept it and see what happens on the street.", 14, UI.MIST)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(note)
	var row := UI.hbox(10)
	v.add_child(row)
	var patch := UI.button("Patch the plan", "ghost")
	patch.pressed.connect(func() -> void: patch_requested.emit())
	row.add_child(patch)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	var go := UI.button("Accept this plan", "primary")
	go.pressed.connect(func() -> void: accepted.emit())
	row.add_child(go)
	UI.fade_in(panel, 0.18)

func _shock_row(s: Dictionary, limit: float, zone_label: Callable) -> Control:
	var held := bool(s["held"])
	var edge := UI.TEAL if held else UI.BRICK
	var card := UI.panel(Color("1c2744"), edge, 12, 2, 12)
	var h := UI.hbox(16)
	card.add_child(h)
	var left := UI.vbox(2)
	left.custom_minimum_size = Vector2(300, 0)
	h.add_child(left)
	left.add_child(UI.label(str(s["label"]), 18, UI.JASMINE, true))
	var tests := UI.label(str(s["tests"]), 13, UI.MIST)
	tests.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(tests)
	var verdict := "Held" if held else "Broke at %s" % str(zone_label.call(str(s["worst_zone"])))
	left.add_child(UI.label(verdict, 16, edge, true))
	var bars := UI.vbox(4)
	bars.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(bars)
	for z in (s["zones"] as Dictionary).keys():
		var peak := float(s["zones"][z])
		var line := UI.hbox(8)
		var name := UI.label(str(zone_label.call(str(z))), 13, UI.MIST)
		name.custom_minimum_size = Vector2(130, 0)
		line.add_child(name)
		var bar := UI.progress(peak, 100.0, 10.0, UI.BRICK if peak >= limit else UI.TEAL)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.tooltip_text = "Stress %d of 100 (a place breaks at %d)" % [int(peak), int(limit)]
		line.add_child(bar)
		bars.add_child(line)
	return card

func _meter(m: Dictionary) -> Control:
	var ok := bool(m["ok"])
	var edge := UI.TEAL if ok else UI.BRICK
	var card := UI.panel(Color("1c2744"), edge, 10, 2, 10)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UI.vbox(4)
	card.add_child(v)
	v.add_child(UI.label(str(m["label"]), 16, UI.JASMINE, true))
	var bar := UI.progress(float(m["value"]), 100.0, 10.0, edge)
	bar.tooltip_text = "Needs at least %d" % int(m["floor"])
	v.add_child(bar)
	v.add_child(UI.label("%s (needs %d)" % ["Fine" if ok else "Too low", int(m["floor"])], 13, edge))
	return card
