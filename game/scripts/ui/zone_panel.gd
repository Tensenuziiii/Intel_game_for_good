extends PanelContainer
## A place on the planning board where cards can be dropped. With zone_id == "" it is the tray.

signal dropped(card_id: String, zone_id: String)
signal clicked(zone_id: String)

const ZoneArt := preload("res://scripts/ui/zone_art.gd")

var zone_id := ""
var holder: VBoxContainer
var _hot := false

func setup(id: String, title: String, hint: String, with_art: bool) -> void:
	zone_id = id
	mouse_filter = Control.MOUSE_FILTER_STOP
	_restyle()
	var v := UI.vbox(6)
	add_child(v)
	if title != "":
		v.add_child(UI.label(title, 19, UI.JASMINE, true))
	if with_art:
		var art := ZoneArt.new()
		art.zone_id = id
		v.add_child(art)
	if hint != "":
		var h := UI.label(hint, 13, UI.MIST)
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(h)
	holder = UI.vbox(6)
	v.add_child(holder)

func _restyle() -> void:
	var bg := Color("182138") if zone_id != "" else Color("141c31")
	var border: Color = UI.SAFFRON if _hot else UI.SLATE
	add_theme_stylebox_override("panel", UI.box(bg, border, 14, 3 if _hot else 2, 12))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit(zone_id)

func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	var ok: bool = data is Dictionary and (data as Dictionary).has("card")
	if ok != _hot:
		_hot = ok
		_restyle()
	return ok

func _drop_data(_at: Vector2, data: Variant) -> void:
	_hot = false
	_restyle()
	dropped.emit(str((data as Dictionary)["card"]), zone_id)

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and _hot:
		_hot = false
		_restyle()
