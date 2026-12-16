extends Node
## Saves progress to user://save.json

const SAVE_PATH := "user://save.json"

func _ready() -> void:
	load_progress()

func save_progress() -> void:
	var data := {
		"version": 1,
		"best_scores": GameState.best_scores,
		"unlocked_levels": GameState.unlocked_levels,
		"patterns": GameState.patterns,
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Could not write save file")
		return
	file.store_string(JSON.stringify(data, "\t"))

func load_progress() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if parsed is Dictionary:
		GameState.best_scores = parsed.get("best_scores", {})
		var unlocked: Array = parsed.get("unlocked_levels", ["krm_l1"])
		GameState.unlocked_levels.assign(unlocked)
		GameState.patterns.assign(parsed.get("patterns", []))
