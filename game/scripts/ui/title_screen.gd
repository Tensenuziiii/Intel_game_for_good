extends Control
## The front panel: animated backdrop, big title and a three-button menu.
## Look and widgets come from godot-liquid-ui (MIT, Miisan); see assets/CREDITS_liquid_ui.md.

const OptionsPanel := preload("res://scripts/ui/options_panel.gd")
const MAP_SCENE := "res://scenes/map_screen.tscn"

var _menu: JuiceMenu
var _busy := false

func _ready() -> void:
	UI.fill(self)
	Sfx.rain(false)
	var backdrop := JuiceBackdrop.new()
	UI.fill(backdrop)
	backdrop.cycle_enabled = false
	backdrop.fixed_palette = 0
	add_child(backdrop)

	var margin := MarginContainer.new()
	UI.fill(margin)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 56)
	add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(col)

	col.add_child(_title("THE CITY DOESN'T", 58, JuicePalette.CREAM))
	col.add_child(_title("TELL YOU WHAT'S WRONG", 58, JuicePalette.GOLD))
	col.add_child(_title("Find the problem. Then fix it.", 22, JuicePalette.CYAN))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 28)
	col.add_child(gap)

	_menu = JuiceMenu.new()
	_menu.intro_style = JuiceButton.IntroStyle.SLIDE
	_menu.add_theme_constant_override("separation", 14)
	_menu.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(_menu)
	_add_button("PLAY", _play)
	_add_button("OPTIONS", _options)
	_add_button("QUIT", func() -> void: get_tree().quit())
	_menu.refresh_buttons()
	_menu.play_intro()

	var foot := Label.new()
	foot.text = "Works offline.   Arrows or mouse to choose, Enter to press."
	foot.add_theme_font_size_override("font_size", 15)
	foot.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	foot.position += Vector2(56, -40)
	add_child(foot)

func _title(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", JuicePalette.font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", JuicePalette.INK)
	l.add_theme_constant_override("shadow_offset_x", 4)
	l.add_theme_constant_override("shadow_offset_y", 4)
	return l

func _add_button(text: String, action: Callable) -> void:
	var b := JuiceButton.new()
	b.text = text
	b.font = JuicePalette.font()
	b.custom_minimum_size = Vector2(420, 66)
	b.pressed.connect(action)
	_menu.add_child(b)

func _play() -> void:
	if _busy:
		return
	_busy = true
	await _menu.play_outro()
	get_tree().change_scene_to_file(MAP_SCENE)

func _options() -> void:
	var o := OptionsPanel.new()
	add_child(o)
