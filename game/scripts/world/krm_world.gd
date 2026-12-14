extends RefCounted
## KR Market level 1 (krm_l1), Phase 1 grey-box layout. Replaces the wide straight street for this level only.
##
## Route:  approach street (x 26 -> -2)  ->  plaza (x -2 .. -14)  ->  heritage gate (facade plane x = -14)
##         ->  arched market hall behind it (x -17.6 .. -44);  and, south of the plaza, the flower market
##         on the ground under the flyover (z 9 .. 24, x -46 .. 4).
## It is mirrored on purpose: the approach street runs east so the traffic jam still arrives from +X exactly as
## weather.gd's `_drive_in` expects. Coordinates: +X east, +Z south, ground at y = 0 everywhere (no kerbs yet).
## Every number that moves a gameplay contract is logged in docs/geo/changes.md.

const Kit := preload("res://scripts/world/kit.gd")
const Props := preload("res://scripts/world/props.gd")
const Street := preload("res://scripts/world/street.gd")
const KrmGate := preload("res://scripts/world/krm_gate.gd")
const KrmBlock := preload("res://scripts/world/krm_block.gd")
const Pal := preload("res://scripts/world/palette.gd")
const DecalAtlas := preload("res://scripts/world/decal_atlas.gd")

const STREET_E := 26.0      # far end of the approach street (the barricade; jam vehicles appear from behind it)
const STREET_W := -2.0      # where the approach street opens into the plaza
const ROW_Z := 5.5          # building fronts of the approach street (z = +-5.5: 11 m between facades; the OSM lanes behind the market are narrower still)
const ROAD_HALF := 2.6      # the road strip down the middle
const GATE_X := -14.0       # front plane of the heritage gate facade
const HALL_END := -44.0
const FLY_Z0 := 10.5        # flyover deck, south of the gate
const FLY_Z1 := 19.5
const FLY_CLEAR := 5.4      # clearance under the deck
const WORLD_X0 := -48.0
const WORLD_X1 := 27.5
const WORLD_Z0 := -20.0
const WORLD_Z1 := 30.0

## Daylight grade for KR Market, aimed at the POLYGON-City references (docs/refs/look/g2, g3): a warm sun at ~48 degrees
## against a cool sky, so lit surfaces go warm and shadowed ones go cool. Targets are in docs/look/00_baseline.md.
const MOOD := {
	"sky_top": Pal.CLEAR_SKY_TOP, "sky_hor": Pal.CLEAR_SKY_HOR, "ground": Pal.DUSTY_PAVEMENT,
	"ambient": Color("b8ab9a"), "ambient_e": 0.98,
	"sun": Pal.SUNLIGHT, "sun_e": 1.7, "sun_rot": Vector3(-46.0, 40.0, 0.0),
	"fog": Pal.DAY_FOG, "fog_d": Pal.CLEAR_AIR,
}

## After the drizzle (brief: sun -40%, grey-blue sky, saturation -10%, contrast -5%, blacks still lifted, 3 s tween).
## The old rain mood cut the sun by 82% and made the fog seven times denser, which is what turned it into a milky wash.
const RAIN_MOOD := {
	"sky_top": Color("7e8fa2"), "sky_hor": Pal.RAIN_SKY, "ground": Pal.DRAIN_STONE,   # horizon = the sheet's rain sky; the top a little bluer
	"ambient": Color("8f9aa6"), "ambient_e": 1.18,
	"sun": Color("dfe6f2"), "sun_e": 1.02,          # 1.7 * 0.6
	"fog": Pal.RAIN_FOG, "fog_d": 0.0065,
}
const RAIN_GRADE := {"saturation": 0.9, "contrast": 0.95}   # 1.0 * 0.9 and 1.0 * 0.95
const RAIN_TWEEN := 3.0

## Where background walkers and the crowd may drift: {x0, x1, z0, z1}. Walkable, away from stall counters.
const LANES: Array = [
	{"x0": -1.0, "x1": 25.0, "z0": -2.7, "z1": -1.7},      # approach street, north side of the lane
	{"x0": 5.0, "x1": 25.0, "z0": 1.7, "z1": 2.7},         # approach street, south side of the lane
	{"x0": -1.0, "x1": 25.0, "z0": -1.2, "z1": 1.2},       # approach street, the middle of the lane (the crowd is thickest here)
	{"x0": -1.0, "x1": 25.0, "z0": -1.2, "z1": 1.2},
	{"x0": -1.0, "x1": 25.0, "z0": -2.7, "z1": -1.7},
	{"x0": -13.0, "x1": -3.0, "z0": -8.0, "z1": 8.0},      # plaza
	{"x0": -43.0, "x1": 2.0, "z0": 9.5, "z1": 12.5},       # flower market, north edge of the deck
	{"x0": -43.0, "x1": 2.0, "z0": 20.0, "z1": 22.5},      # flower market, south edge
	{"x0": -43.0, "x1": 2.0, "z0": 16.5, "z1": 18.7},      # flower market, the main lane under the deck (twice: it is the busy one)
	{"x0": -43.0, "x1": 2.0, "z0": 16.5, "z1": 18.7},
]

static func build_street(root: Node3D, level_id: String) -> Dictionary:
	var refs: Dictionary = {}
	Props.stall_points.clear()
	Props.flower_points.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(level_id)
	var mood: Dictionary = MOOD
	refs["mood"] = mood
	refs["lanes"] = LANES
	refs["rain_mood"] = RAIN_MOOD
	refs["rain_grade"] = RAIN_GRADE
	refs["rain_tween"] = RAIN_TWEEN
	refs["van_z"] = -2.2         # level 2: the unloading van parks in the painted service lane and stops here
	refs["van_stop"] = 7.5
	refs["pool_offset"] = 0.0    # level 3: the pool around the heap shows 10 cm of water (the old road was lower than its pavement)
	refs["kerb_z"] = 1000.0      # flat ground: crowd figures never step up onto a pavement
	refs["jam_to"] = 0.0         # the queue stops on the approach street (positions are set in layouts.gd:_jam_krm)
	refs["probe_box"] = {"center": Vector3(-10.0, 5.0, 4.0), "size": Vector3(90.0, 12.0, 46.0)}
	_ground(root, refs)
	var shops := _approach_street(root, rng)
	refs["shops"] = shops
	_masses(root, rng)
	_gate(root)
	_hall(root)
	_flyover(root)
	_trees(root, rng)
	_skyline(root, rng)
	_overhead(root)
	_lamps(root)
	Street._environment(root, refs, mood)
	_look(refs)
	_flood(root, refs, level_id)
	Street._grime(root, refs, shops, false, _gate_wall_quads())
	Street._barricade(root, STREET_E + 0.15, 1.0, "ROAD CLOSED")
	Kit.collider(root, Vector3(STREET_E + 0.7, 3.0, 0.0), Vector3(1.0, 8.0, 2.0 * ROW_Z))
	return refs

## Dev knob: read a float from an environment variable (used to tune the grade against docs/refs/look), else the default.
static func _knob(name: String, default: float) -> float:
	var v := OS.get_environment(name)
	return float(v) if v != "" else default

## Tone mapping, contrast, shadows and ambient occlusion per quality tier (same grade on every tier; only the cost differs).
static func _look(refs: Dictionary) -> void:
	var env: Environment = refs["env"]
	var sun: DirectionalLight3D = refs["sun"]
	var tm := OS.get_environment("KRM_TONEMAP")   # dev: A/B the tone mapper (filmic | aces | agx)
	match tm:
		"aces": env.tonemap_mode = Environment.TONE_MAPPER_ACES
		"agx": env.tonemap_mode = Environment.TONE_MAPPER_AGX
		"filmic": env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		_: env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var expo := _knob("KRM_EXPO", 0.68)
	var sat := _knob("KRM_SAT", 1.0)   # the palette sheet: keep saturation low
	var con := _knob("KRM_CON", 1.0)
	env.tonemap_exposure = expo
	env.adjustment_enabled = true
	env.adjustment_contrast = con
	env.adjustment_saturation = sat
	refs["sat_dry"] = sat
	refs["con_dry"] = con
	env.glow_intensity = 0.25
	env.fog_sky_affect = 0.15
	env.fog_light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 70.0
	sun.shadow_blur = 1.2
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.2
	env.ssao_power = 1.6
	env.ssao_detail = 0.5
	refs["ssao_ok"] = true
	Street.apply_tier(refs)   # glow, SSAO and the shadow atlas size for the chosen tier

# ---- ground -------------------------------------------------------------------------------------------
static func _ground(root: Node3D, refs: Dictionary) -> void:
	var shader := Shader.new()
	shader.code = Street.ROAD_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("dry_color", Pal.DUSTY_PAVEMENT)   # dusty pavement slabs
	mat.set_shader_parameter("wet_color", Pal.DRAIN_STONE.darkened(0.45))
	mat.set_shader_parameter("slab_amt", 1.0)
	mat.set_shader_parameter("wetness", 0.0)
	mat.set_shader_parameter("detail", 0.0 if Settings.quality == 0 else 1.0)
	mat.set_shader_parameter("tint2", Pal.MUD_SILT)   # darker, greyer patches so the dirt does not read as one flat colour
	mat.set_shader_parameter("tint_amt", 0.75)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var w := WORLD_X1 - WORLD_X0
	var d := WORLD_Z1 - WORLD_Z0
	bm.size = Vector3(w, 0.2, d)
	mi.mesh = bm
	mi.position = Vector3((WORLD_X0 + WORLD_X1) * 0.5, -0.1, (WORLD_Z0 + WORLD_Z1) * 0.5)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	refs["road_mat"] = mat
	Kit.collider(root, Vector3((WORLD_X0 + WORLD_X1) * 0.5, -0.5, (WORLD_Z0 + WORLD_Z1) * 0.5), Vector3(w, 1.0, d))
	# the road strip of the approach street (darker asphalt) with a low kerb line each side
	Kit.box(root, Vector3((STREET_E + STREET_W) * 0.5, 0.004, 0.0), Vector3(STREET_E - STREET_W, 0.008, 2.0 * ROAD_HALF), Pal.DRY_ASPHALT)
	for sz in [-1.0, 1.0]:
		Kit.box(root, Vector3((STREET_E + STREET_W) * 0.5, 0.05, sz * (ROAD_HALF + 0.12)), Vector3(STREET_E - STREET_W, 0.1, 0.24), Pal.DUSTY_PAVEMENT)

# ---- approach street --------------------------------------------------------------------------------------
static func _approach_street(root: Node3D, rng: RandomNumberGenerator) -> Array:
	var shops: Array = []
	var names: Array = Street.SHOP_NAMES["krm"]
	var use_kn: bool = Settings.quality > 0 and Kit.kn_font() != null
	for side in [-1.0, 1.0]:
		var x := STREET_W if side < 0.0 else 4.0
		var idx := 0
		while x < STREET_E - 0.5:
			var w := minf(rng.randf_range(5.0, 7.5), STREET_E - x)
			if STREET_E - (x + w) < 3.0:
				w = STREET_E - x   # the last building runs right up to the end of the street: no gap behind the barricade
			var holder := Node3D.new()
			holder.position = Vector3(x + w * 0.5, 0.0, side * ROW_Z)
			holder.rotation.y = 0.0 if side > 0.0 else PI
			root.add_child(holder)
			var ni := (idx + (0 if side > 0.0 else 3)) % names.size()
			var kn := str(Street.SHOP_NAMES_KN[ni % Street.SHOP_NAMES_KN.size()]) if use_kn else ""
			var h := KrmBlock.build(holder, w, rng.randi_range(3, 5), rng, PLASTER[rng.randi() % PLASTER.size()], str(names[ni]), kn)
			shops.append({"x": x + w * 0.5, "side": side, "w": w - 1.2, "bw": w, "h": h, "z": ROW_Z, "y0": 0.0})
			x += w + 0.1
			idx += 1
	return shops

## Solid blocks that close the world and give the plaza and flower market their walls. Plain for now.
static func _mass(root: Node3D, x0: float, x1: float, z0: float, z1: float, h: float, col: Color) -> void:
	var c := Vector3((x0 + x1) * 0.5, h * 0.5, (z0 + z1) * 0.5)
	var s := Vector3(x1 - x0, h, z1 - z0)
	Kit.box(root, c, s, col)
	Kit.collider(root, c, s)

## Warm Indian-street plaster, from the references: ochre, terracotta, saffron, dusty pink, faded turquoise, lilac, cream.
const PLASTER: Array[Color] = Pal.WALLS

static func _masses(root: Node3D, rng: RandomNumberGenerator) -> void:
	var f := PLASTER
	# behind the approach street rows
	_mass(root, STREET_W, STREET_E, -20.0, -ROW_Z - 9.0, 13.0, f[1])
	_mass(root, 4.0, STREET_E, ROW_Z + 9.0, 24.0, 13.0, f[4])
	# plaza walls: north side, and the corner east of the street
	_mass(root, GATE_X, STREET_W, WORLD_Z0, -10.0, 12.0, f[rng.randi() % f.size()])
	_mass(root, GATE_X - 32.0, GATE_X, -20.0, -9.0, 11.0, f[2])
	# the east edge of the world beside the barricade, and the ground south of the approach street's south row
	_mass(root, STREET_E, WORLD_X1, WORLD_Z0, -ROW_Z, 13.0, f[3])
	_mass(root, STREET_E, WORLD_X1, ROW_Z, WORLD_Z1, 13.0, f[0])
	_mass(root, 4.0, STREET_E, 24.0, WORLD_Z1, 12.0, f[6])
	# the flower market's walls: south, west
	_mass(root, WORLD_X0, 4.0, 24.0, WORLD_Z1, 12.0, f[6])
	_mass(root, WORLD_X0, HALL_END - 0.25, WORLD_Z0, WORLD_Z1, 12.0, f[5])

## A blue municipal sign on a pole, like the ones in refs 01 and 04 (invented wording, no real signs).
static func sign_pole(root: Node3D, pos: Vector3, text: String) -> void:
	Kit.cyl(root, pos + Vector3(0, 1.7, 0), 0.05, 3.4, Color("3a3f48"), -1.0, 6)
	Kit.collider(root, pos + Vector3(0, 1.0, 0), Vector3(0.25, 2.0, 0.25))
	Kit.box(root, pos + Vector3(0, 3.0, 0), Vector3(1.5, 0.75, 0.06), Color("2f6fb0"))
	var l := Kit.label3d(root, pos + Vector3(0, 3.0, 0.045), text, 30, Color("f4f0e4"), 0.0, 0.0085)
	l.outline_size = 0
	var l2 := Kit.label3d(root, pos + Vector3(0, 3.0, -0.045), text, 30, Color("f4f0e4"), PI, 0.0085)
	l2.outline_size = 0

## Wall quads for the grime overlay on the gate facade (the plane x = GATE_X), leaving the arch itself clear.
static func _gate_wall_quads() -> Array:
	var x := GATE_X + 0.012
	var out: Array = []
	for z in [[-9.0, -2.35], [2.35, 9.0]]:
		out.append({"a": Vector3(x, 0.0, z[0]), "b": Vector3(x, 0.0, z[1]), "c": Vector3(x, 11.0, z[1]), "d": Vector3(x, 11.0, z[0])})
	out.append({"a": Vector3(x, 4.95, -2.35), "b": Vector3(x, 4.95, 2.35), "c": Vector3(x, 11.0, 2.35), "d": Vector3(x, 11.0, -2.35)})
	# the long walls facing the flower market: the hall's south wall (z = 9) and the plastered block behind the market (z = 24)
	out.append({"a": Vector3(HALL_END, 0.0, 9.012), "b": Vector3(GATE_X - 3.6, 0.0, 9.012), "c": Vector3(GATE_X - 3.6, 8.0, 9.012), "d": Vector3(HALL_END, 8.0, 9.012), "lat": 0.0})
	out.append({"a": Vector3(WORLD_X0 + 1.0, 0.0, 23.988), "b": Vector3(4.0, 0.0, 23.988), "c": Vector3(4.0, 11.0, 23.988), "d": Vector3(WORLD_X0 + 1.0, 11.0, 23.988), "lat": 0.0})
	return out

# ---- the heritage gate (visuals live in krm_gate.gd; only the colliders are here) ----------------------------------------------
static func _gate(root: Node3D) -> void:
	for s in [-1.0, 1.0]:
		Kit.collider(root, Vector3(GATE_X - 1.8, 4.5, s * 5.4), Vector3(3.6, 9.0, 7.2))   # the wall block beside the 3.6 m passage
	KrmGate.build(root, GATE_X)

# ---- the arched market hall behind the gate -------------------------------------------------------------------
static func _hall(root: Node3D) -> void:
	var x0 := GATE_X - 3.6
	var len := x0 - HALL_END
	var cx := (x0 + HALL_END) * 0.5
	var wall := Pal.OLD_PLASTER
	for s in [-1.0, 1.0]:
		var c := Vector3(cx, 4.0, s * 9.0)
		Kit.box(root, c, Vector3(len, 8.0, 0.5), wall)
		Kit.collider(root, c, Vector3(len, 8.0, 0.5))
	Kit.box(root, Vector3(HALL_END, 4.0, 0.0), Vector3(0.5, 8.0, 18.5), wall)
	Kit.collider(root, Vector3(HALL_END, 4.0, 0.0), Vector3(0.5, 8.0, 18.5))
	Kit.box(root, Vector3(cx, 8.2, 0.0), Vector3(len, 0.4, 18.5), Color("5a5a5e"))

# ---- the flyover over the flower market ----------------------------------------------------------------------------
## Ref 02: a low concrete deck with a slim railing, red-brown painted piers, and a dark underside with girders and lights.
static func _flyover(root: Node3D) -> void:
	var x0 := WORLD_X0
	var x1 := 4.0
	var len := x1 - x0
	var cx := (x0 + x1) * 0.5
	var cz := (FLY_Z0 + FLY_Z1) * 0.5
	var concrete := Pal.STAINED_CONCRETE
	Kit.box(root, Vector3(cx, FLY_CLEAR + 0.5, cz), Vector3(len, 1.0, FLY_Z1 - FLY_Z0), concrete)
	Kit.box(root, Vector3(cx, FLY_CLEAR - 0.01, cz), Vector3(len, 0.06, FLY_Z1 - FLY_Z0), Pal.SHUTTER_GREY.darkened(0.3))   # dark underside
	for gz in [-3.0, 0.0, 3.0]:
		Kit.box(root, Vector3(cx, FLY_CLEAR - 0.27, cz + gz), Vector3(len, 0.5, 0.4), Pal.SHUTTER_GREY)        # girders
	for sz in [FLY_Z0 + 0.15, FLY_Z1 - 0.15]:
		Kit.box(root, Vector3(cx, FLY_CLEAR + 0.12, sz), Vector3(len, 0.5, 0.3), concrete.darkened(0.12))     # edge beam
		Kit.box(root, Vector3(cx, FLY_CLEAR + 1.18, sz), Vector3(len, 0.32, 0.3), concrete.lightened(0.05))   # kerb under the railing
		Kit.box(root, Vector3(cx, FLY_CLEAR + 2.05, sz), Vector3(len, 0.1, 0.12), Color("a8a6a0"))           # top rail
		for bi in int(len / 1.25):
			Kit.box(root, Vector3(x0 + 0.6 + bi * 1.25, FLY_CLEAR + 1.62, sz), Vector3(0.07, 0.85, 0.07), Color("a8a6a0"))
	for px in [-40.0, -30.0, -20.0, -10.0, 0.0]:
		Kit.box(root, Vector3(px, 0.12, cz), Vector3(1.9, 0.24, 2.3), Color("5a5855"))                        # plinth
		Kit.box(root, Vector3(px, FLY_CLEAR * 0.5, cz), Vector3(1.4, FLY_CLEAR, 1.8), Pal.RUSTED_IRON.darkened(0.15))        # painted pier
		Kit.collider(root, Vector3(px, FLY_CLEAR * 0.5, cz), Vector3(1.4, FLY_CLEAR, 1.8))
		Kit.box(root, Vector3(px, FLY_CLEAR - 0.4, cz), Vector3(2.6, 0.8, 6.6), concrete.darkened(0.15))    # pier cap
		Kit.box(root, Vector3(px, 0.8, cz), Vector3(1.44, 0.28, 1.84), Pal.LIMEWASH)                       # white band on the pier
	# tube lights hanging under the deck
	for li in 8:
		for lz in [-2.2, 2.2]:
			Kit.box(root, Vector3(x0 + 4.0 + li * 6.0, FLY_CLEAR - 0.62, cz + lz), Vector3(0.1, 0.08, 1.5), Color("fff0c8"), 0.0, 0.5, 1.6)

## A big shade tree: trunk plus a cluster of flattened leaf blobs (ref 04 has them at the market edge).
static func _tree(root: Node3D, pos: Vector3, s: float, rng: RandomNumberGenerator) -> void:
	Kit.cyl(root, pos + Vector3(0.0, 1.8 * s, 0.0), 0.3 * s, 3.6 * s, Pal.WEATHERED_WOOD, 0.2 * s, 7)
	Kit.collider(root, pos + Vector3(0.0, 1.0, 0.0), Vector3(0.6, 2.0, 0.6))
	var greens: Array[Color] = [Pal.LEAFY, Color("6a8646"), Color("4f6e32"), Color("73904d")]
	for k in 6:
		Kit.sphere(root, pos + Vector3(rng.randf_range(-1.7, 1.7) * s, (4.3 + rng.randf_range(0.0, 1.9)) * s, rng.randf_range(-1.7, 1.7) * s), rng.randf_range(1.7, 2.5) * s, greens[k % 4], 0.85, 8)

static func _trees(root: Node3D, rng: RandomNumberGenerator) -> void:
	for p in [Vector3(-6.0, 0.0, 22.9), Vector3(-15.0, 0.0, 23.0), Vector3(-24.0, 0.0, 22.8), Vector3(-33.0, 0.0, 23.0), Vector3(-41.0, 0.0, 22.7), Vector3(-45.0, 0.0, 12.0)]:
		_tree(root, p, rng.randf_range(0.95, 1.2), rng)

## Wear and litter on the ground (g1 and refs 02, 05): oil stains, trodden petals around the flower stalls and garland tarps,
## and torn posters on the approach street piers. Run after the layout so it knows where the stalls and tarps are.
static func decals(root: Node3D, refs: Dictionary, level_id: String) -> void:
	var q := Settings.quality
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(level_id) + 7
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in [8, 16, 24][q]:
		Street._decal_quad(st, Vector3(rng.randf_range(-44.0, 24.0), 0.012, rng.randf_range(-9.0, 21.0)), rng.randf_range(1.0, 2.4), rng.randf() * TAU, DecalAtlas.STAIN, true)
	for i in [4, 8, 12][q]:   # oil and grime along the lane where the traffic runs
		Street._decal_quad(st, Vector3(rng.randf_range(0.0, 24.0), 0.013, rng.randf_range(-2.4, 2.4)), rng.randf_range(1.2, 2.6), rng.randf() * TAU, DecalAtlas.STAIN, true)
	if q > 0:
		for i in 8:   # trodden petals and leaves along the lane edges, carried out of the stalls
			Street._decal_quad(st, Vector3(rng.randf_range(0.0, 24.0), 0.017, (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(2.2, 3.1)), rng.randf_range(1.6, 2.4), rng.randf() * TAU, DecalAtlas.PETALS, true)
		for p in Props.flower_points:
			Street._decal_quad(st, Vector3(p.x, 0.016, p.z - signf(p.z) * 1.2), 2.0, rng.randf() * TAU, DecalAtlas.PETALS, true)
		for b in refs.get("beds", []):
			Street._decal_quad(st, Vector3(b.x + rng.randf_range(-0.6, 0.6), 0.02, b.y + rng.randf_range(-0.5, 0.5)), rng.randf_range(2.2, 3.0), rng.randf() * TAU, DecalAtlas.PETALS, true)
		var chance := 0.3 if q == 1 else 0.55
		for sh in refs.get("shops", []):
			if rng.randf() < chance:
				var pier := -1.0 if rng.randf() < 0.5 else 1.0
				var px: float = float(sh["x"]) + pier * (float(sh["bw"]) * 0.5 - 0.3)
				var tile := DecalAtlas.POSTER_A if rng.randf() < 0.5 else DecalAtlas.POSTER_B
				Street._decal_quad(st, Vector3(px, 1.7 + rng.randf_range(-0.15, 0.25), float(sh["side"]) * (ROW_Z - 0.015)), 0.6, rng.randf_range(-0.08, 0.08), tile, false)
	var m := StandardMaterial3D.new()
	m.albedo_texture = DecalAtlas.texture()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.9
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

# ---- skyline, wires, lamps, flood ---------------------------------------------------------------------------------------
static func _skyline(root: Node3D, rng: RandomNumberGenerator) -> void:
	for i in 24:
		var x := -95.0 + i * 7.0
		for z in [-36.0, 40.0]:
			var h := rng.randf_range(14.0, 32.0)
			var c := Color(0.22, 0.26, 0.36).lerp(Color(0.34, 0.3, 0.38), rng.randf())
			Kit.box(root, Vector3(x, h * 0.5, z + rng.randf_range(-3.0, 3.0)), Vector3(rng.randf_range(5.0, 9.0), h, rng.randf_range(6.0, 10.0)), c)
	for z in [-24.0, -8.0, 8.0, 24.0]:
		var h2 := rng.randf_range(14.0, 26.0)
		Kit.box(root, Vector3(40.0, h2 * 0.5, z), Vector3(8.0, h2, 8.0), Color(0.24, 0.28, 0.38))
		Kit.box(root, Vector3(-62.0, h2 * 0.5, z), Vector3(8.0, h2, 8.0), Color(0.24, 0.28, 0.38))

static func _overhead(root: Node3D) -> void:
	var palette: Array[Color] = [Color("ffd27a"), Color("ff9a4a"), Color("fff0c0"), Color("ff7a5a")]
	for x in [22.0, 15.0, 8.0, 1.0]:
		Props.string_lights(root, Vector3(x, 6.2, -ROW_Z + 0.4), Vector3(x + 1.0, 6.2, ROW_Z - 0.4), 0.9, 14, palette)
	for k in 3:   # bundles of cables along both sides, and cross-street spans between the blocks
		Props.wire(root, Vector3(STREET_E, 7.6 - k * 0.35, -ROW_Z + 0.5), Vector3(STREET_W, 7.6 - k * 0.35, -ROW_Z + 0.5), 1.1)
		Props.wire(root, Vector3(STREET_E, 7.2 - k * 0.35, ROW_Z - 0.5), Vector3(STREET_W, 7.2 - k * 0.35, ROW_Z - 0.5), 1.1)
	for x in [24.0, 17.0, 10.0, 3.0]:
		Props.wire(root, Vector3(x, 6.9, -ROW_Z + 0.3), Vector3(x + 0.8, 7.2, ROW_Z - 0.3), 0.7)

static func _lamps(root: Node3D) -> void:
	Props.lamp_post(root, Vector3(3.0, 0.0, 3.3), true, PI)
	Props.lamp_post(root, Vector3(24.6, 0.0, -3.2), false, 0.0)
	Props.lamp_post(root, Vector3(-8.0, 0.0, 7.5), true, PI)
	Props.lamp_post(root, Vector3(-24.0, 0.0, 8.8), false, PI)

## Water that rises on the approach street when the drizzle starts (the road_floods event).
static func _flood(root: Node3D, refs: Dictionary, level_id: String = "krm_l1") -> void:
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.30, 0.24, 0.17, 0.82)
	wm.roughness = 0.06
	wm.metallic = 0.15
	wm.metallic_specular = 0.9
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var flood := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(STREET_E - STREET_W + 4.0, 0.3, 2.0 * ROAD_HALF + 0.6)
	var centre := Vector3((STREET_E + STREET_W) * 0.5, -0.4, 0.0)
	if level_id == "krm_l3":   # level 3 floods only a pool around the heap and its drain
		bm.size = Vector3(7.5, 0.3, 3.0)
		centre = Vector3(9.0, -0.4, -2.7)
	flood.mesh = bm
	flood.material_override = wm
	flood.position = centre
	flood.visible = false
	root.add_child(flood)
	refs["flood"] = flood
