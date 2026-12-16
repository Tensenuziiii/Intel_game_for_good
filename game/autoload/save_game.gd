extends Node
## Saves progress to user://save.json

const SAVE_PATH := "user://save.json"

## Where progress is saved. Tests point this at a file of their own so they never touch a player's save.
var save_path := SAVE_PATH

func _ready() -> void:
	load_progress()

func save_progress() -> void:
	var data := {
		"version": 1,
		"best_scores": GameState.best_scores,
		"unlocked_levels": GameState.unlocked_levels,
		"patterns": GameState.patterns,
	}
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_error("Could not write save file")
		return
	file.store_string(JSON.stringify(data, "\t"))

func load_progress() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if parsed is Dictionary:
		GameState.best_scores = parsed.get("best_scores", {})
		var unlocked: Array = parsed.get("unlocked_levels", ["krm_l1"])
		GameState.unlocked_levels.assign(unlocked)
		GameState.patterns.assign(parsed.get("patterns", []))
