extends CanvasLayer
## Touch controls for walking, looking, talking, and the optional action level.

var _root: Control
var _stick: VirtualStick
var _game
var _player
var _boss_mode := false
var _shown := false

class LookSurface extends Control:
	var player
	var touch_index := -1
	var bottom_clearance := 190.0

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			var touch := event as InputEventScreenTouch
			if touch.pressed and touch_index == -1 and touch.position.x >= size.x * 0.42 \
					and touch.position.y >= 48.0 and touch.position.y < size.y - bottom_clearance:
				touch_index = touch.index
				accept_event()
			elif not touch.pressed and touch.index == touch_index:
				touch_index = -1
				accept_event()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and touch_index == -1 and event.position.x >= size.x * 0.42 \
					and event.position.y >= 48.0 and event.position.y < size.y - bottom_clearance:
				touch_index = -2
				accept_event()
			elif not event.pressed and touch_index == -2:
				touch_index = -1
				accept_event()
		elif event is InputEventScreenDrag:
			var drag := event as InputEventScreenDrag
			if drag.index == touch_index and is_instance_valid(player):
				player.look_by(drag.relative)
				accept_event()
		elif event is InputEventMouseMotion and touch_index == -2 and is_instance_valid(player):
			var motion := event as InputEventMouseMotion
			player.look_by(motion.relative)
			accept_event()

class VirtualStick extends Control:
	var touch_index := -1
	var knob := Vector2.ZERO
	var radius := 66.0
	var _axis := Vector2.ZERO

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			var touch := event as InputEventScreenTouch
			if touch.pressed and touch_index == -1:
				touch_index = touch.index
				_update_stick(touch.position)
				accept_event()
			elif not touch.pressed and touch.index == touch_index:
				touch_index = -1
				_set_axis(Vector2.ZERO)
				accept_event()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and touch_index == -1:
				touch_index = -2
				_update_stick(event.position)
				accept_event()
			elif not event.pressed and touch_index == -2:
				touch_index = -1
				_set_axis(Vector2.ZERO)
				accept_event()
		elif event is InputEventScreenDrag:
			var drag := event as InputEventScreenDrag
			if drag.index == touch_index:
				_update_stick(drag.position)
				accept_event()
		elif event is InputEventMouseMotion and touch_index == -2:
			if (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
				_update_stick(event.position)
				accept_event()

	func _update_stick(pos: Vector2) -> void:
		var center := size * 0.5
		var offset := pos - center
		knob = offset.limit_length(radius)
		_set_axis(knob / radius)
		queue_redraw()

	func _set_axis(value: Vector2) -> void:
		_axis = value
		_set_action("move_left", maxf(0.0, -value.x))
		_set_action("move_right", maxf(0.0, value.x))
		_set_action("move_forward", maxf(0.0, -value.y))
		_set_action("move_back", maxf(0.0, value.y))
		if touch_index == -1:
			knob = Vector2.ZERO
			queue_redraw()

	func _set_action(action: String, strength: float) -> void:
		if strength > 0.12:
			Input.action_press(action, strength)
		else:
			Input.action_release(action)

	func _draw() -> void:
		var center := size * 0.5
		draw_circle(center, radius + 16.0, Color(0.03, 0.06, 0.12, 0.48))
		draw_arc(center, radius, 0.0, TAU, 48, Color(1.0, 0.95, 0.82, 0.46), 2.0)
		draw_circle(center + knob, 25.0, Color(1.0, 0.72, 0.22, 0.88))

	func release_all() -> void:
		touch_index = -1
		_set_axis(Vector2.ZERO)

func setup_level(game_scene: Node, player_node: Node) -> void:
	_game = game_scene
	_player = player_node
	_boss_mode = false
	_build()

func setup_boss(fighter: Node, manager: Node) -> void:
	_player = fighter
	_game = manager
	_boss_mode = true
	_build()

func _build() -> void:
	layer = 30
	_root = Control.new()
	UI.fill(_root)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_root)

	if not _boss_mode:
		var look := LookSurface.new()
		UI.fill(look)
		look.mouse_filter = Control.MOUSE_FILTER_PASS
		look.player = _player
		look.bottom_clearance = 300.0
		_root.add_child(look)

	_stick = VirtualStick.new()
	_stick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_stick.offset_left = 14.0
	_stick.offset_top = -194.0
	_stick.offset_right = 194.0
	_stick.offset_bottom = -14.0
	_root.add_child(_stick)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	grid.offset_left = -244.0
	grid.offset_top = -280.0 if not _boss_mode else -218.0
	grid.offset_right = -28.0
	grid.offset_bottom = -14.0
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	_root.add_child(grid)

	if _boss_mode:
		_add_button(grid, "PUNCH", func() -> void: _player.mobile_attack("light"))
		_add_button(grid, "KICK", func() -> void: _player.mobile_attack("heavy"))
		var block := _button("BLOCK")
		block.button_down.connect(func() -> void: Input.action_press("block"))
		block.button_up.connect(func() -> void: Input.action_release("block"))
		grid.add_child(block)
		var run := _button("RUN")
		run.button_down.connect(func() -> void: Input.action_press("run"))
		run.button_up.connect(func() -> void: Input.action_release("run"))
		grid.add_child(run)
		_add_button(grid, "PAUSE", func() -> void: _game.mobile_pause())
	else:
		_add_button(grid, "USE / TALK", func() -> void: _game.mobile_action("interact"))
		_add_button(grid, "NOTES", func() -> void: _game.mobile_action("notebook"))
		_add_button(grid, "HINT", func() -> void: _game.mobile_action("hint"))
		_add_button(grid, "LENS", func() -> void: _game.mobile_action("lens"))
		_add_button(grid, "VIEW", func() -> void: _game.mobile_action("toggle_view"))
		var run := _button("RUN")
		run.button_down.connect(func() -> void: Input.action_press("run"))
		run.button_up.connect(func() -> void: Input.action_release("run"))
		grid.add_child(run)
		_add_button(grid, "MENU", func() -> void: _game.mobile_action("escape"))

	var instruction := Label.new()
	instruction.text = "Landscape works best · drag right side to look"
	instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instruction.add_theme_font_size_override("font_size", 13)
	instruction.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84, 0.8))
	instruction.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	instruction.offset_top = -32.0
	instruction.offset_bottom = -8.0
	instruction.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(instruction)
	_shown = is_mobile_layout()
	_root.visible = _shown

func set_gameplay_visible(on: bool) -> void:
	if _root != null:
		_root.visible = _shown and on
	if not on and _stick != null:
		_stick.release_all()
	Input.action_release("run")
	Input.action_release("block")
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("move_forward")
	Input.action_release("move_back")

func is_mobile_layout() -> bool:
	var view_size := get_window().size
	return DisplayServer.is_touchscreen_available() or OS.has_feature("web_android") \
		or OS.has_feature("web_ios") or OS.has_feature("android") or OS.has_feature("ios") \
		or (OS.has_feature("web") and view_size.x <= 900.0)

func _button(label: String) -> Button:
	var button := UI.button(label, "primary", 16)
	button.custom_minimum_size = Vector2(102.0, 64.0)
	button.focus_mode = Control.FOCUS_NONE
	return button

func _add_button(parent: GridContainer, label: String, callback: Callable) -> void:
	var button := _button(label)
	button.pressed.connect(callback)
	parent.add_child(button)
