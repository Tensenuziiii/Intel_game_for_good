extends Control
## Stylised night map of the city, drawn by code: blocks, roads, a ring road and two lakes.
## No real street data is claimed. It only sets the mood for choosing where to go.

var _t := 0.0

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _draw() -> void:
	var s := size
	if s.x < 10.0:
		return
	draw_rect(Rect2(Vector2.ZERO, s), Color("0f1830"))
	# soft glows
	var glows := [
		[Vector2(0.45, 0.6), 0.38, Color(1.0, 0.62, 0.2, 0.07)],
		[Vector2(0.25, 0.3), 0.30, Color(0.25, 0.55, 0.9, 0.07)],
		[Vector2(0.8, 0.3), 0.30, Color(0.2, 0.75, 0.7, 0.06)],
	]
	for g in glows:
		var c: Vector2 = g[0] * s
		for i in 6:
			var k := 1.0 - float(i) / 6.0
			draw_circle(c, s.y * float(g[1]) * k, Color(g[2].r, g[2].g, g[2].b, g[2].a * 0.6))
	# blocks (deterministic)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var cell := 34.0
	var cols := int(s.x / cell) + 1
	var rows := int(s.y / cell) + 1
	for cx in cols:
		for cy in rows:
			if rng.randf() < 0.45:
				continue
			var p := Vector2(cx * cell + 5.0, cy * cell + 5.0)
			var w := cell - 10.0 - rng.randf() * 8.0
			var h := cell - 10.0 - rng.randf() * 8.0
			var a := 0.16 + rng.randf() * 0.16
			draw_rect(Rect2(p, Vector2(w, h)), Color(0.35, 0.47, 0.75, a))
	# lakes
	_blob(Vector2(0.72, 0.43) * s, s.y * 0.07, Color(0.2, 0.75, 0.75, 0.38), 1.0)
	_blob(Vector2(0.18, 0.52) * s, s.y * 0.05, Color(0.2, 0.7, 0.8, 0.30), 2.0)
	# roads
	var road := Color(0.55, 0.65, 0.88, 0.38)
	for k in 7:
		var y0 := (0.08 + 0.14 * k) * s.y
		var pts := PackedVector2Array()
		for i in 25:
			var x := s.x * float(i) / 24.0
			pts.append(Vector2(x, y0 + sin(float(i) * 0.5 + k) * 14.0 + (x / s.x - 0.5) * 30.0 * (k - 3)))
		draw_polyline(pts, road, 2.0, true)
	for k in 8:
		var x0 := (0.06 + 0.125 * k) * s.x
		var pts2 := PackedVector2Array()
		for i in 21:
			var y := s.y * float(i) / 20.0
			pts2.append(Vector2(x0 + sin(float(i) * 0.6 + k * 1.7) * 16.0, y))
		draw_polyline(pts2, road, 2.0, true)
	# ring road + radial main roads
	var centre := s * 0.5
	var ring: PackedVector2Array = PackedVector2Array()
	for i in 97:
		var a := TAU * float(i) / 96.0
		ring.append(centre + Vector2(cos(a) * s.x * 0.40, sin(a) * s.y * 0.40))
	draw_polyline(ring, Color(1.0, 0.7, 0.28, 0.40), 4.0, true)
	for k in 6:
		var a2 := TAU * float(k) / 6.0 + 0.3
		draw_line(centre, centre + Vector2(cos(a2) * s.x * 0.62, sin(a2) * s.y * 0.62), Color(1.0, 0.7, 0.28, 0.20), 3.0, true)
	# label
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(24, s.y - 22), "BENGALURU", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 1, 1, 0.10))
	# vignette
	for i in 8:
		var k2 := float(i) / 8.0
		draw_rect(Rect2(Vector2(-4 + i * 3, -4 + i * 3), s - Vector2(i * 6 - 8, i * 6 - 8)), Color(0.04, 0.06, 0.12, 0.10 * (1.0 - k2)), false, 6.0)

func _blob(c: Vector2, r: float, col: Color, seed_off: float) -> void:
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * float(i) / 28.0
		var rr := r * (1.0 + 0.28 * sin(a * 3.0 + seed_off) + 0.18 * sin(a * 5.0 + seed_off * 2.0))
		pts.append(c + Vector2(cos(a) * rr * 1.5, sin(a) * rr))
	draw_colored_polygon(pts, col)
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color(col.r, col.g, col.b, 0.7), 1.5, true)
