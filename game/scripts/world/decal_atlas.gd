extends RefCounted
## One small generated texture holding the street's "stuck-on" details: trampled petals, an oil/water stain,
## and two paper posters (colour blocks only: no text, no brands). Made in code, so there is nothing to license.
## Layout: 256x256, four 128x128 tiles. Tile index = col + row * 2.

const PETALS := 0
const STAIN := 1
const POSTER_A := 2
const POSTER_B := 3

static var _tex: ImageTexture = null

static func texture() -> ImageTexture:
	if _tex != null:
		return _tex
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_petals(img, 0, 0)
	_stain(img, 128, 0)
	_poster(img, 0, 128, Color("e8c25a"), Color("b3392b"), Color("f4efe0"), 3)
	_poster(img, 128, 128, Color("7aa0c8"), Color("2c3e66"), Color("f4efe0"), 8)
	img.generate_mipmaps()
	_tex = ImageTexture.create_from_image(img)
	return _tex

## UV rectangle (Rect2) of a tile.
static func uv(tile: int) -> Rect2:
	return Rect2(Vector2((tile % 2) * 0.5, int(tile * 0.5) * 0.5), Vector2(0.5, 0.5))

static func _petals(img: Image, ox: int, oy: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var cols: Array[Color] = [Color("ff9a1f"), Color("ffd23f"), Color("fffaf0"), Color("e8467c"), Color("ff9a1f")]
	for k in 60:
		var c := Vector2(rng.randf_range(10.0, 118.0), rng.randf_range(10.0, 118.0))
		var col: Color = cols[rng.randi() % cols.size()]
		col.a = 0.95
		_ellipse(img, ox + int(c.x), oy + int(c.y), 5.0, 2.4, rng.randf() * PI, col)

static func _ellipse(img: Image, cx: int, cy: int, rx: float, ry: float, ang: float, col: Color) -> void:
	var ca := cos(ang)
	var sa := sin(ang)
	for dy in range(-7, 8):
		for dx in range(-7, 8):
			var u := dx * ca + dy * sa
			var v := -dx * sa + dy * ca
			if (u / rx) * (u / rx) + (v / ry) * (v / ry) <= 1.0:
				var x := cx + dx
				var y := cy + dy
				if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
					img.set_pixel(x, y, col)

static func _stain(img: Image, ox: int, oy: int) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.05
	for y in 128:
		for x in 128:
			var d := Vector2(x - 64.0, y - 64.0).length() / 60.0
			var v := 1.0 - d + noise.get_noise_2d(x, y) * 0.45
			var a := clampf(v * 2.0, 0.0, 1.0) * 0.55
			if a > 0.01:
				img.set_pixel(ox + x, oy + y, Color(0.05, 0.05, 0.06, a))

## A faded poster on a transparent square: torn edge, a header bar, a block and a few lines.
static func _poster(img: Image, ox: int, oy: int, base: Color, bar: Color, block: Color, seed_i: int) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = seed_i
	noise.frequency = 0.12
	var faded := base.lerp(Color(0.8, 0.78, 0.72), 0.25)
	for y in range(8, 120):
		for x in range(24, 104):
			var e := minf(minf(x - 24.0, 103.0 - x), minf(y - 8.0, 119.0 - y))
			if e + noise.get_noise_2d(x, y) * 7.0 < 0.0:
				continue   # torn away
			var c := faded
			if y < 34:
				c = bar.lerp(Color(0.8, 0.78, 0.72), 0.2)
			elif y > 50 and y < 84 and x > 38 and x < 90:
				c = block
			elif y > 92 and y < 96 and x > 34 and x < 94:
				c = bar
			elif y > 102 and y < 105 and x > 34 and x < 80:
				c = bar
			img.set_pixel(ox + x, oy + y, c)
