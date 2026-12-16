extends Node3D
## A citizen's own voice in the street: every so often they call out or mutter a line,
## loud when you are near and fading (and getting a bit muffled) as you walk away.
## Clips are made by tools/make_voices.py from the `barks` in the level file. A citizen with no
## clips never gets this node, so it costs nothing. They stay quiet while you are talking to them.

const MIN_GAP: float = 7.0
const MAX_GAP: float = 17.0
const RADIO_MAX_DIST: float = 16.0

var _person: Node3D
var _streams: Array[AudioStream] = []
var _player: AudioStreamPlayer3D
var _wait: float = 3.0

## Adds ambient voice (and the auto stand radio) to a citizen that has just been placed in the world.
static func attach(person: Node3D, npc: Dictionary, quality: int) -> void:
	if str(npc.get("id", "")) == "auto_driver" and quality > 0:
		# the old radio at the auto stand: audible within about 16 m, fading as you walk off
		Sfx.spawn_3d(person, person.global_position + Vector3(0.9, 1.1, 0.4), "radio", -13.0, true, RADIO_MAX_DIST, 2.5)
	var found: Array[AudioStream] = []
	for line in npc.get("barks", []):
		var st: AudioStream = Sfx.voice_stream(str(line))
		if st != null:
			found.append(st)
	if found.is_empty():
		return
	var v := Node3D.new()
	v.set_script(load("res://scripts/world/npc_voice.gd"))
	person.add_child(v)
	v.call("_setup", person, found)

func _setup(person: Node3D, streams: Array[AudioStream]) -> void:
	_person = person
	_streams = streams
	_wait = randf_range(1.0, MAX_GAP)
	_player = AudioStreamPlayer3D.new()
	_player.position = Vector3(0, 1.6, 0)
	_player.unit_size = 3.0
	_player.max_distance = 15.0
	_player.attenuation_filter_cutoff_hz = 3500.0
	_player.bus = "Ambient"
	_player.volume_db = -4.0
	add_child(_player)

func _process(delta: float) -> void:
	if _player == null:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = randf_range(MIN_GAP, MAX_GAP)
	if bool(_person.get("talking")) or _player.playing:
		return
	_player.stream = _streams[randi() % _streams.size()]
	_player.pitch_scale = randf_range(0.97, 1.03)
	_player.play()
