extends RefCounted
## The live stress test (Field Days). After the plan is placed, the day runs (scripts/logic/ripple.gd) and then a few
## shocks hit it: a shock multiplies how stressed each place is at one hour of the day. A place that goes over the
## limit breaks. Cards also change how three groups of people feel (stakeholders), and each group has a floor.
##
## Everything here is plain arithmetic on the level file, the same on every run. It never reads `requirements` and never
## gives points: it tells the player where their plan holds and where it breaks, not which card would fix it.
## Level file: `solution.shocks` [{id, label, hour, zone_mult{zone: x}, tests}], `solution.stakeholders`
## [{id, label, floor}], `solution.stress_limit`, and each card's optional `effects` {stakeholder: -10..10}.

const Ripple := preload("res://scripts/logic/ripple.gd")

const DEFAULT_LIMIT := 75.0
const START_METER := 50.0

static func is_ready() -> bool:
	return true

static func has_shocks(level: Dictionary) -> bool:
	return not (level.get("solution", {}).get("shocks", []) as Array).is_empty()

## placements: card_id -> zone_id. Returns {} if the level has no shocks. Otherwise
## {"limit", "shocks": [{id, label, tests, hour, held, worst_zone, worst, zones: {zone: peak}}], "held": int,
##  "meters": [{id, label, value, floor, ok}], "meters_ok": bool, "all_ok": bool}
static func run(level: Dictionary, placements: Dictionary) -> Dictionary:
	var sol: Dictionary = level.get("solution", {})
	var shocks: Array = sol.get("shocks", [])
	if shocks.is_empty():
		return {}
	var sim: Dictionary = Ripple.simulate(level, placements)
	var limit := float(sol.get("stress_limit", DEFAULT_LIMIT))
	var zones: Array = sol.get("zones", [])
	var out_shocks: Array = []
	var held := 0
	for sh in shocks:
		var s: Dictionary = sh
		var idx := clampi(int(s.get("hour", 18)) - Ripple.FIRST_HOUR, 0, Ripple.hours().size() - 1)
		var mult: Dictionary = s.get("zone_mult", {})
		var peaks: Dictionary = {}
		var worst := 0.0
		var worst_zone := ""
		for z in zones:
			var v := clampf(float(sim["zones"][str(z)][idx]) * float(mult.get(str(z), 1.0)), 0.0, 100.0)
			peaks[str(z)] = v
			if v > worst:
				worst = v
				worst_zone = str(z)
		var ok := worst < limit
		if ok:
			held += 1
		out_shocks.append({"id": str(s.get("id", "")), "label": str(s.get("label", "")), "tests": str(s.get("tests", "")),
			"hour": int(s.get("hour", 18)), "held": ok, "worst_zone": worst_zone, "worst": worst, "zones": peaks})
	var meters: Array = _meters(sol, placements)
	var meters_ok := true
	for m in meters:
		if not bool(m["ok"]):
			meters_ok = false
	return {"limit": limit, "shocks": out_shocks, "held": held, "meters": meters, "meters_ok": meters_ok,
		"all_ok": held == shocks.size() and meters_ok}

static func _meters(sol: Dictionary, placements: Dictionary) -> Array:
	var out: Array = []
	var cards: Dictionary = {}
	for c in sol.get("cards", []):
		cards[str(c["id"])] = c
	for st in sol.get("stakeholders", []):
		var sid := str((st as Dictionary).get("id", ""))
		var v := START_METER
		for cid in placements.keys():
			if cards.has(str(cid)):
				v += float((cards[str(cid)].get("effects", {}) as Dictionary).get(sid, 0.0))
		v = clampf(v, 0.0, 100.0)
		var floor_v := float(st.get("floor", 35.0))
		out.append({"id": sid, "label": str(st.get("label", sid)), "value": v, "floor": floor_v, "ok": v >= floor_v})
	return out
