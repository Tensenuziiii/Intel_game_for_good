extends RefCounted
## "Months later" (Field Days): what became of the plan, built only from the level file and what the player did.
## Plain code, no model: every sentence is written in the level file and chosen by what the stress test and the plan showed.

## placements: card_id -> zone_id. stress: StressTest.run result. met_count: needs met. Returns [{"title", "text"}].
static func build(level: Dictionary, placements: Dictionary, stress: Dictionary, met_count: int) -> Array:
	var out: Array = []
	var sol: Dictionary = level.get("solution", {})
	# 1. what became of each card that was placed, in the order the level lists them
	var built: Array = []
	for c in sol.get("cards", []):
		if placements.has(str((c as Dictionary)["id"])) and str(c.get("aftermath", "")) != "":
			built.append({"title": _core(str(c["label"])), "text": str(c["aftermath"])})
	if not built.is_empty():
		out.append({"title": "What was built", "items": built})
	# 2. how each shock went
	var shocks: Array = []
	var by_id: Dictionary = {}
	for sh in sol.get("shocks", []):
		by_id[str((sh as Dictionary)["id"])] = sh
	for r in stress.get("shocks", []):
		var sd: Dictionary = by_id.get(str(r["id"]), {})
		var text := str(sd.get("held_text" if bool(r["held"]) else "broke_text", ""))
		if text != "":
			shocks.append({"title": str(r["label"]), "text": text})
	if not shocks.is_empty():
		out.append({"title": "When the shocks came", "items": shocks})
	# 3. the people who were not content
	var upset: Array = []
	var st_by_id: Dictionary = {}
	for st in sol.get("stakeholders", []):
		st_by_id[str((st as Dictionary)["id"])] = st
	for m in stress.get("meters", []):
		if not bool(m["ok"]):
			var low := str((st_by_id.get(str(m["id"]), {}) as Dictionary).get("low_text", ""))
			if low != "":
				upset.append({"title": str(m["label"]), "text": low})
	if not upset.is_empty():
		out.append({"title": "Who was not content", "items": upset})
	# 4. the closing paragraph
	var ep: Dictionary = level.get("epilogue", {})
	var key := "bad"
	if met_count >= 1:
		key = "mixed"
	if met_count >= 3 and bool(stress.get("all_ok", false)):
		key = "good"
	if str(ep.get(key, "")) != "":
		out.append({"title": "A year later", "items": [{"title": "", "text": str(ep[key])}]})
	return out

static func _core(label: String) -> String:
	return label.split("(")[0].strip_edges()
