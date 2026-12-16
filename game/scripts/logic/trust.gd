extends RefCounted
## How much each citizen trusts the player (0 to 100). Pushy or accusing questions lower it; patience, a small
## favour, or showing that you saw something raises it. A fact with `min_trust` is only said once trust is
## high enough, or when the player shows the clue that unlocks it.

const START := 30
const DELTAS := {"polite": 4, "pushy": -8, "accusing": -15, "favour": 15, "evidence": 10}

var _v: Dictionary = {}     # npc id -> int

func setup(npcs: Array) -> void:
	_v.clear()
	for n in npcs:
		var t: Dictionary = (n as Dictionary).get("trust", {})
		_v[str(n["id"])] = clampi(int(t.get("start", START)), 0, 100)

func value(npc_id: String) -> int:
	return int(_v.get(npc_id, START))

func change(npc_id: String, delta: int) -> int:
	_v[npc_id] = clampi(value(npc_id) + delta, 0, 100)
	return value(npc_id)

## Apply a kind of question or action: "polite", "pushy", "accusing", "favour" or "evidence".
func apply(npc_id: String, kind: String) -> int:
	return change(npc_id, int(DELTAS.get(kind, 0)))

## True if this person would say this fact now. `shown_clues` are the clue ids the player is holding up.
func would_say(npc_id: String, shard: Dictionary, shown_clues: Array = []) -> bool:
	var need := int(shard.get("min_trust", 0))
	if value(npc_id) >= need:
		return true
	var unlock := str(shard.get("unlocked_by", ""))
	return unlock != "" and unlock in shown_clues

func snapshot() -> Dictionary:
	return _v.duplicate()
