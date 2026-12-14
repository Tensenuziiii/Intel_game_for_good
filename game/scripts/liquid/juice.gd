extends Node
## A tiny stand-in for the "Juice" autoload of godot-liquid-ui (MIT, by Miisan).
## The widgets call these three functions. We map the sounds to our own generated
## sounds and skip screen shake and hit-stop (they would make the walking game feel odd).

const SOUND_MAP := {"click": "click", "confirm": "pop", "error": "error"}

func play_sfx(sound_name: StringName, _at: Node = null, gain_db: float = -6.0) -> void:
	Sfx.play(str(SOUND_MAP.get(str(sound_name), "click")), gain_db)

func shake(_amount: float = 0.0) -> void:
	pass

func hitstop(_seconds: float = 0.0) -> void:
	pass
