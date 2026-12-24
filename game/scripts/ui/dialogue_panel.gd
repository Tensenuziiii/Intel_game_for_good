extends Control
## Talking to a citizen: a chat log, a few starter questions, and a free-text box.
## The panel never calls the AI itself. It emits `said` and the level answers it,
## so the UI stays responsive (it only shows "thinking" while a reply is pending).

signal said(text: String)
## The player showed the citizen a clue from their notebook (cross-examination).
signal presented(clue_id: String, label: String)
signal closed

const Portrait := preload("res://scripts/ui/npc_portrait.gd")
const Backdrop := preload("res://scripts/ui/dialogue_backdrop.gd")

## Visual-novel layout: scenery behind, the citizen's portrait in the middle,
## the conversation card along the bottom. Text appears letter by letter.
const TYPE_SPEED: float = 110.0
const CARD_HEIGHT: int = 330

const STARTERS: Array[String] = [
	"Hello! How has your day been?",
	"What has been bothering you lately?",
	"Tell me more about that.",
	"Who else should I talk to?",
]

var _log: RichTextLabel
var _input: LineEdit
var _send: Button
var _status: Label
var _chips: HFlowContainer
var _show_btn: Button
var _clue_row: HFlowContainer
var _name := ""
var _busy := false
var _dots_t := 0.0
var _thinking_line := false
var _portrait: Portrait
var _shown: float = 0.0
var _last_npc := false
var _voiced := false          # the current line has a recorded voice clip
var _type_speed: float = TYPE_SPEED
var _blip_step: int = 0
var _card_height: float = CARD_HEIGHT

func setup(npc_name: String, role_hint: String, look: Dictionary = {}, level_id: String = "") -> void:
	_name = npc_name
	UI.fill(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# setup() runs before this panel is in the tree, where get_viewport_rect() is empty; ask the UI autoload instead.
	var viewport_size: Vector2 = UI.get_viewport().get_visible_rect().size
	_card_height = minf(CARD_HEIGHT, viewport_size.y * 0.54)
	var horizontal_margin := 14 if viewport_size.x < 600.0 else 50

	# 1. scenery
	var backdrop := Backdrop.new()
	backdrop.theme_name = Backdrop.theme_for_level(level_id)
	UI.fill(backdrop)
	add_child(backdrop)

	# 2. the citizen (the 3D model from the street, see npc_portrait.gd), standing behind the card: the view ends a little
	# below the card's top edge, so the body is cut off by the card like in a visual novel
	var por_size := Vector2(440.0, 430.0)
	_portrait = Portrait.new()
	_portrait.look = look
	_portrait.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_portrait.offset_left = -por_size.x * 0.5 + 40.0
	_portrait.offset_right = por_size.x * 0.5 + 40.0
	_portrait.offset_bottom = -(_card_height + 16.0) + 36.0
	_portrait.offset_top = _portrait.offset_bottom - por_size.y
	add_child(_portrait)

	# 3. the conversation card
	var wrap := MarginContainer.new()
	wrap.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	wrap.offset_top = -_card_height
	wrap.add_theme_constant_override("margin_left", horizontal_margin)
	wrap.add_theme_constant_override("margin_right", horizontal_margin)
	wrap.add_theme_constant_override("margin_bottom", 16)
	add_child(wrap)
	var panel := UI.panel(Color(0.07, 0.10, 0.19, 0.90), UI.SAFFRON, 18, 2, 18)
	wrap.add_child(panel)

	# the name tab, sitting on the top-left edge of the card
	var tab := UI.panel(UI.SAFFRON, UI.JASMINE, 10, 2, 8)
	tab.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	tab.offset_left = 74.0
	tab.offset_right = 74.0
	tab.offset_top = -_card_height - 20.0
	tab.offset_bottom = -_card_height - 20.0
	tab.add_child(UI.label(npc_name, 26, UI.INK, true))
	add_child(tab)

	var v := UI.vbox(10)
	panel.add_child(v)

	var head := UI.hbox(12)
	v.add_child(head)
	var role := UI.label(role_hint, 15, UI.MIST)
	role.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(role)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	_status = UI.label("", 14, UI.MIST)
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_status)
	var bye := UI.button("Bye (Esc)", "ghost", 15)
	bye.pressed.connect(func() -> void: request_close())
	head.add_child(bye)

	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.custom_minimum_size = Vector2(0, 100)
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.add_theme_font_size_override("normal_font_size", 19)
	_log.add_theme_font_size_override("bold_font_size", 19)
	_log.add_theme_font_size_override("italics_font_size", 19)
	_log.add_theme_stylebox_override("normal", UI.box(Color("0e1527"), Color(0, 0, 0, 0), 10, 0, 12))
	v.add_child(_log)

	_chips = HFlowContainer.new()
	_chips.add_theme_constant_override("h_separation", 8)
	_chips.add_theme_constant_override("v_separation", 4)
	v.add_child(_chips)
	for q in STARTERS:
		var b := UI.button(q, "ghost", 15)
		b.pressed.connect(func() -> void: _submit(q))
		_chips.add_child(b)

	_show_btn = UI.button("Show a clue", "ghost", 15)
	_show_btn.tooltip_text = "Show something from your notebook and watch how they react."
	_show_btn.pressed.connect(func() -> void: _clue_row.visible = not _clue_row.visible)
	_chips.add_child(_show_btn)
	_clue_row = HFlowContainer.new()
	_clue_row.add_theme_constant_override("h_separation", 6)
	_clue_row.add_theme_constant_override("v_separation", 4)
	_clue_row.visible = false
	v.add_child(_clue_row)

	var row := UI.hbox(8)
	v.add_child(row)
	_input = LineEdit.new()
	_input.placeholder_text = "Ask anything, in your own words..."
	_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input.add_theme_font_size_override("font_size", 19)
	_input.max_length = 240
	_input.text_submitted.connect(func(t: String) -> void: _submit(t))
	row.add_child(_input)
	_send = UI.button("Send", "primary")
	_send.pressed.connect(func() -> void: _submit(_input.text))
	row.add_child(_send)
	_input.call_deferred("grab_focus")
	set_status("")
	Sfx.duck(true)
	tree_exiting.connect(func() -> void:
		Sfx.duck(false)
		Sfx.stop_voice())

## The clues in the player's notebook: Array of {"id", "label"}. Each one becomes a button under "Show a clue".
func set_clues(clues: Array) -> void:
	for c in _clue_row.get_children():
		c.queue_free()
	_show_btn.disabled = clues.is_empty()
	_show_btn.tooltip_text = "Show something from your notebook and watch how they react." if not clues.is_empty() else "Your notebook is empty. Find a clue first."
	for c in clues:
		var cid := str((c as Dictionary).get("id", ""))
		var lbl := str((c as Dictionary).get("label", cid))
		var b := UI.button(lbl, "ghost", 13)
		b.pressed.connect(func() -> void: _present(cid, lbl))
		_clue_row.add_child(b)

func _present(clue_id: String, label: String) -> void:
	if _busy:
		return
	_clue_row.visible = false
	_input.text = ""
	add_note("You show them: %s" % label)
	Sfx.play("click")
	presented.emit(clue_id, label)

func _process(delta: float) -> void:
	if _busy:
		_dots_t += delta
	var total: int = _log.get_total_character_count()
	if _shown < float(total):
		_shown = minf(float(total), _shown + _type_speed * delta)
		var bs: int = int(_shown) / 3
		if bs != _blip_step:
			_blip_step = bs
			if _last_npc and not _voiced:
				Sfx.blip(_name)
		_log.visible_characters = int(_shown)
		_portrait.talking = _last_npc
	else:
		if _log.visible_characters != -1:
			_log.visible_characters = -1
		_portrait.talking = false

func _submit(text: String) -> void:
	var t := text.strip_edges()
	if t == "" or _busy:
		return
	_input.text = ""
	add_player_line(t)
	Sfx.play("click")
	said.emit(t)

func add_player_line(text: String) -> void:
	_log.append_text("[color=#6fb5ff][b]You:[/b][/color] %s\n" % _escape(text))
	_last_npc = false
	_shown = float(_log.get_total_character_count())   # your own words show at once

func add_npc_line(text: String) -> void:
	_log.append_text("[color=#ffb347][b]%s:[/b][/color] %s\n\n" % [_name, _escape(text)])
	_last_npc = true
	# A recorded line is spoken and the text types at the speed of the voice; otherwise small speech blips play.
	_voiced = Sfx.play_voice(text)
	_type_speed = TYPE_SPEED
	if _voiced:
		var st: AudioStream = Sfx.voice_stream(text)
		_type_speed = clampf(float(text.length() + _name.length() + 2) / maxf(st.get_length() * 0.95, 0.5), 35.0, 220.0)

func add_note(text: String) -> void:
	_log.append_text("[color=#aab6d3][i]%s[/i][/color]\n" % _escape(text))

func set_thinking(on: bool) -> void:
	_busy = on
	_portrait.thinking = on
	_send.disabled = on
	_input.editable = not on
	for c in _chips.get_children():
		if c != _show_btn:
			(c as Button).disabled = on
	_show_btn.disabled = on or _clue_row.get_child_count() == 0
	if on:
		_status.text = "%s is thinking..." % _name
		_dots_t = 0.0
	else:
		_input.call_deferred("grab_focus")

## "AI" or "notes": says honestly where the last answer came from.
func set_status(source: String) -> void:
	match source:
		"llm": _status.text = "Answered by the local AI model"
		"scripted": _status.text = "Speaking from notes"
		"": _status.text = ""
		_: _status.text = source

func request_close() -> void:
	closed.emit()

func _escape(s: String) -> String:
	return s.replace("[", "(").replace("]", ")")
