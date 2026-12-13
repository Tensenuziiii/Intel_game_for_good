extends Node
## What the player has done.

signal clue_found(clue_id: String)

## The four societies from the PRD. A society with no level files shows as "coming soon".
## `pin` is where its marker sits on the stylised city map (0..1 of the map area).
const SOCIETIES: Array = [
	{"id": "general", "name": "General", "place": "A residential layout", "blurb": "Water, homes and everyday life.", "pin": Vector2(0.24, 0.30)},
	{"id": "it", "name": "IT", "place": "Tech park, Outer Ring Road", "blurb": "Commutes, lakes and gridlock.", "pin": Vector2(0.78, 0.30)},
	{"id": "markets_general", "name": "Markets, general", "place": "KR Market", "blurb": "Flowers, vegetables and a very old drain.", "pin": Vector2(0.45, 0.62)},
	{"id": "markets_specialised", "name": "Markets, specialised", "place": "SP Road", "blurb": "Electronics, cables and black water.", "pin": Vector2(0.68, 0.74)},
]

## Which level must be passed to open a level. The level files have no `next_level`
## field yet, so this lives here (flagged in the hand-off notes).
const UNLOCK_AFTER: Dictionary = {
	"krm_l2": "krm_l1",
	"krm_l3": "krm_l2",
	"spr_l1": "krm_l1",
}

var current_level_id := ""
var clues_found: Array[String] = []
var best_scores: Dictionary = {}
var unlocked_levels: Array[String] = ["krm_l1"]
var attempts: int = 0   # evaluated plans in this visit to the level (for "first try")

func start_level(level_id: String) -> void:
	current_level_id = level_id
	clues_found.clear()
	attempts = 0

func add_clue(clue_id: String) -> bool:
	if clue_id in clues_found:
		return false
	clues_found.append(clue_id)
	clue_found.emit(clue_id)
	return true

## Remember the best single attempt (never a sum). Returns the levels newly unlocked by it.
func record_score(level_id: String, points: int) -> Array[String]:
	var newly: Array[String] = []
	if points > int(best_scores.get(level_id, 0)):
		best_scores[level_id] = points
	var level: Dictionary = ContentDB.get_level(level_id)
	var threshold: int = int(level.get("scoring", {}).get("unlock_next_at", 0))
	if threshold > 0 and int(best_scores.get(level_id, 0)) >= threshold:
		for target in UNLOCK_AFTER.keys():
			if UNLOCK_AFTER[target] == level_id and not (target in unlocked_levels):
				unlocked_levels.append(target)
				newly.append(target)
	SaveGame.save_progress()
	return newly

func is_unlocked(level_id: String) -> bool:
	return level_id in unlocked_levels

func best_score(level_id: String) -> int:
	return int(best_scores.get(level_id, 0))

## The levels of a society, in play order.
func society_levels(society_id: String) -> Array:
	var list: Array = ContentDB.levels_in_society(society_id)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["id"]) < str(b["id"]))
	return list

## Text for a locked level, e.g. "Score 400 in the previous level to unlock".
func locked_reason(level_id: String) -> String:
	var prev: String = str(UNLOCK_AFTER.get(level_id, ""))
	if prev == "":
		return "Locked"
	var need: int = int(ContentDB.get_level(prev).get("scoring", {}).get("unlock_next_at", 0))
	return "Score %d in the previous level to unlock" % need

func reset_progress() -> void:
	best_scores.clear()
	unlocked_levels.assign(["krm_l1"])
	SaveGame.save_progress()
