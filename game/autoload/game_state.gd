extends Node
## What the player has done.

signal clue_found(clue_id: String)

var current_level_id := ""
var clues_found: Array[String] = []
var best_scores: Dictionary = {}
var unlocked_levels: Array[String] = ["krm_l1"]

func start_level(level_id: String) -> void:
	current_level_id = level_id
	clues_found.clear()

func add_clue(clue_id: String) -> bool:
	if clue_id in clues_found:
		return false
	clues_found.append(clue_id)
	clue_found.emit(clue_id)
	return true

func record_score(level_id: String, points: int) -> void:
	if points > best_scores.get(level_id, 0):
		best_scores[level_id] = points
		SaveGame.save_progress()

func is_unlocked(level_id: String) -> bool:
	return level_id in unlocked_levels
