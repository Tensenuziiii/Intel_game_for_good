extends Control
## The notebook: everything the player has heard or seen, and the button to name the cause.

signal diagnose_requested
signal closed

var _diagnose: Button

## clues: Array of {"id", "label", "text", "source"} in the order they were found.
## patterns: lessons learned on earlier levels, [{"label", "text"}] (Field Days).
func setup(clues: Array, can_diagnose: bool, already_diagnosed: bool = false, patterns: Array = []) -> void:
	UI.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.09, 0.72)
	UI.fill(dim)
	add_child(dim)
	var centre := CenterContainer.new()
	UI.fill(centre)
	add_child(centre)
	var panel := UI.panel(UI.NIGHT, UI.SAFFRON, 18, 2, 24)
	panel.custom_minimum_size = Vector2(760, 0)
	centre.add_child(panel)
	var v := UI.vbox(12)
	panel.add_child(v)
	var head := UI.hbox(10)
	v.add_child(head)
	head.add_child(UI.label("Notebook", 30, UI.SAFFRON, true))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var count := UI.label("%d clue%s" % [clues.size(), "" if clues.size() == 1 else "s"], 18, UI.MIST)
	count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(count)
	v.add_child(UI.label("Things you have heard or seen. Which one explains the others?", 15, UI.MIST))

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 330)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var list := UI.vbox(10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	if clues.is_empty():
		var empty := UI.label("Nothing yet. Talk to people. Watch what happens around you.", 18, UI.MIST)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(empty)
	for c in clues:
		list.add_child(_clue_card(c))
	if not patterns.is_empty():
		list.add_child(UI.label("What you have learned", 19, UI.TEAL, true))
		for pt in patterns:
			var pl := UI.label("%s: %s" % [str(pt["label"]), str(pt["text"])], 15, UI.JASMINE)
			pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			list.add_child(pl)

	var row := UI.hbox(10)
	v.add_child(row)
	var back := UI.button("Keep investigating (N)", "ghost")
	back.pressed.connect(func() -> void: request_close())
	row.add_child(back)
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp2)
	_diagnose = UI.button("Design the fix" if already_diagnosed else "What's really wrong?", "primary")
	_diagnose.disabled = not can_diagnose
	if can_diagnose:
		_diagnose.tooltip_text = "Name the cause."
	else:
		_diagnose.tooltip_text = "Keep looking. You need more clues first."
	_diagnose.pressed.connect(func() -> void: diagnose_requested.emit())
	row.add_child(_diagnose)
	if not can_diagnose:
		v.add_child(UI.label("You can name the cause once you have enough clues.", 14, UI.MIST))
	UI.fade_in(panel, 0.18)

func _clue_card(c: Dictionary) -> Control:
	var card := UI.panel(Color("1c2744"), UI.SLATE, 12, 1, 14)
	var v := UI.vbox(4)
	card.add_child(v)
	v.add_child(UI.label(str(c.get("label", "")), 19, UI.JASMINE, true))
	var body := UI.label("\"%s\"" % str(c.get("text", "")) if str(c.get("source", "")) != "What you saw" else str(c.get("text", "")), 16, UI.JASMINE)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(body)
	v.add_child(UI.label(("Heard from " + str(c.get("source", ""))) if str(c.get("source", "")) != "What you saw" else "Something you saw", 13, UI.SAFFRON))
	if c.has("state"):   # Field Days: how well this is known
		var st := str(c["state"])
		var words: Dictionary = {"confirmed": "Confirmed: seen by you, or told by two people", "heard": "Heard once: not confirmed yet", "rumour": "Rumour: do not build on it"}
		var col: Color = {"confirmed": UI.TEAL, "heard": UI.SAFFRON, "rumour": UI.BRICK}.get(st, UI.MIST)
		v.add_child(UI.label(str(words.get(st, "")), 13, col))
	return card

func request_close() -> void:
	closed.emit()
