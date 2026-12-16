extends RefCounted
## The street block: ground, kerbs, drains, buildings, wires, lights, sky and mood.
## Level-specific people and props are added by layouts.gd.
## Street runs along X (-26 .. +26). Road is z in [-4.5, 4.5]; pavements beyond that.

const Kit := preload("res://scripts/world/kit.gd")
const Props := preload("res://scripts/world/props.gd")
const DecalAtlas := preload("res://scripts/world/decal_atlas.gd")
const Lighting := preload("res://scripts/world/lighting_presets.gd")
const Surface := preload("res://scripts/world/surface_shader.gd")
const Pal := preload("res://scripts/world/palette.gd")
const KrmBlock := preload("res://scripts/world/krm_block.gd")

const HALF_LEN := 26.0
const ROAD_HALF := 4.5
const KERB_H := 0.12

## Mood presets per level (time of day). rain_* are the values the drizzle blends toward.
const MOODS: Dictionary = {
	# the KR Market levels use krm_world.gd's mood; these are kept for the other levels. All from palette.gd.
	"krm_l1": {"sky_top": Pal.CLEAR_SKY_TOP, "sky_hor": Pal.CLEAR_SKY_HOR, "ground": Pal.DUSTY_PAVEMENT, "ambient": Color("b8ab9a"), "ambient_e": 0.98,
		"sun": Pal.SUNLIGHT, "sun_e": 1.2, "sun_rot": Vector3(-14, 62, 0), "fog": Pal.DAY_FOG, "fog_d": Pal.CLEAR_AIR},
	"krm_l2": {"sky_top": Pal.CLEAR_SKY_TOP, "sky_hor": Pal.CLEAR_SKY_HOR, "ground": Pal.DUSTY_PAVEMENT, "ambient": Color("b8ab9a"), "ambient_e": 0.98,
		"sun": Pal.SUNLIGHT, "sun_e": 1.15, "sun_rot": Vector3(-10, 58, 0), "fog": Pal.DAY_FOG, "fog_d": Pal.CLEAR_AIR},
	"krm_l3": {"sky_top": Pal.CLEAR_SKY_TOP, "sky_hor": Pal.CLEAR_SKY_HOR, "ground": Pal.DUSTY_PAVEMENT, "ambient": Color("b8ab9a"), "ambient_e": 0.98,
		"sun": Pal.SUNLIGHT, "sun_e": 1.1, "sun_rot": Vector3(-12, -70, 0), "fog": Pal.DAY_FOG, "fog_d": Pal.CLEAR_AIR},
	"spr_l1": {"sky_top": Pal.CLEAR_SKY_TOP, "sky_hor": Pal.CLEAR_SKY_HOR, "ground": Pal.DUSTY_PAVEMENT, "ambient": Color("b4aca0"), "ambient_e": 1.0,
		"sun": Pal.SUNLIGHT, "sun_e": 1.1, "sun_rot": Vector3(-36, 40, 0), "fog": Pal.DAY_FOG, "fog_d": Pal.CLEAR_AIR},
}
## A clear weekday morning outside the college.
const CMR_MOOD := {"sky_top": Pal.CLEAR_SKY_TOP, "sky_hor": Pal.CLEAR_SKY_HOR, "ground": Pal.DUSTY_PAVEMENT, "ambient": Color("b4aca0"), "ambient_e": 1.0,
	"sun": Pal.SUNLIGHT, "sun_e": 1.25, "sun_rot": Vector3(-24, 118, 0), "fog": Pal.DAY_FOG, "fog_d": Pal.CLEAR_AIR}

## Midday inside the campus in summer: bright, dry and a little hazy.
const CMC_MOOD := {"sky_top": Pal.CLEAR_SKY_TOP, "sky_hor": Pal.CLEAR_SKY_HOR, "ground": Pal.DUSTY_PAVEMENT, "ambient": Color("bab0a2"), "ambient_e": 1.05,
	"sun": Pal.SUNLIGHT, "sun_e": 1.4, "sun_rot": Vector3(-52, 118, 0), "fog": Pal.DAY_FOG, "fog_d": Pal.CLEAR_AIR}

const RAIN_MOOD := {"sky_top": Color("7e8fa2"), "sky_hor": Pal.RAIN_SKY, "ground": Pal.DRAIN_STONE, "ambient": Color("8f9aa6"), "ambient_e": 1.0,
	"sun": Color("b8c2d4"), "sun_e": 0.28, "fog": Pal.RAIN_FOG, "fog_d": 0.022}
## Colour grade the drizzle blends toward (dry values are set in _environment): flatter and greyer.
const RAIN_GRADE := {"saturation": 0.9, "contrast": 1.0}

## Road surface. `wetness` 0..1 (driven by the drizzle) darkens the asphalt and grows irregular, glossy
## puddles from a world-space noise mask, biased towards the kerbs. `detail` adds a second noise octave
## (0 on Low). No textures: the mask is computed, so there is nothing to license.
const ROAD_SHADER := """
shader_type spatial;
uniform vec4 dry_color : source_color = vec4(0.227, 0.227, 0.251, 1.0);
uniform vec4 wet_color : source_color = vec4(0.137, 0.145, 0.169, 1.0);
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform float detail : hint_range(0.0, 1.0) = 1.0;
uniform vec4 tint2 : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float tint_amt : hint_range(0.0, 1.0) = 0.0;
uniform float slab_amt : hint_range(0.0, 1.0) = 0.0;   // 1 = stone-slab paving (KR Market floor), 0 = plain asphalt or dirt
uniform vec2 slab_size = vec2(0.9, 0.6);      // metres; the CMRIT floors use smaller, more even tiles
uniform float slab_var : hint_range(0.0, 1.0) = 1.0;   // how much each slab differs in shade (1 = the market's worn look)
uniform float joint_amt : hint_range(0.0, 1.0) = 0.85;  // how dark the joints are
uniform float bond = 0.5;                     // 0.5 = running bond, 0 = tiles in straight rows
uniform float floor_rough = -1.0;             // >= 0 replaces the matte default (a polished interior floor)
varying vec3 wpos;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float n = vnoise(wpos.xz * 0.35) * 0.7 + 0.3 * mix(0.5, vnoise(wpos.xz * 1.7), detail);
	n += smoothstep(2.6, 4.4, abs(wpos.z)) * 0.22;
	float puddle = smoothstep(1.02 - wetness * 0.5, 1.10 - wetness * 0.5, n) * step(0.01, wetness);
	float patch = vnoise(wpos.xz * 0.11) * 0.65 + vnoise(wpos.xz * 0.9) * 0.35;
	vec3 base = mix(dry_color.rgb, tint2.rgb, smoothstep(0.35, 0.75, patch) * tint_amt);
	vec3 col = mix(base, wet_color.rgb, wetness * 0.8);
	col = mix(col, wet_color.rgb * 0.7, puddle);
	// asphalt grain and pale chips of stone, fading out with distance so it never shimmers
	float near = 1.0 - smoothstep(10.0, 32.0, length(VERTEX));
	float g1 = vnoise(wpos.xz * 26.0);
	float g2 = vnoise(wpos.xz * 7.0 + 31.0);
	float chip = step(0.975, hash(floor(wpos.xz * 70.0)));
	col *= 1.0 + ((g1 - 0.5) * 0.34 + (g2 - 0.5) * 0.24) * detail * near * (1.0 - 0.6 * wetness) * (1.0 - 0.7 * slab_amt);
	col += vec3(0.05) * chip * detail * near * (1.0 - puddle) * (1.0 - slab_amt);
	if (slab_amt > 0.01) {
		// stone slabs 0.9 x 0.6 m in running bond: each its own warm shade, dark joints, worn and stained patches
		vec2 q = wpos.xz / slab_size;
		q.x += mod(floor(q.y), 2.0) * bond;
		vec2 cell = floor(q);
		vec2 f = fract(q);
		float edge = min(min(f.x, 1.0 - f.x) * slab_size.x, min(f.y, 1.0 - f.y) * slab_size.y);   // metres to the nearest joint
		float h1 = hash(cell);
		float h2 = hash(cell + 7.3);
		vec3 shade = mix(vec3(1.0), mix(vec3(1.0), vec3(1.10, 0.99, 0.86), slab_var), h2);                  // some slabs more ochre, some greyer
		float lum = mix(1.0 - 0.2 * slab_var, 1.0 + 0.2 * slab_var, h1);
		float wear = vnoise(wpos.xz * 2.3 + cell) * 0.5 + 0.5;
		vec3 slab = col * shade * lum * mix(0.86, 1.0, wear);
		float joint = 1.0 - smoothstep(0.010, 0.032, edge);
		slab = mix(slab, slab * 0.35, joint * joint_amt * clamp(near + 0.35, 0.0, 1.0));
		col = mix(col, slab, slab_amt * (1.0 - puddle * 0.6));
	}
	ALBEDO = col;
	ROUGHNESS = floor_rough >= 0.0 ? mix(floor_rough, 0.05, puddle) : mix(mix(0.92, 0.35, wetness), 0.05, puddle);
	SPECULAR = mix(0.3, 0.9, puddle);
	METALLIC = 0.0;
}
"""

const FACADES: Array[Color] = Pal.WALLS

const SHOP_NAMES := {
	"krm": ["JASMINE STORES", "SRI LAKSHMI FLOWERS", "FRESH VEGETABLES", "BANGALORE TRADERS", "NEW AMBIKA STORES", "FRUIT CENTRE", "MARIGOLD TRADERS", "RAJU PROVISIONS", "SAI TEA CENTRE", "VINAYAKA STORES"],
	"cmr": ["XEROX AND PRINTS", "JUICE CORNER", "STATIONERY MART", "TEA POINT", "BAKERY AND SWEETS", "MOBILE ACCESSORIES", "MEDICAL STORE", "BOOK CENTRE", "DARSHINI CAFE", "PG FOR STUDENTS"],
	"cmh": ["ACADEMIC BLOCK A", "ACADEMIC BLOCK B", "CENTRAL LIBRARY", "DIGITAL LIBRARY", "MAKERSPACE", "COMPUTER LAB", "PROJECT LAB", "CAFETERIA", "FOOD COURT", "ADMIN BLOCK"],
	"cmc": ["CANTEEN", "CENTRAL LIBRARY", "HOSTEL BLOCK B", "ACADEMIC BLOCK A", "MAKERSPACE", "PLACEMENT CELL", "HOSTEL BLOCK A", "ACADEMIC BLOCK B", "CAFETERIA", "SPORTS ROOM"],
	"spr": ["LAPTOP ZONE", "CCTV AND SECURITY", "CABLE HOUSE", "NEW MOBILE CARE", "PC PARTS", "RAM AND SSD", "COMPUTER SPARES", "POWER BANK HUB", "SERVICE CENTRE"],
}

## Kannada for the KR Market boards, in the same order as SHOP_NAMES["krm"]. Plain trade words.
const SHOP_NAMES_KN := ["ಮಲ್ಲಿಗೆ ಅಂಗಡಿ", "ಶ್ರೀ ಲಕ್ಷ್ಮಿ ಹೂವಿನ ಅಂಗಡಿ", "ತಾಜಾ ತರಕಾರಿ", "ಬೆಂಗಳೂರು ಟ್ರೇಡರ್ಸ್", "ನ್ಯೂ ಅಂಬಿಕಾ ಸ್ಟೋರ್ಸ್", "ಹಣ್ಣಿನ ಕೇಂದ್ರ", "ಚೆಂಡು ಹೂವು ಟ್ರೇಡರ್ಸ್", "ರಾಜು ದಿನಸಿ ಅಂಗಡಿ", "ಸಾಯಿ ಟೀ ಸೆಂಟರ್", "ವಿನಾಯಕ ಸ್ಟೋರ್ಸ್"]

## Builds the shared street into `root` and returns references the level needs.
static func build(level_id: String, root: Node3D) -> Dictionary:
	Surface.set_detail(0.0 if Settings.quality == 0 else 1.0)
	var refs: Dictionary = {}
	Props.stall_points.clear()
	Props.flower_points.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(level_id)
	var prefix := level_id.substr(0, 3)
	if level_id == "cmr_l2":
		prefix = "cmc"   # inside the campus: blocks on both sides, no college wall and gate
	elif level_id == "cmr_l1":
		prefix = "cmh"   # the campus hub: four zones along one walkway
	var mood: Dictionary = MOODS.get(level_id, MOODS["krm_l1"])
	if prefix == "cmr":
		mood = CMR_MOOD
	elif prefix == "cmc" or prefix == "cmh":
		mood = CMC_MOOD
	refs["mood"] = mood
	_ground(root, refs, rng)
	var shops := _buildings(root, rng, prefix)
	_street_ends(root, rng, prefix)
	_backdrop(root, rng)
	if prefix == "krm":
		_flyover(root)
	_overhead(root, rng, mood, prefix)
	_lamps(root)
	_environment(root, refs, mood)
	_flood(root, refs)
	_spill(root, refs, shops)
	_grime(root, refs, shops)
	_decals(root, shops, level_id)
	_boundaries(root)
	return refs

# ---- ground -----------------------------------------------------------------------------
static func _ground(root: Node3D, refs: Dictionary, rng: RandomNumberGenerator) -> void:
	# far ground so the world never ends in a void
	Kit.box(root, Vector3(0, -0.35, 0), Vector3(240, 0.3, 240), Color("2a2622"))
	# road, with a material we can darken and make shiny when it rains
	var road_shader := Shader.new()
	road_shader.code = ROAD_SHADER
	var road_mat := ShaderMaterial.new()
	road_mat.shader = road_shader
	road_mat.set_shader_parameter("dry_color", Pal.DRY_ASPHALT)
	road_mat.set_shader_parameter("wet_color", Pal.WET_ASPHALT)
	road_mat.set_shader_parameter("wetness", 0.0)
	road_mat.set_shader_parameter("detail", 0.0 if Settings.quality == 0 else 1.0)
	var road := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(HALF_LEN * 2.0 + 6.0, 0.2, ROAD_HALF * 2.0)
	road.mesh = bm
	road.position = Vector3(0, -0.1, 0)
	road.material_override = road_mat
	root.add_child(road)
	refs["road_mat"] = road_mat
	# physics floor (flat; kerbs are ramps)
	Kit.collider(root, Vector3(0, -0.5, 0), Vector3(HALF_LEN * 2.0 + 10.0, 1.0, 60.0))
	# lane markings
	for i in 26:
		Kit.box(root, Vector3(-25.0 + i * 2.0, 0.006, 0), Vector3(1.0, 0.012, 0.12), Color("e8e2c8"))
	Kit.box(root, Vector3(0, 0.006, -4.1), Vector3(HALF_LEN * 2.0, 0.012, 0.1), Color("d8d2b8"))
	Kit.box(root, Vector3(0, 0.006, 4.1), Vector3(HALF_LEN * 2.0, 0.012, 0.1), Color("d8d2b8"))
	# patches and cracks for age
	for i in 22:
		var p := Kit.box(root, Vector3(rng.randf_range(-24, 24), 0.004, rng.randf_range(-3.8, 3.8)), Vector3(rng.randf_range(0.8, 3.0), 0.008, rng.randf_range(0.5, 1.6)), Color("2f2f35") if i % 2 == 0 else Color("45454c"), rng.randf() * 0.3)
		p.rotation.y = rng.randf_range(-0.2, 0.2)
	# pavements, kerbs, tiles
	for side in [-1.0, 1.0]:
		var zc: float = side * 6.25
		Kit.box(root, Vector3(0, KERB_H * 0.5, zc), Vector3(HALF_LEN * 2.0 + 6.0, KERB_H, 3.5), Color("77726b"))
		Kit.box(root, Vector3(0, KERB_H * 0.5, side * 4.62), Vector3(HALF_LEN * 2.0 + 6.0, KERB_H, 0.24), Color("a29d94"))
		for i in 44:
			Kit.box(root, Vector3(-26.0 + i * 1.2, KERB_H + 0.002, zc), Vector3(0.03, 0.004, 3.4), Color("5f5b55"))
		# walkable pavement: a wedge collider so the 12 cm kerb can be stepped up
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var hull := ConvexPolygonShape3D.new()
		var x0 := -HALF_LEN - 3.0
		var x1 := HALF_LEN + 3.0
		var z_in: float = side * 4.2
		var z_kerb: float = side * 4.5
		var z_out: float = side * 8.0
		hull.points = PackedVector3Array([
			Vector3(x0, -0.5, z_in), Vector3(x1, -0.5, z_in), Vector3(x0, 0.0, z_in), Vector3(x1, 0.0, z_in),
			Vector3(x0, KERB_H, z_kerb), Vector3(x1, KERB_H, z_kerb),
			Vector3(x0, KERB_H, z_out), Vector3(x1, KERB_H, z_out), Vector3(x0, -0.5, z_out), Vector3(x1, -0.5, z_out)])
		shape.shape = hull
		body.add_child(shape)
		root.add_child(body)
		# storm drain grates in the road gutter, every few metres
		for i in 9:
			Props.drain_grate(root, Vector3(-22.0 + i * 5.6, 0.0, side * 4.28), 1.1, 0.0, false)

# ---- buildings ----------------------------------------------------------------------------
static func _buildings(root: Node3D, rng: RandomNumberGenerator, prefix: String) -> Array:
	var shops: Array = []   # [{"x": centre, "side": +-1, "w": opening width}] for the wet-ground light spill
	var names: Array = SHOP_NAMES.get(prefix, SHOP_NAMES["krm"])
	for side in [1.0, -1.0]:
		if prefix == "cmr" and side < 0.0:
			_campus(root, rng)
			continue
		var x := -HALF_LEN - 3.0
		var idx := 0
		while x < HALF_LEN + 3.0:
			var w := rng.randf_range(5.0, 7.5)
			var h := rng.randf_range(8.5, 15.0)
			var holder := Node3D.new()
			holder.position = Vector3(x + w * 0.5, 0, side * 8.0)
			holder.rotation.y = 0.0 if side > 0 else PI
			root.add_child(holder)
			var ni := (idx + (0 if side > 0 else 3)) % names.size()
			var kn := ""
			if prefix == "krm" and Settings.quality > 0 and Kit.kn_font() != null:
				kn = SHOP_NAMES_KN[ni % SHOP_NAMES_KN.size()]
			_building(holder, w, h, rng, FACADES[rng.randi() % FACADES.size()], str(names[ni]), kn)
			shops.append({"x": x + w * 0.5, "side": side, "w": w - 1.2, "bw": w, "h": h})
			x += w + 0.1
			idx += 1
	return shops

## One building, facing -Z in local space (its front face is the plane z = 0).
static func _building(n: Node3D, w: float, h: float, rng: RandomNumberGenerator, col: Color, shop_name: String, kn_name: String = "") -> void:
	var depth := 9.0
	Kit.box(n, Vector3(0, h * 0.5, depth * 0.5), Vector3(w, h, depth), col)
	Kit.collider(n, Vector3(0, h * 0.5, depth * 0.5 - 0.5), Vector3(w, h, depth - 1.0))
	# base band and cornice
	Kit.box(n, Vector3(0, 0.4, -0.04), Vector3(w + 0.1, 0.8, 0.1), col.darkened(0.25))
	Kit.box(n, Vector3(0, h + 0.1, -0.12), Vector3(w + 0.35, 0.3, 0.4), col.lightened(0.15))
	# ground-floor shop opening
	var open_w := w - 1.2
	Kit.box(n, Vector3(0, 1.35, -0.05), Vector3(open_w, 2.5, 0.08), Pal.DEEP_SHADOW)
	# inside the shop: a dim back wall with a warm lamp glow near the ceiling (not a flat bright panel)
	Kit.box(n, Vector3(0, 0.75, -0.12), Vector3(open_w - 0.3, 1.5, 0.04), Pal.DARK_WOOD, 0.0, 0.95)
	Kit.box(n, Vector3(0, 1.95, -0.12), Vector3(open_w - 0.3, 0.9, 0.04), Color("d9b070"), 0.0, 0.9, 0.30)
	var shutter_col: Color = [Pal.SHUTTER_GREY, Pal.TARP_BLUE, Pal.RUSTED_IRON, Pal.TIN_SHEET, Pal.AUTO_GREEN][rng.randi() % 5]
	Kit.box(n, Vector3(0, 2.45, -0.14), Vector3(open_w, 0.55, 0.1), shutter_col)
	# sign board
	if kn_name == "":
		Kit.box(n, Vector3(0, 3.35, -0.18), Vector3(w - 0.5, 0.62, 0.12), KrmBlock.SIGN_COLS[absi(hash(shop_name)) % KrmBlock.SIGN_COLS.size()])
		Kit.label3d(n, Vector3(0, 3.35, -0.26), shop_name, 36, Color("ffe6a8"), PI, 0.011)
	else:
		# bilingual board: Kannada on top, English beneath
		Kit.box(n, Vector3(0, 3.45, -0.18), Vector3(w - 0.5, 0.9, 0.12), KrmBlock.SIGN_COLS[absi(hash(shop_name)) % KrmBlock.SIGN_COLS.size()])
		Kit.label3d(n, Vector3(0, 3.65, -0.26), kn_name, 34, Color("ffe6a8"), PI, 0.011, Kit.kn_font())
		Kit.label3d(n, Vector3(0, 3.22, -0.26), shop_name, 26, Color("ffe6a8"), PI, 0.011)
	KrmBlock._shop_details(n, w, open_w, shop_name)   # shelves, counter, shrine, meter and the other small things (shared with the KR Market)
	# upper floors: windows, balconies, a few AC boxes
	var floors := int((h - 4.2) / 3.0)
	var cols := maxi(2, int((w - 1.0) / 1.7))
	for f in floors:
		var y := 4.7 + f * 3.0
		for c in cols:
			var wx := -w * 0.5 + (w / cols) * (c + 0.5)
			var lit := rng.randf() < 0.5
			Kit.box(n, Vector3(wx, y, -0.06), Vector3(0.95, 1.35, 0.1), Pal.DARK_WOOD)
			var glass: Color = Color("d9b070") if lit else Color("3c4a54")
			Kit.box(n, Vector3(wx, y, -0.12), Vector3(0.78, 1.18, 0.04), glass, 0.0, 0.3, 0.5 if lit else 0.0)
			# frame detail (no random numbers used, so the street layout and colours stay as they were):
			# a stone sill under every window and a pair of louvred shutters in a colour chosen per building
			Kit.box(n, Vector3(wx, y - 0.7, -0.17), Vector3(1.15, 0.07, 0.22), col.lightened(0.25))
			var shut: Color = [Pal.AUTO_GREEN, Pal.WEATHERED_WOOD, Pal.TARP_BLUE, Pal.RUSTED_IRON][int(w * 10.0) % 4]
			for sx in [-1.0, 1.0]:
				Kit.box(n, Vector3(wx + sx * 0.6, y, -0.11), Vector3(0.32, 1.3, 0.04), shut)
				for sl in 4:
					Kit.box(n, Vector3(wx + sx * 0.6, y - 0.45 + sl * 0.3, -0.135), Vector3(0.28, 0.025, 0.02), shut.darkened(0.35))
			if rng.randf() < 0.35:
				Kit.box(n, Vector3(wx, y - 0.72, -0.4), Vector3(1.2, 0.08, 0.7), col.darkened(0.3))
				Kit.box(n, Vector3(wx, y - 0.4, -0.72), Vector3(1.2, 0.7, 0.04), Color("3a3d44"))
				# railing: a top rail and thin balusters along the front edge of the balcony slab
				Kit.box(n, Vector3(wx, y - 0.05, -0.74), Vector3(1.24, 0.05, 0.05), Color("2a2d33"))
				for bl in 6:
					Kit.box(n, Vector3(wx - 0.5 + bl * 0.2, y - 0.3, -0.74), Vector3(0.03, 0.5, 0.03), Color("2a2d33"))
				if rng.randf() < 0.5:
					Kit.sphere(n, Vector3(wx + 0.3, y - 0.55, -0.5), 0.18, Color("4f9a45"), 0.8, 6)
			elif rng.randf() < 0.18:
				Kit.box(n, Vector3(wx + 0.2, y - 0.2, -0.3), Vector3(0.6, 0.45, 0.4), Color("c9ced6"))
	# roof clutter
	Kit.box(n, Vector3(0, h + 0.35, depth - 0.2), Vector3(w, 0.5, 0.3), col.darkened(0.2))
	if rng.randf() < 0.6:
		Kit.cyl(n, Vector3(rng.randf_range(-w * 0.3, w * 0.3), h + 0.9, 2.5), 0.6, 1.2, Pal.TARP_BLUE, -1.0, 8)
	# hanging banner or flag now and then
	if rng.randf() < 0.4:
		Kit.box(n, Vector3(rng.randf_range(-w * 0.3, w * 0.3), 5.4, -0.55), Vector3(0.05, 1.3, 0.5), [Pal.TOMATO, Pal.MARIGOLD, Pal.AUTO_GREEN][rng.randi() % 3])

# ---- the college side of the road (cmr levels) -------------------------------------------------
## A compound wall with a gate in the middle, trees inside, and the academic block behind.
## The gate is decoration: the level is about getting to it, so the player stays on the road side.
static func _campus(root: Node3D, rng: RandomNumberGenerator) -> void:
	var wall := Pal.LIMEWASH
	var coping := Pal.RUSTED_IRON
	for seg in [[-HALF_LEN - 3.5, -4.2], [4.2, HALF_LEN + 3.5]]:
		var x0: float = seg[0]
		var x1: float = seg[1]
		var cx := (x0 + x1) * 0.5
		Kit.box(root, Vector3(cx, 1.1, -8.25), Vector3(x1 - x0, 2.2, 0.3), wall)
		Kit.box(root, Vector3(cx, 2.27, -8.25), Vector3(x1 - x0, 0.14, 0.42), coping)
		var n := int((x1 - x0) / 3.0)
		for k in n + 1:
			Kit.box(root, Vector3(x0 + k * (x1 - x0) / n, 1.2, -8.1), Vector3(0.36, 2.4, 0.2), wall.darkened(0.08))
	# the gate: two pillars, a name board, a raised boom barrier and the guard's cabin
	for gx in [-4.0, 4.0]:
		Kit.box(root, Vector3(gx, 1.7, -8.25), Vector3(0.9, 3.4, 0.9), Pal.SIGNBOARD_RED.darkened(0.3))
		Kit.box(root, Vector3(gx, 3.5, -8.25), Vector3(1.1, 0.2, 1.1), Color("d9b46a"))
	Kit.box(root, Vector3(0, 3.95, -8.25), Vector3(8.8, 0.9, 0.3), Pal.TARP_BLUE)
	Kit.label3d(root, Vector3(0, 3.95, -8.08), "CMR INSTITUTE OF TECHNOLOGY", 44, Color("fff4d9"), 0.0, 0.011)
	Kit.box(root, Vector3(-3.4, 0.6, -8.0), Vector3(0.3, 1.2, 0.3), Color("30343c"))
	var boom := Kit.box(root, Vector3(-3.4, 2.4, -8.0), Vector3(0.12, 3.6, 0.12), Color("e0574a"))
	boom.rotation.z = 0.12
	Kit.box(root, Vector3(5.6, 1.3, -9.8), Vector3(2.0, 2.6, 2.0), Color("d8d2c0"))
	Kit.box(root, Vector3(5.6, 1.6, -8.79), Vector3(1.4, 0.8, 0.04), Color("1f2a38"))
	Kit.box(root, Vector3(5.6, 2.7, -9.8), Vector3(2.3, 0.15, 2.3), coping)
	# inside: driveway, trees, the academic block
	Kit.box(root, Vector3(0, 0.005, -16.0), Vector3(7.6, 0.02, 15.0), Pal.DRAIN_STONE)
	for k in 12:
		var tx := -27.0 + k * 4.9
		if absf(tx) < 5.0:
			continue
		var tz := -10.6 - rng.randf() * 1.2
		Kit.cyl(root, Vector3(tx, 1.4, tz), 0.18, 2.8, Pal.WEATHERED_WOOD, -1.0, 6)
		Kit.sphere(root, Vector3(tx, 3.6, tz), rng.randf_range(1.5, 2.0), Pal.LEAFY.darkened(0.12), 0.9, 8)
		Kit.sphere(root, Vector3(tx + 0.6, 4.4, tz + 0.3), rng.randf_range(1.0, 1.4), Pal.LEAFY, 0.9, 8)
	var block := Pal.LIMEWASH
	Kit.box(root, Vector3(0, 8.0, -27.0), Vector3(36.0, 16.0, 10.0), block)
	Kit.box(root, Vector3(0, 16.2, -27.0), Vector3(36.4, 0.4, 10.4), block.darkened(0.15))
	for row in 4:
		for col in 15:
			Kit.box(root, Vector3(-15.4 + col * 2.2, 2.6 + row * 3.6, -21.96), Vector3(1.4, 1.6, 0.06), Color("2b3a52"))
	Kit.box(root, Vector3(-26.0, 6.0, -24.0), Vector3(12.0, 12.0, 8.0), block.darkened(0.05))
	Kit.box(root, Vector3(26.0, 5.0, -24.0), Vector3(12.0, 10.0, 8.0), block.darkened(0.05))

# ---- both ends of the street ------------------------------------------------------------------
## The block ends at a cross road with a row of buildings facing us, and a striped
## barricade stands exactly where the invisible wall is, so the edge of the level
## reads as "road closed" instead of an empty fog you can't walk into.
static func _street_ends(root: Node3D, rng: RandomNumberGenerator, prefix: String) -> void:
	var names: Array = SHOP_NAMES.get(prefix, SHOP_NAMES["krm"])
	for sx in [-1.0, 1.0]:
		# the cross road and the far pavement
		Kit.box(root, Vector3(sx * (HALF_LEN + 5.5), -0.1, 0), Vector3(7.0, 0.2, 50.0), Pal.DRY_ASPHALT)
		Kit.box(root, Vector3(sx * (HALF_LEN + 9.0), KERB_H * 0.5, 0), Vector3(1.6, KERB_H, 50.0), Color("77726b"))
		for i in 12:
			Kit.box(root, Vector3(sx * (HALF_LEN + 5.5), 0.006, -22.0 + i * 4.0), Vector3(0.12, 0.012, 2.0), Color("e8e2c8"))
		# a row of shops facing down our street
		var z := -24.0
		var idx := 3
		while z < 24.0:
			var w := rng.randf_range(5.0, 7.5)
			var h := rng.randf_range(8.5, 14.0)
			var holder := Node3D.new()
			holder.position = Vector3(sx * (HALF_LEN + 9.8), 0, z + w * 0.5)
			holder.rotation.y = sx * PI / 2.0
			root.add_child(holder)
			_building(holder, w, h, rng, FACADES[rng.randi() % FACADES.size()], str(names[idx % names.size()]))
			z += w + 0.1
			idx += 1
		_barricade(root, sx * (HALF_LEN + 0.15), sx, "AREA CLOSED\nCLASSES IN SESSION" if prefix == "cmh" else ("NO ENTRY" if prefix == "cmc" else "ROAD CLOSED"))

static func _barricade(root: Node3D, x: float, facing: float, sign_text: String = "ROAD CLOSED") -> void:
	var yellow := Color("f2c230")
	var black := Color("1f1f24")
	for k in 7:
		var zc := -6.6 + k * 2.2
		var y0 := KERB_H if absf(zc) > 4.5 else 0.0
		for dz in [-0.95, 0.95]:
			Kit.box(root, Vector3(x, y0 + 0.5, zc + dz), Vector3(0.08, 1.0, 0.08), Color("cfd3da"))
		for board_y in [0.55, 0.95]:
			Kit.box(root, Vector3(x, y0 + board_y, zc), Vector3(0.06, 0.22, 2.1), yellow)
			for s in 4:
				Kit.box(root, Vector3(x - facing * 0.035, y0 + board_y, zc - 0.78 + s * 0.52), Vector3(0.01, 0.22, 0.24), black)
	var sign_x := x - facing * 0.06
	var sign_h := 1.0 if sign_text.contains("\n") else 0.62
	Kit.box(root, Vector3(x, 1.6, 0.0), Vector3(0.06, sign_h, 3.8), Color("c0392b"))
	Kit.label3d(root, Vector3(sign_x - facing * 0.01, 1.6, 0.0), sign_text, 40, Color("fff4d9"), -facing * PI / 2.0, 0.011)

# ---- distant skyline ------------------------------------------------------------------------
static func _backdrop(root: Node3D, rng: RandomNumberGenerator) -> void:
	for i in 26:
		var x := -70.0 + i * 5.5
		for side in [-1.0, 1.0]:
			var h := rng.randf_range(14.0, 34.0)
			var c := Color("8f9aa3").lerp(Color("a9a398"), rng.randf())   # distant buildings in clear air: light neutral stone, not dark blocks
			Kit.box(root, Vector3(x, h * 0.5, side * rng.randf_range(24.0, 36.0)), Vector3(rng.randf_range(4, 8), h, rng.randf_range(4, 8)), c)
			for k in 3:
				Kit.box(root, Vector3(x + rng.randf_range(-2, 2), rng.randf_range(4, h - 1), side * 24.0 - side * 3.0), Vector3(0.7, 0.9, 0.1), Color("ffcf7a"), 0.0, 0.5, 0.9)
	# the street ends: cross-buildings far away at both ends
	Kit.box(root, Vector3(-44, 8, 0), Vector3(8, 16, 40), Color("8a949c"))
	Kit.box(root, Vector3(46, 10, 0), Vector3(8, 20, 40), Color("8a949c"))

# ---- flyover landmark -----------------------------------------------------------------------------------
## A concrete flyover crossing the far end of the market street beyond the gate (x = +36), seen above the
## arch from the junction. It is outside the invisible walls, so it has no collision. Low: deck and 4 piers.
## Medium: 6 piers, parapets, lamps. High: 8 piers, rain stains, tall vehicles with lights on top.
static func _flyover(root: Node3D) -> void:
	var q := Settings.quality
	var fx := 36.0
	var top := 8.45          # road surface on the deck
	var concrete := Color("8b8a86")
	Kit.box(root, Vector3(fx, top - 0.45, 0), Vector3(9.0, 0.9, 64.0), concrete)
	var pier_z: Array = [-24.0, -8.0, 8.0, 24.0]
	if q == 1:
		pier_z = [-25.0, -15.0, -5.0, 5.0, 15.0, 25.0]
	elif q > 1:
		pier_z = [-28.0, -20.0, -12.0, -4.0, 4.0, 12.0, 20.0, 28.0]
	for pz in pier_z:
		Kit.box(root, Vector3(fx, 0.2, pz), Vector3(2.0, 0.4, 2.0), Color("6a6965"))
		Kit.box(root, Vector3(fx, 3.45, pz), Vector3(1.6, 6.9, 1.6), Color("7d7c78"))
		Kit.box(root, Vector3(fx, 7.1, pz), Vector3(6.5, 0.9, 2.0), concrete.darkened(0.08))   # T cap beam
		if q > 1:
			for k in 2:
				var sh := 2.5 + (k * 1.7 + absf(pz) * 0.37) - floorf(k * 1.7 + absf(pz) * 0.37)
				Kit.box(root, Vector3(fx - 0.81, 6.4 - sh * 0.5, pz - 0.5 + k * 0.9), Vector3(0.02, sh, 0.14), Color("4a4946"))
	if q > 0:
		for sx in [-4.3, 4.3]:
			Kit.box(root, Vector3(fx + sx, top + 0.55, 0), Vector3(0.4, 1.1, 64.0), Color("a09e98"))
			Kit.box(root, Vector3(fx + sx, top + 1.16, 0), Vector3(0.6, 0.12, 64.0), Color("b4b2ac"))
			for i in 8:
				var lz := -28.0 + i * 8.0
				Kit.cyl(root, Vector3(fx + sx * 0.85, top + 1.6, lz), 0.05, 0.9, Color("2e333d"), -1.0, 6)
				Kit.sphere(root, Vector3(fx + sx * 0.85, top + 2.15, lz), 0.14, Color("ffd9a0"), 0.7, 6, 0.3, 2.4)
	if q > 1:
		# a few tall vehicles crossing: their roofs and lights show over the parapet from the street
		var vr := RandomNumberGenerator.new()
		vr.seed = 36
		var tints: Array[Color] = [Color("5a6f8a"), Color("a8442f"), Color("7a8a5a")]
		for i in 4:
			var vz := -26.0 + i * 15.0 + vr.randf_range(-3.0, 3.0)
			var lane := -1.8 if i % 2 == 0 else 1.8
			Kit.box(root, Vector3(fx + lane, top + 1.6, vz), Vector3(2.3, 3.0, 8.5), tints[i % tints.size()])
			Kit.box(root, Vector3(fx + lane, top + 0.9, vz + (4.26 if i % 2 == 0 else -4.26)), Vector3(1.8, 0.25, 0.06), Color("ffcf7a"), 0.0, 0.5, 1.8)

# ---- wires, bunting, string lights ---------------------------------------------------------------
static func _overhead(root: Node3D, rng: RandomNumberGenerator, mood: Dictionary, prefix: String = "krm") -> void:
	var palette: Array[Color] = [Color("ffd27a"), Color("ff9a4a"), Color("fff0c0"), Color("ff7a5a")]
	for i in 5:
		if prefix == "cmr" or prefix == "cmc" or prefix == "cmh":
			break   # no festival lights across a college road
		var x := -20.0 + i * 10.0
		Props.string_lights(root, Vector3(x, 6.2, -7.6), Vector3(x + 1.5, 6.2, 7.6), 0.9, 16, palette)
	if prefix == "cmh":
		return   # inside the campus: no street wires or poles over the walkway
	for i in 6:
		var x2 := -23.0 + i * 9.0
		Props.wire(root, Vector3(x2, 8.2, -7.8), Vector3(x2 + rng.randf_range(-2, 2), 8.6, 7.8), 0.6)
	Props.wire(root, Vector3(-26, 7.4, -5.8), Vector3(26, 7.4, -5.8), 1.2)
	Props.wire(root, Vector3(-26, 7.0, 5.8), Vector3(26, 7.0, 5.8), 1.2)
	for i in 3:
		Props.elec_pole(root, Vector3(-16.0 + i * 16.0, 0.0, -5.9), 0.0)

static func _lamps(root: Node3D) -> void:
	var xs := [-21.0, -7.0, 8.0, 21.0]
	for i in xs.size():
		Props.lamp_post(root, Vector3(xs[i], 0.0, 5.2), i % 2 == 0, PI)
		Props.lamp_post(root, Vector3(xs[i] + 6.0, 0.0, -5.2), false, 0.0)

# ---- sky, light, mood ----------------------------------------------------------------------------
static func _environment(root: Node3D, refs: Dictionary, mood: Dictionary) -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = mood["sky_top"]
	sky_mat.sky_horizon_color = mood["sky_hor"]
	sky_mat.ground_horizon_color = mood["ground"]
	sky_mat.ground_bottom_color = Color("1c1a1e")
	sky_mat.sky_curve = 0.18
	sky_mat.sun_angle_max = 6.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = mood["ambient"]
	env.ambient_light_energy = float(mood["ambient_e"])
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_light_color = mood["fog"]
	env.fog_density = float(mood["fog_d"])
	env.fog_sky_affect = 0.5
	env.glow_enabled = Settings.quality > 0   # Low: no glow
	env.glow_intensity = 0.55
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.05
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.0   # the palette sheet: keep saturation low
	env.adjustment_contrast = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = mood["sun"]
	sun.light_energy = float(mood["sun_e"])
	Lighting.apply_sun(sun, Settings.quality)
	sun.rotation_degrees = Lighting.sun_rotation(mood["sun_rot"])
	root.add_child(sun)
	refs["env"] = env
	refs["sky_mat"] = sky_mat
	refs["sun"] = sun

## Re-applies the parts of the look that depend on the Low/Medium/High setting.
## The parts of the look that depend on the quality tier, in one place:
##   Low:    glow off, SSAO off, sun shadows 1024 (contact darkening comes from the wall overlay instead)
##   Medium: glow, SSAO at half resolution, shadows 2048
##   High:   glow, full-resolution SSAO, shadows 2048
## SSAO exists only in the Forward+ renderer; a level opts in with refs["ssao_ok"].
static func apply_tier(refs: Dictionary) -> void:
	var q := Settings.quality
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 2048][q], true)
	var env: Environment = refs.get("env")
	if env == null:
		return
	env.glow_enabled = q > 0
	if bool(refs.get("ssao_ok", false)):
		var fp := RenderingServer.get_current_rendering_method() == "forward_plus"
		env.ssao_enabled = fp and q > 0
		if fp:
			RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM if q < 2 else RenderingServer.ENV_SSAO_QUALITY_HIGH, q < 2, 0.5, 2, 50.0, 300.0)

static func apply_quality(refs: Dictionary) -> void:
	apply_tier(refs)
	var road: ShaderMaterial = refs.get("road_mat")
	if road != null:
		road.set_shader_parameter("detail", 0.0 if Settings.quality == 0 else 1.0)
	Surface.set_detail(0.0 if Settings.quality == 0 else 1.0)
	var sun: DirectionalLight3D = refs.get("sun")
	if sun != null:
		Lighting.apply_sun(sun, Settings.quality)
	_update_spill(refs)

## 0 = dry mood, 1 = full rain mood. Called while the drizzle fades in.
static func apply_rain_mood(refs: Dictionary, amount: float) -> void:
	var mood: Dictionary = refs["mood"]
	var env: Environment = refs["env"]
	var sky_mat: ProceduralSkyMaterial = refs["sky_mat"]
	var sun: DirectionalLight3D = refs["sun"]
	var a := clampf(amount, 0.0, 1.0)
	var rm: Dictionary = refs.get("rain_mood", RAIN_MOOD)    # a level can bring its own rain look (krm_world.gd)
	var rg: Dictionary = refs.get("rain_grade", RAIN_GRADE)
	sky_mat.sky_top_color = (mood["sky_top"] as Color).lerp(rm["sky_top"], a)
	sky_mat.sky_horizon_color = (mood["sky_hor"] as Color).lerp(rm["sky_hor"], a)
	sky_mat.ground_horizon_color = (mood["ground"] as Color).lerp(rm["ground"], a)
	env.ambient_light_color = (mood["ambient"] as Color).lerp(rm["ambient"], a)
	env.ambient_light_energy = lerpf(float(mood["ambient_e"]), float(rm["ambient_e"]), a)
	env.fog_light_color = (mood["fog"] as Color).lerp(rm["fog"], a)
	env.fog_density = lerpf(float(mood["fog_d"]), float(rm["fog_d"]), a)
	env.adjustment_saturation = lerpf(float(refs.get("sat_dry", 1.0)), float(rg["saturation"]), a)
	env.adjustment_contrast = lerpf(float(refs.get("con_dry", 1.0)), float(rg["contrast"]), a)
	sun.light_color = (mood["sun"] as Color).lerp(rm["sun"], a)
	sun.light_energy = lerpf(float(mood["sun_e"]), float(rm["sun_e"]), a)
	# wet road: darker and shinier
	(refs["road_mat"] as ShaderMaterial).set_shader_parameter("wetness", a)
	refs["wet"] = a
	if a >= 0.98 and Settings.quality > 0:
		_add_probe(refs)
	_update_spill(refs)
	var grime: ShaderMaterial = refs.get("grime_mat")
	if grime != null:
		grime.set_shader_parameter("wet", a)

# ---- flood water (puddles are in the road shader) ---------------------------------------------------------------------------
static func _flood(root: Node3D, refs: Dictionary) -> void:
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.30, 0.24, 0.17, 0.82)
	wm.roughness = 0.06
	wm.metallic = 0.15
	wm.metallic_specular = 0.9
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var flood := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(HALF_LEN * 2.0 + 4.0, 0.3, ROAD_HALF * 2.0 - 0.1)
	flood.mesh = bm
	flood.material_override = wm
	flood.position = Vector3(0, -0.4, 0)
	flood.visible = false
	root.add_child(flood)
	refs["flood"] = flood

# ---- grime: rain streaks on facades, stained pavement -------------------------------------------------------
## One transparent overlay mesh (one draw call) with a computed noise pattern, so nothing is textured and the
## merged flat-colour geometry underneath is untouched. COLOR.r picks the surface: 0 = facade, 1 = pavement.
## Low: pavement only. Medium: pavement and facades. High: adds a finer second noise layer.
const GRIME_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float wet : hint_range(0.0, 1.0) = 0.0;
uniform float detail : hint_range(0.0, 1.0) = 0.0;
varying vec3 wpos;
varying float kind;
varying float lat;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	kind = COLOR.r;
	lat = mix(wpos.x, wpos.z, COLOR.g);   // COLOR.g = 1: the wall runs along z (a facade facing +x), not along x
}
void fragment() {
	float a = 0.0;
	if (kind < 0.5) {
		// facade: streaks run downwards, so the noise is stretched along y; none on the ground floor
		float n = vnoise(vec2(lat * 3.2, wpos.y * 0.18)) * 0.7 + 0.3 * mix(0.5, vnoise(vec2(lat * 9.0, wpos.y * 0.35)), detail);
		a = smoothstep(0.5, 0.8, n) * 0.4 * clamp((wpos.y - 2.8) / 1.5, 0.0, 1.0);
		a += 0.4 * (1.0 - smoothstep(0.0, 1.8, wpos.y)) * (0.6 + 0.4 * vnoise(vec2(lat * 1.3, 0.5)));   // dirty wall base
	} else {
		// pavement: patchy stains, dirtier against the shop wall and along the gutter
		float n = vnoise(wpos.xz * 0.8) * 0.7 + 0.3 * mix(0.5, vnoise(wpos.xz * 3.1), detail);
		float az = abs(wpos.z);
		a = smoothstep(0.5, 0.85, n) * 0.3;
		a += 0.25 * smoothstep(7.0, 7.9, az);
		a += 0.3 * (1.0 - smoothstep(4.6, 5.2, az));
	}
	ALBEDO = vec3(0.07, 0.065, 0.06);
	ALPHA = clamp(a * (1.0 + 0.4 * wet), 0.0, 0.7);
}
"""

## `pavement` = the old raised pavements (off for flat-ground layouts). `extra` = more wall quads {a, b, c, d: Vector3};
## quads in the plane x = const set `along_z` so the streaks follow the wall. A shop entry may carry its own "z" (row
## distance from the centre line) and "y0" (where the wall quad starts).
static func _grime(root: Node3D, refs: Dictionary, shops: Array, pavement: bool = true, extra: Array = []) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if pavement:
		for side in [-1.0, 1.0]:
			_quad(st, Vector3(-29.0, 0.13, side * 4.5), Vector3(29.0, 0.13, side * 4.5), Vector3(29.0, 0.13, side * 8.0), Vector3(-29.0, 0.13, side * 8.0), Color(1, 0, 0, 1))
	if Settings.quality > 0 or not pavement:
		for sh in shops:
			var z: float = float(sh["side"]) * (float(sh.get("z", 8.0)) - 0.012)
			var y0: float = float(sh.get("y0", 3.0))
			var x0: float = float(sh["x"]) - float(sh["bw"]) * 0.5
			var x1: float = float(sh["x"]) + float(sh["bw"]) * 0.5
			var h: float = sh["h"]
			_quad(st, Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, h, z), Vector3(x0, h, z), Color(0, 0, 0, 1))
		for q in extra:
			_quad(st, q["a"], q["b"], q["c"], q["d"], Color(0, float(q.get("lat", 1.0)), 0, 1))
	var m := ShaderMaterial.new()
	var sd := Shader.new()
	sd.code = GRIME_SHADER
	m.shader = sd
	m.set_shader_parameter("detail", 1.0 if Settings.quality > 1 else 0.0)
	m.set_shader_parameter("wet", 0.0)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	refs["grime"] = mi
	refs["grime_mat"] = m

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	for v in [a, b, c, a, c, d]:
		st.set_color(col)
		st.add_vertex(v)

# ---- stuck-on details: petals, stains, posters ----------------------------------------------------------------
## Flat alpha quads from one generated atlas, all in one mesh (one draw call). Quads rather than `Decal` nodes:
## the ground and facades are huge merged meshes and the Mobile renderer caps decals per mesh (UNVERIFIED limit).
## Low: stains only. Medium: + petals at flower stalls + posters on 25% of buildings. High: more of each.
static func _decals(root: Node3D, shops: Array, level_id: String) -> void:
	var q := Settings.quality
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(level_id) + 7
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# oil and water stains on the road and pavement
	var n_stain: int = [6, 10, 14][q]
	for i in n_stain:
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var x := rng.randf_range(-23.0, 23.0)
		if i % 2 == 0:
			_decal_quad(st, Vector3(x, 0.014, rng.randf_range(-3.6, 3.6)), rng.randf_range(1.0, 2.2), rng.randf() * TAU, DecalAtlas.STAIN, true)
		else:
			_decal_quad(st, Vector3(x, 0.14, side * rng.randf_range(5.0, 7.4)), rng.randf_range(0.9, 1.8), rng.randf() * TAU, DecalAtlas.STAIN, true)
	if q > 0:
		# trampled petals in front of each flower stall and along the kerb
		for p in Props.flower_points:
			var zs := signf(p.z)
			_decal_quad(st, Vector3(p.x, 0.136, p.z - zs * 1.1), 1.7, rng.randf() * TAU, DecalAtlas.PETALS, true)
			_decal_quad(st, Vector3(p.x + rng.randf_range(-0.6, 0.6), 0.136, zs * 4.9), 1.2, rng.randf() * TAU, DecalAtlas.PETALS, true)
			if q > 1:
				_decal_quad(st, Vector3(p.x + rng.randf_range(1.0, 1.6), 0.136, p.z - zs * 0.7), 1.3, rng.randf() * TAU, DecalAtlas.PETALS, true)
		# posters on the wall piers between shop openings
		var chance := 0.25 if q == 1 else 0.5
		for sh in shops:
			if rng.randf() < chance:
				var pier := -1.0 if rng.randf() < 0.5 else 1.0
				var px: float = float(sh["x"]) + pier * (float(sh["bw"]) * 0.5 - 0.3)
				var side2: float = sh["side"]
				var tile := DecalAtlas.POSTER_A if rng.randf() < 0.5 else DecalAtlas.POSTER_B
				_decal_quad(st, Vector3(px, 1.7 + rng.randf_range(-0.15, 0.25), side2 * (8.0 - 0.015)), 0.6, rng.randf_range(-0.08, 0.08), tile, false)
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

## A square quad of side `size`. Flat quads lie on the ground (`rot` = yaw, normal up). Upright quads face the
## street (toward z = 0) with `rot` as a small tilt.
static func _decal_quad(st: SurfaceTool, c: Vector3, size: float, rot: float, tile: int, flat: bool) -> void:
	var r: Rect2 = DecalAtlas.uv(tile)
	var h := size * 0.5
	var corners := [Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)]
	var pts: Array[Vector3] = []
	var uvs: Array[Vector2] = []
	var normal := Vector3.UP
	if not flat:
		normal = Vector3(0, 0, -signf(c.z))
	for k in 4:
		var l: Vector2 = corners[k]
		if flat:
			pts.append(c + Basis(Vector3.UP, rot) * Vector3(l.x, 0.0, l.y))
		else:
			# upright: local x runs along the street, local y is up (v runs the other way)
			pts.append(c + Basis(Vector3(0, 0, 1), rot) * Vector3(l.x, -l.y, 0.0))
		uvs.append(r.position + Vector2((l.x / size + 0.5) * r.size.x, (l.y / size + 0.5) * r.size.y))
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_normal(normal)
		st.set_uv(uvs[i])
		st.add_vertex(pts[i])

# ---- reflection probe for the wet road ---------------------------------------------------------------------
## One ReflectionProbe, added the first time the rain mood is fully in (so it captures the grey wet look,
## not the dry sunset) and updated once. Medium/High only; never created on levels where it does not rain.
## The capture renders the scene 6 times once, so expect a brief hitch at that moment (not measured).
static func _add_probe(refs: Dictionary) -> void:
	var world: Node3D = refs.get("world")
	if world == null or refs.has("probe"):
		return
	var pr := ReflectionProbe.new()
	var box: Dictionary = refs.get("probe_box", {})
	pr.size = box.get("size", Vector3(56.0, 10.0, 18.0))
	pr.position = box.get("center", Vector3(0.0, 3.5, 0.0))
	pr.box_projection = true
	pr.ambient_mode = ReflectionProbe.AMBIENT_DISABLED   # reflections only: leave the scene's ambient light alone
	pr.update_mode = ReflectionProbe.UPDATE_ONCE
	world.add_child(pr)
	refs["probe"] = pr

# ---- shop light spilling onto wet ground -----------------------------------------------------------------
## One mesh (one draw call) of soft warm streaks in front of every shop opening, on the pavement and a
## little way onto the road. Hidden when dry and on Low; fades in with the rain.
static func _spill(root: Node3D, refs: Dictionary, shops: Array) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var warm := Color(1.0, 0.78, 0.42)
	for sh in shops:
		var x: float = sh["x"]
		var side: float = sh["side"]
		var w: float = float(sh["w"]) * 0.9
		# pavement part: bright at the shop, gone at the kerb
		_streak(st, x, side * 7.9, side * 4.7, 0.135, w, w * 0.65, Color(warm, 0.9), Color(warm, 0.0))
		# road part: fainter, tapering
		_streak(st, x, side * 4.45, side * 1.9, 0.02, w * 0.7, w * 0.4, Color(warm, 0.45), Color(warm, 0.0))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(1, 1, 1, 0.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	root.add_child(mi)
	refs["spill_streaks"] = mi
	refs["spill_mat"] = m

static func _streak(st: SurfaceTool, x: float, z0: float, z1: float, y: float, w0: float, w1: float, c0: Color, c1: Color) -> void:
	var v := [Vector3(x - w0 * 0.5, y, z0), Vector3(x + w0 * 0.5, y, z0), Vector3(x + w1 * 0.5, y, z1), Vector3(x - w1 * 0.5, y, z1)]
	var c := [c0, c0, c1, c1]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_color(c[i])
		st.add_vertex(v[i])

static func _update_spill(refs: Dictionary) -> void:
	var mi: MeshInstance3D = refs.get("spill_streaks")
	if mi == null:
		return
	var a: float = float(refs.get("wet", 0.0))
	mi.visible = Settings.quality > 0 and a > 0.05
	# with a real reflection probe in place the fake streaks are dialled back so they do not stack on it
	(refs["spill_mat"] as StandardMaterial3D).albedo_color.a = (0.35 if refs.has("probe") else 0.55) * a

# ---- invisible walls so the player stays in the block ------------------------------------------------------------
static func _boundaries(root: Node3D) -> void:
	Kit.collider(root, Vector3(-HALF_LEN - 0.5, 3, 0), Vector3(1, 8, 20))
	Kit.collider(root, Vector3(HALF_LEN + 0.5, 3, 0), Vector3(1, 8, 20))
	Kit.collider(root, Vector3(0, 3, -7.9), Vector3(HALF_LEN * 2.0 + 4.0, 8, 0.4))
	Kit.collider(root, Vector3(0, 3, 7.9), Vector3(HALF_LEN * 2.0 + 4.0, 8, 0.4))
