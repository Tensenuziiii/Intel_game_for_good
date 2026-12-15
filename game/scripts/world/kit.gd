extends RefCounted
## Tiny helpers for building low-poly, flat-colour scenery from primitives.
## Materials are cached by colour so the whole street shares a handful of them.

const Pal := preload("res://scripts/world/palette.gd")

static var _mats: Dictionary = {}
static var _blob_tex: GradientTexture2D = null

static func mat(c: Color, rough: float = 0.9, emit: float = 0.0, unshaded: bool = false) -> StandardMaterial3D:
	if not unshaded:
		c = Pal.mute(c)   # the palette rule: nothing brighter than about 50% saturation
	var key := "%s|%.2f|%.2f|%s" % [c.to_html(true), rough, emit, str(unshaded)]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic_specular = 0.25
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	if c.a < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mats[key] = m
	return m

static var _net_tex: ImageTexture = null

## A see-through net: a flat quad (facing +Z before rotation) with a fine mesh pattern. Used for goals, cricket lanes and the
## volleyball net. One material per mesh size and colour, so the field keeps only a few.
static func net(parent: Node, pos: Vector3, w: float, h: float, c: Color, rot_y: float = 0.0, rot_x: float = 0.0, cell: float = 0.14) -> MeshInstance3D:
	if _net_tex == null:
		var img := Image.create(16, 16, true, Image.FORMAT_RGBA8)
		img.fill(Color(1, 1, 1, 0))
		for i in 16:
			for t in 3:
				img.set_pixel(i, t, Color(1, 1, 1, 1))
				img.set_pixel(t, i, Color(1, 1, 1, 1))
		img.generate_mipmaps()
		_net_tex = ImageTexture.create_from_image(img)
	var key := "net|%s|%.2f|%.2f" % [c.to_html(false), w / cell, h / cell]
	var m: StandardMaterial3D
	if _mats.has(key):
		m = _mats[key]
	else:
		m = StandardMaterial3D.new()
		m.albedo_texture = _net_tex
		m.albedo_color = Pal.mute(c)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_HASH
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 1.0
		m.uv1_scale = Vector3(w / cell, h / cell, 1.0)
		_mats[key] = m
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.position = pos
	mi.rotation = Vector3(rot_x, rot_y, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func _inst(parent: Node, mesh: Mesh, pos: Vector3, c: Color, rough: float, emit: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(c, rough, emit)
	mi.position = pos
	# casts sun shadows (they are only drawn when the sun has shadows on: Medium and High)
	parent.add_child(mi)
	return mi

## Any mesh (for example one loaded from a .glb) with a flat colour, so the Batcher can still merge it.
static func mesh(parent: Node, m: Mesh, pos: Vector3, c: Color, rot_y: float = 0.0, rough: float = 0.9, emit: float = 0.0) -> MeshInstance3D:
	var mi := _inst(parent, m, pos, c, rough, emit)
	mi.rotation.y = rot_y
	return mi

static func box(parent: Node, pos: Vector3, size: Vector3, c: Color, rot_y: float = 0.0, rough: float = 0.9, emit: float = 0.0) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	var mi := _inst(parent, m, pos, c, rough, emit)
	mi.rotation.y = rot_y
	return mi

static func cyl(parent: Node, pos: Vector3, radius: float, height: float, c: Color, top_radius: float = -1.0, seg: int = 10, rough: float = 0.9, emit: float = 0.0) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.bottom_radius = radius
	m.top_radius = radius if top_radius < 0.0 else top_radius
	m.height = height
	m.radial_segments = seg
	m.rings = 1
	return _inst(parent, m, pos, c, rough, emit)

static func sphere(parent: Node, pos: Vector3, radius: float, c: Color, squash_y: float = 1.0, seg: int = 10, rough: float = 0.9, emit: float = 0.0) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = seg
	m.rings = maxi(4, seg / 2)
	var mi := _inst(parent, m, pos, c, rough, emit)
	mi.scale.y = squash_y
	return mi

## A dome (top half of a sphere) sitting on y = pos.y. Used for hair, caps and umbrellas.
static func dome(parent: Node, pos: Vector3, radius: float, c: Color, seg: int = 12, rough: float = 0.9) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius
	m.is_hemisphere = true
	m.radial_segments = seg
	m.rings = 5
	return _inst(parent, m, pos, c, rough, 0.0)

static func capsule(parent: Node, pos: Vector3, radius: float, height: float, c: Color, seg: int = 10, rough: float = 0.9) -> MeshInstance3D:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = maxf(height, radius * 2.0 + 0.01)
	m.radial_segments = seg
	m.rings = 4
	return _inst(parent, m, pos, c, rough, 0.0)

static func torus(parent: Node, pos: Vector3, inner: float, outer: float, c: Color, rough: float = 0.8) -> MeshInstance3D:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = 14
	m.ring_segments = 6
	return _inst(parent, m, pos, c, rough, 0.0)

static func prism(parent: Node, pos: Vector3, size: Vector3, c: Color, rot_y: float = 0.0) -> MeshInstance3D:
	var m := PrismMesh.new()
	m.size = size
	var mi := _inst(parent, m, pos, c, 0.9, 0.0)
	mi.rotation.y = rot_y
	return mi

## An invisible solid box so the player cannot walk through things.
## Turns every collider under `node` on or off. Hidden props (the jam before the rain)
## must not be invisible walls.
static func set_solid(node: Node, on: bool) -> void:
	for child in node.get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).disabled = not on
		set_solid(child, on)

static func collider(parent: Node, pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	body.add_child(shape)
	parent.add_child(body)
	return body

const KN_FONT_PATH := "res://assets/fonts/NotoSansKannada-Regular.ttf"
static var _kn_font: Font = null
static var _kn_checked := false

## The bundled Kannada font (Noto Sans Kannada, SIL OFL: see assets/fonts/OFL.txt), or null if it has not
## been imported yet, in which case callers keep the English-only sign instead of drawing empty boxes.
static func kn_font() -> Font:
	if not _kn_checked:
		_kn_checked = true
		if ResourceLoader.exists(KN_FONT_PATH):
			_kn_font = load(KN_FONT_PATH) as Font
	return _kn_font

static func label3d(parent: Node, pos: Vector3, text: String, font_size: int, c: Color, rot_y: float = 0.0, pixel: float = 0.01, font: Font = null) -> Label3D:
	var l := Label3D.new()
	if font != null:
		l.font = font
	l.text = text
	l.font_size = font_size
	l.pixel_size = pixel
	l.modulate = c
	l.outline_size = 6
	l.outline_modulate = Color(0, 0, 0, 0.85)
	l.position = pos
	l.rotation.y = rot_y
	l.double_sided = false
	l.shaded = false
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(l)
	return l

## Soft dark disc under people and vehicles: cheap stand-in for real-time shadows.
static func blob_shadow(parent: Node, pos: Vector3, radius: float, alpha: float = 0.45) -> MeshInstance3D:
	if _blob_tex == null:
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(0, 0, 0, 1), Color(0, 0, 0, 0)])
		g.offsets = PackedFloat32Array([0.0, 1.0])
		_blob_tex = GradientTexture2D.new()
		_blob_tex.gradient = g
		_blob_tex.fill = GradientTexture2D.FILL_RADIAL
		_blob_tex.fill_from = Vector2(0.5, 0.5)
		_blob_tex.fill_to = Vector2(1.0, 0.5)
		_blob_tex.width = 64
		_blob_tex.height = 64
	var q := QuadMesh.new()
	q.size = Vector2(radius * 2.0, radius * 2.0)
	q.orientation = PlaneMesh.FACE_Y
	var mi := MeshInstance3D.new()
	mi.mesh = q
	var key := "blob|%.2f" % alpha
	var m: StandardMaterial3D
	if _mats.has(key):
		m = _mats[key]
	else:
		m = StandardMaterial3D.new()
		m.albedo_texture = _blob_tex
		m.albedo_color = Color(0, 0, 0, alpha)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[key] = m
	mi.material_override = m
	mi.position = pos + Vector3(0, 0.02, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

## Yaw (rotation about Y) that makes a node's forward (-Z) point along (dx, dz).
static func yaw_to(dx: float, dz: float) -> float:
	return atan2(-dx, -dz)


static var _ao_tex: GradientTexture2D = null

## A soft dark gradient strip along a wall (contact shadow / ambient occlusion fake): opaque at the bottom edge, clear at the top.
## `flip` puts the dark edge at the top (where a wall meets the ceiling). Faces +Z before rotation; unshaded, no shadow, merged by the Batcher.
static func ao_strip(parent: Node, pos: Vector3, w: float, h: float, rot_y: float, alpha: float = 0.3, flip: bool = false) -> MeshInstance3D:
	if _ao_tex == null:
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(0.05, 0.04, 0.03, 1.0), Color(0.05, 0.04, 0.03, 0.0)])
		g.offsets = PackedFloat32Array([0.0, 1.0])
		_ao_tex = GradientTexture2D.new()
		_ao_tex.gradient = g
		_ao_tex.fill = GradientTexture2D.FILL_LINEAR
		_ao_tex.fill_from = Vector2(0.0, 1.0)
		_ao_tex.fill_to = Vector2(0.0, 0.0)
		_ao_tex.width = 4
		_ao_tex.height = 64
	var key := "ao|%.2f|%s" % [alpha, str(flip)]
	var m: StandardMaterial3D
	if _mats.has(key):
		m = _mats[key]
	else:
		m = StandardMaterial3D.new()
		m.albedo_texture = _ao_tex
		m.albedo_color = Color(1, 1, 1, alpha)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if flip:
			m.uv1_scale = Vector3(1, -1, 1)
			m.uv1_offset = Vector3(0, 1, 0)
		_mats[key] = m
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.position = pos
	mi.rotation.y = rot_y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
