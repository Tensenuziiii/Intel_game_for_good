extends Node3D
## A police car built from simple boxes (no model file): white body, blue stripe, a light bar that
## flashes red and blue, a looping two-tone siren. The front points toward -X.

const Kit := preload("res://scripts/world/kit.gd")

var _red: MeshInstance3D
var _blue: MeshInstance3D
var _siren: AudioStreamPlayer3D
var _t: float = 0.0
var flashing: bool = false

func _ready() -> void:
	Kit.box(self, Vector3(0, 0.55, 0), Vector3(4.3, 0.7, 1.8), Color("e9ecef"))                 # lower body
	Kit.box(self, Vector3(0.2, 1.1, 0), Vector3(2.2, 0.55, 1.65), Color("dfe3e8"))               # cabin
	Kit.box(self, Vector3(0.2, 1.12, 0), Vector3(2.0, 0.42, 1.69), Color("2a3340"))              # windows
	Kit.box(self, Vector3(0, 0.38, 0), Vector3(4.35, 0.22, 1.84), Color("1f4f9e"))               # blue stripe
	Kit.box(self, Vector3(-2.15, 0.62, 0), Vector3(0.1, 0.18, 1.5), Color("fff3b0"), 0.0, 0.9, 1.2)   # headlights
	for sx in [-1.35, 1.35]:
		for sz in [-0.95, 0.95]:
			var w := Kit.cyl(self, Vector3(sx, 0.32, sz), 0.32, 0.22, Color("14161a"))
			w.rotation.x = PI / 2.0
	_red = Kit.box(self, Vector3(0.2, 1.47, -0.38), Vector3(0.5, 0.16, 0.5), Color("5a0d0d"), 0.0, 0.9, 0.0)
	_blue = Kit.box(self, Vector3(0.2, 1.47, 0.38), Vector3(0.5, 0.16, 0.5), Color("0d1f5a"), 0.0, 0.9, 0.0)
	_red.material_override = StandardMaterial3D.new()     # the lights get their own materials (Kit shares and caches its own)
	_blue.material_override = StandardMaterial3D.new()
	_set_light(_red, Color("5a0d0d"), 0.0)
	_set_light(_blue, Color("0d1f5a"), 0.0)
	for side in [-1.0, 1.0]:
		Kit.label3d(self, Vector3(0.0, 0.7, side * 0.93), "POLICE", 56, Color("1f4f9e"), 0.0 if side > 0.0 else PI, 0.006)
	_siren = Sfx.spawn_3d(self, Vector3.ZERO, "siren", -9.0, false, 60.0, 8.0)
	if _siren != null:
		_siren.position = Vector3(0, 1.5, 0)

func set_flashing(on: bool) -> void:
	flashing = on
	if on and _siren != null and not _siren.playing:
		_siren.play()
	elif not on and _siren != null:
		_siren.stop()
		_set_light(_red, Color("5a0d0d"), 0.0)
		_set_light(_blue, Color("0d1f5a"), 0.0)

func _process(delta: float) -> void:
	if not flashing:
		return
	_t += delta
	var red_on: bool = int(_t * 5.0) % 2 == 0
	_set_light(_red, Color("ff2a2a") if red_on else Color("5a0d0d"), 2.2 if red_on else 0.0)
	_set_light(_blue, Color("2a5aff") if not red_on else Color("0d1f5a"), 2.2 if not red_on else 0.0)

func _set_light(m: MeshInstance3D, c: Color, emit: float) -> void:
	var mat := m.material_override as StandardMaterial3D
	if mat == null:
		mat = StandardMaterial3D.new()
		m.material_override = mat
	mat.albedo_color = c
	mat.emission_enabled = emit > 0.0
	mat.emission = c
	mat.emission_energy_multiplier = emit
