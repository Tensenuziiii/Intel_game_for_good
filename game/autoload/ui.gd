extends Node
## Shared look and small UI builders (autoload "UI").
## One palette, one theme, so every screen matches. All art is drawn by code.

const INK := Color("0f1626")         # deepest background
const NIGHT := Color("182138")       # panels
const DUSK := Color("26324f")        # raised panels
const SLATE := Color("3b4a6b")       # borders
const SAFFRON := Color("ffb347")     # primary accent
const MARIGOLD := Color("ff8a2b")
const JASMINE := Color("fff4d9")     # main text
const MIST := Color("aab6d3")        # secondary text
const TEAL := Color("34c3b0")        # good / met
const BRICK := Color("e0604a")       # bad / missed
const LEAF := Color("86c26a")
const SKY := Color("6fb5ff")

var theme: Theme
var bold_font: FontVariation

func _ready() -> void:
	bold_font = FontVariation.new()
	bold_font.base_font = ThemeDB.fallback_font
	bold_font.variation_embolden = 0.7
	theme = _build_theme()
	get_tree().root.theme = theme
	# Controls below a CanvasLayer don't inherit the window theme, so make this the default look too.
	ThemeDB.get_default_theme().merge_with(theme)

# ---- styleboxes ------------------------------------------------------------------------
func box(bg: Color, border: Color = Color(0, 0, 0, 0), radius: int = 10, border_w: int = 0, pad: int = 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.6
	s.content_margin_bottom = pad * 0.6
	s.anti_aliasing = true
	return s

func _build_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 18
	# Buttons
	t.set_stylebox("normal", "Button", box(DUSK, SLATE, 10, 2, 16))
	t.set_stylebox("hover", "Button", box(Color("31406a"), SAFFRON, 10, 2, 16))
	t.set_stylebox("pressed", "Button", box(Color("1d2a49"), SAFFRON, 10, 2, 16))
	t.set_stylebox("disabled", "Button", box(Color("1a2236"), Color("2a3552"), 10, 2, 16))
	t.set_stylebox("focus", "Button", box(Color(0, 0, 0, 0), SAFFRON, 10, 2, 16))
	t.set_color("font_color", "Button", JASMINE)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", SAFFRON)
	t.set_color("font_disabled_color", "Button", Color("66718f"))
	t.set_font_size("font_size", "Button", 18)
	# Labels
	t.set_color("font_color", "Label", JASMINE)
	t.set_color("default_color", "RichTextLabel", JASMINE)
	t.set_font("bold_font", "RichTextLabel", bold_font)
	t.set_font_size("normal_font_size", "RichTextLabel", 18)
	t.set_font_size("bold_font_size", "RichTextLabel", 18)
	# Text input
	t.set_stylebox("normal", "LineEdit", box(Color("111a2e"), SLATE, 8, 2, 12))
	t.set_stylebox("focus", "LineEdit", box(Color("111a2e"), SAFFRON, 8, 2, 12))
	t.set_color("font_color", "LineEdit", JASMINE)
	t.set_color("font_placeholder_color", "LineEdit", Color("6c7897"))
	t.set_color("caret_color", "LineEdit", SAFFRON)
	t.set_stylebox("normal", "TextEdit", box(Color("111a2e"), SLATE, 8, 2, 12))
	t.set_stylebox("focus", "TextEdit", box(Color("111a2e"), SAFFRON, 8, 2, 12))
	t.set_color("font_color", "TextEdit", JASMINE)
	# Panels and tooltips
	t.set_stylebox("panel", "PanelContainer", box(NIGHT, SLATE, 14, 2, 16))
	t.set_stylebox("panel", "TooltipPanel", box(Color("0b1020"), SAFFRON, 8, 1, 10))
	t.set_color("font_color", "TooltipLabel", JASMINE)
	# Bars and sliders
	t.set_stylebox("background", "ProgressBar", box(Color("0e1527"), SLATE, 8, 1, 0))
	t.set_stylebox("fill", "ProgressBar", box(SAFFRON, Color(0, 0, 0, 0), 8, 0, 0))
	t.set_color("font_color", "ProgressBar", Color("0f1626"))
	t.set_stylebox("slider", "HSlider", box(Color("0e1527"), SLATE, 4, 1, 6))
	t.set_stylebox("grabber_area", "HSlider", box(SAFFRON, Color(0, 0, 0, 0), 4, 0, 6))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(MARIGOLD, Color(0, 0, 0, 0), 4, 0, 6))
	# Option dropdown, check box
	t.set_stylebox("normal", "OptionButton", box(DUSK, SLATE, 10, 2, 14))
	t.set_stylebox("hover", "OptionButton", box(Color("31406a"), SAFFRON, 10, 2, 14))
	t.set_stylebox("pressed", "OptionButton", box(Color("1d2a49"), SAFFRON, 10, 2, 14))
	t.set_color("font_color", "OptionButton", JASMINE)
	t.set_color("font_color", "CheckButton", JASMINE)
	t.set_color("font_color", "CheckBox", JASMINE)
	# Scroll bars
	t.set_stylebox("scroll", "VScrollBar", box(Color(0, 0, 0, 0.2), Color(0, 0, 0, 0), 6, 0, 0))
	t.set_stylebox("grabber", "VScrollBar", box(SLATE, Color(0, 0, 0, 0), 6, 0, 0))
	t.set_stylebox("grabber_highlight", "VScrollBar", box(MIST, Color(0, 0, 0, 0), 6, 0, 0))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(SAFFRON, Color(0, 0, 0, 0), 6, 0, 0))
	return t

# ---- small builders ------------------------------------------------------------------
## A progress bar with explicit colours (does not depend on the theme being inherited).
func progress(value: float, max_value: float, height: float = 10.0, color: Color = SAFFRON) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = maxf(max_value, 0.001)
	bar.value = clampf(value, 0.0, bar.max_value)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, height)
	bar.add_theme_stylebox_override("background", box(Color("0e1527"), SLATE, 8, 1, 0))
	bar.add_theme_stylebox_override("fill", box(color, Color(0, 0, 0, 0), 8, 0, 0))
	return bar

func label(text: String, size: int = 18, color: Color = JASMINE, bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_font_override("font", bold_font)
	return l

func rich(bbcode: String, size: int = 18, color: Color = JASMINE) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.add_theme_color_override("default_color", color)
	r.text = bbcode
	return r

## kind: "primary" (saffron), "good" (teal), "danger" (brick), "ghost" (plain).
func button(text: String, kind: String = "ghost", size: int = 18) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	match kind:
		"primary":
			_tint(b, SAFFRON, Color("ffc56e"), Color("e89a2c"), INK)
		"good":
			_tint(b, TEAL, Color("5fe0cd"), Color("27a392"), INK)
		"danger":
			_tint(b, BRICK, Color("f07d68"), Color("c24b38"), INK)
	return b

func _tint(b: Button, base: Color, hover: Color, press: Color, text: Color) -> void:
	b.add_theme_stylebox_override("normal", box(base, Color(0, 0, 0, 0), 10, 0, 18))
	b.add_theme_stylebox_override("hover", box(hover, Color(0, 0, 0, 0), 10, 0, 18))
	b.add_theme_stylebox_override("pressed", box(press, Color(0, 0, 0, 0), 10, 0, 18))
	b.add_theme_stylebox_override("focus", box(Color(0, 0, 0, 0), Color.WHITE, 10, 2, 18))
	b.add_theme_color_override("font_color", text)
	b.add_theme_color_override("font_hover_color", text)
	b.add_theme_color_override("font_pressed_color", text)
	b.add_theme_color_override("font_disabled_color", Color("66718f"))

func panel(bg: Color = NIGHT, border: Color = SLATE, radius: int = 14, border_w: int = 2, pad: int = 16) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, border, radius, border_w, pad))
	return p

func spacer(h: int = 8, w: int = 0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	return c

func hbox(sep: int = 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h

func vbox(sep: int = 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

func fill(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

## "clue_customers_gone" -> "Customers gone"; "market_street" -> "Market street".
func pretty(id: String) -> String:
	var s := id
	if s.begins_with("clue_"):
		s = s.substr(5)
	s = s.replace("_", " ").strip_edges()
	if s.length() == 0:
		return id
	return s.substr(0, 1).to_upper() + s.substr(1)

## Fade a control in/out. Returns the tween.
func fade_in(c: CanvasItem, t: float = 0.25) -> Tween:
	c.modulate.a = 0.0
	var tw := c.create_tween()
	tw.tween_property(c, "modulate:a", 1.0, t)
	return tw
