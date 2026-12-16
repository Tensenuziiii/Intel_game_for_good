extends RefCounted
## The street crowd: simple figures (body + head, plus umbrellas in rain) drawn as MultiMeshes, so the whole
## crowd costs 2-3 draw calls. They are visual only (no collision): they step aside when the player comes
## close and shrink away inside ~3 m, where the full-rig walkers and vendors take over.
## Behaviours: walkers drift along the pavement, browsers stand at stalls, pairs bargain (a small nodding bob).
## Count by quality: Low 12 (no umbrellas), Medium 28, High 44.

const Props := preload("res://scripts/world/props.gd")
const Models := preload("res://scripts/world/models.gd")
const WalkClear := preload("res://scripts/world/walk_clear.gd")

const TROUSERS: Array[Color] = [Color("2a2d3a"), Color("3b4a6a"), Color("efe6d2"), Color("4a3a2e"), Color("30343c"), Color("5a6a8a"), Color("f3eadb"), Color("efe6d2")]   # dark trousers, and cream dhoti / pyjama
## Clothing from the references: saffron, magenta, teal and turmeric saris and kurtas, white shirts, indigo, maroon, rose.
const CLOTHES: Array[Color] = [Color("e6e1d3"), Color("b8a88c"), Color("3f5f7a"), Color("9a6a5a"), Color("8a4f6a"), Color("5e7a3a"), Color("c9c1b0"), Color("c09040"), Color("a8443a"), Color("6e8790"), Color("e6e1d3"), Color("7a6a58")]   # worn cotton: cream, dusty clay, faded blue, olive, marigold, brick
const SKIN: Array[Color] = [Color("b07850"), Color("a06b46"), Color("8a5a38"), Color("c08a62"), Color("96613c")]
const HAIR: Array[Color] = [Color("15110e"), Color("1c1612"), Color("2a1f17"), Color("3a3a3e"), Color("15110e")]
const UMBRELLAS: Array[Color] = [Color("a8443a"), Color("d9a53a"), Color("4f7a3e"), Color("3f5f7a"), Color("8a4f6a"), Color("2a2d3a")]
const FADE_NEAR := 4.2
const FADE_FAR := 4.8
const PUSH_R := 1.3
const WALK_LIMIT := 24.0

static func build(root: Node3D, refs: Dictionary, level_id: String) -> void:
	var q := Settings.quality
	var n: int = [26, 72, 112][q]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(level_id) + 99
	var stalls: Array[Vector3] = Props.stall_points
	var browsers := int(n * 0.3) if not stalls.is_empty() else 0
	var pair_people := int(n * 0.05) * 2 if not stalls.is_empty() else 0
	var boxes: Array = refs.get("blockers", [])   # solid boxes (walk_clear.gd): nobody stands in or walks through one
	var ppl: Array = []
	for i in browsers:
		var s: Vector3 = stalls[i % stalls.size()]
		var zs := signf(s.z)
		var at := WalkClear.push_out(boxes, Vector2(s.x + rng.randf_range(-1.3, 1.3), s.z - zs * 1.6), 0.35)
		ppl.append(_person(rng, 1, at, 0.0, 0.0, rng.randf() * TAU))
	for k in int(pair_people * 0.5):
		var s2: Vector3 = stalls[(k * 2 + 1) % stalls.size()]
		var c := WalkClear.push_out(boxes, Vector2(s2.x + rng.randf_range(-0.8, 0.8), s2.z - signf(s2.z) * 2.0), 0.7)
		var ph := rng.randf() * TAU
		ppl.append(_person(rng, 2, c + Vector2(-0.3, 0.0), 0.0, 0.0, ph))
		ppl.append(_person(rng, 2, c + Vector2(0.3, 0.0), 0.0, 0.0, ph + PI))
	var lanes: Array = refs.get("lanes", [])
	var tries := 0
	while ppl.size() < n and tries < n * 12:
		tries += 1
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var z := side * (rng.randf_range(3.0, 4.2) if rng.randf() < 0.15 else rng.randf_range(4.8, 7.4))
		var x0 := -WALK_LIMIT
		var x1 := WALK_LIMIT
		if not lanes.is_empty():   # a layout can say exactly where people may drift
			var ln: Dictionary = lanes[rng.randi() % lanes.size()]
			x0 = float(ln["x0"])
			x1 = float(ln["x1"])
			z = rng.randf_range(float(ln["z0"]), float(ln["z1"]))
		var dir := 1.0 if rng.randf() < 0.5 else -1.0
		var px := rng.randf_range(x0, x1)
		# keep to the free stretch of the line: it ends at a vehicle or a prop instead of running through it
		var span := WalkClear.free_span(boxes, z, x0, x1, px, 0.35)
		if span.y - span.x < 3.0:
			continue
		var whole := span.x <= x0 + 0.001 and span.y >= x1 - 0.001
		if px < span.x or px > span.y:
			px = rng.randf_range(span.x, span.y)
		var person := _person(rng, 0, Vector2(px, z), dir, rng.randf_range(0.5, 1.1), rng.randf() * TAU)
		person["x0"] = span.x
		person["x1"] = span.y
		person["bounce"] = not whole
		ppl.append(person)

	# the Blender person (tools/blender/build_crowd_person.py, about 400 triangles); the old shapes are the fallback
	var m_body: Mesh = Models.mesh("crowd_person", "body")
	var m_legs: Mesh = Models.mesh("crowd_person", "legs")
	var m_hair: Mesh = Models.mesh("crowd_person", "hair")
	var m_head: Mesh = Models.mesh("crowd_person", "head")
	var modelled := m_body != null and m_legs != null and m_hair != null and m_head != null
	var legs: Mesh = m_legs
	var body: Mesh = m_body
	var head: Mesh = m_head
	var hair: Mesh = m_hair
	if not modelled:
		legs = _two_legs()             # trousers / lungi: two separate legs
		body = _torso_with_arms()      # shirt / kurta, with arms hanging at the sides
		var head_s := SphereMesh.new()
		head_s.radius = 0.12
		head_s.height = 0.24
		head_s.radial_segments = 8
		head_s.rings = 4
		head = head_s
		var hair_s := SphereMesh.new()        # a cap of hair over the top of the head
		hair_s.radius = 0.131
		hair_s.height = 0.131
		hair_s.is_hemisphere = true
		hair_s.radial_segments = 8
		hair_s.rings = 3
		hair = hair_s
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	var c_hair := _multimesh(root, hair, ppl.size(), mat)
	var c_legs := _multimesh(root, legs, ppl.size(), mat)
	var c_body := _multimesh(root, body, ppl.size(), mat)
	var c_head := _multimesh(root, head, ppl.size(), mat)
	var c_umb: MultiMesh = null
	if q > 0:
		var um := SphereMesh.new()
		um.radius = 0.55
		um.height = 0.55
		um.is_hemisphere = true
		um.radial_segments = 8
		um.rings = 3
		c_umb = _multimesh(root, um, ppl.size(), mat)
	for i in ppl.size():
		c_hair.set_instance_color(i, HAIR[rng.randi() % HAIR.size()])
		c_legs.set_instance_color(i, TROUSERS[rng.randi() % TROUSERS.size()])
		c_body.set_instance_color(i, CLOTHES[rng.randi() % CLOTHES.size()])
		ppl[i]["h"] = rng.randf_range(0.93, 1.07)
		c_head.set_instance_color(i, SKIN[rng.randi() % SKIN.size()])
		if c_umb != null:
			c_umb.set_instance_color(i, UMBRELLAS[rng.randi() % UMBRELLAS.size()])
			ppl[i]["umb"] = rng.randf() < 0.55
	refs["crowd"] = {"ppl": ppl, "legs": c_legs, "hair": c_hair, "body": c_body, "head": c_head, "umb": c_umb, "t": 0.0, "modelled": modelled, "kerb_z": float(refs.get("kerb_z", 4.5))}
	update(refs, 0.0, Vector3(0.0, 0.0, 1000.0))   # place everyone before the first frame is drawn

static func _two_legs() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leg := CylinderMesh.new()
	leg.top_radius = 0.105
	leg.bottom_radius = 0.085
	leg.height = 0.82
	leg.radial_segments = 6
	leg.rings = 1
	st.append_from(leg, 0, Transform3D(Basis(), Vector3(-0.09, 0.0, 0.0)))
	st.append_from(leg, 0, Transform3D(Basis(), Vector3(0.09, 0.0, 0.0)))
	return st.commit()

static func _torso_with_arms() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := CylinderMesh.new()
	body.top_radius = 0.2
	body.bottom_radius = 0.17
	body.height = 0.7
	body.radial_segments = 8
	body.rings = 1
	st.append_from(body, 0, Transform3D())
	var arm := CylinderMesh.new()
	arm.top_radius = 0.05
	arm.bottom_radius = 0.04
	arm.height = 0.62
	arm.radial_segments = 5
	arm.rings = 1
	st.append_from(arm, 0, Transform3D(Basis(Vector3(0, 0, 1), 0.08), Vector3(-0.27, -0.03, 0.0)))
	st.append_from(arm, 0, Transform3D(Basis(Vector3(0, 0, 1), -0.08), Vector3(0.27, -0.03, 0.0)))
	return st.commit()

static func _person(_rng: RandomNumberGenerator, kind: int, base: Vector2, dir: float, speed: float, ph: float) -> Dictionary:
	return {"kind": kind, "base": base, "dir": dir, "speed": speed, "ph": ph, "off": Vector2.ZERO, "umb": false}

static func _multimesh(root: Node3D, mesh: Mesh, count: int, mat: Material) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.custom_aabb = AABB(Vector3(-30, -1, -12), Vector3(60, 4, 24))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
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
	var legs: MultiMesh = c["legs"]
	var hair: MultiMesh = c["hair"]
	var body: MultiMesh = c["body"]
	var head: MultiMesh = c["head"]
	var umb: MultiMesh = c["umb"]
	var pp := Vector2(player_pos.x, player_pos.z)
	var i := 0
	for p in c["ppl"]:
		var base: Vector2 = p["base"]
		var ph: float = p["ph"]
		var bob := 0.0
		if int(p["kind"]) == 0:
			base.x += float(p["dir"]) * float(p["speed"]) * delta
			var lo := float(p.get("x0", -WALK_LIMIT))
			var hi := float(p.get("x1", WALK_LIMIT))
			if bool(p.get("bounce", false)):   # a stretch cut short by a vehicle or a prop: turn round at its end
				if base.x > hi or base.x < lo:
					base.x = clampf(base.x, lo, hi)
					p["dir"] = -float(p["dir"])
			elif base.x > hi:
				base.x = lo
			elif base.x < lo:
				base.x = hi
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
		var y := (0.12 if absf(pos.y) > float(c["kerb_z"]) else 0.0) + bob
		var hh := float(p.get("h", 1.0))
		var tilt := 0.0
		match int(p["kind"]):
			0: tilt = -signf(float(p["dir"])) * 0.07 + sin(t * 6.0 + ph) * 0.02   # leans into the walk
			1: tilt = sin(t * 0.9 + ph) * 0.03                                    # shifts weight
			_: tilt = sin(t * 3.5 + ph) * 0.06                                    # nods while bargaining
		var b := Basis(Vector3(0, 0, 1), tilt) * Basis().scaled(Vector3(sc, sc * hh, sc))
		if bool(c.get("modelled", false)):
			# the Blender person: body, legs and hair share one origin 0.75 m up; the head's origin is 1.62 m up
			var o := Vector3(pos.x, y + 0.75 * sc * hh, pos.y)
			legs.set_instance_transform(i, Transform3D(b, o))
			body.set_instance_transform(i, Transform3D(b, o))
			hair.set_instance_transform(i, Transform3D(b, o))
			head.set_instance_transform(i, Transform3D(b, Vector3(pos.x, y + 1.62 * sc * hh, pos.y)))
		else:
			legs.set_instance_transform(i, Transform3D(b, Vector3(pos.x, y + 0.41 * sc * hh, pos.y)))
			body.set_instance_transform(i, Transform3D(b, Vector3(pos.x, y + (0.82 + 0.35) * sc * hh, pos.y)))
			head.set_instance_transform(i, Transform3D(b, Vector3(pos.x, y + 1.66 * sc * hh, pos.y)))
			hair.set_instance_transform(i, Transform3D(b, Vector3(pos.x, y + 1.69 * sc * hh, pos.y)))
		if umb != null:
			var su := sc if (umb_on and bool(p["umb"])) else 0.0001
			umb.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * su), Vector3(pos.x, y + 1.95 * sc, pos.y)))
		i += 1
