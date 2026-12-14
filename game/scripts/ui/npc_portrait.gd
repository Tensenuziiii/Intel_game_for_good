extends Control
## A 2D bust of a citizen, drawn by code from the same `look` dictionary the 3D person uses
## (skin, hair, hair_style, top, bottom, outfit, accessories, female, stocky).
## No image files. Idles (breathes, blinks) and moves its mouth while `talking` is true.
## Design space is 460 x 620; the control scales it to whatever size it is given.

const DESIGN := Vector2(460.0, 620.0)
const CX: float = 230.0

var look: Dictionary = {}
var talking: bool = false
var thinking: bool = false

var _t: float = 0.0
var _blink_in: float = 2.5
var _blink: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false

func _process(delta: float) -> void:
	_t += delta
	_blink_in -= delta
	if _blink_in <= 0.0:
		_blink = 0.14
		_blink_in = randf_range(2.2, 4.8)
	if _blink > 0.0:
		_blink -= delta
	queue_redraw()

# ---- helpers ------------------------------------------------------------------------
func _ell(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 40:
		var a: float = TAU * float(i) / 40.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)
	pts.append(pts[0])
	draw_polyline(pts, col, 1.5, true)

func _poly(pts: PackedVector2Array, col: Color) -> void:
	draw_colored_polygon(pts, col)
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, col, 1.5, true)

func _arc_top(c: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 21:
		var a: float = PI + PI * float(i) / 20.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts

func _shade(col: Color, f: float) -> Color:
	return Color(clampf(col.r * f, 0.0, 1.0), clampf(col.g * f, 0.0, 1.0), clampf(col.b * f, 0.0, 1.0), col.a)

# ---- drawing ------------------------------------------------------------------------
func _draw() -> void:
	var s: float = minf(size.x / DESIGN.x, size.y / DESIGN.y)
	var bob: float = sin(_t * 1.8) * 3.0
	if talking:
		bob += sin(_t * 9.0) * 1.5
	draw_set_transform(Vector2((size.x - DESIGN.x * s) * 0.5, size.y - DESIGN.y * s + bob * s), 0.0, Vector2(s, s))

	var skin: Color = look.get("skin", Color("b07850"))
	var hair: Color = look.get("hair", Color("1e1612"))
	var top: Color = look.get("top", Color("4f7fb8"))
	var bottom: Color = look.get("bottom", Color("2c3350"))
	var outfit: String = look.get("outfit", "shirt")
	var style: String = look.get("hair_style", "short")
	var acc: Array = look.get("accessories", [])
	var female: bool = look.get("female", false)
	var stocky: bool = look.get("stocky", false)

	var head_c := Vector2(CX, 140.0)
	var rx: float = 76.0 if female else 80.0
	var ry: float = 90.0
	if stocky:
		rx += 6.0
	var body_rx: float = 190.0 if not stocky else 215.0
	var skin_dark: Color = _shade(skin, 0.82)

	# --- behind the head: long hair, headscarf ---
	if style == "long":
		_ell(Vector2(CX, 200.0), rx + 22.0, 150.0, hair)
	if "headscarf" in acc:
		_ell(Vector2(CX, 150.0), rx + 22.0, ry + 24.0, Color("2a9d8f"))

	# --- body ---
	_ell(Vector2(CX, 500.0), body_rx, 235.0, skin if outfit == "vest_tee" else top)
	match outfit:
		"shirt", "jacket", "lungi":
			var collar: Color = _shade(top, 1.25)
			_poly(PackedVector2Array([Vector2(CX - 40, 262), Vector2(CX - 6, 262), Vector2(CX - 4, 318), Vector2(CX - 58, 290)]), collar)
			_poly(PackedVector2Array([Vector2(CX + 40, 262), Vector2(CX + 6, 262), Vector2(CX + 4, 318), Vector2(CX + 58, 290)]), collar)
			_poly(PackedVector2Array([Vector2(CX - 30, 262), Vector2(CX + 30, 262), Vector2(CX, 312)]), skin_dark)
		"kurta":
			_ell(Vector2(CX, 272.0), 40.0, 26.0, skin_dark)
			draw_line(Vector2(CX, 296), Vector2(CX, 620), _shade(top, 1.3), 4.0, true)
			for i in 4:
				draw_circle(Vector2(CX + 10, 320.0 + float(i) * 44.0), 4.0, _shade(top, 1.4))
		"saree":
			_ell(Vector2(CX, 272.0), 42.0, 26.0, skin_dark)
			_poly(PackedVector2Array([Vector2(CX - 150, 330), Vector2(CX - 70, 285), Vector2(CX + 190, 620), Vector2(CX + 40, 620)]), bottom)
			draw_line(Vector2(CX - 70, 290), Vector2(CX + 190, 620), Color("e8c24a"), 5.0, true)
		"vest_tee":
			_poly(PackedVector2Array([Vector2(CX - 110, 440), Vector2(CX - 62, 292), Vector2(CX - 34, 296), Vector2(CX, 345), Vector2(CX + 34, 296), Vector2(CX + 62, 292), Vector2(CX + 110, 440), Vector2(CX + 150, 620), Vector2(CX - 150, 620)]), top)

	# --- accessories on the body ---
	for a in acc:
		match str(a):
			"hivis":
				_poly(PackedVector2Array([Vector2(CX - 120, 360), Vector2(CX - 60, 280), Vector2(CX + 60, 280), Vector2(CX + 120, 360), Vector2(CX + 150, 620), Vector2(CX - 150, 620)]), Color("f08a1d"))
				draw_rect(Rect2(CX - 110, 470, 220, 22), Color("e8f0c0"))
			"apron":
				_poly(PackedVector2Array([Vector2(CX - 70, 330), Vector2(CX + 70, 330), Vector2(CX + 100, 620), Vector2(CX - 100, 620)]), Color("e9e3d2"))
			"scarf":
				_ell(Vector2(CX, 292.0), 70.0, 22.0, Color("d94f3d"))
			"towel":
				_poly(PackedVector2Array([Vector2(CX + 50, 280), Vector2(CX + 130, 310), Vector2(CX + 150, 500), Vector2(CX + 100, 500)]), Color("e8e0cf"))
			"dupatta":
				_poly(PackedVector2Array([Vector2(CX - 150, 330), Vector2(CX - 70, 290), Vector2(CX + 70, 290), Vector2(CX + 150, 330), Vector2(CX + 120, 365), Vector2(CX - 120, 365)]), Color("e07aa0"))
			"bag":
				draw_line(Vector2(CX - 120, 330), Vector2(CX + 130, 620), Color("8a4a1c"), 14.0, true)
			"lanyard":
				draw_line(Vector2(CX - 24, 275), Vector2(CX - 4, 440), Color("2aa6e0"), 6.0, true)
				draw_line(Vector2(CX + 24, 275), Vector2(CX + 4, 440), Color("2aa6e0"), 6.0, true)
				draw_rect(Rect2(CX - 22, 440, 44, 58), Color("ffffff"))
				draw_rect(Rect2(CX - 22, 440, 44, 14), Color("2aa6e0"))
			"garland":
				for i in 13:
					var a2: float = 0.15 * PI + 0.7 * PI * float(i) / 12.0
					draw_circle(Vector2(CX + cos(a2) * 62.0, 262.0 + sin(a2) * 70.0), 9.0, Color("ff9a1f") if i % 2 == 0 else Color("ffd34a"))

	# --- neck, ears, head ---
	draw_rect(Rect2(CX - 34, 205, 68, 80), skin_dark)
	for sx in [-1.0, 1.0]:
		_ell(Vector2(CX + float(sx) * (rx + 2.0), 150.0), 15.0, 24.0, skin)
	_ell(head_c, rx, ry, skin)

	# --- face ---
	var talk_open: float = 0.0
	if talking:
		talk_open = (sin(_t * 14.0) * 0.5 + 0.5) * 0.9 + 0.1
	var look_up: float = -4.0 if thinking else 0.0
	for sx in [-1.0, 1.0]:
		var ex: float = CX + float(sx) * 32.0
		if _blink > 0.0:
			draw_line(Vector2(ex - 15, 152), Vector2(ex + 15, 152), Color("1a1410"), 3.0, true)
		else:
			_ell(Vector2(ex, 150.0), 15.0, 12.0, Color("fbfaf6"))
			_ell(Vector2(ex, 150.0 + look_up), 8.0, 8.0, Color("2a1a12"))
			draw_circle(Vector2(ex - 3, 147.0 + look_up), 2.5, Color("ffffff"))
		var brow_col: Color = hair if hair.get_luminance() < 0.6 else Color("3a3028")
		var lift: float = -6.0 if thinking else 0.0
		draw_polyline(PackedVector2Array([Vector2(ex - 17, 126 + lift), Vector2(ex, 120 + lift), Vector2(ex + 17, 126 + lift)]), brow_col, 5.0, true)
	draw_line(Vector2(CX, 160), Vector2(CX - 5, 184), skin_dark, 3.0, true)
	draw_line(Vector2(CX - 5, 184), Vector2(CX + 5, 186), skin_dark, 3.0, true)
	if talking and talk_open > 0.25:
		_ell(Vector2(CX, 212.0), 16.0, 4.0 + 12.0 * talk_open, Color("5a1a1a"))
	else:
		draw_arc(Vector2(CX, 204.0), 20.0, 0.25 * PI, 0.75 * PI, 12, Color("7a2a24"), 4.0, true)
	if female:
		_ell(Vector2(CX - 52, 190.0), 14.0, 8.0, Color(1.0, 0.45, 0.4, 0.18))
		_ell(Vector2(CX + 52, 190.0), 14.0, 8.0, Color(1.0, 0.45, 0.4, 0.18))

	# --- hair in front ---
	var fringe := PackedVector2Array([Vector2(CX + 74, 124), Vector2(CX + 42, 100), Vector2(CX + 12, 112), Vector2(CX - 20, 98), Vector2(CX - 52, 110), Vector2(CX - 74, 126)])
	match style:
		"short", "bun", "long":
			var cap := _arc_top(Vector2(CX, 138.0), rx + 5.0, ry + 8.0)
			cap.append_array(fringe)
			_poly(cap, hair)
			if style == "bun":
				_ell(Vector2(CX, 38.0), 34.0, 30.0, hair)
			if style == "long":
				for sx in [-1.0, 1.0]:
					draw_rect(Rect2(CX + float(sx) * (rx + 2.0) - 14.0, 130, 28, 120), hair)
		"cap":
			var dome := _arc_top(Vector2(CX, 128.0), rx + 12.0, ry + 4.0)
			dome.append(Vector2(CX + rx + 12.0, 126))
			dome.append(Vector2(CX - rx - 12.0, 126))
			_poly(dome, Color("d8d2c0"))
			_poly(PackedVector2Array([Vector2(CX - 90, 118), Vector2(CX + 90, 118), Vector2(CX + 120, 136), Vector2(CX - 120, 136)]), Color("b9b39f"))
			_poly(PackedVector2Array([Vector2(CX - rx - 4.0, 130), Vector2(CX - rx + 14.0, 130), Vector2(CX - rx + 10.0, 168), Vector2(CX - rx - 6.0, 160)]), hair)
			_poly(PackedVector2Array([Vector2(CX + rx + 4.0, 130), Vector2(CX + rx - 14.0, 130), Vector2(CX + rx - 10.0, 168), Vector2(CX + rx + 6.0, 160)]), hair)
		"turban":
			var wrap := _arc_top(Vector2(CX, 128.0), rx + 16.0, ry + 14.0)
			wrap.append(Vector2(CX + rx + 16.0, 128))
			wrap.append(Vector2(CX - rx - 16.0, 128))
			_poly(wrap, Color("e8e2d0"))
			draw_arc(Vector2(CX, 128.0), rx + 4.0, PI + 0.2, TAU - 0.2, 20, Color("c8c2b0"), 5.0, true)
		"bald":
			_ell(Vector2(CX - rx + 4.0, 140.0), 9.0, 28.0, hair)
			_ell(Vector2(CX + rx - 4.0, 140.0), 9.0, 28.0, hair)
	if "headscarf" in acc:
		var hood := _arc_top(Vector2(CX, 140.0), rx + 18.0, ry + 20.0)
		hood.append_array(PackedVector2Array([Vector2(CX + 62, 112), Vector2(CX + 30, 100), Vector2(CX, 108), Vector2(CX - 30, 100), Vector2(CX - 62, 112)]))
		_poly(hood, Color("2a9d8f"))

	# --- accessories on the face ---
	for a in acc:
		match str(a):
			"glasses":
				for sx in [-1.0, 1.0]:
					draw_arc(Vector2(CX + float(sx) * 32.0, 150.0), 21.0, 0.0, TAU, 28, Color("1a1a1a"), 4.0, true)
				draw_line(Vector2(CX - 11, 148), Vector2(CX + 11, 148), Color("1a1a1a"), 4.0, true)
			"moustache":
				_poly(PackedVector2Array([Vector2(CX - 36, 196), Vector2(CX - 8, 188), Vector2(CX, 192), Vector2(CX + 8, 188), Vector2(CX + 36, 196), Vector2(CX + 22, 204), Vector2(CX, 198), Vector2(CX - 22, 204)]), hair if hair.get_luminance() < 0.6 else Color("3a3028"))
			"bindi":
				draw_circle(Vector2(CX, 118), 5.0, Color("c01818"))
			"gajra":
				for i in 7:
					draw_circle(Vector2(CX - 60.0 + 20.0 * float(i), 96.0 + absf(float(i) - 3.0) * 4.0), 8.0, Color("fffaf0"))

	if thinking:
		var bx: float = 370.0
		var by: float = 56.0
		_ell(Vector2(bx, by), 54.0, 32.0, Color(1, 1, 1, 0.92))
		for i in 3:
			var k: float = (sin(_t * 5.0 - float(i) * 0.9) * 0.5 + 0.5)
			draw_circle(Vector2(bx - 26.0 + 26.0 * float(i), by), 6.0 + 3.0 * k, Color("26324f"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
