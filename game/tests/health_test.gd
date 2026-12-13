extends Node

func _ready() -> void:
	print("Levels loaded: ", ContentDB.levels.keys())
	var health := await AiClient.check_health()
	print("Health: ", health)
