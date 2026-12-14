extends RefCounted
## Zone Z1: the heritage gate of KR Market, in the flat, chunky POLYGON-City style but with the real proportions of
## `docs/refs/kr_market/03_heritage_gate.jpg`: a symmetrical red-brick facade with white stone bands, twin towers
## with tiled pyramid roofs and finials, a round-arched entrance under a Kannada board and an English panel, a clock
## in a curved gable, arched windows, a candy-striped flag pole and notice boards.
## Everything here is visual. Colliders for the walkable gate (the two wall blocks and the 3.6 m passage) stay in
## krm_world.gd so the gameplay contracts do not depend on this file.
##
## Scale checks (m): storey 3.2-4.6, entrance 3.6 wide x 4.4 high, person 1.65, auto 2.6 long.
## Budget: hero <= 15 k tris. Measured in docs/geo/z1_notes.md.
##
## Coordinates: +X faces the plaza, the facade front plane is x = gx and the building goes back toward -X.
## Outlines are 2D polygons in (z, y) extruded along x.

const Kit := preload("res://scripts/world/kit.gd")

const BRICK := Color("a8443a")
const BRICK_DARK := Color("93392f")
const STONE := Color("c9c1b0")
const TILE := Color("a5573a")
const TEAL := Color("4f7a3e")
const BLUE_SIGN := Color("3f5f7a")
const GLASS := Color("34414f")
const IRON := Color("2e333d")

const HALF := 4.5           # half width of the centre block
const TOWER_OUT := 9.0      # outer edge of each tower
const H_GF := 4.6           # ground floor
const H_1F := 7.8           # top of the first floor
const H_TOP := 11.0         # eave line
const ARCH_R := 1.8
const ARCH_SPRING := 2.6

static var _mats: Dictionary = {}

static func _mat(c: Color) -> StandardMaterial3D:
	var key := c.to_html(true)
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.92
	m.metallic_specular = 0.2
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[key] = m
	return m

# ---- geometry helpers ------------------------------------------------------------------------------------------------
## Extrudes a 2D outline (u = z, v = y) along x from `x_front` back by `depth`. Returns the mesh instance.
static func slab(parent: Node, outline: PackedVector2Array, x_front: float, depth: float, col: Color) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := Geometry2D.triangulate_polygon(outline)
	var xb := x_front - depth
	for i in range(0, tris.size(), 3):
		for k in 3:
			var p := outline[tris[i + k]]
			st.set_normal(Vector3.RIGHT)
			st.add_vertex(Vector3(x_front, p.y, p.x))
		for k in 3:
			var p2 := outline[tris[i + k]]
			st.set_normal(Vector3.LEFT)
			st.add_vertex(Vector3(xb, p2.y, p2.x))
	var area := 0.0
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		area += a.x * b.y - b.x * a.y
	var flip := 1.0 if area > 0.0 else -1.0
	for i in outline.size():
		var a2 := outline[i]
		var b2 := outline[(i + 1) % outline.size()]
		var e := b2 - a2
		if e.length() < 0.0001:
			continue
		var n := Vector3(0.0, -e.x, e.y).normalized() * flip   # outward in the (z, y) plane
		st.set_normal(n)
		st.add_vertex(Vector3(x_front, a2.y, a2.x))
		st.add_vertex(Vector3(x_front, b2.y, b2.x))
		st.add_vertex(Vector3(xb, b2.y, b2.x))
		st.add_vertex(Vector3(x_front, a2.y, a2.x))
		st.add_vertex(Vector3(xb, b2.y, b2.x))
		st.add_vertex(Vector3(xb, a2.y, a2.x))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat(col)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

static func arc(cz: float, cy: float, r: float, a0: float, a1: float, steps: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(steps + 1):
		var a := lerpf(a0, a1, float(i) / steps)
		pts.append(Vector2(cz + r * cos(a), cy + r * sin(a)))
	return pts

## A four-sided pyramid (tiled roof) with a flat base at y0.
static func pyramid(parent: Node, cx: float, cz: float, wx: float, wz: float, y0: float, h: float, col: Color) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var apex := Vector3(cx, y0 + h, cz)
	var c := [Vector3(cx - wx * 0.5, y0, cz - wz * 0.5), Vector3(cx + wx * 0.5, y0, cz - wz * 0.5), Vector3(cx + wx * 0.5, y0, cz + wz * 0.5), Vector3(cx - wx * 0.5, y0, cz + wz * 0.5)]
	for i in 4:
		var a: Vector3 = c[i]
		var b: Vector3 = c[(i + 1) % 4]
		var n := (b - a).cross(apex - a).normalized()
		st.set_normal(n)
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(apex)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat(col)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

## A half-pipe roof: semicircular profile (radius r) running along x from x0 to x1, base at y.
static func barrel(parent: Node, x0: float, x1: float, cz: float, r: float, y: float, col: Color) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := arc(cz, y, r, 0.0, PI, 10)
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var m := (a + b) * 0.5 - Vector2(cz, y)
		var n := Vector3(0.0, m.y, m.x).normalized()
		st.set_normal(n)
		for v in [Vector3(x0, a.y, a.x), Vector3(x1, a.y, a.x), Vector3(x1, b.y, b.x), Vector3(x0, a.y, a.x), Vector3(x1, b.y, b.x), Vector3(x0, b.y, b.x)]:
			st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat(col)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

static func arched_window(parent: Node, gx: float, z: float, y0: float, w: float, h: float, wall: bool = true) -> void:
	var hw := w * 0.5
	var yt := y0 + h - hw
	var outer := PackedVector2Array([Vector2(z - hw - 0.22, y0 - 0.15), Vector2(z + hw + 0.22, y0 - 0.15), Vector2(z + hw + 0.22, yt)])
	outer.append_array(arc(z, yt, hw + 0.22, 0.0, PI, 8))
	outer.append(Vector2(z - hw - 0.22, yt))
	slab(parent, outer, gx + 0.1, 0.2, STONE)
	var inner := PackedVector2Array([Vector2(z - hw, y0), Vector2(z + hw, y0), Vector2(z + hw, yt)])
	inner.append_array(arc(z, yt, hw, 0.0, PI, 8))
	inner.append(Vector2(z - hw, yt))
	slab(parent, inner, gx + 0.13, 0.12, GLASS)
	# a mullion and a transom so it reads as a glazed, barred window
	Kit.box(parent, Vector3(gx + 0.17, y0 + h * 0.5 - hw * 0.5, z), Vector3(0.05, h - hw, 0.07), STONE)
	Kit.box(parent, Vector3(gx + 0.17, y0 + (h - hw) * 0.55, z), Vector3(0.05, 0.07, w), STONE)

static func square_window(parent: Node, gx: float, z: float, y0: float, w: float, h: float) -> void:
	Kit.box(parent, Vector3(gx + 0.08, y0 + h * 0.5, z), Vector3(0.18, h + 0.3, w + 0.3), STONE)
	Kit.box(parent, Vector3(gx + 0.15, y0 + h * 0.5, z), Vector3(0.06, h, w), GLASS)
	for i in 4:
		Kit.box(parent, Vector3(gx + 0.2, y0 + h * 0.5, z - w * 0.5 + (i + 0.5) * w / 4.0), Vector3(0.04, h, 0.04), IRON)

static func board(parent: Node, pos: Vector3, size: Vector2, col: Color, text: String, font_size: int, txt_col: Color, font: Font = null, pixel: float = 0.01) -> void:
	Kit.box(parent, pos, Vector3(0.14, size.y, size.x), col)
	var l := Kit.label3d(parent, pos + Vector3(0.09, 0.0, 0.0), text, font_size, txt_col, PI / 2.0, pixel, font)
	l.outline_size = 0

# ---- the gate ------------------------------------------------------------------------------------------------------------
static func build(root: Node3D, gx: float) -> void:
	var g := Node3D.new()
	g.name = "HeritageGate"
	root.add_child(g)
	# centre block with the round-arched entrance cut out of it
	var c := PackedVector2Array([Vector2(-HALF, 0.0), Vector2(-ARCH_R, 0.0), Vector2(-ARCH_R, ARCH_SPRING)])
	var arch := arc(0.0, ARCH_SPRING, ARCH_R, PI, 0.0, 14)
	for i in range(1, arch.size()):
		c.append(arch[i])
	c.append_array([Vector2(ARCH_R, 0.0), Vector2(HALF, 0.0), Vector2(HALF, H_TOP), Vector2(-HALF, H_TOP)])
	slab(g, c, gx, 3.6, BRICK)
	# white arch moulding around the entrance
	var ring := PackedVector2Array()
	ring.append_array(arc(0.0, ARCH_SPRING, ARCH_R + 0.45, 0.0, PI, 14))
	var inner_ring := arc(0.0, ARCH_SPRING, ARCH_R, PI, 0.0, 14)
	ring.append_array(inner_ring)
	slab(g, ring, gx + 0.1, 0.25, STONE)
	for s in [-1.0, 1.0]:
		Kit.box(g, Vector3(gx + 0.12, ARCH_SPRING * 0.5, s * (ARCH_R + 0.22)), Vector3(0.25, ARCH_SPRING, 0.45), STONE)
	# curved clock gable on top of the centre block
	var gable := PackedVector2Array([Vector2(-2.9, H_TOP), Vector2(2.9, H_TOP)])
	gable.append_array(arc(0.0, H_TOP - 1.6, 3.6, deg_to_rad(40.0), deg_to_rad(140.0), 14))
	slab(g, gable, gx, 1.4, BRICK)
	var clock := Kit.cyl(g, Vector3(gx + 0.1, H_TOP + 0.95, 0.0), 0.95, 0.2, STONE, -1.0, 18)
	clock.rotation.z = PI / 2.0
	var face := Kit.cyl(g, Vector3(gx + 0.2, H_TOP + 0.95, 0.0), 0.78, 0.12, Color("f4efe0"), -1.0, 18)
	face.rotation.z = PI / 2.0
	Kit.box(g, Vector3(gx + 0.28, H_TOP + 1.2, 0.0), Vector3(0.04, 0.5, 0.06), IRON)
	Kit.box(g, Vector3(gx + 0.28, H_TOP + 0.95, 0.22), Vector3(0.04, 0.06, 0.45), IRON)
	# horizontal white bands and the cornice across the whole front
	for y in [H_GF, H_1F]:
		Kit.box(g, Vector3(gx + 0.1, y, 0.0), Vector3(0.2, 0.32, 2.0 * TOWER_OUT + 0.2), STONE)
	Kit.box(g, Vector3(gx + 0.22, H_TOP + 0.1, 0.0), Vector3(0.45, 0.36, 2.0 * TOWER_OUT + 0.4), STONE)
	# towers
	for s in [-1.0, 1.0]:
		var cz: float = s * (HALF + TOWER_OUT) * 0.5
		var tw := TOWER_OUT - HALF
		Kit.box(g, Vector3(gx - 1.9, H_TOP * 0.5, cz), Vector3(3.8, H_TOP, tw), BRICK)
		Kit.box(g, Vector3(gx - 1.9, H_TOP + 0.35, cz), Vector3(4.2, 0.7, tw + 0.4), STONE)                  # parapet band
		pyramid(g, gx - 1.9, cz, 4.4, tw + 0.5, H_TOP + 0.7, 3.8, TILE)
		Kit.box(g, Vector3(gx - 1.9, H_TOP + 4.7, cz), Vector3(0.12, 0.6, 0.12), IRON)                       # finial
		Kit.sphere(g, Vector3(gx - 1.9, H_TOP + 5.1, cz), 0.2, Color("7a3a28"), 1.0, 8)
		Kit.box(g, Vector3(gx - 1.9, H_TOP + 6.0, cz), Vector3(0.05, 1.4, 0.05), IRON)                      # rooftop ironwork
		Kit.box(g, Vector3(gx - 1.9, H_TOP + 6.4, cz), Vector3(0.05, 0.05, 0.9), IRON)
		# white quoins up the tower corners
		for qz in [cz - tw * 0.5 + 0.22, cz + tw * 0.5 - 0.22]:
			Kit.box(g, Vector3(gx + 0.08, H_TOP * 0.5, qz), Vector3(0.2, H_TOP, 0.44), STONE)
		# windows
		arched_window(g, gx, cz, 1.0, 1.3, 2.9)
		arched_window(g, gx, cz, H_GF + 0.7, 1.3, 2.4)
		square_window(g, gx, cz, H_1F + 0.8, 1.0, 1.1)
	# centre block windows: beside the entrance, on the first floor and the triple window under the clock
	for s in [-1.0, 1.0]:
		arched_window(g, gx, s * 3.2, 1.0, 1.2, 2.6)
		arched_window(g, gx, s * 3.95, H_GF + 0.9, 0.8, 1.8)
		arched_window(g, gx, s * 1.9, H_1F + 0.6, 1.0, 2.2)
	arched_window(g, gx, 0.0, H_1F + 0.5, 1.5, 2.5)
	# the boards over the entrance: English panel on the moulding, teal Kannada board above it
	var kn := Kit.kn_font()
	board(g, Vector3(gx + 0.12, 5.05, 0.0), Vector2(4.6, 0.8), Color("efeadb"), "SRI KRISHNARAJENDRA MARKET", 40, Color("30343c"), null, 0.0085)
	if kn != null:
		board(g, Vector3(gx + 0.12, 6.35, 0.0), Vector2(6.4, 1.1), TEAL, "ಶ್ರೀ ಕೃಷ್ಣರಾಜೇಂದ್ರ ಮಾರುಕಟ್ಟೆ", 56, Color("f4efe0"), kn, 0.0088)
	else:
		board(g, Vector3(gx + 0.12, 6.35, 0.0), Vector2(6.4, 1.1), TEAL, "KRISHNARAJENDRA MARKET", 44, Color("f4efe0"), null, 0.0085)
	# notice boards on the tower bases (invented names)
	board(g, Vector3(gx + 0.1, 2.4, TOWER_OUT - 1.0), Vector2(2.4, 1.1), BLUE_SIGN, "MARKET OFFICE", 36, Color("f4efe0"), null, 0.008)
	board(g, Vector3(gx + 0.1, 2.2, -(TOWER_OUT - 1.0)), Vector2(2.4, 1.5), Color("e8e2cf"), "PRICE LIST\nAND NOTICES", 30, Color("30343c"), null, 0.008)
	for i in 5:
		Kit.box(g, Vector3(gx + 0.2, 2.0 + (i % 2) * 0.35, -(TOWER_OUT - 1.0) - 0.9 + i * 0.42), Vector3(0.03, 0.28, 0.3), [Color("f2b134"), Color("e0574a"), Color("5aa84a"), Color("3d7bd6"), Color("e87aa6")][i])
	# a candy-striped flag pole with the red-and-yellow flag, in front of the left tower
	for i in 10:
		Kit.cyl(g, Vector3(gx + 1.2, 0.5 + i * 1.0, -TOWER_OUT - 0.9), 0.06, 1.0, Color("e8d27a") if i % 2 == 0 else Color("c0392b"), -1.0, 6)
	Kit.box(g, Vector3(gx + 1.2, 10.2, -TOWER_OUT - 1.9), Vector3(0.04, 0.55, 1.7), Color("f2c230"))
	Kit.box(g, Vector3(gx + 1.2, 9.65, -TOWER_OUT - 1.9), Vector3(0.04, 0.55, 1.7), Color("c0392b"))
	# the hall behind the gate: a row of arched roof bays (see refs 04 and 06)
	for i in 5:
		barrel(g, gx - 3.6, gx - 30.0, -7.2 + i * 3.6, 1.8, 8.6, Color("2f8f9a"))
