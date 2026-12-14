extends RefCounted
## The planning board's "a day with this plan" preview: a rough, deterministic picture of how stressed
## each place is from 6 AM to 10 PM, and how stress moves from one place to the next.
##
## It reads only what the level file publishes for the picture (`solution.ripple`, each card's
## `decoy` flag and `decoy_behavior`). It never reads `requirements`, never says which needs are met and
## never gives points: a root-cause card eases the place it is put in and everything that place feeds, a
## symptom-only decoy gives short relief and then rebounds past where it started. Scores come from
## local_rules.gd / ai/cityai/rules.py, not from here.

const FIRST_HOUR := 6
const LAST_HOUR := 22
const SIGMA := 1.7
const FLOOR := 8.0
const DEFAULT_CUT := 0.55

static func hours() -> Array:
	var out: Array = []
	for h in range(FIRST_HOUR, LAST_HOUR + 1):
		out.append(h)
	return out

## The authored stress curve of one zone (0..100), one value per hour.
static func curve(zone_stress: Dictionary) -> Array:
	var out: Array = []
	for h in hours():
		var v := FLOOR
		for p in zone_stress.get("peaks", []):
			var d: float = float(h) - float(p[0])
			v = maxf(v, FLOOR + (float(p[1]) - FLOOR) * exp(-(d * d) / (2.0 * SIGMA * SIGMA)))
		out.append(v)
	return out

## Zones in an order where every link goes forward (upstream first). Cycles are cut where they close.
static func order(zones: Array, links: Array) -> Array:
	var indeg: Dictionary = {}
	for z in zones:
		indeg[str(z)] = 0
	for l in links:
		if indeg.has(str(l["to"])) and indeg.has(str(l["from"])):
			indeg[str(l["to"])] += 1
	var out: Array = []
	var left: Array = zones.duplicate()
	while not left.is_empty():
		var pick := ""
		for z in left:
			if int(indeg[str(z)]) == 0:
				pick = str(z)
				break
		if pick == "":
			pick = str(left[0])   # a cycle: validate_content.py rejects these, but never hang
		left.erase(pick)
		out.append(pick)
		for l in links:
			if str(l["from"]) == pick and indeg.has(str(l["to"])):
				indeg[str(l["to"])] -= 1
	return out

static func _smooth(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / maxf(b - a, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

## Multiplier on a zone's own stress at hour `h` for one placed card.
static func card_factor(card: Dictionary, h: int) -> float:
	if bool(card.get("decoy", false)):
		var b: Dictionary = card.get("decoy_behavior", {})
		var relief := float(b.get("relief", 0.3))
		var until := float(b.get("relief_until", 13))
		var rebound := float(b.get("rebound", 0.25))
		return lerpf(1.0 - relief, 1.0 + rebound, _smooth(until, until + 2.0, float(h)))
	var cut := float(card.get("ripple_cut", DEFAULT_CUT))
	return 1.0 - cut * _smooth(float(FIRST_HOUR), float(FIRST_HOUR) + 3.0, float(h))

## placements: card_id -> zone_id. Returns
##   {"zones": {zone: [stress per hour]}, "total": [..], "base_zones": {...}, "base_total": [..],
##    "peak": float, "base_peak": float, "peak_hour": int}
static func simulate(level: Dictionary, placements: Dictionary) -> Dictionary:
	var sol: Dictionary = level.get("solution", {})
	var rip: Dictionary = sol.get("ripple", {})
	var zones: Array = sol.get("zones", [])
	var links: Array = rip.get("zone_links", [])
	var stress: Dictionary = rip.get("zone_stress", {})
	var cards: Dictionary = {}
	for c in sol.get("cards", []):
		cards[str(c["id"])] = c
	var ord := order(zones, links)
	var n := hours().size()
	var base: Dictionary = {}
	for z in zones:
		base[str(z)] = curve(stress.get(str(z), {"peaks": []}))
	# what each zone would feel by itself, once upstream pressure is taken out of the authored curve
	var own0: Dictionary = {}
	for z in ord:
		var arr: Array = []
		for i in n:
			var amp := 1.0
			for l in links:
				if str(l["to"]) == z and base.has(str(l["from"])):
					amp += float(l["weight"]) * _at(base[str(l["from"])], i - int(l["lag_hours"])) / 100.0
			arr.append(float(base[z][i]) / amp)
		own0[z] = arr
	var total: Dictionary = {}
	for z in ord:
		var arr2: Array = []
		for i in n:
			var own: float = float(own0[z][i])
			for cid in placements.keys():
				if str(placements[cid]) == z and cards.has(str(cid)):
					own *= card_factor(cards[str(cid)], FIRST_HOUR + i)
			var amp2 := 1.0
			for l in links:
				if str(l["to"]) == z and total.has(str(l["from"])):
					amp2 += float(l["weight"]) * _at(total[str(l["from"])], i - int(l["lag_hours"])) / 100.0
			arr2.append(clampf(own * amp2, 0.0, 100.0))
		total[z] = arr2
	var combined: Array = []
	var base_combined: Array = []
	for i in n:
		var s := 0.0
		var sb := 0.0
		for z in zones:
			s += float(total[str(z)][i])
			sb += float(base[str(z)][i])
		combined.append(s / maxf(1.0, float(zones.size())))
		base_combined.append(sb / maxf(1.0, float(zones.size())))
	var peak := 0.0
	var peak_i := 0
	for i in n:
		if float(combined[i]) > peak:
			peak = float(combined[i])
			peak_i = i
	var base_peak := 0.0
	for v in base_combined:
		base_peak = maxf(base_peak, float(v))
	return {"zones": total, "total": combined, "base_zones": base, "base_total": base_combined,
		"peak": peak, "base_peak": base_peak, "peak_hour": FIRST_HOUR + peak_i}

static func _at(arr: Array, i: int) -> float:
	if i < 0:
		return float(arr[0])
	return float(arr[mini(i, arr.size() - 1)])

## "6 AM", "1 PM"...
static func hour_label(h: int) -> String:
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	return "%d %s" % [h12, "AM" if h < 12 else "PM"]
