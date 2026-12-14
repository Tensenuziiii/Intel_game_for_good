extends RefCounted
## Rain, flooding and the other things that happen on a timer.
## Each handler starts its own tweens on `ctx` (the level scene) and returns what to tell the player.
## Texts here only describe what is seen. They never say why it happened.

const Kit := preload("res://scripts/world/kit.gd")
const Props := preload("res://scripts/world/props.gd")
const Street := preload("res://scripts/world/street.gd")
const Person := preload("res://scripts/world/person.gd")

## What the player sees on screen for each effect, and what goes into the notebook.
const DESCRIPTIONS: Dictionary = {
	"road_floods": {"banner": "A light drizzle begins.", "seen": "A light drizzle began, and within minutes the market street was under water."},
	"lane_blocked_by_unloading": {"banner": "A delivery van pulls in and stops.", "seen": "A delivery van stopped across the service lane to unload, and the traffic behind it piled up."},
	"rain_drains_quickly": {"banner": "A light drizzle begins.", "seen": "The drizzle came down hard for a moment, and the water was gone from the road within minutes."},
	"waste_heap_spills_onto_road": {"banner": "Part of the heap slumps and slides.", "seen": "A corner of the waste heap slid out across the road and stayed there."},
	"water_pools_at_heap": {"banner": "A light drizzle begins.", "seen": "In the drizzle, water pooled around the heap of waste and the drain beside it."},
	"manhole_overflows": {"banner": "A light drizzle begins.", "seen": "In the drizzle, dark water bubbled up out of a manhole and spread across the road."},
}

const DRIZZLE := 0.55   # share of the full rain drawn for "a light drizzle" events

static func make_rain(density: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = maxi(200, int(2200.0 * density))
	p.lifetime = 0.9
	p.preprocess = 1.0
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-16, -16, -16), Vector3(32, 18, 32))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(14, 0.2, 14)
	pm.direction = Vector3(0.1, -1.0, 0.04)
	pm.spread = 1.5
	pm.initial_velocity_min = 17.0
	pm.initial_velocity_max = 21.0
	pm.gravity = Vector3(0, -3, 0)
	p.process_material = pm
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.014, 0.5, 0.014)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.78, 0.86, 1.0, 0.5)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = m
	p.draw_pass_1 = mesh
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

## Ground splashes: flat expanding rings, one emitter over the road and one over the pavement (the kerb is
## 12 cm high, so a single emitter would hide rings under it or float them above the road).
## Returns [] on Low. Particles are 125 / 225 per emitter on Medium / High.
static func make_splashes() -> Array:
	if Settings.quality == 0:
		return []
	var out: Array = []
	var each := 125 if Settings.quality == 1 else 225
	for ext in [Vector3(10.0, 0.01, 4.4), Vector3(10.0, 0.01, 1.6)]:
		var p := GPUParticles3D.new()
		p.amount = each
		p.lifetime = 0.3
		p.local_coords = false
		p.visibility_aabb = AABB(Vector3(-12, -1, -12), Vector3(24, 2, 24))
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = ext
		pm.gravity = Vector3.ZERO
		pm.initial_velocity_min = 0.0
		pm.initial_velocity_max = 0.0
		var grow := Curve.new()
		grow.add_point(Vector2(0.0, 0.3))
		grow.add_point(Vector2(1.0, 1.4))
		var grow_tex := CurveTexture.new()
		grow_tex.curve = grow
		pm.scale_curve = grow_tex
		var fade := Gradient.new()
		fade.colors = PackedColorArray([Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.0)])
		fade.offsets = PackedFloat32Array([0.0, 1.0])
		var fade_tex := GradientTexture1D.new()
		fade_tex.gradient = fade
		pm.color_ramp = fade_tex
		p.process_material = pm
		var q := QuadMesh.new()
		q.size = Vector2(0.3, 0.3)
		q.orientation = PlaneMesh.FACE_Y
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color(0.85, 0.9, 1.0)
		m.albedo_texture = _ring_tex()
		q.material = m
		p.draw_pass_1 = q
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.emitting = false
		out.append(p)
	return out

static var _ring: GradientTexture2D = null

static func _ring_tex() -> GradientTexture2D:
	if _ring == null:
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		g.offsets = PackedFloat32Array([0.0, 0.55, 0.8, 1.0])
		_ring = GradientTexture2D.new()
		_ring.gradient = g
		_ring.fill = GradientTexture2D.FILL_RADIAL
		_ring.fill_from = Vector2(0.5, 0.5)
		_ring.fill_to = Vector2(1.0, 0.5)
		_ring.width = 64
		_ring.height = 64
	return _ring

## `intensity` 0..1 scales how many drops and splashes are drawn: drizzle is thin, a downpour is dense.
static func rain_on(ctx: Node, refs: Dictionary, on: bool, seconds: float = 6.0, intensity: float = 1.0) -> void:
	var rain: GPUParticles3D = refs.get("rain")
	if rain != null:
		rain.emitting = on
		if on:
			rain.amount_ratio = intensity
	for sp in refs.get("splashes", []):
		(sp as GPUParticles3D).emitting = on
		if on:
			(sp as GPUParticles3D).amount_ratio = intensity
	Sfx.rain(on, -10.0)
	var tw := ctx.create_tween()
	var from := 0.0 if on else 1.0
	var to := 1.0 if on else 0.0
	tw.tween_method(func(a: float) -> void: Street.apply_rain_mood(refs, a), from, to, seconds)

## Runs one event effect. Returns {"banner": String, "seen": String}.
static func run(effect: String, refs: Dictionary, ctx: Node) -> Dictionary:
	var info: Dictionary = DESCRIPTIONS.get(effect, {"banner": "Something changes on the street.", "seen": "Something changed on the street."})
	match effect:
		"road_floods":
			rain_on(ctx, refs, true, 6.0, DRIZZLE)
			_rise_flood(ctx, refs, 0.0, 16.0)
			_bring_jam(ctx, refs)
		"lane_blocked_by_unloading":
			_van_arrives(ctx, refs)
		"rain_drains_quickly":
			rain_on(ctx, refs, true, 4.0, 1.0)
			var tw := ctx.create_tween()
			tw.tween_interval(26.0)
			tw.tween_callback(func() -> void: rain_on(ctx, refs, false, 8.0))
		"waste_heap_spills_onto_road":
			var spill: Node3D = refs.get("spill")
			if spill != null:
				spill.visible = true
				spill.scale = Vector3(0.1, 0.1, 0.1)
				var t2 := ctx.create_tween()
				t2.tween_property(spill, "scale", Vector3.ONE, 3.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		"water_pools_at_heap":
			rain_on(ctx, refs, true, 5.0, DRIZZLE)
			_rise_flood(ctx, refs, -0.12, 14.0)
		"manhole_overflows":
			rain_on(ctx, refs, true, 5.0, DRIZZLE)
			_overflow(ctx, refs)
	return info

static func _rise_flood(ctx: Node, refs: Dictionary, final_offset: float, seconds: float) -> void:
	var flood: MeshInstance3D = refs.get("flood")
	if flood == null:
		return
	flood.visible = true
	flood.position.y = -0.2
	var tw := ctx.create_tween()
	tw.tween_property(flood, "position:y", -0.045 + final_offset, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

static func _bring_jam(ctx: Node, refs: Dictionary) -> void:
	var jam: Node3D = refs.get("jam")
	if jam == null:
		return
	jam.visible = true
	jam.position = Vector3(40, 0, 0)
	var tw := ctx.create_tween()
	tw.tween_property(jam, "position:x", 0.0, 7.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void: Sfx.play("honk", -8.0))
	tw.tween_interval(1.4)
	tw.tween_callback(func() -> void: Sfx.play("honk", -10.0))

static func _van_arrives(ctx: Node, refs: Dictionary) -> void:
	var holder: Node3D = refs.get("world")
	if holder == null:
		return
	var van := Props.van(holder, Vector3(34, 0, -3.1), PI / 2.0, Color("eceff4"), "FRESH FOODS")
	refs["van"] = van
	var tw := ctx.create_tween()
	tw.tween_property(van, "position:x", 6.5, 5.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void: Sfx.play("honk", -9.0))
	# two workers start unloading crates at the back of the van
	tw.tween_callback(func() -> void:
		for i in 2:
			var w := Person.new()
			holder.add_child(w)
			w.build({"skin": Color("a06b46"), "hair": Color("15110e"), "hair_style": "short", "top": Color("e8873a"), "bottom": Color("2a2d3a"), "outfit": "shirt"})
			w.position = Vector3(9.0 + i * 1.0, 0.0, -2.6 + i * 0.6)
			w.rotation.y = Kit.yaw_to(-1.0, 0.0)
			w.talking = true
		Props.crate_stack(holder, Vector3(9.8, 0.0, -4.2), 0.0, 6, 7))
	# the queue behind it
	var jam: Node3D = refs.get("jam")
	if jam != null:
		jam.visible = true
		jam.position = Vector3(30, 0, 0)
		var t2 := ctx.create_tween()
		t2.tween_interval(3.0)
		t2.tween_property(jam, "position:x", 0.0, 6.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

static func _overflow(ctx: Node, refs: Dictionary) -> void:
	var manholes: Array = refs.get("manholes", [])
	var pool: MeshInstance3D = refs.get("pool")
	if manholes.size() > 1:
		var lid: Node3D = (manholes[1] as Node3D).get_node("Lid")
		var tw := ctx.create_tween()
		tw.tween_property(lid, "position:y", 0.22, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(lid, "rotation:z", 0.35, 0.6)
	if pool != null:
		pool.visible = true
		var t2 := ctx.create_tween()
		t2.tween_property(pool, "scale", Vector3(3.2, 1.0, 2.4), 14.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
