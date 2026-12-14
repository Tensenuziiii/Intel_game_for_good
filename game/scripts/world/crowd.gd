extends RefCounted
## The street crowd: simple figures (body + head, plus umbrellas in rain) drawn as MultiMeshes, so the whole
## crowd costs 2-3 draw calls. They are visual only (no collision): they step aside when the player comes
## close and shrink away inside ~3 m, where the full-rig walkers and vendors take over.
## Behaviours: walkers drift along the pavement, browsers stand at stalls, pairs bargain (a small nodding bob).
## Count by quality: Low 12 (no umbrellas), Medium 28, High 44.

const Props := preload("res://scripts/world/props.gd")
const Models := preload("res://scripts/world/models.gd")

const CLOTHES: Array[Color] = [Color("d85a7a"), Color("3aa08a"), Color("e8d27a"), Color("5a7ab0"), Color("7d4fa3"), Color("e0574a"), Color("d8a02a"), Color("c0c0c8"), Color("2f9e8f"), Color("e87aa6")]
const SKIN: Array[Color] = [Color("b07850"), Color("a06b46"), Color("8a5a38"), Color("c08a62"), Color("96613c")]
const DARKS: Array[Color] = [Color("1e1b1a"), Color("2a2220"), Color("332a24"), Color("1f2430"), Color("26211f")]   # legs and hair
const UMBRELLAS: Array[Color] = [Color("e0574a"), Color("f2b134"), Color("2f9e8f"), Color("3d7bd6"), Color("e87aa6"), Color("2a2d3a")]
const FADE_NEAR := 2.5
const FADE_FAR := 3.5
const PUSH_R := 1.3
const WALK_LIMIT := 24.0

static func build(root: Node3D, refs: Dictionary, level_id: String) -> void:
	var q := Settings.quality
	var n: int = [12, 28, 44][q]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(level_id) + 99
	var stalls: Array[Vector3] = Props.stall_points
	var browsers := int(n * 0.3) if not stalls.is_empty() else 0
	var pair_people := int(n * 0.05) * 2 if not stalls.is_empty() else 0
	var ppl: Array = []
	for i in browsers:
		var s: Vector3 = stalls[i % stalls.size()]
		var zs := signf(s.z)
		ppl.append(_person(rng, 1, Vector2(s.x + rng.randf_range(-1.3, 1.3), s.z - zs * 1.6), 0.0, 0.0, rng.randf() * TAU))
	for k in int(pair_people * 0.5):
		var s2: Vector3 = stalls[(k * 2 + 1) % stalls.size()]
		var c := Vector2(s2.x + rng.randf_range(-0.8, 0.8), s2.z - signf(s2.z) * 2.0)
		var ph := rng.randf() * TAU
		ppl.append(_person(rng, 2, c + Vector2(-0.3, 0.0), 0.0, 0.0, ph))
		ppl.append(_person(rng, 2, c + Vector2(0.3, 0.0), 0.0, 0.0, ph + PI))
	while ppl.size() < n:
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var z := side * (rng.randf_range(3.0, 4.2) if rng.randf() < 0.15 else rng.randf_range(4.8, 7.4))
		var dir := 1.0 if rng.randf() < 0.5 else -1.0
		ppl.append(_person(rng, 0, Vector2(rng.randf_range(-WALK_LIMIT, WALK_LIMIT), z), dir, rng.randf_range(0.5, 1.1), rng.randf() * TAU))

	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	# the person from tools/blender/build_crowd_person.py; the old capsule and ball are the fallback
	var m_body: Mesh = Models.mesh("crowd_person", "body")
	var m_dark: Mesh = Models.mesh("crowd_person", "dark")
	var m_head: Mesh = Models.mesh("crowd_person", "head")
	var modelled := m_body != null and m_dark != null and m_head != null
	if modelled:
		for m in [m_body, m_dark, m_head]:
			(m as Mesh).surface_set_material(0, mat)
	else:
		var body := CapsuleMesh.new()
		body.radius = 0.2
		body.height = 1.5
		body.radial_segments = 6
		body.rings = 2
		var head := SphereMesh.new()
		head.radius = 0.12
		head.height = 0.24
		head.radial_segments = 6
		head.rings = 3
		body.material = mat
		head.material = mat
		m_body = body
		m_head = head
	var c_body := _multimesh(root, m_body, ppl.size())
	var c_head := _multimesh(root, m_head, ppl.size())
	var c_dark: MultiMesh = null
	if modelled:
		c_dark = _multimesh(root, m_dark, ppl.size())
	var c_umb: MultiMesh = null
	if q > 0:
		var um := SphereMesh.new()
		um.radius = 0.55
		um.height = 0.55
		um.is_hemisphere = true
		um.radial_segments = 8
		um.rings = 3
		um.material = mat
		c_umb = _multimesh(root, um, ppl.size())
	for i in ppl.size():
		c_body.set_instance_color(i, CLOTHES[rng.randi() % CLOTHES.size()])
		c_head.set_instance_color(i, SKIN[rng.randi() % SKIN.size()])
		if c_dark != null:
			c_dark.set_instance_color(i, DARKS[rng.randi() % DARKS.size()])
		if c_umb != null:
			c_umb.set_instance_color(i, UMBRELLAS[rng.randi() % UMBRELLAS.size()])
			ppl[i]["umb"] = rng.randf() < 0.55
	refs["crowd"] = {"ppl": ppl, "body": c_body, "head": c_head, "dark": c_dark, "umb": c_umb, "t": 0.0}
	update(refs, 0.0, Vector3(0.0, 0.0, 1000.0))   # place everyone before the first frame is drawn

static func _person(_rng: RandomNumberGenerator, kind: int, base: Vector2, dir: float, speed: float, ph: float) -> Dictionary:
	return {"kind": kind, "base": base, "dir": dir, "speed": speed, "ph": ph, "off": Vector2.ZERO, "umb": false}

static func _multimesh(root: Node3D, mesh: Mesh, count: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.custom_aabb = AABB(Vector3(-30, -1, -12), Vector3(60, 4, 24))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)
	return mm

static func update(refs: Dictionary, delta: float, player_pos: Vector3) -> void:
	var c: Dictionary = refs.get("crowd", {})
	if c.is_empty():
		return
	c["t"] = float(c["t"]) + delta
	var t: float = c["t"]
	var umb_on := float(refs.get("wet", 0.0)) > 0.05
	var body: MultiMesh = c["body"]
	var head: MultiMesh = c["head"]
	var umb: MultiMesh = c["umb"]
	var dark: MultiMesh = c.get("dark")
	var pp := Vector2(player_pos.x, player_pos.z)
	var i := 0
	for p in c["ppl"]:
		var base: Vector2 = p["base"]
		var ph: float = p["ph"]
		var bob := 0.0
		if int(p["kind"]) == 0:
			base.x += float(p["dir"]) * float(p["speed"]) * delta
			if base.x > WALK_LIMIT:
				base.x = -WALK_LIMIT
			elif base.x < -WALK_LIMIT:
				base.x = WALK_LIMIT
			p["base"] = base
			bob = absf(sin(t * 6.0 + ph)) * 0.03
		elif int(p["kind"]) == 1:
			base += Vector2(sin(t * 0.7 + ph) * 0.12, 0.0)   # a slow sway (not stored: base stays put)
			bob = sin(t * 1.3 + ph) * 0.006
		else:
			bob = (sin(t * 3.5 + ph) * 0.5 + 0.5) * 0.04      # bargaining: nodding
		# step aside when the player comes close
		var d := base - pp
		var dist := d.length()
		var target := Vector2.ZERO
		if dist < PUSH_R and dist > 0.001:
			target = d / dist * (PUSH_R - dist) * 1.2
		var off: Vector2 = (p["off"] as Vector2).lerp(target, minf(1.0, 8.0 * delta))
		p["off"] = off
		var pos := base + off
		var s := clampf((dist - FADE_NEAR) / (FADE_FAR - FADE_NEAR), 0.0, 1.0)
		var sc := maxf(s, 0.0001)
		var y := (0.12 if absf(pos.y) > 4.5 else 0.0) + bob
		var b := Basis().scaled(Vector3.ONE * sc)
		body.set_instance_transform(i, Transform3D(b, Vector3(pos.x, y + 0.75 * sc, pos.y)))
		head.set_instance_transform(i, Transform3D(b, Vector3(pos.x, y + 1.62 * sc, pos.y)))
		if dark != null:
			dark.set_instance_transform(i, Transform3D(b, Vector3(pos.x, y + 0.75 * sc, pos.y)))
		if umb != null:
			var su := sc if (umb_on and bool(p["umb"])) else 0.0001
			umb.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * su), Vector3(pos.x, y + 1.95 * sc, pos.y)))
		i += 1
