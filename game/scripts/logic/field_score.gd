extends RefCounted
## The Field Days score: Plan (the three hidden needs, exactly as in the classic flow), Resilience (how many shocks the plan
## held) and Insight (how good the evidence was). Plain arithmetic on what the player did, never from a language model.
##
##   Plan        as scored by local_rules.gd / the service: 100 / 250 / 500 for 1 / 2 / 3 needs met (per the level's `scoring`)
##   Resilience  0 to 100: 100 x shocks held / shocks
##   Insight     0 to 100: the chain (40) + how much of it is confirmed (30) + few checks (20) + no hearsay (10)
##   Defence     0 to 100: the ward meeting, from the evidence the player cited (scripts/logic/meeting_rules.gd)
## Resilience, Insight and Defence are only paid on a plan that meets at least one need, so a nothing-plan scores nothing.

const RESILIENCE_MAX := 100
const INSIGHT_MAX := 100
const CHECK_PENALTY := 4

## The clue ids the true chain runs through.
static func chain_clues(chain_links: Array) -> Array:
	var out: Array = []
	for l in chain_links:
		for k in ["from", "to"]:
			var c := str((l as Dictionary).get(k, ""))
			if c != "" and not (c in out):
				out.append(c)
	return out

## evidence: an Evidence instance. Returns {"points", "max", "parts": [{"label", "points", "max"}]}.
static func insight(evidence, chain_links: Array, chain_complete: bool) -> Dictionary:
	var parts: Array = []
	var chain_pts := 40 if chain_complete else 0
	parts.append({"label": "You linked the true chain", "points": chain_pts, "max": 40})
	var clues := chain_clues(chain_links)
	var confirmed := 0
	for c in clues:
		if evidence.state(str(c)) == "confirmed":
			confirmed += 1
	var conf_pts := int(round(30.0 * float(confirmed) / float(maxi(1, clues.size()))))
	parts.append({"label": "Evidence you confirmed (%d of %d)" % [confirmed, clues.size()], "points": conf_pts, "max": 30})
	var extra_checks := maxi(0, evidence.checks_used - 1)
	var check_pts := maxi(0, 20 - CHECK_PENALTY * extra_checks)
	parts.append({"label": "Few checks on the board (%d used)" % evidence.checks_used, "points": check_pts, "max": 20})
	var hear_pts := 10 if evidence.rumour_links == 0 else 0
	parts.append({"label": "No hearsay on the chain", "points": hear_pts, "max": 10})
	var total := 0
	for p in parts:
		total += int(p["points"])
	return {"points": total, "max": INSIGHT_MAX, "parts": parts}

## stress: the StressTest.run result ({} if the level has no shocks).
static func resilience(stress: Dictionary) -> Dictionary:
	var shocks: Array = stress.get("shocks", [])
	if shocks.is_empty():
		return {"points": 0, "max": 0, "held": 0, "total": 0}
	var held := int(stress.get("held", 0))
	return {"points": int(round(float(RESILIENCE_MAX) * float(held) / float(shocks.size()))), "max": RESILIENCE_MAX, "held": held, "total": shocks.size()}

## The whole attempt. `met_count` is how many of the level's needs the plan met.
static func total(plan_points: int, met_count: int, insight_pts: int, resilience_pts: int, defence_pts: int = 0) -> int:
	if met_count <= 0:
		return plan_points
	return plan_points + insight_pts + resilience_pts + defence_pts
