extends RefCounted
## Surface detail for all the merged flat-colour scenery (walls, kerbs, stalls, props).
## One generated grey noise texture (no downloads, nothing to license) is sampled by world position:
## a fine grain for plaster / stone, a vertical streak layer on walls, and darker grime near the ground.
## The merged meshes keep ONE shared material per roughness, so draw calls do not go up.
## Every tuning number is in the CONST block below. `detail` 0 turns it all off (Low quality).

const TEX_SIZE := 512
const GRAIN_SCALE := 0.45      # texture repeats per metre (fine grain)
const BLOTCH_SCALE := 0.07     # big soft patches (uneven paint, patched plaster)
const GRAIN_STRENGTH := 0.22
const BLOTCH_STRENGTH := 0.30
const STREAK_STRENGTH := 0.12  # vertical rain streaks on walls
const GRIME_HEIGHT := 2.2      # metres: darker, dirtier wall bases
const GRIME_STRENGTH := 0.28

static var _tex: ImageTexture = null
static var _mats: Dictionary = {}
static var _detail := 1.0
static var _clean := 1.0   # 1 = weathered market walls; lower = a cleaner, newer campus (less grime and streaking)

const CODE := """
shader_type spatial;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float rough = 0.9;
uniform float spec = 0.25;
uniform float detail = 1.0;
uniform float grain_scale = 0.45;
uniform float blotch_scale = 0.07;
uniform float grain_strength = 0.3;
uniform float blotch_strength = 0.3;
uniform float streak_strength = 0.22;
uniform float grime_height = 2.2;
uniform float grime_strength = 0.28;
varying vec3 wpos;
varying vec3 wnor;
vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
}
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnor = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 base = to_linear(COLOR.rgb);
	float m = 1.0;
	if (detail > 0.01) {
		vec3 a = abs(wnor);
		vec2 uv;
		vec2 streak_uv;
		float wall = 1.0;
		if (a.y > 0.7) {
			uv = wpos.xz;
			streak_uv = wpos.xz * vec2(1.0, 1.0);
			wall = 0.0;
		} else if (a.z > a.x) {
			uv = wpos.xy;
			streak_uv = vec2(wpos.x * 1.3, wpos.y * 0.06);
		} else {
			uv = wpos.zy;
			streak_uv = vec2(wpos.z * 1.3, wpos.y * 0.06);
		}
		float grain = texture(noise_tex, uv * grain_scale).r - 0.5;
		float blotch = texture(noise_tex, uv * blotch_scale + vec2(0.37, 0.61)).r - 0.5;
		m += grain * grain_strength * 2.0 * detail + blotch * blotch_strength * 2.0 * detail;
		if (wall > 0.5) {
			float s = texture(noise_tex, streak_uv).r - 0.5;
			m += s * streak_strength * 2.0 * detail;
			m -= grime_strength * detail * (1.0 - smoothstep(0.0, grime_height, wpos.y));
		}
	}
	ALBEDO = base * clamp(m, 0.35, 1.5);
	ROUGHNESS = rough;
	SPECULAR = spec;
}
"""

static func texture() -> ImageTexture:
	if _tex != null:
		return _tex
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = 5
	n.frequency = 0.012
	n.seed = 1234
	var img := n.get_seamless_image(TEX_SIZE, TEX_SIZE, false, false, 0.2)
	img.generate_mipmaps()
	_tex = ImageTexture.create_from_image(img)
	return _tex

## The shared surface material for a roughness / specular pair (cached, so the street keeps a handful).
static func material(rough: float, spec: float) -> ShaderMaterial:
	var key := "%.2f|%.2f" % [rough, spec]
	if _mats.has(key):
		return _mats[key]
	var sh := Shader.new()
	sh.code = CODE
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("noise_tex", texture())
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("spec", spec)
	m.set_shader_parameter("detail", _detail)
	m.set_shader_parameter("grain_scale", GRAIN_SCALE)
	m.set_shader_parameter("blotch_scale", BLOTCH_SCALE)
	m.set_shader_parameter("grain_strength", GRAIN_STRENGTH * _clean)
	m.set_shader_parameter("blotch_strength", BLOTCH_STRENGTH * _clean)
	m.set_shader_parameter("streak_strength", STREAK_STRENGTH * _clean)
	m.set_shader_parameter("grime_height", GRIME_HEIGHT)
	m.set_shader_parameter("grime_strength", GRIME_STRENGTH * _clean)
	_mats[key] = m
	return m

## 1.0 on Medium/High, 0.0 on Low. Updates every material already made.
static func set_detail(d: float) -> void:
	_detail = d
	for m in _mats.values():
		(m as ShaderMaterial).set_shader_parameter("detail", d)

## 1.0 for the weathered market levels, about 0.4 for the clean campus. Updates every material already made.
static func set_clean(c: float) -> void:
	_clean = c
	for m in _mats.values():
		var sm := m as ShaderMaterial
		sm.set_shader_parameter("grain_strength", GRAIN_STRENGTH * c)
		sm.set_shader_parameter("blotch_strength", BLOTCH_STRENGTH * c)
		sm.set_shader_parameter("streak_strength", STREAK_STRENGTH * c)
		sm.set_shader_parameter("grime_strength", GRIME_STRENGTH * c)
