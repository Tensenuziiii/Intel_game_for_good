extends RefCounted
## The one colour palette of the world: realistic, low saturation. Hex codes come from the team's "Realistic game palette" sheet.
## Rules from the sheet (kept here so they are not forgotten):
##  - every colour is under about 50% saturation; anything brighter looks fake in the game
##  - accents (signs, fruit, flowers, autos, tarps) go on SMALL things only; walls and ground come from the neutral groups
##  - wet surfaces are about 30% darker in rain: use WET_ASPHALT and RAIN_FOG
##  - these are albedo tints: the surface shader adds dirt and variation on top of them

# ---- ground and road
const DRY_ASPHALT := Color("4a4743")
const WET_ASPHALT := Color("2e2c2a")
const DUSTY_PAVEMENT := Color("8c8273")
const MUD_SILT := Color("6b5640")
const DRAIN_STONE := Color("5a5650")
const GUTTER_GRIME := Color("3a3631")
# ---- walls
const OLD_PLASTER := Color("b5a58c")
const SANDSTONE := Color("a08a6c")
const LIMEWASH := Color("c9c1b0")
const STAINED_CONCRETE := Color("7e7a72")
const FADED_OCHRE := Color("b08a55")
const FADED_BLUE_WASH := Color("6e8790")
# ---- wood and metal
const WEATHERED_WOOD := Color("6e5440")
const DARK_WOOD := Color("3b2a1e")
const RUSTED_IRON := Color("7a4a2e")
const TIN_SHEET := Color("8e9294")
const SHUTTER_GREY := Color("55504a")
const GUNNY_SACK := Color("9a8a70")
# ---- light and atmosphere
const SUNLIGHT := Color("f2ddb8")
const DAY_FOG := Color("d9d3c7")
const HAZY_SKY := Color("c8ccc8")
const RAIN_SKY := Color("8a9096")
const RAIN_FOG := Color("5c6670")
const DEEP_SHADOW := Color("2a2420")
# ---- clear air (no haze, no pollution): used by every dry mood. Rain keeps its own sky and fog above.
const CLEAR_SKY_TOP := Color("78a0c8")
const CLEAR_SKY_HOR := Color("c4d8ea")
const CLEAR_AIR := 0.0004      # fog density: almost none, so distant buildings stay crisp and keep their colour
# ---- the CMRIT campus (limewashed blocks, red murram field)
const CAMPUS_WHITE := Color("f1ede3")
const CAMPUS_WHITE_SHADE := Color("dcd7ca")
const CAMPUS_GLASS := Color("4f5f6b")
const CAMPUS_GLASS_DARK := Color("3a4650")
const MURRAM := Color("b5784f")       # the orange-red sand of the sports ground
const LAWN := Color("6f8a45")
# ---- faded accents (small things only)
const SIGNBOARD_RED := Color("a8443a")
const MARIGOLD := Color("d9a53a")
const JASMINE := Color("e6e1d3")
const TOMATO := Color("b04a33")
const LEAFY := Color("5e7a3a")
const AUTO_GREEN := Color("4f7a3e")
const AUTO_YELLOW := Color("d4b23a")
const TARP_BLUE := Color("3f5f7a")
const FADED_POSTER := Color("8a4f6a")

## Plaster for building fronts: only the neutral wall group (old plaster twice, so it is the most common).
const WALLS: Array[Color] = [OLD_PLASTER, SANDSTONE, LIMEWASH, OLD_PLASTER, FADED_OCHRE, STAINED_CONCRETE, FADED_BLUE_WASH, LIMEWASH]
## Painted woodwork and shutters.
const SHUTTERS: Array[Color] = [AUTO_GREEN, TARP_BLUE, WEATHERED_WOOD, RUSTED_IRON, SHUTTER_GREY]
## Small accent colours for signs, cloth, awnings, tarps, goods.
const ACCENTS: Array[Color] = [SIGNBOARD_RED, MARIGOLD, TOMATO, TARP_BLUE, FADED_POSTER, AUTO_GREEN, LEAFY]
## Cloth and awning stripes.
const CLOTH: Array[Color] = [MARIGOLD, TOMATO, JASMINE, TARP_BLUE, FADED_POSTER, LEAFY, FADED_OCHRE]

## The most saturated a colour may be. The sheet says "under about 50%", but its own accents (marigold, auto yellow, tomato) are
## up to about 73%, so the safety net starts just above them and only catches colours brighter than the sheet allows.
const MAX_SAT := 0.74

## Pulls any colour that is too saturated back toward the sheet's rule, keeping its hue.
## Used by the material factory, so nothing built from primitives can break the rule by accident.
static func mute(c: Color) -> Color:
	var s := c.s
	var out := c
	if s > MAX_SAT:
		out.s = MAX_SAT + (s - MAX_SAT) * 0.3
	if c.v > 0.9:
		out.v = 0.9 + (c.v - 0.9) * 0.5
	return out

## A little more desaturated than `mute`: for clothing, which in real streets is worn cotton, not bright paint.
static func soften(c: Color) -> Color:
	var out := mute(c)
	out.s = out.s * 0.85
	return out
