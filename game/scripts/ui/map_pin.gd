extends Control
## One society marker on the city map.

signal chosen(society_id: String)

var society: Dictionary = {}
var state: String = "locked"   # "open", "locked" or "soon"
var selected := false
var _t := 0.0
var _hover := false

func _ready() -> void:
	custom_minimum_size = Vector2(220, 110)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func() -> void: _hover = true)
	mouse_exited.connect(func() -> void: _hover = false)

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Sfx.play("click")
		chosen.emit(str(society.get("id", "")))

func _draw() -> void:
	var c := Vector2(size.x * 0.5, 34.0)
	var open := state == "open"
	var base: Color = UI.SAFFRON if open else Color("56638a")
	var pulse := 0.5 + 0.5 * sin(_t * 2.4)
	if open:
		draw_circle(c, 26.0 + pulse * 7.0, Color(base.r, base.g, base.b, 0.10 + 0.10 * pulse))
		draw_circle(c, 20.0 + pulse * 3.0, Color(base.r, base.g, base.b, 0.18))
	if selected:
		draw_arc(c, 31.0, 0.0, TAU, 48, UI.JASMINE, 2.5, true)
	if _hover:
		draw_arc(c, 34.0, 0.0, TAU, 48, Color(1, 1, 1, 0.5), 1.5, true)
	draw_circle(c, 15.0, Color("0f1626"))
	draw_circle(c, 12.0, base)
	match state:
		"open":
			draw_circle(c, 4.5, Color("0f1626"))
		"locked":
			# padlock
			draw_rect(Rect2(c + Vector2(-5, -1), Vector2(10, 8)), Color("0f1626"))
			draw_arc(c + Vector2(0, -1), 4.0, PI, TAU, 12, Color("0f1626"), 2.0, true)
		_:
			# three dots: coming soon
			for i in 3:
				draw_circle(c + Vector2(-5.0 + i * 5.0, 0), 1.6, Color("0f1626"))
	var font := ThemeDB.fallback_font
	var name_color: Color = UI.JASMINE if open else UI.MIST
	var nm := str(society.get("name", ""))
	draw_string(UI.bold_font, Vector2(0, 76), nm, HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, name_color)
	draw_string(font, Vector2(0, 96), str(society.get("place", "")), HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, Color(UI.MIST.r, UI.MIST.g, UI.MIST.b, 0.9))
