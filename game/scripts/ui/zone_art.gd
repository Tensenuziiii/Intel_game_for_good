extends Control
## A tiny top-down picture for each zone, chosen from words in the zone id.
## Purely decorative: it says what kind of place the zone is, never what to put there.

var zone_id := ""

func _ready() -> void:
	custom_minimum_size = Vector2(0, 54)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var s := size
	var r := Rect2(Vector2.ZERO, s)
	var ground := Color("2a3350")
	var road := Color("3a3d4a")
	var line := Color("c8c4b0")
	draw_rect(r, ground)
	var id := zone_id
	if "courtyard" in id:
		draw_rect(r, Color("5a5d68"))
		for i in 8:
			draw_rect(Rect2(4 + i * (s.x - 8) / 8.0, 6, (s.x - 8) / 8.0 - 3, s.y - 12), Color("6b6e7a"))
		draw_rect(Rect2(s.x - 20, s.y * 0.3, 14, s.y * 0.4), Color("1c1f2a"))
	elif "tank" in id:
		draw_rect(Rect2(s.x * 0.36, s.y * 0.1, s.x * 0.28, s.y * 0.5), Color("4a8fd0"))
		draw_rect(Rect2(s.x * 0.34, s.y * 0.06, s.x * 0.32, 4), Color("2e333d"))
		draw_rect(Rect2(s.x * 0.38, s.y * 0.6, 4, s.y * 0.4), Color("2e333d"))
		draw_rect(Rect2(s.x * 0.6 - 4, s.y * 0.6, 4, s.y * 0.4), Color("2e333d"))
		draw_rect(Rect2(s.x * 0.64, s.y * 0.3, s.x * 0.2, 4), Color("9aa0ac"))
	elif "canteen" in id:
		draw_rect(Rect2(0, 0, s.x, s.y * 0.3), Color("7a5a3a"))
		for i in 4:
			draw_rect(Rect2(10 + i * s.x / 4.2, s.y * 0.5, s.x * 0.16, s.y * 0.14), Color("c9a46a"))
			draw_rect(Rect2(14 + i * s.x / 4.2, s.y * 0.68, 4, s.y * 0.22), Color("3a3027"))
	elif "borewell" in id:
		draw_rect(Rect2(0, s.y * 0.28, s.x, s.y * 0.72), Color("4a3a2e"))
		draw_rect(Rect2(s.x * 0.48, s.y * 0.1, 5, s.y * 0.85), Color("9aa0ac"))
		draw_rect(Rect2(0, s.y * 0.8, s.x, s.y * 0.2), Color("2c4a68"))
	elif "footpath" in id:
		draw_rect(Rect2(0, s.y * 0.62, s.x, s.y * 0.38), road)
		for i in 9:
			draw_rect(Rect2(4 + i * (s.x - 8) / 9.0, 8, (s.x - 8) / 9.0 - 4, s.y * 0.5), Color("6f6a62"))
	elif "gate" in id:
		draw_rect(Rect2(0, s.y * 0.38, s.x, s.y * 0.62), road)
		draw_rect(Rect2(0, 0, s.x, s.y * 0.3), Color("4a4f5c"))
		draw_rect(Rect2(s.x * 0.4, 0, s.x * 0.2, s.y * 0.3), Color("2a3350"))
		for i in 9:
			draw_rect(Rect2(8 + i * s.x / 9.0, s.y * 0.68, 14, 2), line)
	elif "bus" in id:
		draw_rect(Rect2(0, 0, s.x, s.y * 0.6), road)
		draw_rect(Rect2(s.x * 0.3, s.y * 0.66, s.x * 0.4, s.y * 0.1), Color("3d7bd6"))
		draw_rect(Rect2(s.x * 0.32, s.y * 0.76, 3, s.y * 0.2), Color("c8c4b0"))
		draw_rect(Rect2(s.x * 0.68 - 3, s.y * 0.76, 3, s.y * 0.2), Color("c8c4b0"))
	elif "junction" in id:
		draw_rect(Rect2(0, s.y * 0.32, s.x, s.y * 0.36), road)
		draw_rect(Rect2(s.x * 0.42, 0, s.x * 0.16, s.y), road)
		for i in 5:
			draw_rect(Rect2(s.x * 0.42 + 3 + i * 5, s.y * 0.32, 2, s.y * 0.36), line)
	elif "parking" in id:
		draw_rect(r, Color("30343f"))
		for i in 6:
			draw_rect(Rect2(10 + i * (s.x - 20) / 6.0, 8, 2, s.y - 16), line)
		draw_string(ThemeDB.fallback_font, Vector2(s.x * 0.5 - 8, s.y * 0.5 + 10), "P", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 1, 1, 0.5))
	elif "manhole" in id:
		draw_rect(Rect2(0, s.y * 0.22, s.x, s.y * 0.56), road)
		for i in 3:
			var c := Vector2(s.x * (0.2 + 0.3 * i), s.y * 0.5)
			draw_circle(c, 10, Color("14161c"))
			draw_circle(c, 7, Color("5a5f6a"))
	elif "lane" in id and "service" in id or id == "service_lane":
		draw_rect(Rect2(0, s.y * 0.35, s.x, s.y * 0.3), road)
		for i in 8:
			var x := 10.0 + i * s.x / 8.0
			draw_line(Vector2(x, s.y * 0.5), Vector2(x + 14, s.y * 0.5), Color("f2c230"), 2)
	elif "side_lanes" in id:
		draw_rect(Rect2(0, s.y * 0.42, s.x, s.y * 0.16), road)
		for i in 3:
			draw_rect(Rect2(s.x * (0.15 + 0.3 * i), 0, s.x * 0.08, s.y), road)
	elif "road" in id or "street" in id:
		draw_rect(Rect2(0, s.y * 0.2, s.x, s.y * 0.6), road)
		for i in 9:
			draw_rect(Rect2(8 + i * s.x / 9.0, s.y * 0.5 - 1, 14, 2), line)
	elif "vendor" in id or "stalls" in id:
		for i in 5:
			var x := 10.0 + i * (s.x - 20) / 5.0
			draw_rect(Rect2(x, 14, (s.x - 40) / 5.0, 12), [Color("e0574a"), Color("f2b134"), Color("2f9e8f"), Color("e8e2cf"), Color("3d7bd6")][i])
			draw_rect(Rect2(x, 26, (s.x - 40) / 5.0, 12), Color("8a5a35"))
	elif "collection" in id:
		for i in 3:
			draw_rect(Rect2(s.x * (0.2 + 0.25 * i), 14, 26, 28), [Color("2f8f5f"), Color("2f6fb0"), Color("2f8f5f")][i])
			draw_rect(Rect2(s.x * (0.2 + 0.25 * i) - 2, 12, 30, 5), Color("1f1f24"))
	elif "yard" in id:
		draw_rect(r, Color("3a3a30"))
		for i in 10:
			draw_rect(Rect2(6 + i * (s.x - 12) / 10.0, 6, 3, s.y - 12), Color("7a6a50"))
		draw_rect(Rect2(6, 6, s.x - 12, 3), Color("7a6a50"))
	elif "shop" in id:
		for i in 6:
			var x := 6.0 + i * (s.x - 12) / 6.0
			draw_rect(Rect2(x, 8, (s.x - 12) / 6.0 - 4, s.y - 16), [Color("d4a373"), Color("8fb0a2"), Color("c07a63")][i % 3])
			draw_rect(Rect2(x + 3, s.y - 24, (s.x - 12) / 6.0 - 10, 12), Color("ffcf7a"))
	else:
		for i in 4:
			draw_rect(Rect2(10 + i * (s.x - 20) / 4.0, 10, (s.x - 20) / 4.0 - 6, s.y - 20), Color("3a4a6b"))
	draw_rect(r, Color(1, 1, 1, 0.12), false, 1.0)
