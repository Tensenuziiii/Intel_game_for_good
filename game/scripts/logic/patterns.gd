extends RefCounted
## Patterns: short lessons the player earns on a level and carries to later ones (Field Days). Earned from what the
## player did, in plain code; each is listed in the level file with a condition (`earned_by`). Learned patterns are saved
## in GameState, shown in the notebook, and every two of them give one more check on the evidence board (at most two).

const MAX_BONUS_CHECKS := 2

## facts: {chain_complete: bool, strong_answers: int, decoy_patched: bool, stakeholders_ok: bool, shocks_held: int}
static func earned(level: Dictionary, facts: Dictionary) -> Array:
	var out: Array = []
	for p in level.get("patterns", []):
		var by: Dictionary = (p as Dictionary).get("earned_by", {})
		var ok := false
		match str(by.get("kind", "")):
			"chain_complete": ok = bool(facts.get("chain_complete", false))
			"strong_answers": ok = int(facts.get("strong_answers", 0)) >= int(by.get("min", 1))
			"decoy_patched": ok = bool(facts.get("decoy_patched", false))
			"stakeholders_ok": ok = bool(facts.get("stakeholders_ok", false))
			"shocks_held": ok = int(facts.get("shocks_held", 0)) >= int(by.get("min", 1))
		if ok:
			out.append(str(p["id"]))
	return out

## The earned ones the player did not know yet.
static func new_ones(level: Dictionary, facts: Dictionary, known: Array) -> Array:
	var out: Array = []
	for id in earned(level, facts):
		if not (id in known):
			out.append(id)
	return out

static func bonus_checks(known: Array) -> int:
	return mini(MAX_BONUS_CHECKS, known.size() / 2)

## {"id", "label", "text"} for an id, searching a list of levels; {} if unknown.
static func info(pattern_id: String, levels: Array) -> Dictionary:
	for lv in levels:
		for p in (lv as Dictionary).get("patterns", []):
			if str((p as Dictionary).get("id", "")) == pattern_id:
				return {"id": pattern_id, "label": str(p.get("label", "")), "text": str(p.get("text", ""))}
	return {}
