extends Node
## What the player has done.

signal clue_found(clue_id: String)

## The maps on the start screen: KR Market and CMR IT College, nothing else.
## Other level files (e.g. spr_l1, SP Road) stay in content/ but don't show up here.
## `pin` is where the marker sits on the stylised city map (0..1 of the map area).
const SOCIETIES: Array = [
	{"id": "markets_general", "name": "KR Market", "place": "KR Market, old city", "blurb": "Flowers, vegetables and a very old drain.", "pin": Vector2(0.40, 0.60)},
	{"id": "it", "name": "CMR IT College", "place": "ITPL Main Road, Kundalahalli", "blurb": "Classes at nine, buses at the gate.", "pin": Vector2(0.78, 0.36)},
]

## Which level must be passed to open a level. Scoring at least the level's
## `unlock_next_at` (100 points: one need met) in the earlier level opens it.
const UNLOCK_AFTER: Dictionary = {
	"krm_l2": "krm_l1",
	"krm_l3": "krm_l2",
	"cmr_l1": "krm_l1",
	"cmr_l2": "cmr_l1",
	"cmr_l3": "cmr_l2",
}

## Action levels are played, not planned: no clues, no score. They have no JSON file in content/ (the puzzle schema does
## not fit a fight), so they are listed here. Beating one marks it cleared (best score 1) and opens what follows it.
const ACTION_LEVELS: Dictionary = {
	"krm_boss": {
		"id": "krm_boss", "society": "markets_general", "action_level": true,
		"title": "KR Market: The Gunda Showdown",
		"scene": "res://scenes/boss_level.tscn",
		"blurb": "A bully is harassing the vendors. Stand up to him.",
		"controls": "WASD move, Shift run, J / left click punch, K / right click kick.",
	},
}

## The order the levels of a society are shown in. The action level comes right after level 1.
const PLAY_ORDER: Array = ["krm_l1", "krm_boss", "krm_l2", "krm_l3"]

var current_level_id := ""
var clues_found: Array[String] = []
var best_scores: Dictionary = {}
var unlocked_levels: Array[String] = ["krm_l1"]
var patterns: Array[String] = []   # lessons learned on earlier levels (Field Days), carried forward and saved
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
func record_score(level_id: String, points: int, unlock_points: int = -1) -> Array[String]:
	var newly: Array[String] = []
	if points > int(best_scores.get(level_id, 0)):
		best_scores[level_id] = points
	var level: Dictionary = ContentDB.get_level(level_id)
	var threshold: int = int(level.get("scoring", {}).get("unlock_next_at", 0))
	# Classic: the best attempt counts. Field Days passes this attempt's plan points alone, so insight and
	# resilience bonuses can never unlock a level by themselves.
	var counted: int = int(best_scores.get(level_id, 0)) if unlock_points < 0 else unlock_points
	if threshold > 0 and counted >= threshold:
		for target in UNLOCK_AFTER.keys():
			if UNLOCK_AFTER[target] == level_id and not (target in unlocked_levels):
				unlocked_levels.append(target)
				newly.append(target)
	SaveGame.save_progress()
	return newly

func is_unlocked(level_id: String) -> bool:
	# Action levels are always open: you can go straight to the fight without finishing level 1.
	return level_id in unlocked_levels or ACTION_LEVELS.has(level_id)

func best_score(level_id: String) -> int:
	return int(best_scores.get(level_id, 0))

## The levels of a society, in play order.
func society_levels(society_id: String) -> Array:
	var list: Array = ContentDB.levels_in_society(society_id)
	for id in ACTION_LEVELS.keys():
		if str(ACTION_LEVELS[id]["society"]) == society_id:
			list.append(ACTION_LEVELS[id])
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _order_key(str(a["id"])) < _order_key(str(b["id"])))
	return list

func _order_key(id: String) -> String:
	var i: int = PLAY_ORDER.find(id)
	return ("%02d_" % i if i >= 0 else "99_") + id

## The title of any level, puzzle or action.
func level_title(level_id: String) -> String:
	if ACTION_LEVELS.has(level_id):
		return str(ACTION_LEVELS[level_id]["title"])
	return str(ContentDB.get_level(level_id).get("title", level_id))

func is_action_level(level_id: String) -> bool:
	return ACTION_LEVELS.has(level_id)

## Beating an action level: remember it and open the levels that wait for it.
func complete_action_level(level_id: String) -> Array[String]:
	var newly: Array[String] = []
	best_scores[level_id] = 1
	for target in UNLOCK_AFTER.keys():
		if UNLOCK_AFTER[target] == level_id and not (target in unlocked_levels):
			unlocked_levels.append(target)
			newly.append(target)
	SaveGame.save_progress()
	return newly

## Text for a locked level, e.g. "Score 400 in the previous level to unlock".
func locked_reason(level_id: String) -> String:
	var prev: String = str(UNLOCK_AFTER.get(level_id, ""))
	if prev == "":
		return "Locked"
	if ACTION_LEVELS.has(prev):
		return "Win the fight in the previous level to unlock"
	var need: int = int(ContentDB.get_level(prev).get("scoring", {}).get("unlock_next_at", 0))
	return "Score %d in the previous level to unlock" % need

## Learn patterns (ids). Returns the ones that were new. Saved.
func learn_patterns(ids: Array) -> Array:
	var fresh: Array = []
	for id in ids:
		if not (str(id) in patterns):
			patterns.append(str(id))
			fresh.append(str(id))
	if not fresh.is_empty():
		SaveGame.save_progress()
	return fresh

func reset_progress() -> void:
	best_scores.clear()
	patterns.clear()
	unlocked_levels.assign(["krm_l1"])
	SaveGame.save_progress()
