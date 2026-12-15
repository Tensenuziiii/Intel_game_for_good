extends Control
## Spec sheets side by side. A sheet is {title, kind: "real" | "game", source, rows: [[label, value]], note}.
## A "real" sheet carries figures from the maker's own pages (see content/facts/); a "game" sheet is made up and says so.
## A footer shows what is measured right now on the laptop running the game, or says nothing could be measured.

signal closed

var _live: Label

func setup(sheets: Array, title: String) -> void:
	UI.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.09, 0.78)
	UI.fill(dim)
	add_child(dim)
	var centre := CenterContainer.new()
	UI.fill(centre)
	add_child(centre)
	var outer := UI.panel(UI.NIGHT, UI.SAFFRON, 18, 2, 20)
	centre.add_child(outer)
	var v := UI.vbox(10)
	outer.add_child(v)
	v.add_child(UI.label(title, 26, UI.SAFFRON, true))
	v.add_child(UI.label("Read what each machine is. Which one fits what you have seen?", 15, UI.MIST))
	var row := UI.hbox(12)
	v.add_child(row)
	for sh in sheets:
		row.add_child(_sheet(sh))
	_live = UI.label("This laptop, measured now: reading...", 14, UI.MIST)
	_live.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_live.custom_minimum_size = Vector2(900, 0)
	v.add_child(_live)
	var foot := UI.hbox(8)
	v.add_child(foot)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(sp)
	var back := UI.button("Close (Esc)", "ghost")
	back.pressed.connect(request_close)
	foot.add_child(back)

func _sheet(sh: Dictionary) -> Control:
	var real: bool = str(sh.get("kind", "game")) == "real"
	var p := UI.panel(Color(0.07, 0.11, 0.2, 1.0), UI.TEAL if real else UI.SLATE, 12, 2 if real else 1, 14)
	p.custom_minimum_size = Vector2(290, 0)
	var v := UI.vbox(6)
	p.add_child(v)
	v.add_child(UI.label(str(sh.get("title", "")), 19, UI.JASMINE, true))
	var ribbon := UI.label("Real specification" if real else "Game data, not a real product", 13, UI.TEAL if real else UI.SAFFRON, true)
	v.add_child(ribbon)
	for r in sh.get("rows", []):
		var rv := UI.vbox(0)
		rv.add_child(UI.label(str(r[0]), 12, UI.MIST))
		var val := UI.label(str(r[1]), 15, UI.JASMINE)
		val.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		val.custom_minimum_size = Vector2(262, 0)
		rv.add_child(val)
		v.add_child(rv)
	var note := UI.label(str(sh.get("note", "")), 14, UI.MIST)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(262, 0)
	v.add_child(note)
	var src := UI.label("Source: " + str(sh.get("source", "")), 11, UI.MIST)
	src.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	src.custom_minimum_size = Vector2(262, 0)
	v.add_child(src)
	return p

## What is really measured on this machine right now (the same numbers as the F3 demo overlay); nothing is invented.
func set_live(text: String) -> void:
	if is_instance_valid(_live):
		_live.text = text

func request_close() -> void:
	closed.emit()
