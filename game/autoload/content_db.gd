extends Node
## Loads every level JSON from res://data/levels/ (copied there by tools/sync_content.py).

const LEVEL_DIR := "res://data/levels"

var levels: Dictionary = {}  # level_id -> level Dictionary

func _ready() -> void:
	reload()

func reload() -> void:
	levels.clear()
	var dir := DirAccess.open(LEVEL_DIR)
	if dir == null:
		push_warning("No level folder at %s. Run: py -3 tools/sync_content.py" % LEVEL_DIR)
		return
	for file_name in dir.get_files():
		if file_name.ends_with(".json"):
			var level := _load_json("%s/%s" % [LEVEL_DIR, file_name])
			if level.has("id"):
				levels[level["id"]] = level

func get_level(level_id: String) -> Dictionary:
	return levels.get(level_id, {})

func levels_in_society(society: String) -> Array:
	var result: Array = []
	for level in levels.values():
		if level.get("society", "") == society:
			result.append(level)
	return result

func _load_json(path: String) -> Dictionary:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed
	push_error("Could not parse level file: " + path)
	return {}
