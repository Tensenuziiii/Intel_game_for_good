extends RefCounted
## Zone Z3: the worn market-street blocks of KR Market (refs 01, 04 and g1). Modular 3-5 storey buildings with a
## plastered front: plinth band, pilasters, floor bands, a shop opening with a rolled shutter and a bilingual sign,
## upper windows with louvred shutters, balconies with grilles, AC boxes, faded paint patches, a parapet and rooftop
## water tanks. Same footprint rules as Street._building: the front is the plane z = 0 facing -Z, the body is 9 m deep
## behind it with a collider, so the layout contracts do not change.
## Budget: building <= 3 k tris (the Batcher merges these boxes into a few draw calls).

const Kit := preload("res://scripts/world/kit.gd")

const DEPTH := 9.0
const GF := 4.0         # ground floor height
const STOREY := 3.2
const SHUTTERS: Array[Color] = [Color("3f7a52"), Color("2f5f8a"), Color("7a4a32"), Color("8a2f2a"), Color("5a6a3a")]
const SHOP_FRONTS: Array[Color] = [Color("3d7bd6"), Color("c0453a"), Color("2f9e8f"), Color("7d4fa3"), Color("d8a02a")]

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
	Kit.box(n, Vector3(0, 1.35, -0.05), Vector3(open_w, 2.5, 0.08), Color("1d1a18"))
	Kit.box(n, Vector3(0, 1.3, -0.12), Vector3(open_w - 0.3, 2.2, 0.04), Color("ffcf7a"), 0.0, 0.9, 0.55)   # warm light from inside
	var front: Color = SHOP_FRONTS[rng.randi() % SHOP_FRONTS.size()]
	Kit.box(n, Vector3(0, 2.78, -0.16), Vector3(open_w, 0.42, 0.22), front)                               # rolled-up shutter drum
	for s in 4:
		Kit.box(n, Vector3(0, 2.62 - s * 0.07, -0.28), Vector3(open_w, 0.03, 0.04), front.darkened(0.3))    # slats
	for i in 3:
		Kit.box(n, Vector3(-open_w * 0.4 + i * open_w * 0.4, 0.7 + i * 0.1, -0.2), Vector3(open_w * 0.3, 0.5 + i * 0.1, 0.25), [Color("d9a441"), Color("c44a3a"), Color("5aa84a")][i], 0.0, 0.9)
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

## Bold painted signboards and hanging cloth, from the references (red, magenta and blue boards; saris and cloth on rails).
## Chosen from the shop name and width, never from the random generator, so the layout stays exactly as it was.
const SIGN_COLS: Array[Color] = [Color("a8242f"), Color("b02a63"), Color("1f5f8f"), Color("2a6a4a"), Color("7a2a1f"), Color("1f2430")]
const CLOTH: Array[Color] = [Color("e8c63a"), Color("2fa8a0"), Color("d9487a"), Color("c8402f"), Color("f4efe0"), Color("6a5ab0"), Color("e58a2a")]

const HANG_TEXT: Array[String] = ["LODGING", "TAILORS", "TEA", "MEDICAL", "SWEETS", "STORES", "HOTEL"]
const HANG_COL: Array[Color] = [Color("2f6fb0"), Color("c0453a"), Color("e0a010"), Color("2f9e8f")]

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
