extends RefCounted
## Zone Z3: the worn market-street blocks of KR Market (refs 01, 04 and g1). Modular 3-5 storey buildings with a
## plastered front: plinth band, pilasters, floor bands, a shop opening with a rolled shutter and a bilingual sign,
## upper windows with louvred shutters, balconies with grilles, AC boxes, faded paint patches, a parapet and rooftop
## water tanks. Same footprint rules as Street._building: the front is the plane z = 0 facing -Z, the body is 9 m deep
## behind it with a collider, so the layout contracts do not change.
## Budget: building <= 3 k tris (the Batcher merges these boxes into a few draw calls).

const Kit := preload("res://scripts/world/kit.gd")
const Pal := preload("res://scripts/world/palette.gd")

const DEPTH := 9.0
const GF := 4.0         # ground floor height
const STOREY := 3.2
const SHUTTERS: Array[Color] = Pal.SHUTTERS
const SHOP_FRONTS: Array[Color] = [Pal.SHUTTER_GREY, Pal.TARP_BLUE, Pal.RUSTED_IRON, Pal.TIN_SHEET, Pal.AUTO_GREEN]   # rolling-shutter drums: metal and faded paint

## Builds one block into `n` and returns its height.
static func build(n: Node3D, w: float, floors: int, rng: RandomNumberGenerator, col: Color, shop_name: String, kn_name: String) -> float:
	var h := GF + (floors - 1) * STOREY
	Kit.box(n, Vector3(0, h * 0.5, DEPTH * 0.5), Vector3(w, h, DEPTH), col)
	Kit.collider(n, Vector3(0, h * 0.5, DEPTH * 0.5 - 0.5), Vector3(w, h, DEPTH - 1.0))
	Kit.box(n, Vector3(0, 0.45, -0.05), Vector3(w + 0.1, 0.9, 0.12), col.darkened(0.3))               # plinth
	for sx in [-1.0, 1.0]:
		Kit.box(n, Vector3(sx * (w * 0.5 - 0.2), h * 0.5, -0.1), Vector3(0.4, h, 0.22), col.lightened(0.08))   # pilasters
	for f in range(1, floors):
		Kit.box(n, Vector3(0, GF + (f - 1) * STOREY - 0.05, -0.08), Vector3(w, 0.2, 0.2), col.darkened(0.16))  # floor bands
	Kit.box(n, Vector3(0, h + 0.15, -0.14), Vector3(w + 0.4, 0.3, 0.5), col.lightened(0.12))          # cornice
	Kit.box(n, Vector3(0, h - 0.3, -0.1), Vector3(w, 0.34, 0.1), col.lightened(0.28))                  # frieze band under it
	Kit.box(n, Vector3(0, h - 0.3, -0.16), Vector3(w, 0.07, 0.06), col.darkened(0.35))                 # with a dark painted line
	Kit.box(n, Vector3(0, h + 0.6, 0.15), Vector3(w, 0.6, 0.3), col.darkened(0.04))                   # parapet
	# faded paint patches: a darker or lighter rectangle of old plaster
	for i in rng.randi_range(1, 3):
		var pw := rng.randf_range(1.0, 2.4)
		var ph := rng.randf_range(1.0, 2.2)
		Kit.box(n, Vector3(rng.randf_range(-w * 0.35, w * 0.35), rng.randf_range(GF + 0.5, h - 1.0), -0.02), Vector3(pw, ph, 0.02), col.darkened(0.14) if rng.randf() < 0.6 else col.lightened(0.1))
	_shop(n, w, rng, shop_name, kn_name)
	if Settings.quality > 0 and rng.randf() < 0.55:
		_hanging_sign(n, w, rng)
	_upper_floors(n, w, floors, h, rng, col)
	_roof(n, w, h, rng)
	return h

static func _shop(n: Node3D, w: float, rng: RandomNumberGenerator, shop_name: String, kn_name: String) -> void:
	var open_w := w - 1.2
	Kit.box(n, Vector3(0, 1.35, -0.05), Vector3(open_w, 2.5, 0.08), Pal.DEEP_SHADOW)
	Kit.box(n, Vector3(0, 1.3, -0.12), Vector3(open_w - 0.3, 2.2, 0.04), Color("8a6a48"), 0.0, 0.95, 0.12)   # a dim interior: the lit parts are the shelves, the tube light and the goods
	var front: Color = SHOP_FRONTS[rng.randi() % SHOP_FRONTS.size()]
	Kit.box(n, Vector3(0, 2.78, -0.16), Vector3(open_w, 0.42, 0.22), front)                               # rolled-up shutter drum
	for s in 4:
		Kit.box(n, Vector3(0, 2.62 - s * 0.07, -0.28), Vector3(open_w, 0.03, 0.04), front.darkened(0.3))    # slats
	# hanging cloth on a rail under the shutter drum, on two shops out of three
	var seed_w := int(w * 10.0)
	if seed_w % 3 != 0:
		var count := maxi(3, int(open_w / 0.62))
		Kit.box(n, Vector3(0, 2.5, -0.3), Vector3(open_w - 0.1, 0.04, 0.04), Color("2a2d33"))
		for k in count:
			var cx := -open_w * 0.5 + (open_w / count) * (k + 0.5)
			var ch := 0.8 + 0.12 * float((seed_w + k * 5) % 4)
			Kit.box(n, Vector3(cx, 2.5 - ch * 0.5, -0.31), Vector3(open_w / count * 0.8, ch, 0.03), CLOTH[(seed_w + k * 3) % CLOTH.size()])
	var kn: bool = kn_name != ""
	var sign_y := 3.5 if kn else 3.4
	var sign_h := 0.9 if kn else 0.62
	Kit.box(n, Vector3(0, sign_y, -0.18), Vector3(w - 0.5, sign_h, 0.12), SIGN_COLS[absi(hash(shop_name)) % SIGN_COLS.size()])
	if kn:
		Kit.label3d(n, Vector3(0, sign_y + 0.2, -0.26), kn_name, 34, Color("ffe6a8"), PI, 0.011, Kit.kn_font())
		Kit.label3d(n, Vector3(0, sign_y - 0.22, -0.26), shop_name, 26, Color("ffe6a8"), PI, 0.011)
	else:
		Kit.label3d(n, Vector3(0, sign_y, -0.26), shop_name, 36, Color("ffe6a8"), PI, 0.011)
	_shop_details(n, w, open_w, shop_name)

## The small things that make a shop front read as real. Everything is picked from the shop name and width (never from the random
## generator), so the street layout stays exactly as it was. Palette: tools only from palette.gd.
static func _shop_details(n: Node3D, w: float, open_w: float, shop_name: String) -> void:
	var sw := int(w * 10.0)
	var h := absi(hash(shop_name))
	var acc: Array[Color] = Pal.ACCENTS
	# -- inside: three shelves along the back, each with a row of goods (boxes, jars, packets), a tube light above
	Kit.box(n, Vector3(0, 2.5, -0.2), Vector3(open_w * 0.55, 0.05, 0.05), Pal.JASMINE, 0.0, 0.5, 1.1)              # tube light
	var per := maxi(3, int((open_w - 0.6) / 0.5))
	for sh in 3:
		var sy := 0.95 + sh * 0.62
		Kit.box(n, Vector3(0, sy, -0.26), Vector3(open_w - 0.5, 0.04, 0.28), Pal.WEATHERED_WOOD)
		for k in per:
			var gx := -(open_w - 0.9) * 0.5 + (open_w - 0.9) * (k + 0.5) / per
			var kind := (sw + sh * 3 + k * 7 + h) % 5
			var col: Color = acc[(sw + sh * 2 + k * 3) % acc.size()]
			match kind:
				0, 1:
					Kit.box(n, Vector3(gx, sy + 0.13, -0.26), Vector3(0.28, 0.22, 0.2), col)                          # a box or tin
				2:
					Kit.cyl(n, Vector3(gx, sy + 0.14, -0.26), 0.075, 0.24, Pal.JASMINE, -1.0, 8, 0.5)                # a glass jar
					Kit.cyl(n, Vector3(gx, sy + 0.27, -0.26), 0.08, 0.04, Pal.TIN_SHEET, -1.0, 8, 0.4)              # with a lid
				3:
					Kit.box(n, Vector3(gx, sy + 0.1, -0.26), Vector3(0.34, 0.16, 0.2), Pal.GUNNY_SACK)                # a sack of grain
				_:
					Kit.box(n, Vector3(gx, sy + 0.08, -0.26), Vector3(0.18, 0.12, 0.18), Pal.LIMEWASH)               # a small packet
	# -- the counter in front, with a weighing scale and a stool behind it
	Kit.box(n, Vector3(0, 0.45, -0.62), Vector3(open_w - 0.3, 0.9, 0.42), Pal.WEATHERED_WOOD)
	Kit.box(n, Vector3(0, 0.92, -0.62), Vector3(open_w - 0.2, 0.05, 0.5), Pal.DARK_WOOD)
	var sx := open_w * 0.28 * (1.0 if sw % 2 == 0 else -1.0)
	Kit.box(n, Vector3(sx, 1.0, -0.62), Vector3(0.26, 0.1, 0.18), Pal.DEEP_SHADOW)                                     # scale base
	Kit.cyl(n, Vector3(sx, 1.1, -0.62), 0.016, 0.16, Pal.TIN_SHEET, -1.0, 6, 0.4)                                      # its post
	Kit.cyl(n, Vector3(sx, 1.2, -0.62), 0.13, 0.02, Pal.TIN_SHEET, -1.0, 10, 0.35)                                     # and pan
	Kit.box(n, Vector3(-sx * 0.8, 1.01, -0.6), Vector3(0.2, 0.1, 0.14), acc[(sw + 2) % acc.size()])                    # a cash tin or a ledger
	# -- the door jamb: a lemon and chillies hung against the evil eye, and a small shrine
	var jx := open_w * 0.5 - 0.06
	Kit.box(n, Vector3(jx, 2.3, -0.2), Vector3(0.012, 0.42, 0.012), Pal.DEEP_SHADOW)                                   # the string
	Kit.sphere(n, Vector3(jx, 2.08, -0.2), 0.034, Pal.AUTO_YELLOW, 1.0, 6)                                              # a lemon
	for ch in 3:
		Kit.box(n, Vector3(jx - 0.04 + ch * 0.04, 2.03, -0.2), Vector3(0.014, 0.075, 0.014), Pal.TOMATO)              # and chillies
	var lx := -open_w * 0.5 + 0.28
	Kit.box(n, Vector3(lx, 2.05, -0.2), Vector3(0.22, 0.3, 0.02), Pal.DARK_WOOD)                                       # a framed god picture
	Kit.box(n, Vector3(lx, 2.06, -0.215), Vector3(0.17, 0.24, 0.01), Pal.TOMATO.darkened(0.1))
	Kit.box(n, Vector3(lx, 1.88, -0.22), Vector3(0.24, 0.05, 0.05), Pal.MARIGOLD)                                      # a marigold garland under it
	Kit.box(n, Vector3(lx + 0.14, 1.78, -0.22), Vector3(0.008, 0.16, 0.008), Pal.DEEP_SHADOW)                          # an incense stick
	# -- on the wall pillar: the electricity meter and its conduit
	var mx := -(w * 0.5 - 0.2)
	Kit.box(n, Vector3(mx, 1.75, -0.26), Vector3(0.22, 0.3, 0.1), Pal.TIN_SHEET)
	Kit.box(n, Vector3(mx, 1.78, -0.32), Vector3(0.12, 0.12, 0.02), Pal.DEEP_SHADOW)
	Kit.box(n, Vector3(mx, 2.7, -0.24), Vector3(0.03, 1.4, 0.03), Pal.DEEP_SHADOW)
	# -- the pavement in front: a bucket and a broom, a sack by the door, a pot of tulsi (not at every shop)
	var fx := -open_w * 0.5 + 0.2
	if sw % 3 == 0:
		Kit.cyl(n, Vector3(fx, 0.15, -1.05), 0.16, 0.3, Pal.TIN_SHEET, 0.12, 10, 0.4)
		var br := Kit.box(n, Vector3(fx + 0.3, 0.6, -0.95), Vector3(0.04, 1.2, 0.04), Pal.WEATHERED_WOOD)
		br.rotation.z = 0.12
		Kit.box(n, Vector3(fx + 0.34, 0.05, -0.95), Vector3(0.22, 0.1, 0.06), Pal.GUNNY_SACK)
	elif sw % 3 == 1:
		var sk := Kit.sphere(n, Vector3(open_w * 0.5 - 0.35, 0.28, -1.0), 0.3, Pal.GUNNY_SACK, 0.9, 8)
		sk.scale = Vector3(1.0, 0.95, 0.8)
		Kit.sphere(n, Vector3(open_w * 0.5 - 0.35, 0.58, -1.0), 0.09, Pal.GUNNY_SACK.darkened(0.15), 1.0, 6)           # the tied neck
	else:
		Kit.cyl(n, Vector3(fx, 0.14, -1.0), 0.15, 0.28, Pal.RUSTED_IRON, 0.11, 8)                                      # a pot
		Kit.sphere(n, Vector3(fx, 0.38, -1.0), 0.18, Pal.LEAFY, 0.8, 7)                                                # with a tulsi plant
	# -- bananas hung from a hook, on one shop in three
	if sw % 3 == 2:
		var bx := open_w * 0.2
		Kit.box(n, Vector3(bx, 2.3, -0.4), Vector3(0.02, 0.3, 0.02), Pal.DEEP_SHADOW)
		for bn in 5:
			var b := Kit.box(n, Vector3(bx - 0.08 + bn * 0.04, 1.95 - absf(bn - 2.0) * 0.015, -0.4), Vector3(0.04, 0.22, 0.04), Pal.AUTO_YELLOW)
			b.rotation.z = (bn - 2.0) * 0.1
	# -- a chalk price board on the counter, on every other shop (Medium and High only: a label costs a draw call)
	if Settings.quality > 0 and sw % 2 == 0:
		var prices: Array[String] = ["40 / KG", "RS 60", "30 / DOZEN", "RS 25", "50 / KG"]
		var bd := Kit.box(n, Vector3(-sx * 0.1, 1.2, -0.78), Vector3(0.5, 0.34, 0.03), Pal.DEEP_SHADOW)
		bd.rotation.x = -0.25
		var pl := Kit.label3d(n, Vector3(-sx * 0.1, 1.21, -0.80), prices[h % prices.size()], 22, Pal.JASMINE, PI, 0.0075)
		pl.outline_size = 0

## Bold painted signboards and hanging cloth, from the references (red, magenta and blue boards; saris and cloth on rails).
## Chosen from the shop name and width, never from the random generator, so the layout stays exactly as it was.
const SIGN_COLS: Array[Color] = [Pal.SIGNBOARD_RED, Pal.TARP_BLUE, Pal.AUTO_GREEN, Pal.FADED_POSTER, Pal.DARK_WOOD, Pal.SIGNBOARD_RED]
const CLOTH: Array[Color] = Pal.CLOTH

const HANG_TEXT: Array[String] = ["LODGING", "TAILORS", "TEA", "MEDICAL", "SWEETS", "STORES", "HOTEL"]
const HANG_COL: Array[Color] = [Pal.TARP_BLUE, Pal.SIGNBOARD_RED, Pal.MARIGOLD, Pal.AUTO_GREEN]

## A shop sign that sticks out from the wall at right angles, so it reads from along the street (refs 01 and 04).
static func _hanging_sign(n: Node3D, w: float, rng: RandomNumberGenerator) -> void:
	var x := (w * 0.5 - 0.75) * (1.0 if rng.randf() < 0.5 else -1.0)
	var y := GF + 1.3
	var col: Color = HANG_COL[rng.randi() % HANG_COL.size()]
	Kit.box(n, Vector3(x, y + 0.55, -0.45), Vector3(0.06, 0.06, 0.95), Color("2a2d33"))               # bracket
	Kit.box(n, Vector3(x, y, -0.95), Vector3(0.1, 0.85, 1.15), col)                                    # board, edge-on to the wall
	var t: String = HANG_TEXT[rng.randi() % HANG_TEXT.size()]
	for s in [-1.0, 1.0]:
		var l := Kit.label3d(n, Vector3(x + s * 0.07, y, -0.95), t, 26, Color("f4efe0"), s * PI / 2.0, 0.0085)
		l.outline_size = 0

static func _upper_floors(n: Node3D, w: float, floors: int, h: float, rng: RandomNumberGenerator, col: Color) -> void:
	var cols := maxi(2, int((w - 1.0) / 1.9))
	for f in range(1, floors):
		var y := GF + (f - 1) * STOREY + STOREY * 0.5 + 0.1
		for c in cols:
			var wx := -w * 0.5 + (w / cols) * (c + 0.5)
			Kit.box(n, Vector3(wx, y, -0.06), Vector3(1.0, 1.45, 0.12), Color("33291f"))                  # frame
			# arched head over the window: a ring of seven stone blocks (voussoirs), lighter than the wall
			var trim := col.lightened(0.3)
			for k in 7:
				var a := PI * (k + 0.5) / 7.0
				var blk := Kit.box(n, Vector3(wx + cos(a) * 0.56, y + 0.72 + sin(a) * 0.38, -0.1), Vector3(0.22, 0.16, 0.12), trim)
				blk.rotation.z = a - PI * 0.5
			Kit.box(n, Vector3(wx, y - 0.78, -0.12), Vector3(1.25, 0.07, 0.22), trim)                      # stone sill
			var lit := rng.randf() < 0.35
			Kit.box(n, Vector3(wx, y, -0.12), Vector3(0.8, 1.25, 0.04), Color("ffcf7a") if lit else Color("3a4b66"), 0.0, 0.3, 0.7 if lit else 0.0)
			if rng.randf() < 0.65:   # louvred shutters either side
				var sc: Color = SHUTTERS[rng.randi() % SHUTTERS.size()]
				for sx in [-0.66, 0.66]:
					Kit.box(n, Vector3(wx + sx, y, -0.15), Vector3(0.38, 1.42, 0.05), sc)
					for l in 4:
						Kit.box(n, Vector3(wx + sx, y - 0.5 + l * 0.33, -0.19), Vector3(0.34, 0.03, 0.03), sc.darkened(0.35))
			var r := rng.randf()
			if r < 0.4:   # balcony with an iron grille
				Kit.box(n, Vector3(wx, y - 0.78, -0.45), Vector3(1.5, 0.1, 0.8), col.darkened(0.25))
				for cs in [-0.62, 0.62]:   # carved corbels under the slab: a stepped bracket at each end
					Kit.box(n, Vector3(wx + cs, y - 0.93, -0.3), Vector3(0.14, 0.2, 0.5), col.darkened(0.3))
					Kit.box(n, Vector3(wx + cs, y - 1.07, -0.2), Vector3(0.14, 0.1, 0.28), col.darkened(0.3))
				for k in 6:
					Kit.box(n, Vector3(wx - 0.65 + k * 0.26, y - 0.32, -0.83), Vector3(0.035, 0.85, 0.035), Color("2a2d33"))
				Kit.box(n, Vector3(wx, y + 0.1, -0.83), Vector3(1.5, 0.05, 0.05), Color("2a2d33"))
				if rng.randf() < 0.5:
					Kit.sphere(n, Vector3(wx + 0.45, y - 0.55, -0.55), 0.17, Color("4f9a45"), 0.8, 6)            # a pot plant
			elif r < 0.62:   # window air-conditioner
				Kit.box(n, Vector3(wx + 0.55, y - 0.35, -0.3), Vector3(0.6, 0.45, 0.4), Color("c9ced6"))
			elif r < 0.72:   # washing on a line
				Kit.box(n, Vector3(wx, y - 0.5, -0.4), Vector3(0.5, 0.7, 0.02), [Color("e0574a"), Color("f2b134"), Color("e8e2cf"), Color("3d7bd6")][rng.randi() % 4])

static func _roof(n: Node3D, w: float, h: float, rng: RandomNumberGenerator) -> void:
	for i in rng.randi_range(1, 2):   # blue water tanks on stands
		var tx := rng.randf_range(-w * 0.3, w * 0.3)
		Kit.cyl(n, Vector3(tx, h + 1.35, 3.2 + i * 1.9), 0.62, 1.05, Color("2a6fb0"), -1.0, 10)
		Kit.box(n, Vector3(tx, h + 0.85, 3.2 + i * 1.9), Vector3(1.0, 0.5, 1.0), Color("6a6862"))
	if rng.randf() < 0.6:
		Kit.box(n, Vector3(rng.randf_range(-w * 0.3, w * 0.3), h + 1.1, 6.5), Vector3(1.5, 1.2, 1.6), Color("8a8780"))   # stair head
	if rng.randf() < 0.5:
		Kit.cyl(n, Vector3(rng.randf_range(-w * 0.4, w * 0.4), h + 1.8, 1.0), 0.03, 2.6, Color("30343c"), -1.0, 5)       # antenna

## A lean-to stall against a wall: two poles, a sloping corrugated roof (blue, teal or grey), and a few crates under it.
## `pos` is the wall end of the stall; `yaw` turns the open front toward the street.
static func lean_to(parent: Node3D, pos: Vector3, yaw: float, w: float, rng: RandomNumberGenerator) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = yaw
	parent.add_child(n)
	var roof_col: Color = [Color("2f6fb0"), Color("2a8f8a"), Color("7a7e86"), Color("3d7bd6")][rng.randi() % 4]
	for sx in [-1.0, 1.0]:
		Kit.cyl(n, Vector3(sx * (w * 0.5 - 0.1), 1.2, -1.6), 0.04, 2.4, Color("4a4038"), -1.0, 5)
	var roof := Kit.box(n, Vector3(0, 2.55, -0.8), Vector3(w, 0.06, 2.0), roof_col)
	roof.rotation.x = 0.2                                              # slopes down toward the street
	for s in 6:
		Kit.box(n, Vector3(-w * 0.5 + (s + 0.5) * w / 6.0, 2.5, -0.8), Vector3(0.04, 0.05, 2.0), roof_col.darkened(0.25)).rotation.x = 0.2
	for i in 3:
		Kit.box(n, Vector3(-w * 0.3 + i * w * 0.3, 0.3, -0.4), Vector3(0.55, 0.38, 0.42), [Color("8a5a35"), Color("a06b3c"), Color("c9a063")][i])
	Kit.collider(n, Vector3(0, 0.4, -0.4), Vector3(w, 0.8, 0.8))
