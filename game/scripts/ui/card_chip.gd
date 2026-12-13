extends PanelContainer
## One action card. Looks the same for every card: nothing here knows which cards help.
## Drag it onto a zone, or click it and then click a zone.

signal clicked(card_id: String)
signal remove_pressed(card_id: String)

var card: Dictionary = {}
var placed := false
var selected := false : set = _set_selected

func setup(c: Dictionary, is_placed: bool) -> void:
	card = c
	placed = is_placed
	custom_minimum_size = Vector2(0, 56)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	_restyle()
	var row := UI.hbox(10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	var coin := PanelContainer.new()
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin.add_theme_stylebox_override("panel", UI.box(UI.SAFFRON, Color("e89a2c"), 16, 2, 6))
	coin.custom_minimum_size = Vector2(32, 32)
	var cost := UI.label(str(int(c.get("cost", 0))), 17, UI.INK, true)
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin.add_child(cost)
	row.add_child(coin)
	var t := UI.label(str(c.get("label", "")), 16 if is_placed else 17, UI.JASMINE)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.custom_minimum_size = Vector2(150, 0)
	row.add_child(t)
	if is_placed:
		var x := UI.button("x", "ghost", 15)
		x.tooltip_text = "Take this card back"
		x.pressed.connect(func() -> void: remove_pressed.emit(str(card.get("id", ""))))
		row.add_child(x)

func _restyle() -> void:
	var border: Color = UI.JASMINE if selected else (UI.SAFFRON if placed else UI.SLATE)
	add_theme_stylebox_override("panel", UI.box(Color("26335a") if not placed else Color("1f2c4e"), border, 12, 3 if selected else 2, 10))

func _set_selected(v: bool) -> void:
	selected = v
	if is_inside_tree():
		_restyle()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit(str(card.get("id", "")))

func _get_drag_data(_at: Vector2) -> Variant:
	Sfx.play("pop")
	var preview := PanelContainer.new()
	preview.add_theme_stylebox_override("panel", UI.box(Color("31406a"), UI.SAFFRON, 12, 2, 10))
	var l := UI.label(str(card.get("label", "")), 16)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(220, 0)
	preview.add_child(l)
	preview.modulate.a = 0.92
	set_drag_preview(preview)
	return {"card": str(card.get("id", ""))}
