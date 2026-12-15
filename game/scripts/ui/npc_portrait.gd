extends Control
## The citizen on the conversation screen: the same Quaternius 3D model the person has in the street (person.gd,
## chosen from the same `look`), shown as a bust in a small transparent 3D view of its own. It idles, waves now and
## then while `talking` is true, and turns its head away a little while `thinking` is true.
## The 3D view is a SubViewport with its own world, two lights and no shadows: one model, so it costs almost nothing.
## No image files. Keeps the interface the old drawn portrait had (`look`, `talking`, `thinking`).

const Person := preload("res://scripts/world/person.gd")

const RES_SCALE: float = 2.0     # the view is drawn at twice the control's size, so it stays sharp at 1080p
const SPAN: float = 0.74         # metres of the person that fit the control's height, from just above the head down
const HEADROOM: float = 0.12     # metres of free space above the head
const FOV: float = 24.0          # a long, flat portrait lens
const TURN: float = 0.34         # radians the person is turned from the camera, so it is not a flat passport photo

var look: Dictionary = {}
var talking: bool = false : set = _set_talking
var thinking: bool = false

var _sub: SubViewport
var _tex: TextureRect
var _person: Node3D
var _t: float = 0.0
var _lean: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false

	_sub = SubViewport.new()
	_sub.own_world_3d = true
	_sub.transparent_bg = true
	_sub.handle_input_locally = false
	_sub.gui_disable_input = true
	_sub.msaa_3d = Viewport.MSAA_2X if Settings.quality > 0 else Viewport.MSAA_DISABLED
	_sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_sub)

	_tex = TextureRect.new()
	_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tex.stretch_mode = TextureRect.STRETCH_SCALE
	_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tex.texture = _sub.get_texture()
	add_child(_tex)

	# the person: the same look as in the street, and always with a model (the background budget does not apply here)
	var spec: Dictionary = look.duplicate()
	spec["priority"] = true
	_person = Person.new()
	_sub.add_child(_person)
	_person.build(spec)
	_person.talking = talking
	_person.rotation.y = TURN

	# camera in front of the person (a person's front is -Z), aimed a little below the top of the head
	var head_top: float = Person.RIG_HEIGHT * float(spec.get("height", 1.0))
	var aim_y: float = head_top + HEADROOM - SPAN * 0.5
	var dist: float = (SPAN * 0.5) / tan(deg_to_rad(FOV * 0.5))
	var cam := Camera3D.new()
	cam.fov = FOV
	cam.near = 0.05
	cam.far = 12.0
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	_sub.add_child(cam)
	cam.look_at_from_position(Vector3(0.0, aim_y, -dist), Vector3(0.0, aim_y, 0.0), Vector3.UP)
	cam.current = true

	# plain ambient light plus a key light from the front left and a weak fill from the right; no shadows
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.86, 0.86, 0.92)
	env.ambient_light_energy = 0.6
	cam.environment = env
	var key := DirectionalLight3D.new()
	key.light_energy = 1.0
	key.shadow_enabled = false
	_sub.add_child(key)
	key.look_at_from_position(Vector3(-1.6, 2.4, -2.6), Vector3(0.0, 1.2, 0.0), Vector3.UP)
	var fill := DirectionalLight3D.new()
	fill.light_energy = 0.35
	fill.light_color = Color(0.85, 0.9, 1.0)
	fill.shadow_enabled = false
	_sub.add_child(fill)
	fill.look_at_from_position(Vector3(2.0, 1.4, -2.0), Vector3(0.0, 1.2, 0.0), Vector3.UP)

	resized.connect(_fit_view)
	_fit_view()

func _fit_view() -> void:
	if _sub == null:
		return
	var px := Vector2i((size * RES_SCALE).round())
	_sub.size = Vector2i(maxi(px.x, 64), maxi(px.y, 64))

func _set_talking(v: bool) -> void:
	talking = v
	if _person != null:
		_person.talking = v

func _process(delta: float) -> void:
	if _person == null:
		return
	_t += delta
	_lean = lerpf(_lean, 1.0 if thinking else 0.0, clampf(delta * 4.0, 0.0, 1.0))
	# a slow sway; a small bounce while talking; the head turns away while thinking
	_person.rotation.y = TURN + sin(_t * 0.7) * 0.04 - _lean * 0.30
	_person.position.y = sin(_t * 9.0) * 0.004 if talking else 0.0
