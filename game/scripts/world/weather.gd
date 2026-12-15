extends RefCounted
## Rain, flooding and the other things that happen on a timer.
## Each handler starts its own tweens on `ctx` (the level scene) and returns what to tell the player.
## Texts here only describe what is seen. They never say why it happened.

const Kit := preload("res://scripts/world/kit.gd")
const Props := preload("res://scripts/world/props.gd")
const Street := preload("res://scripts/world/street.gd")
const Person := preload("res://scripts/world/person.gd")
const WalkClear := preload("res://scripts/world/walk_clear.gd")

## Where the vehicles that events bring come to rest (and how they face). The street keeps its walkers out of these spots
## from the start (`reserved`), and the people an event brings walk round them.
const VAN_START_X := 34.0
const VAN_YAW := PI / 2.0
const TANKER_START_X := 34.0
const TANKER_STOP := Vector3(9.0, 0.0, -3.1)
const TANKER_YAW := PI / 2.0

## What the player sees on screen for each effect, and what goes into the notebook.
const DESCRIPTIONS: Dictionary = {
	"road_floods": {"banner": "A light drizzle begins.", "seen": "A light drizzle began, and within minutes the market street was under water."},
	"lane_blocked_by_unloading": {"banner": "A delivery van pulls in and stops.", "seen": "A delivery van stopped across the service lane to unload, and the traffic behind it piled up."},
	"rain_drains_quickly": {"banner": "A light drizzle begins.", "seen": "The drizzle came down hard for a moment, and the water was gone from the road within minutes."},
	"waste_heap_spills_onto_road": {"banner": "Part of the heap slumps and slides.", "seen": "A corner of the waste heap slid out across the road and stayed there."},
	"water_pools_at_heap": {"banner": "A light drizzle begins.", "seen": "In the drizzle, water pooled around the heap of waste and the drain beside it."},
	"manhole_overflows": {"banner": "A light drizzle begins.", "seen": "In the drizzle, dark water bubbled up out of a manhole and spread across the road."},
	"tanker_at_canteen": {"banner": "It's lunch time. A lorry rumbles in.", "seen": "At lunch the canteen taps ran dry. A water tanker backed in beside the canteen, and students lined up with cans while it filled the tank."},
	"period_bell_crush": {"banner": "The bell rings. Every class lets out at once.", "seen": "When the bell rang, every class let out at the same moment, and a crowd of students packed the one staircase while the lecture screen stalled."},
	"lunch_rush_overflow": {"banner": "Lunch break. The courtyard fills up.", "seen": "At lunch the queue for the one open counter wound around the courtyard, the bins overflowed, and the portal slowed down for everyone online."},
	"vents_cleaned_retry": {"banner": "Raghu opens the PC and blows out the dust.", "seen": "Raghu cleaned the dust out of the vents and played the video again. It ran smoothly for a few minutes, then began to stutter again while the PC's fan roared."},
	"class_rush_at_gate": {"banner": "It's ten to nine. Here comes the rush.", "seen": "Just before nine, a college bus stopped in the lane behind the city bus, and a crowd of students crossed the road between the cars to reach the gate."},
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
	# The sound never jumps: it fades in over at least ~12 s as a soft drizzle, and fades out slowly.
	if on:
		Sfx.rain_to(intensity * 0.65, maxf(seconds * 2.0, 12.0))
	else:
		Sfx.rain_to(0.0, maxf(seconds, 6.0))
	var tw := ctx.create_tween()
	var from := 0.0 if on else 1.0
	var to := 1.0 if on else 0.0
	tw.tween_method(func(a: float) -> void: Street.apply_rain_mood(refs, a), from, to, float(refs.get("rain_tween", seconds)))

## After `delay` seconds, grow the rain (drops and sound together) to `to_intensity` over `seconds`.
static func _swell_rain(ctx: Node, refs: Dictionary, delay: float, to_intensity: float, seconds: float) -> void:
	var tw := ctx.create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func() -> void:
		var rain: GPUParticles3D = refs.get("rain")
		if rain != null and rain.emitting:   # skip if the rain was already switched off
			Sfx.rain_to(to_intensity, seconds)
			ctx.create_tween().tween_property(rain, "amount_ratio", to_intensity, seconds))

## The people an event brings in are evidence the player must be able to see, so they always get a model.
static func _event_look(i: int) -> Dictionary:
	var d: Dictionary = (STUDENT_LOOKS[i % STUDENT_LOOKS.size()] as Dictionary).duplicate()
	d["priority"] = true
	return d

## Runs one event effect. Returns {"banner": String, "seen": String}.
static func run(effect: String, refs: Dictionary, ctx: Node) -> Dictionary:
	var info: Dictionary = DESCRIPTIONS.get(effect, {"banner": "Something changes on the street.", "seen": "Something changed on the street."})
	match effect:
		"road_floods":
			rain_on(ctx, refs, true, 6.0, DRIZZLE)
			_swell_rain(ctx, refs, 12.0, 0.9, 22.0)   # it starts as a drizzle and builds into heavy rain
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
			_rise_flood(ctx, refs, float(refs.get("pool_offset", -0.12)), 14.0)
		"class_rush_at_gate":
			_class_rush(ctx, refs)
		"tanker_at_canteen":
			_tanker_arrives(ctx, refs)
		"vents_cleaned_retry":
			_vents_retry(ctx, refs)
		"period_bell_crush":
			_period_bell(ctx, refs)
		"lunch_rush_overflow":
			_lunch_rush(ctx, refs)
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
	var tw := _drive_in(ctx, jam, 40.0, float(refs.get("jam_to", 0.0)), 7.0)
	tw.tween_callback(func() -> void: Kit.set_solid(jam, true))   # solid once it has stopped
	tw.tween_callback(func() -> void: Sfx.play("honk", -8.0))
	tw.tween_interval(1.4)
	tw.tween_callback(func() -> void: Sfx.play("honk", -10.0))

static func _van_arrives(ctx: Node, refs: Dictionary) -> void:
	var holder: Node3D = refs.get("world")
	if holder == null:
		return
	var vz := float(refs.get("van_z", -3.1))      # the lane the van parks in and where it stops: a level can move them
	var vx := float(refs.get("van_stop", 6.5))
	var van := Props.van(holder, Vector3(VAN_START_X, 0, vz), VAN_YAW, Color("eceff4"), "FRESH FOODS")
	refs["van"] = van
	Kit.set_solid(van, false)
	var tw := _drive_in(ctx, van, VAN_START_X, vx, 5.0)
	tw.tween_callback(func() -> void: Kit.set_solid(van, true))
	tw.tween_callback(func() -> void: Sfx.play("honk", -9.0))
	# two workers start unloading crates at the back of the van
	tw.tween_callback(func() -> void:
		for i in 2:
			var w := Person.new()
			holder.add_child(w)
			w.build({"skin": Color("a06b46"), "hair": Color("15110e"), "hair_style": "short", "top": Color("e8873a"), "bottom": Color("2a2d3a"), "outfit": "shirt", "priority": true})
			w.position = Vector3(vx + 2.5 + i * 1.0, 0.0, vz + 0.5 + i * 0.6)
			w.rotation.y = Kit.yaw_to(-1.0, 0.0)
			w.talking = true
		Props.crate_stack(holder, Vector3(vx + 3.3, 0.0, vz - 1.1), 0.0, 6, 7))
	# the queue behind it
	var jam: Node3D = refs.get("jam")
	if jam != null:
		jam.visible = true
		var t2 := _drive_in(ctx, jam, 30.0, 0.0, 6.0, 3.0)
		t2.tween_callback(func() -> void: Kit.set_solid(jam, true))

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

# ---- vehicles arriving from the far end of the street -----------------------------------------------
## Slides `node` along x from `from_x` to `to_x`. Vehicles stay hidden while any part of them is
## still beyond the ROAD CLOSED barricade, so nothing visibly drives through it.
static func _drive_in(ctx: Node, node: Node3D, from_x: float, to_x: float, seconds: float, delay: float = 0.0) -> Tween:
	node.position.x = from_x
	_hide_beyond_barricade(node)
	var tw := ctx.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_method(func(x: float) -> void:
		node.position.x = x
		_hide_beyond_barricade(node), from_x, to_x, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	return tw

## Vehicles driving in stay hidden until they are past the barricade at the end of the street. The campus has no barricade
## (the public road beyond its gate is in view), so level_scene.gd turns this off there.
static var hide_beyond := true

static func _hide_beyond_barricade(node: Node3D) -> void:
	if not hide_beyond:
		node.visible = true
		return
	var limit := Street.HALF_LEN
	if node.has_meta("half_len"):
		node.visible = node.global_position.x + float(node.get_meta("half_len")) < limit
		return
	for child in node.get_children():
		if child is Node3D:
			var c := child as Node3D
			c.visible = c.global_position.x + float(c.get_meta("half_len", 2.5)) < limit

## Where the vehicles of the level's events will stand, as boxes for people to keep out of (walk_clear.gd): the van and the
## tanker are built when their event fires, so the street cannot see them until then. The traffic jam is built hidden
## and is found in the level itself.
static func reserved(events: Array, refs: Dictionary) -> Array:
	var out: Array = []
	var scratch := Node3D.new()
	for ef in events:
		match str(ef):
			"lane_blocked_by_unloading":
				var van := Props.van(scratch, Vector3.ZERO, 0.0)
				out.append_array(WalkClear.swept_prop(van, Vector3(float(refs.get("van_stop", 6.5)), 0.0, float(refs.get("van_z", -3.1))), VAN_YAW))
			"tanker_at_canteen":
				out.append_array(WalkClear.swept_prop(Props.water_tanker(scratch, Vector3.ZERO, 0.0), TANKER_STOP, TANKER_YAW))
	scratch.free()
	return out

## Adds to tween `t` the walk of `p` from `a` to `b`, round whatever is solid in between. The pace is the straight line's
## (`seconds` for a to b), so a longer way takes longer; `p` turns to face each leg.
static func _walk_to(t: Tween, p: Node3D, boxes: Array, a: Vector3, b: Vector3, seconds: float) -> void:
	var pts: Array = WalkClear.route(boxes, Vector2(a.x, a.z), Vector2(b.x, b.z))
	var pace := maxf(0.1, a.distance_to(b) / maxf(seconds, 0.1))
	var from := a
	for q in pts:
		var to := Vector3((q as Vector2).x, b.y, (q as Vector2).y)
		var leg_from := from
		t.tween_callback(func() -> void: p.rotation.y = Kit.yaw_to(to.x - leg_from.x, to.z - leg_from.z))
		t.tween_property(p, "position", to, maxf(0.15, from.distance_to(to) / pace))
		from = to

# ---- CMR IT College: the nine o'clock rush ---------------------------------------------------------------
const STUDENT_LOOKS: Array = [
	{"skin": Color("b07850"), "hair": Color("15110e"), "hair_style": "short", "top": Color("3a6fd0"), "bottom": Color("2a2d3a"), "outfit": "shirt", "accessories": ["bag", "lanyard"]},
	{"skin": Color("c08a62"), "hair": Color("15110e"), "hair_style": "long", "top": Color("e07aa0"), "bottom": Color("3b4a8a"), "outfit": "kurta", "female": true, "accessories": ["bag", "lanyard"]},
	{"skin": Color("96613c"), "hair": Color("1a1410"), "hair_style": "short", "top": Color("e8e4d6"), "bottom": Color("30343c"), "outfit": "shirt", "accessories": ["bag"]},
	{"skin": Color("a06b46"), "hair": Color("15110e"), "hair_style": "bun", "top": Color("2f9e8f"), "bottom": Color("2a2d3a"), "outfit": "kurta", "female": true, "accessories": ["bag", "lanyard"]},
	{"skin": Color("b98258"), "hair": Color("15110e"), "hair_style": "cap", "top": Color("d8a02a"), "bottom": Color("2d3a5a"), "outfit": "shirt", "accessories": ["bag"]},
]

static func _class_rush(ctx: Node, refs: Dictionary) -> void:
	var holder: Node3D = refs.get("world")
	if holder == null:
		return
	# the college bus pulls up behind the city bus, in the same lane
	var cbus := Props.bus(holder, Vector3(40, 0, 2.5), PI / 2.0, Color("eef0f4"), "COLLEGE BUS")
	refs["college_bus"] = cbus
	Kit.set_solid(cbus, false)
	var tw := _drive_in(ctx, cbus, 40.0, 6.6, 6.0)
	tw.tween_callback(func() -> void:
		Kit.set_solid(cbus, true)
		Sfx.play("honk", -8.0))
	# then a crowd of students gets off and crosses between the cars to the gate
	tw.tween_callback(func() -> void: _students_cross(ctx, holder))
	_bring_jam(ctx, refs)

static func _students_cross(ctx: Node, holder: Node3D) -> void:
	# off the bus on the kerb side, round the front of the bus, then straight across to the gate
	for i in 9:
		var p := Person.new()
		holder.add_child(p)
		p.build(_event_look(i))
		var door := Vector3(2.4 + (i % 5) * 0.9, 0.0, 4.15 + (i / 5) * 0.35)
		var corner := Vector3(0.7 - (i % 3) * 0.55, 0.0, 4.1)
		var gate := Vector3(-0.6 + (i % 4) * 0.5, 0.12, -9.0)
		p.position = door
		p.walk_amount = 1.2
		p.visible = false
		var t := ctx.create_tween()
		t.tween_interval(0.4 * i)
		t.tween_callback(func() -> void:
			p.visible = true
			p.rotation.y = Kit.yaw_to(corner.x - door.x, corner.z - door.z))
		t.tween_property(p, "position", corner, maxf(0.6, door.distance_to(corner) / 1.6))
		t.tween_callback(func() -> void: p.rotation.y = Kit.yaw_to(gate.x - corner.x, gate.z - corner.z))
		t.tween_property(p, "position", gate, 7.5 + (i % 3) * 0.7)
		t.tween_callback(p.queue_free)

# ---- CMRIT campus: the lunchtime tanker -----------------------------------------------------------------
static func _tanker_arrives(ctx: Node, refs: Dictionary) -> void:
	var holder: Node3D = refs.get("world")
	if holder == null:
		return
	var tanker := Props.water_tanker(holder, Vector3(TANKER_START_X, 0, TANKER_STOP.z), TANKER_YAW, "WATER TANKER")
	refs["tanker"] = tanker
	Kit.set_solid(tanker, false)
	var tw := _drive_in(ctx, tanker, TANKER_START_X, TANKER_STOP.x, 6.0)
	tw.tween_callback(func() -> void:
		Kit.set_solid(tanker, true)
		Sfx.play("honk", -9.0))
	# students arrive from the canteen with cans and line up on the north kerb beside the tanker
	tw.tween_callback(func() -> void:
		var boxes: Array = WalkClear.collect(holder, refs)   # the tanker is in place and solid by now: they walk round it
		for i in 5:
			var p := Person.new()
			holder.add_child(p)
			p.build(_event_look(i))
			var spot := Vector3(7.0 + i * 0.95, 0.12, -5.3)
			var start := Vector3(9.0 + (i % 3) * 0.6, 0.12, 4.6)
			p.position = start
			p.walk_amount = 1.1
			p.rotation.y = Kit.yaw_to(spot.x - start.x, spot.z - start.z)
			var can := Kit.cyl(holder, spot + Vector3(0.0, 0.17, 0.35), 0.12, 0.34, Color("2f7fc8"), -1.0, 8)
			can.visible = false
			var t := ctx.create_tween()
			t.tween_interval(0.35 * i)
			_walk_to(t, p, boxes, start, spot, 6.5 + 0.4 * i)
			t.tween_callback(func() -> void:
				p.walk_amount = 0.0
				p.rotation.y = Kit.yaw_to(0.0, 1.0)
				can.visible = true))


# ---- CMRIT campus hub: the bell and the lunch rush ------------------------------------------------------
## People that walk to `spots` and stand there. Not solid, so they can never trap the player.
static func _crowd_to(ctx: Node, holder: Node3D, refs: Dictionary, list: Array, count: int, from_x: float, spots: Array, face: Vector3, seconds: float) -> void:
	var boxes: Array = WalkClear.collect(holder, refs)   # they walk round vehicles and props, never through
	for i in count:
		var p := Person.new()
		holder.add_child(p)
		p.build(_event_look(i))
		var spot: Vector3 = spots[i % spots.size()]
		var start := Vector3(from_x + float(i % 4) * 0.8, 0.12, 4.2 + float(i % 3) * 0.7)
		var out := WalkClear.push_out(boxes, Vector2(start.x, start.z), 0.35)
		start = Vector3(out.x, start.y, out.y)
		p.position = start
		p.walk_amount = 1.1
		p.rotation.y = Kit.yaw_to(spot.x - start.x, spot.z - start.z)
		list.append(p)
		var t := ctx.create_tween()
		t.tween_interval(0.12 * float(i))
		_walk_to(t, p, boxes, start, spot, seconds + 0.15 * float(i % 5))
		t.tween_callback(func() -> void:
			p.walk_amount = 0.0
			p.rotation.y = Kit.yaw_to(face.x - spot.x, face.z - spot.z)
			p.freeze())   # standing for good: one mesh instead of eight

## The classroom video: "stutter" (jerky frames, low frame rate), "smooth" (even, 24 fps). Game data, labelled as such.
static func video_mode(refs: Dictionary, mode: String) -> void:
	var scr: MeshInstance3D = refs.get("video_screen")
	if scr != null and scr.material_override is ShaderMaterial:
		(scr.material_override as ShaderMaterial).set_shader_parameter("jitter", 1.0 if mode == "stutter" else 0.0)
	var lbl: Label3D = refs.get("video_label")
	if lbl != null:
		lbl.text = "VIDEO   9 fps   (game data)" if mode == "stutter" else "VIDEO   24 fps   (game data)"
		lbl.modulate = Color("ff9a7a") if mode == "stutter" else Color("8ae3a8")
	# the class: while the video stutters a couple of students put a hand up; when it plays well they settle
	var hands_up: Node3D = refs.get("class_hands_up")
	var hands_down: Node3D = refs.get("class_hands_down")
	if hands_up != null and hands_down != null:
		hands_up.visible = mode == "stutter"
		hands_down.visible = mode != "stutter"
	# the PC's fan: roaring while the chip is hot, quiet once it is cool
	var fan: AudioStreamPlayer3D = refs.get("pc_fan_snd")
	if fan != null and is_instance_valid(fan):
		fan.stream = Sfx._stream("fan_hot" if mode == "stutter" else "fan_soft")
		fan.volume_db = -9.0 if mode == "stutter" else -19.0
		fan.play()
	var tl: Label3D = refs.get("pc_temp_label")
	if tl != null:
		tl.text = "CPU 95 C   (game data)" if mode == "stutter" else "CPU 52 C   (game data)"
		tl.modulate = Color("ff9a7a") if mode == "stutter" else Color("8ae3a8")

## Raghu cleans the vents and replays the video: it runs well for a few minutes, then the stutter comes back.
static func _vents_retry(ctx: Node, refs: Dictionary) -> void:
	var holder: Node3D = refs.get("world")
	if holder == null:
		return
	Sfx.play("chime", -10.0)
	var vent: Vector3 = refs.get("pc_vent_pos", Vector3.ZERO)
	# the technician walks to the PC, works at it (hands busy), and walks back
	var npcs: Variant = ctx.get("npcs")
	if npcs is Dictionary and (npcs as Dictionary).has("raghu_tech") and refs.has("raghu_work_spot"):
		var rg: Node3D = (npcs as Dictionary)["raghu_tech"]["node"]
		var home: Vector3 = rg.position
		var home_yaw: float = rg.rotation.y
		var spot: Vector3 = refs["raghu_work_spot"]
		var wtw := ctx.create_tween()
		wtw.tween_callback(func() -> void:
			rg.rotation.y = Kit.yaw_to(spot.x - rg.position.x, spot.z - rg.position.z)
			rg.set("walk_amount", 1.0))
		wtw.tween_property(rg, "position", spot, 1.4)
		wtw.tween_callback(func() -> void:
			rg.rotation.y = 0.0   # facing the PC (north)
			rg.set("walk_amount", 0.0)
			rg.set("talking", true))
		wtw.tween_interval(5.0)
		wtw.tween_callback(func() -> void:
			rg.set("talking", false)
			rg.rotation.y = Kit.yaw_to(home.x - rg.position.x, home.z - rg.position.z)
			rg.set("walk_amount", 1.0))
		wtw.tween_property(rg, "position", home, 1.4)
		wtw.tween_callback(func() -> void:
			rg.set("walk_amount", 0.0)
			rg.rotation.y = home_yaw)
	# a cloud of dust leaves the vents
	for k in 16:
		var puff := Kit.sphere(holder, vent, 0.035 + 0.015 * float(k % 3), Color("8a8478"), 1.0, 6)
		puff.set_meta("no_merge", true)
		var dir := Vector3(0.6 + float(k % 4) * 0.12, 0.25 + float(k % 5) * 0.1, -0.35 + float(k % 7) * 0.12)
		var tw := ctx.create_tween().set_parallel(true)
		tw.tween_property(puff, "position", vent + dir * 1.4, 2.6).set_delay(float(k) * 0.12)
		tw.tween_property(puff, "scale", Vector3.ONE * 1.7, 2.6).set_delay(float(k) * 0.12)
		tw.chain().tween_callback(puff.queue_free)
	var seq := ctx.create_tween()
	seq.tween_interval(4.0)
	seq.tween_callback(func() -> void: video_mode(refs, "smooth"))   # clean and cool: it plays well
	seq.tween_interval(7.0)
	seq.tween_callback(func() -> void:
		var cap: Label3D = refs.get("video_caption")
		if cap != null:
			cap.text = "7 minutes later..."
			cap.visible = true)
	seq.tween_interval(2.5)
	seq.tween_callback(func() -> void:
		video_mode(refs, "stutter")   # the processor is flat out again and slows itself down
		var cap2: Label3D = refs.get("video_caption")
		if cap2 != null:
			cap2.text = "The PC is hot again."
		Sfx.play("click", -6.0))
	seq.tween_interval(3.0)
	seq.tween_callback(func() -> void:
		var cap3: Label3D = refs.get("video_caption")
		if cap3 != null:
			cap3.visible = false)

static func _period_bell(ctx: Node, refs: Dictionary) -> void:
	var holder: Node3D = refs.get("world")
	if holder == null:
		return
	Sfx.play("chime", -4.0)
	var lbl: Label3D = refs.get("projector_label")
	if lbl != null:
		lbl.text = "LECTURE HALL 2\nNO SIGNAL"
		lbl.modulate = Color("ff8a7a")
	# 14 students from both sides squeeze into the foot of the one staircase
	var spots: Array = []
	for k in 14:
		spots.append(Vector3(-13.6 + float(k % 5) * 0.62, 0.12, -4.0 - float(k / 5) * 0.55))
	var list: Array = refs.get("period_crowd", [])
	_crowd_to(ctx, holder, refs, list, 14, -18.0, spots, Vector3(-12.0, 0.12, -6.5), 4.5)
	refs["period_crowd"] = list

static func _lunch_rush(ctx: Node, refs: Dictionary) -> void:
	var holder: Node3D = refs.get("world")
	if holder == null:
		return
	Sfx.play("chime", -6.0)
	# a long queue for the one open counter, along the north pavement of the courtyard
	var spots: Array = []
	for k in 12:
		spots.append(Vector3(16.6 + float(k % 6) * 0.9, 0.12, -5.0 - float(k / 6) * 0.5))
	var list: Array = refs.get("lunch_queue", [])
	_crowd_to(ctx, holder, refs, list, 12, 12.0, spots, Vector3(15.8, 0.12, -6.9), 5.0)
	refs["lunch_queue"] = list
	var trash: Node3D = refs.get("overflow_trash")
	if trash != null:
		trash.visible = true
		trash.scale = Vector3(1, 0.1, 1)
		ctx.create_tween().tween_property(trash, "scale", Vector3.ONE, 3.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for w in refs.get("net_warn", []):
		(w as Node3D).visible = true
	var lbl: Label3D = refs.get("projector_label")
	if lbl != null:
		lbl.text = "LECTURE HALL 2\nBUFFERING..."
		lbl.modulate = Color("ffd27a")
