extends CanvasLayer
## Everything drawn on top of the boss level: the two HP bars, cutscene captions and letterbox,
## the anime-style VS card, the 3-2-1-FIGHT countdown, and the end screens (YOU LOST / level complete).
## Pure UI. It knows nothing about the fight; the level manager tells it what to show.

const Portrait := preload("res://scripts/ui/npc_portrait.gd")

signal retry_pressed(skip_intro: bool)
signal map_pressed
signal pause_changed(paused: bool)

var pause_allowed: bool = false

var _root: Control
var _bar_player: HpBar
var _bar_boss: HpBar
var _bars: Control
var _top_bar: ColorRect
var _bot_bar: ColorRect
var _cap_who: Label
var _cap_text: Label
var _cap_box: Control
var _cap_id: int = 0
var _skip_hint: Label
var _help: Label
var _pause_panel: Control

## A slanted HP bar with a "lag" strip that shows what the last hit took away.
class HpBar extends Control:
	var frac: float = 1.0
	var lag: float = 1.0
	var fill: Color = Color("34c3b0")
	var mirrored: bool = false
	var title: String = ""
	var amount: String = ""

	func _process(delta: float) -> void:
		if lag > frac:
			lag = move_toward(lag, frac, 0.4 * delta)
		else:
			lag = frac
		queue_redraw()

	func _slab(a: float, b: float, col: Color) -> void:
		var slant: float = 16.0
		var inner: float = size.x - slant
		var h: float = size.y
		var x0: float = inner * a
		var x1: float = inner * b
		var pts := PackedVector2Array([Vector2(slant + x0, 0), Vector2(slant + x1, 0), Vector2(x1, h), Vector2(x0, h)])
		if mirrored:
			for i in pts.size():
				pts[i].x = size.x - pts[i].x
		draw_colored_polygon(pts, col)

	func _draw() -> void:
		_slab(0.0, 1.0, Color(0.05, 0.07, 0.12, 0.85))
		_slab(0.0, lag, Color("ffd36a"))
		_slab(0.0, frac, fill)
		var f: Font = ThemeDB.fallback_font
		var x: float = 22.0
		var al: int = HORIZONTAL_ALIGNMENT_LEFT
		if mirrored:
			al = HORIZONTAL_ALIGNMENT_RIGHT
		draw_string(f, Vector2(x, size.y + 24.0) if not mirrored else Vector2(0, size.y + 24.0), title, al, size.x - 22.0, 18, Color("fff4d9"))
		draw_string(f, Vector2(0, size.y - 8.0) if not mirrored else Vector2(0, size.y - 8.0), amount, HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, Color("ffffff"))

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	UI.fill(_root)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_bars = HBoxContainer.new()
	_bars.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_bars.offset_left = 40.0
	_bars.offset_right = -40.0
	_bars.offset_top = 18.0
	_bars.offset_bottom = 60.0
	_bars.add_theme_constant_override("separation", 12)
	_bars.visible = false
	_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bars)
	_bar_player = HpBar.new()
	_bar_player.title = "YOU"
	_bar_player.fill = Color("34c3b0")
	_bar_player.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar_player.custom_minimum_size = Vector2(0, 40)
	_bars.add_child(_bar_player)
	var vs := UI.label("VS", 20, UI.SAFFRON, true)
	vs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bars.add_child(vs)
	_bar_boss = HpBar.new()
	_bar_boss.title = "THE GUNDA"
	_bar_boss.fill = Color("e0604a")
	_bar_boss.mirrored = true
	_bar_boss.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar_boss.custom_minimum_size = Vector2(0, 40)
	_bars.add_child(_bar_boss)

	_top_bar = ColorRect.new()
	_top_bar.color = Color.BLACK
	_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_bar.offset_bottom = 0.0
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_top_bar)
	_bot_bar = ColorRect.new()
	_bot_bar.color = Color.BLACK
	_bot_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bot_bar.offset_top = 0.0
	_bot_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bot_bar)

	_cap_box = VBoxContainer.new()
	_cap_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_cap_box.offset_left = -480.0
	_cap_box.offset_right = 480.0
	_cap_box.offset_bottom = -92.0
	_cap_box.offset_top = -190.0
	_cap_box.visible = false
	_cap_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_cap_box)
	_cap_who = UI.label("", 20, UI.SAFFRON, true)
	_cap_who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cap_box.add_child(_cap_who)
	_cap_text = UI.label("", 28, Color.WHITE, false)
	_cap_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cap_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cap_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_cap_text.add_theme_constant_override("outline_size", 8)
	_cap_box.add_child(_cap_text)

	_skip_hint = UI.label("Space: skip", 16, UI.MIST)
	_skip_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_hint.offset_left = -170.0
	_skip_hint.offset_top = -110.0
	_skip_hint.offset_right = -24.0
	_skip_hint.offset_bottom = -80.0
	_skip_hint.visible = false
	_root.add_child(_skip_hint)

	_help = UI.label("WASD move   Shift run   J / click: punch   K / right click: kick   L / Space: block", 17, UI.JASMINE)
	_help.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_help.offset_left = -400.0
	_help.offset_right = 400.0
	_help.offset_top = -52.0
	_help.offset_bottom = -20.0
	_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_help.visible = false
	_root.add_child(_help)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE and pause_allowed:
		_toggle_pause()

# ---- HP bars ------------------------------------------------------------------------------------
func show_bars(on: bool) -> void:
	_bars.visible = on

func set_player_hp(hp: int, max_hp: int) -> void:
	_bar_player.frac = float(hp) / float(maxi(max_hp, 1))
	_bar_player.amount = "%d" % hp

func set_boss_hp(hp: int, max_hp: int) -> void:
	_bar_boss.frac = float(hp) / float(maxi(max_hp, 1))
	_bar_boss.amount = "%d" % hp

func show_help(on: bool) -> void:
	_help.visible = on
	if on:
		await get_tree().create_timer(9.0).timeout
		_help.visible = false

# ---- cutscene furniture -------------------------------------------------------------------------
func letterbox(on: bool) -> void:
	var h: float = 64.0 if on else 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_top_bar, "offset_bottom", h, 0.4)
	tw.tween_property(_bot_bar, "offset_top", -h, 0.4)
	_skip_hint.visible = on

func caption(who: String, text: String, secs: float) -> void:
	_cap_id += 1
	var mine: int = _cap_id
	_cap_who.text = who
	_cap_text.text = text
	_cap_box.visible = true
	await get_tree().create_timer(secs).timeout
	if mine == _cap_id:
		_cap_box.visible = false

func clear_caption() -> void:
	_cap_id += 1
	_cap_box.visible = false

# ---- the VS card --------------------------------------------------------------------------------
## Split screen, anime face-off style: you on the left, the gunda on the right, a big VS between.
## Returns when the card has left the screen.
func play_vs(p_look: Dictionary, b_look: Dictionary, p_name: String, b_name: String) -> void:
	var sz: Vector2 = get_viewport().get_visible_rect().size
	var card := Control.new()
	UI.fill(card)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(card)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0)
	UI.fill(dim)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(dim)
	var left := _vs_side(sz, true, p_look, p_name, Color("0e8a80"), Color("0a4f4a"))
	var right := _vs_side(sz, false, b_look, b_name, Color("c2402e"), Color("6e1d14"))
	left.position = Vector2(-sz.x, 0)
	right.position = Vector2(sz.x, 0)
	card.add_child(left)
	card.add_child(right)

	# the white slash between the halves
	var slash := Polygon2D.new()
	slash.polygon = PackedVector2Array([Vector2(sz.x * 0.555, 0), Vector2(sz.x * 0.585, 0), Vector2(sz.x * 0.465, sz.y), Vector2(sz.x * 0.435, sz.y)])
	slash.color = Color(1, 1, 1, 0)
	card.add_child(slash)

	var rays := Node2D.new()
	rays.position = sz * 0.5
	card.add_child(rays)
	for i in 14:
		var a: float = TAU * float(i) / 14.0
		var ray := Polygon2D.new()
		ray.polygon = PackedVector2Array([Vector2.ZERO, Vector2(cos(a - 0.05), sin(a - 0.05)) * sz.x, Vector2(cos(a + 0.05), sin(a + 0.05)) * sz.x])
		ray.color = Color(1, 1, 1, 0.07)
		rays.add_child(ray)

	var vs := Label.new()
	vs.text = "VS"
	vs.add_theme_font_override("font", UI.bold_font)
	vs.add_theme_font_size_override("font_size", 190)
	vs.add_theme_color_override("font_color", Color("fff4d9"))
	vs.add_theme_color_override("font_outline_color", Color("0f1626"))
	vs.add_theme_constant_override("outline_size", 22)
	vs.size = Vector2(420, 260)
	vs.position = sz * 0.5 - vs.size * 0.5
	vs.pivot_offset = vs.size * 0.5
	vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vs.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vs.scale = Vector2.ZERO
	vs.rotation = -0.12
	card.add_child(vs)

	var tw := create_tween().set_parallel(true)
	tw.tween_property(dim, "color:a", 0.85, 0.2)
	tw.tween_property(left, "position:x", 0.0, 0.38).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(right, "position:x", 0.0, 0.38).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	Sfx.play("whoosh", -6.0, 0.8)
	await get_tree().create_timer(0.42).timeout

	slash.color = Color(1, 1, 1, 1)
	var tw2 := create_tween().set_parallel(true)
	tw2.tween_property(slash, "color:a", 0.0, 0.5)
	tw2.tween_property(vs, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw2.tween_property(vs, "rotation", 0.0, 0.32)
	Sfx.play("hit_heavy", -2.0, 0.85)
	await get_tree().create_timer(0.34).timeout
	var spin := create_tween().set_loops()
	spin.tween_property(rays, "rotation", TAU, 14.0).from(0.0)
	# a little shake of the halves right after the slam
	var shake := create_tween()
	for i in 6:
		shake.tween_property(card, "position", Vector2(randf_range(-9, 9), randf_range(-6, 6)), 0.035)
	shake.tween_property(card, "position", Vector2.ZERO, 0.04)
	await get_tree().create_timer(1.7).timeout

	var out := create_tween().set_parallel(true)
	out.tween_property(left, "position:x", -sz.x, 0.3).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	out.tween_property(right, "position:x", sz.x, 0.3).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	out.tween_property(vs, "scale", Vector2(2.4, 2.4), 0.3)
	out.tween_property(vs, "modulate:a", 0.0, 0.3)
	out.tween_property(dim, "color:a", 0.0, 0.3)
	await get_tree().create_timer(0.34).timeout
	spin.kill()
	card.queue_free()

func _vs_side(sz: Vector2, is_left: bool, look: Dictionary, who: String, col: Color, col_dark: Color) -> Control:
	var side := Control.new()
	side.size = sz
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var poly := Polygon2D.new()
	var shade := Polygon2D.new()
	if is_left:
		poly.polygon = PackedVector2Array([Vector2(0, 0), Vector2(sz.x * 0.555, 0), Vector2(sz.x * 0.435, sz.y), Vector2(0, sz.y)])
		shade.polygon = PackedVector2Array([Vector2(0, sz.y * 0.72), Vector2(sz.x * 0.47, sz.y * 0.72), Vector2(sz.x * 0.435, sz.y), Vector2(0, sz.y)])
	else:
		poly.polygon = PackedVector2Array([Vector2(sz.x * 0.585, 0), Vector2(sz.x, 0), Vector2(sz.x, sz.y), Vector2(sz.x * 0.465, sz.y)])
		shade.polygon = PackedVector2Array([Vector2(sz.x * 0.53, sz.y * 0.72), Vector2(sz.x, sz.y * 0.72), Vector2(sz.x, sz.y), Vector2(sz.x * 0.465, sz.y)])
	poly.color = col
	shade.color = col_dark
	side.add_child(poly)
	side.add_child(shade)
	var por := Portrait.new()
	por.look = look
	por.size = Vector2(sz.x * 0.4, sz.y * 0.82)
	por.position = Vector2(sz.x * 0.05, sz.y * 0.04) if is_left else Vector2(sz.x * 0.55, sz.y * 0.04)
	side.add_child(por)
	var name_l := Label.new()
	name_l.text = who
	name_l.add_theme_font_override("font", UI.bold_font)
	name_l.add_theme_font_size_override("font_size", 56)
	name_l.add_theme_color_override("font_color", Color("fff4d9"))
	name_l.add_theme_color_override("font_outline_color", Color("0f1626"))
	name_l.add_theme_constant_override("outline_size", 10)
	name_l.size = Vector2(sz.x * 0.42, 80)
	name_l.position = Vector2(sz.x * 0.04, sz.y * 0.84) if is_left else Vector2(sz.x * 0.54, sz.y * 0.84)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if is_left else HORIZONTAL_ALIGNMENT_RIGHT
	side.add_child(name_l)
	return side

# ---- 3, 2, 1, FIGHT! ----------------------------------------------------------------------------
func play_countdown() -> void:
	var l := Label.new()
	l.add_theme_font_override("font", UI.bold_font)
	l.add_theme_font_size_override("font_size", 200)
	l.add_theme_color_override("font_outline_color", Color("0f1626"))
	l.add_theme_constant_override("outline_size", 20)
	l.size = Vector2(900, 300)
	var sz: Vector2 = get_viewport().get_visible_rect().size
	l.position = sz * 0.5 - l.size * 0.5 - Vector2(0, 40)
	l.pivot_offset = l.size * 0.5
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(l)
	for s in ["3", "2", "1", "FIGHT!"]:
		l.text = s
		l.modulate.a = 1.0
		l.add_theme_color_override("font_color", UI.SAFFRON if s == "FIGHT!" else Color.WHITE)
		l.scale = Vector2(2.3, 2.3)
		create_tween().tween_property(l, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		Sfx.play("success" if s == "FIGHT!" else "pop", -4.0, 1.0)
		await get_tree().create_timer(0.85 if s != "FIGHT!" else 0.7).timeout
	var tw := create_tween()
	tw.tween_property(l, "modulate:a", 0.0, 0.2)
	await tw.finished
	l.queue_free()

# ---- end screens --------------------------------------------------------------------------------
## GTA-style: everything fades to black, then YOU LOST slams in with Try Again under it.
func show_game_over(skip_default: bool) -> void:
	pause_allowed = false
	_bars.visible = false
	var sz: Vector2 = get_viewport().get_visible_rect().size
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0)
	UI.fill(shade)
	_root.add_child(shade)
	create_tween().tween_property(shade, "color:a", 0.93, 1.1)
	await get_tree().create_timer(1.3).timeout
	var title := Label.new()
	title.text = "YOU LOST"
	title.add_theme_font_override("font", UI.bold_font)
	title.add_theme_font_size_override("font_size", 170)
	title.add_theme_color_override("font_color", Color("e0604a"))
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.add_theme_constant_override("outline_size", 18)
	title.size = Vector2(sz.x, 240)
	title.position = Vector2(0, sz.y * 0.5 - 220)
	title.pivot_offset = title.size * 0.5
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.scale = Vector2(2.4, 2.4)
	title.modulate.a = 0.0
	shade.add_child(title)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(title, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(title, "modulate:a", 1.0, 0.25)
	Sfx.play("error", -4.0, 0.7)
	await get_tree().create_timer(0.9).timeout
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	col.size = Vector2(360, 200)
	col.position = Vector2(sz.x * 0.5 - 180, sz.y * 0.5 + 40)
	col.modulate.a = 0.0
	shade.add_child(col)
	var again := UI.button("Try Again", "primary", 26)
	again.custom_minimum_size = Vector2(0, 58)
	col.add_child(again)
	var skip := CheckBox.new()
	skip.text = "Skip the opening cutscene"
	skip.button_pressed = skip_default
	skip.add_theme_font_size_override("font_size", 17)
	col.add_child(skip)
	var back := UI.button("Back to the map", "ghost", 18)
	col.add_child(back)
	create_tween().tween_property(col, "modulate:a", 1.0, 0.4)
	again.pressed.connect(func() -> void: retry_pressed.emit(skip.button_pressed))
	back.pressed.connect(func() -> void: map_pressed.emit())
	again.call_deferred("grab_focus")

func show_victory(headline: String, sub: String, button_text: String) -> void:
	pause_allowed = false
	_bars.visible = false
	var sz: Vector2 = get_viewport().get_visible_rect().size
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0)
	UI.fill(shade)
	_root.add_child(shade)
	create_tween().tween_property(shade, "color:a", 0.82, 0.9)
	await get_tree().create_timer(0.9).timeout
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	col.size = Vector2(760, 340)
	col.position = Vector2(sz.x * 0.5 - 380, sz.y * 0.5 - 170)
	shade.add_child(col)
	var h := UI.label(headline, 64, UI.SAFFRON, true)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(h)
	var s := UI.label(sub, 24, UI.JASMINE)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(s)
	var b := UI.button(button_text, "primary", 24)
	b.custom_minimum_size = Vector2(0, 56)
	col.add_child(b)
	b.pressed.connect(func() -> void: map_pressed.emit())
	col.modulate.a = 0.0
	create_tween().tween_property(col, "modulate:a", 1.0, 0.5)
	Sfx.play("success", -4.0, 1.0)
	b.call_deferred("grab_focus")

# ---- pause --------------------------------------------------------------------------------------
func _toggle_pause() -> void:
	var on: bool = not get_tree().paused
	get_tree().paused = on
	pause_changed.emit(on)
	if on:
		var sz: Vector2 = get_viewport().get_visible_rect().size
		_pause_panel = ColorRect.new()
		(_pause_panel as ColorRect).color = Color(0, 0, 0, 0.6)
		UI.fill(_pause_panel)
		_root.add_child(_pause_panel)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 12)
		col.size = Vector2(320, 180)
		col.position = Vector2(sz.x * 0.5 - 160, sz.y * 0.5 - 90)
		_pause_panel.add_child(col)
		var t := UI.label("Paused", 40, UI.SAFFRON, true)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(t)
		var r := UI.button("Resume (Esc)", "primary", 22)
		r.pressed.connect(_toggle_pause)
		col.add_child(r)
		var m := UI.button("Leave the fight", "ghost", 18)
		m.pressed.connect(func() -> void:
			get_tree().paused = false
			map_pressed.emit())
		col.add_child(m)
	elif _pause_panel != null:
		_pause_panel.queue_free()
		_pause_panel = null
