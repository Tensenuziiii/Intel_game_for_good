extends Control
## The evidence board (Field Days): the player's clues as cards, and the cause-and-effect links they draw between them.
##
## Click a card, then the card it leads to: that draws an arrow "this causes that". Click an arrow's cross in the list to
## remove it. "Check my links" asks the evidence rules (scripts/logic/evidence.gd) about the first three links and says only
## how many are right, never which. Nothing here knows the answer: the true links are only passed to the Evidence object.

signal completed
signal closed

const Evidence := preload("res://scripts/logic/evidence.gd")

const CARD := Vector2(190, 84)

var _evidence                          # an Evidence instance (holds the checks)
var _truth: Array = []
var _cards: Array = []                 # [{id, label, text, source, state}]
var _links: Array = []                 # [{from, to}] in the order drawn
var _selected := ""
var _canvas: Control
var _card_nodes: Dictionary = {}       # clue id -> PanelContainer
var _links_box: VBoxContainer
var _result: Label
var _checks: Label
var _check_btn: Button
var _done := false

## cards: the clues the player holds. truth: the level's true links. evidence: the run's Evidence (clue states, checks).
func setup(cards: Array, truth: Array, evidence) -> void:
	_cards = cards
	_truth = truth
	_evidence = evidence
	UI.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.09, 0.8)
	UI.fill(dim)
	add_child(dim)
	var centre := CenterContainer.new()
	UI.fill(centre)
	add_child(centre)
	var panel := UI.panel(UI.NIGHT, UI.SAFFRON, 18, 2, 20)
	panel.custom_minimum_size = Vector2(1180, 640)
	centre.add_child(panel)
	var v := UI.vbox(10)
	panel.add_child(v)
	var head := UI.hbox(10)
	v.add_child(head)
	head.add_child(UI.label("Evidence board", 30, UI.SAFFRON, true))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var back := UI.button("Back to the street", "ghost")
	back.pressed.connect(func() -> void: closed.emit())
	head.add_child(back)
	var how := UI.label("Click a clue, then the clue it leads to, to draw an arrow: this causes that. Link the clues into one chain, from the root to what people see. Checking tells you how many of your first three links are right, not which.", 15, UI.MIST)
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(how)
	var row := UI.hbox(14)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(row)
	# the board
	var board := PanelContainer.new()
	board.add_theme_stylebox_override("panel", UI.box(Color("121a2e"), UI.SLATE, 14, 1, 0))
	board.custom_minimum_size = Vector2(800, 500)
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(board)
	_canvas = Control.new()
	_canvas.custom_minimum_size = Vector2(800, 500)
	_canvas.draw.connect(_draw_links)
	board.add_child(_canvas)
	# the side
	var side := UI.vbox(8)
	side.custom_minimum_size = Vector2(300, 0)
	row.add_child(side)
	side.add_child(UI.label("Your links", 20, UI.JASMINE, true))
	_links_box = UI.vbox(4)
	side.add_child(_links_box)
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(fill)
	_result = UI.label("", 17, UI.JASMINE)
	_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(_result)
	_checks = UI.label("", 14, UI.MIST)
	side.add_child(_checks)
	_check_btn = UI.button("Check my links", "primary")
	_check_btn.pressed.connect(check)
	side.add_child(_check_btn)
	_place_cards()
	_refresh()
	UI.fade_in(panel, 0.18)

# ---- cards -----------------------------------------------------------------------------------------------------
func _place_cards() -> void:
	var n := _cards.size()
	var size := Vector2(800, 500)
	for i in n:
		var c: Dictionary = _cards[i]
		var angle := TAU * float(i) / float(maxi(1, n)) - PI / 2.0
		var centre := size * 0.5 + Vector2(cos(angle) * (size.x * 0.5 - CARD.x * 0.6), sin(angle) * (size.y * 0.5 - CARD.y * 0.7))
		var node := _make_card(c)
		node.position = centre - CARD * 0.5
		_canvas.add_child(node)
		_card_nodes[str(c["id"])] = node

func _make_card(c: Dictionary) -> PanelContainer:
	var state := str(c.get("state", "heard"))
	var edge: Color = {"confirmed": UI.TEAL, "heard": UI.SAFFRON, "rumour": UI.BRICK}.get(state, UI.SLATE)
	var card := UI.panel(Color("1c2744"), edge, 10, 2, 8)
	card.custom_minimum_size = CARD
	card.size = CARD
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	var v := UI.vbox(2)
	card.add_child(v)
	var title := UI.label(str(c.get("label", "")), 15, UI.JASMINE, true)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(title)
	var chip := UI.label({"confirmed": "Confirmed", "heard": "Heard once", "rumour": "Rumour"}.get(state, ""), 12, edge)
	v.add_child(chip)
	card.tooltip_text = str(c.get("text", ""))
	card.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			select(str(c["id"])))
	return card

## Click on a card: the first click picks where an arrow starts, the second where it ends.
func select(clue_id: String) -> void:
	if _done:
		return
	if _selected == "":
		_selected = clue_id
	elif _selected == clue_id:
		_selected = ""
	else:
		link(_selected, clue_id)
		_selected = ""
	_refresh()

func link(from_id: String, to_id: String) -> void:
	if from_id == to_id or has_link(from_id, to_id):
		return
	_links.append({"from": from_id, "to": to_id})
	_evidence.note_link(from_id, to_id)
	_result.text = ""
	_refresh()

func unlink(index: int) -> void:
	if index >= 0 and index < _links.size():
		_links.remove_at(index)
		_result.text = ""
		_refresh()

func has_link(from_id: String, to_id: String) -> bool:
	for l in _links:
		if str(l["from"]) == from_id and str(l["to"]) == to_id:
			return true
	return false

func links() -> Array:
	return _links.duplicate(true)

# ---- checking --------------------------------------------------------------------------------------------------------
## Ask about the first three links. Returns the evidence result (also shown on screen).
func check() -> Dictionary:
	if _done:
		return {}
	var res: Dictionary = _evidence.check_links(_links, _truth)
	if not bool(res.get("ok", false)):
		if _evidence.checks_left() <= 0:
			_result.text = "You have no checks left. Go back to the street and look for more evidence: a new clue, or a new day, gives you more."
			_result.add_theme_color_override("font_color", UI.BRICK)
		else:
			_result.text = "Draw at least one link first."
			_result.add_theme_color_override("font_color", UI.MIST)
	elif bool(res["complete"]):
		_done = true
		_result.text = "Every link holds. That is the chain."
		_result.add_theme_color_override("font_color", UI.TEAL)
		_check_btn.disabled = true
		get_tree().create_timer(1.1).timeout.connect(func() -> void: completed.emit())
	else:
		var right := int(res["right"])
		var checked := int(res["checked"])
		_result.text = "%d of the first %d link%s %s right." % [right, checked, "" if checked == 1 else "s", "is" if right == 1 else "are"]
		if _links.size() > checked:
			_result.text += " Only the first %d were looked at." % checked
		elif right == checked:
			_result.text += " But the chain is not complete."
		_result.add_theme_color_override("font_color", UI.SAFFRON)
	_refresh()
	return res

# ---- drawing ---------------------------------------------------------------------------------------------------------
func _refresh() -> void:
	for id in _card_nodes.keys():
		var node: PanelContainer = _card_nodes[id]
		node.modulate = Color(1.35, 1.25, 0.9) if str(id) == _selected else Color.WHITE
	for ch in _links_box.get_children():
		ch.queue_free()
	if _links.is_empty():
		var none := UI.label("None yet.", 14, UI.MIST)
		_links_box.add_child(none)
	for i in _links.size():
		var l: Dictionary = _links[i]
		var row := UI.hbox(6)
		var txt := UI.label("%s  →  %s" % [_short(str(l["from"])), _short(str(l["to"]))], 14, UI.JASMINE if i < 3 else UI.MIST)
		txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(txt)
		var x := UI.button("×", "ghost", 14)
		var idx := i
		x.pressed.connect(func() -> void: unlink(idx))
		x.disabled = _done
		row.add_child(x)
		_links_box.add_child(row)
	_checks.text = "Checks left: %d   (the first 3 links are checked)" % _evidence.checks_left()
	_canvas.queue_redraw()

func _short(id: String) -> String:
	for c in _cards:
		if str(c["id"]) == id:
			return str(c["label"])
	return id

func _draw_links() -> void:
	for i in _links.size():
		var l: Dictionary = _links[i]
		if not _card_nodes.has(str(l["from"])) or not _card_nodes.has(str(l["to"])):
			continue
		var a: Vector2 = (_card_nodes[str(l["from"])] as Control).position + CARD * 0.5
		var b: Vector2 = (_card_nodes[str(l["to"])] as Control).position + CARD * 0.5
		var dir := (b - a).normalized()
		var start := a + dir * _edge_distance(dir)
		var end := b - dir * _edge_distance(dir)
		var col := UI.SAFFRON if i < 3 else UI.MIST
		_canvas.draw_line(start, end, col, 3.0, true)
		var side := Vector2(-dir.y, dir.x)
		_canvas.draw_colored_polygon(PackedVector2Array([end, end - dir * 16.0 + side * 8.0, end - dir * 16.0 - side * 8.0]), col)

## How far from a card's centre a line in direction `dir` leaves the card's box.
func _edge_distance(dir: Vector2) -> float:
	var tx := (CARD.x * 0.5) / maxf(absf(dir.x), 0.001)
	var ty := (CARD.y * 0.5) / maxf(absf(dir.y), 0.001)
	return minf(tx, ty) + 4.0
