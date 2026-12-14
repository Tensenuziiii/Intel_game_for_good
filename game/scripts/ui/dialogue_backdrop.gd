extends Control
## The scenery behind a conversation (visual-novel style), drawn by code. No image files.
## theme: "market" (KR Market), "college" (CMRIT campus), "road" (SP Road).

var theme_name: String = "market"
var _t: float = 0.0

static func theme_for_level(level_id: String) -> String:
	if level_id.begins_with("cmr"):
		return "college"
	if level_id.begins_with("spr"):
		return "road"
	return "market"

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _grad(r: Rect2, top_c: Color, bot_c: Color) -> void:
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([top_c, top_c, bot_c, bot_c]))

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	match theme_name:
		"college":
			_draw_college(w, h)
		"road":
			_draw_road(w, h)
		_:
			_draw_market(w, h)
	# soft darkening so the character and text read clearly
	_grad(Rect2(0, 0, w, h * 0.25), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0.0))
	_grad(Rect2(0, h * 0.55, w, h * 0.45), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.45))

func _draw_market(w: float, h: float) -> void:
	_grad(Rect2(0, 0, w, h * 0.62), Color("f3b977"), Color("f9e2b8"))
	# far buildings
	var x: float = -20.0
	var i: int = 0
	while x < w:
		var bw: float = 120.0 + float((i * 37) % 60)
		var bh: float = 90.0 + float((i * 53) % 90)
		var c: Color = Color("c9a58a") if i % 2 == 0 else Color("b8957c")
		draw_rect(Rect2(x, h * 0.40 - bh, bw, bh + 40.0), c)
		for wx in 3:
			draw_rect(Rect2(x + 14.0 + float(wx) * 34.0, h * 0.40 - bh + 18.0, 18.0, 24.0), Color("8a6a58"))
		x += bw + 6.0
		i += 1
	# stalls with striped awnings
	var cols: Array[Color] = [Color("d9473a"), Color("2f8f6b"), Color("e0a02a"), Color("3a6fb0")]
	var sx: float = 0.0
	var k: int = 0
	var aw: float = w / 5.0
	while sx < w:
		var col: Color = cols[k % cols.size()]
		var top_y: float = h * 0.40
		draw_rect(Rect2(sx + 10.0, top_y + 40.0, aw - 20.0, h * 0.3), Color("5a4332"))
		for st in 8:
			var seg: float = (aw - 20.0) / 8.0
			draw_rect(Rect2(sx + 10.0 + float(st) * seg, top_y, seg, 46.0), col if st % 2 == 0 else Color("f5efe0"))
		for cr in 4:
			draw_rect(Rect2(sx + 24.0 + float(cr) * ((aw - 60.0) / 4.0), top_y + 120.0, 44.0, 36.0), Color("e8a22b") if cr % 2 == 0 else Color("7aa84a"))
		sx += aw
		k += 1
	# hanging bulbs
	for b in 14:
		var bx: float = float(b) * (w / 13.0)
		draw_line(Vector2(bx, h * 0.3), Vector2(bx, h * 0.3 + 28.0 + sin(_t * 1.5 + float(b)) * 2.0), Color("3a2a20"), 2.0)
		draw_circle(Vector2(bx, h * 0.3 + 32.0), 6.0, Color(1.0, 0.9, 0.55, 0.9))
	# wet ground
	_grad(Rect2(0, h * 0.62, w, h * 0.38), Color("6f6a66"), Color("3a3836"))

func _draw_college(w: float, h: float) -> void:
	_grad(Rect2(0, 0, w, h), Color("ccd0d8"), Color("a9b2c4"))
	# ceiling lights
	for l in 5:
		var lx: float = w * (0.1 + 0.2 * float(l))
		draw_colored_polygon(PackedVector2Array([Vector2(lx, 10), Vector2(lx + 150, 10), Vector2(lx + 130, 44), Vector2(lx + 20, 44)]), Color(1, 1, 1, 0.9))
	# windows with bright light
	for wi in 3:
		var wx: float = 30.0 + float(wi) * (w * 0.2)
		_grad(Rect2(wx, h * 0.18, w * 0.16, h * 0.42), Color("ffffff"), Color("d9e8ff"))
		draw_rect(Rect2(wx, h * 0.18, w * 0.16, h * 0.42), Color("8a8f9a"), false, 5.0)
		draw_line(Vector2(wx + w * 0.08, h * 0.18), Vector2(wx + w * 0.08, h * 0.6), Color("8a8f9a"), 4.0)
	# notice board and blackboard
	draw_rect(Rect2(w * 0.68, h * 0.22, w * 0.28, h * 0.3), Color("2f4a44"))
	draw_rect(Rect2(w * 0.68, h * 0.22, w * 0.28, h * 0.3), Color("a98a5a"), false, 6.0)
	for n in 3:
		draw_rect(Rect2(w * 0.64 + float(n) * 30.0, h * 0.2, 22.0, 30.0), Color("f4e9b8"))
	# floor and desks
	_grad(Rect2(0, h * 0.64, w, h * 0.36), Color("9aa4b8"), Color("6d7690"))
	for d in 6:
		var dx: float = float(d) * (w / 5.0) - 30.0
		draw_rect(Rect2(dx, h * 0.66, 190.0, 18.0), Color("4d5f86"))
		draw_rect(Rect2(dx + 10.0, h * 0.66 + 18.0, 8.0, 60.0), Color("3a486a"))
		draw_rect(Rect2(dx + 170.0, h * 0.66 + 18.0, 8.0, 60.0), Color("3a486a"))

func _draw_road(w: float, h: float) -> void:
	_grad(Rect2(0, 0, w, h * 0.5), Color("7e8aa3"), Color("c6c2c6"))
	# shop fronts with signboards and shutters
	var cols: Array[Color] = [Color("2e6fb0"), Color("c0392b"), Color("2f8f6b"), Color("d99a1f"), Color("7d4fa3")]
	var sw: float = w / 5.0
	for s in 5:
		var sx: float = float(s) * sw
		draw_rect(Rect2(sx + 6.0, h * 0.24, sw - 12.0, h * 0.42), Color("8d8479"))
		draw_rect(Rect2(sx + 14.0, h * 0.27, sw - 28.0, 44.0), cols[s])
		draw_rect(Rect2(sx + 24.0, h * 0.27 + 12.0, sw - 48.0, 6.0), Color(1, 1, 1, 0.8))
		draw_rect(Rect2(sx + 20.0, h * 0.27 + 70.0, sw - 40.0, h * 0.25), Color("5b5a60"))
		for g in 6:
			draw_line(Vector2(sx + 20.0, h * 0.27 + 80.0 + float(g) * 22.0), Vector2(sx + sw - 20.0, h * 0.27 + 80.0 + float(g) * 22.0), Color("45444a"), 3.0)
	# overhead wires
	for wy in 3:
		draw_line(Vector2(0, 30.0 + float(wy) * 22.0), Vector2(w, 50.0 + float(wy) * 22.0), Color("2a2a30"), 2.0, true)
	# dark wet road
	_grad(Rect2(0, h * 0.66, w, h * 0.34), Color("4a4a50"), Color("2a2a2e"))
	for dash in 8:
		draw_rect(Rect2(float(dash) * (w / 7.0), h * 0.8, 70.0, 8.0), Color(0.9, 0.85, 0.5, 0.5))
