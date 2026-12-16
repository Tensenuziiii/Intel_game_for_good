extends RefCounted
## The live stress test: after the plan is placed, the day runs and then a few shocks hit it (iteration 4).
## This is only the shape of it for now, so the rest of the code can call it. It does not simulate anything yet.

## Returns {} until iteration 4 fills it in.
static func run(_level: Dictionary, _placements: Dictionary) -> Dictionary:
	return {}

static func is_ready() -> bool:
	return false
