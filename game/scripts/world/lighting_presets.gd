extends RefCounted
## Every number for the sun and its shadows lives here, so the look can be tuned in one place.
## Low: no shadows. Medium: 2 cascades, 2048 map. High: 2 cascades, 4096 map, longer range.

## The mood tables give a very low sun (10-14 degrees). Shadows from that cover the whole street, so the
## sun is lifted to at least this angle: long shadows, but with patches of light between them.
const SUN_MIN_ELEVATION := 45.0

const SHADOW_DISTANCE: Array[float] = [0.0, 42.0, 60.0]
const SHADOW_MAP_SIZE: Array[int] = [2048, 2048, 4096]
const SHADOW_BIAS := 0.06
const SHADOW_NORMAL_BIAS := 1.4
const SHADOW_BLUR := 1.6

## Rotation (degrees) for the sun: same direction as the mood, but not lower than SUN_MIN_ELEVATION.
static func sun_rotation(mood_rot: Vector3) -> Vector3:
	return Vector3(minf(mood_rot.x, -SUN_MIN_ELEVATION), mood_rot.y, mood_rot.z)

## Turns the sun's shadows on or off for a quality level (0 Low, 1 Medium, 2 High).
static func apply_sun(sun: DirectionalLight3D, quality: int) -> void:
	var q := clampi(quality, 0, 2)
	sun.shadow_enabled = q > 0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = SHADOW_DISTANCE[q]
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = SHADOW_BIAS
	sun.shadow_normal_bias = SHADOW_NORMAL_BIAS
	sun.shadow_blur = SHADOW_BLUR
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_MAP_SIZE[q], true)
