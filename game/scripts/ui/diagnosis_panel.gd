extends Control
## "What is the real problem?" A three-step cause chain:
##   1. Root cause          (the four choices every level already has)
##   2. System bottleneck   (how that cause chokes the place)
##   3. Visible symptom     (what people actually see and feel)
## Each right link cites a clue the player found. A wrong pick sends the player back to the clues.
## A level file without `diagnosis.chain_builder` keeps the old single pick.
## The answers live in the level file; nothing here is scored by a language model.

signal chosen(cause_id: String)                       # step 1: the root cause that was picked
signal step_chosen(step: String, option_id: String, correct: bool)
signal completed                                      # the whole chain is linked
signal closed

const NOT_QUITE := "Not quite. Look at your clues again: which one explains the others?"
const NOT_LINKED := "That does not link up with what you found. Look at your clues again and try another link."
const STEPS: Array[String] = ["cause", "bottleneck", "symptom"]
const STEP_TITLES := {"cause": "Root cause", "bottleneck": "System bottleneck", "symptom": "Visible symptom"}
const STEP_CONFIRM := {"cause": "This is the root cause", "bottleneck": "This is the bottleneck", "symptom": "This is what they see"}
const ADVANCE_DELAY := 0.9

var _causes: Array = []
var _chain: Dictionary = {}
var _clue_labels: Dictionary = {}
var _step := 0
var _picked: Dictionary = {}          # step -> {"id", "label", "clue"}
var _options: Array = []              # the current step's options: [{"id","label","correct"?,"clue"?}]
var _buttons: Dictionary = {}
var _selected := ""
var _locked := false                  # a right answer is showing; waiting to move on
var _confirm: Button
var _feedback: Label
var _title: Label
var _prompt: Label
var _opts_box: VBoxContainer
var _strip: Dictionary = {}           # step -> {"panel", "value"}
var _clue_line: Label

## causes: Array of {"id","label"}, already shuffled by the caller so position gives nothing away.
## chain: the level's diagnosis.chain_builder ({} keeps the old single pick).
## clues: the clues found so far, Array of {"id","label"}.
func setup(causes: Array, chain: Dictionary = {}, clues: Array = []) -> void:
	_causes = causes
	_chain = chain
	for c in clues:
		_clue_labels[str(c.get("id", ""))] = str(c.get("label", ""))
	UI.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.09, 0.78)
	UI.fill(dim)
	add_child(dim)
	var centre := CenterContainer.new()
	UI.fill(centre)
	add_child(centre)
	var panel := UI.panel(UI.NIGHT, UI.SAFFRON, 18, 2, 28)
	panel.custom_minimum_size = Vector2(760, 0)
	centre.add_child(panel)
	var v := UI.vbox(12)
	panel.add_child(v)
	_title = UI.label("What is the real problem?", 32, UI.SAFFRON, true)
	v.add_child(_title)
	if has_chain():
		v.add_child(_build_strip())
	_clue_line = UI.label(_clue_text(), 14, UI.MIST)
	_clue_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_clue_line)
	_prompt = UI.label("", 17, UI.MIST)
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_prompt)
	_opts_box = UI.vbox(10)
	v.add_child(_opts_box)
	_feedback = UI.label("", 17, UI.BRICK)
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_feedback)
	var row := UI.hbox(10)
	v.add_child(row)
	var back := UI.button("Keep investigating", "ghost")
	back.pressed.connect(func() -> void: request_close())
	row.add_child(back)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	_confirm = UI.button("This is it", "primary")
	_confirm.disabled = true
	_confirm.pressed.connect(_on_confirm)
	row.add_child(_confirm)
	_render_step()
	UI.fade_in(panel, 0.18)

func has_chain() -> bool:
	return _chain.has("bottleneck") and _chain.has("symptom")

## "cause", "bottleneck" or "symptom": the step on screen.
func current_step() -> String:
	return STEPS[_step]

func picked(step: String) -> Dictionary:
	return _picked.get(step, {})

# ---- layout ---------------------------------------------------------------------------------------
func _build_strip() -> Control:
	var row := UI.hbox(6)
	row.name = "ChainStrip"
	for i in STEPS.size():
		var step := STEPS[i]
		var box := UI.panel(Color("1c2744"), UI.SLATE, 10, 2, 8)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var col := UI.vbox(2)
		box.add_child(col)
		col.add_child(UI.label(str(STEP_TITLES[step]).to_upper(), 12, UI.MIST, true))
		var val := UI.label("?", 15, UI.MIST)
		val.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		val.custom_minimum_size = Vector2(0, 56)
		col.add_child(val)
		row.add_child(box)
		_strip[step] = {"panel": box, "value": val}
		if i < STEPS.size() - 1:
			var arrow := UI.label("→", 26, UI.SAFFRON, true)
			arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(arrow)
	return row

func _clue_text() -> String:
	if _clue_labels.is_empty():
		return ""
	return "Your clues: " + "  ·  ".join(_clue_labels.values())

func _render_step() -> void:
	for c in _opts_box.get_children():
		c.queue_free()
	_buttons.clear()
	_selected = ""
	_locked = false
	var step := current_step()
	var title := "What is the real problem?"
	var prompt := "Choose the cause that explains what you have heard and seen."
	_options = []
	if step == "cause":
		for c in _causes:
			_options.append(c)
	else:
		title = "Step %d of 3: %s" % [_step + 1, STEP_TITLES[step]]
		var block: Dictionary = _chain.get(step, {})
		prompt = str(block.get("prompt", ""))
		var opts: Array = (block.get("options", []) as Array).duplicate()
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		for i in range(opts.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp = opts[i]
			opts[i] = opts[j]
			opts[j] = tmp
		_options = opts
	if has_chain() and step == "cause":
		title = "Step 1 of 3: Root cause"
	_title.text = title
	_prompt.text = prompt
	_confirm.text = str(STEP_CONFIRM[step]) if has_chain() else "This is it"
	_confirm.disabled = true
	_feedback.text = ""
	for c in _options:
		var b := UI.button(str(c["label"]), "ghost", 20)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 54)
		b.toggle_mode = true
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var id := str(c["id"])
		b.pressed.connect(func() -> void: _select(id))
		_opts_box.add_child(b)
		_buttons[id] = b
	_refresh_strip()

func _refresh_strip() -> void:
	for step in _strip.keys():
		var box: PanelContainer = _strip[step]["panel"]
		var val: Label = _strip[step]["value"]
		var done: bool = _picked.has(step)
		val.text = str(_picked[step]["label"]) if done else "?"
		val.add_theme_color_override("font_color", UI.JASMINE if done else UI.MIST)
		var border := UI.TEAL if done else (UI.SAFFRON if step == current_step() else UI.SLATE)
		box.add_theme_stylebox_override("panel", UI.box(Color("1c2744"), border, 10, 2, 8))

# ---- choosing ---------------------------------------------------------------------------------------
func _select(id: String) -> void:
	if _locked or not _buttons.has(id):
		return
	Sfx.play("click")
	_selected = id
	for k in _buttons.keys():
		(_buttons[k] as Button).button_pressed = (k == id)
	_confirm.disabled = false
	_feedback.text = ""

func _on_confirm() -> void:
	if _selected == "" or _locked:
		return
	if current_step() == "cause":
		chosen.emit(_selected)          # the level checks it and calls show_verdict()
	else:
		_check_link()

## Called by the level after it has checked the root-cause pick.
func show_verdict(correct: bool) -> void:
	if correct:
		_accept("cause", _selected if _selected != "" else _right_cause_id())
		_feedback.add_theme_color_override("font_color", UI.TEAL)
		_feedback.text = "Yes. That fits everything you found." if not has_chain() else "Yes. That is the root. Now: how does it choke the place?"
		_lock_all()
		if has_chain():
			_advance_later()
	else:
		_reject()

func _right_cause_id() -> String:
	for c in _causes:
		if bool(c.get("correct", false)):
			return str(c["id"])
	return ""

## Steps 2 and 3 are checked here, from the level file's own `correct` flags.
func _check_link() -> void:
	var step := current_step()
	var opt: Dictionary = {}
	for o in _options:
		if str(o["id"]) == _selected:
			opt = o
	var ok := bool(opt.get("correct", false))
	step_chosen.emit(step, _selected, ok)
	if ok:
		_accept(step, _selected)
		var clue_id := str(opt.get("clue", ""))
		var shown := str(_clue_labels.get(clue_id, UI.pretty(clue_id))) if clue_id != "" else ""
		_feedback.add_theme_color_override("font_color", UI.TEAL)
		_feedback.text = "Yes. That fits what you found." + (("  Backed by your clue: " + shown) if shown != "" else "")
		_lock_all()
		_advance_later()
	else:
		_reject(NOT_LINKED)

func _accept(step: String, id: String) -> void:
	var label := id
	var clue := ""
	for o in _options:
		if str(o["id"]) == id:
			label = str(o["label"])
			clue = str(o.get("clue", ""))
	_picked[step] = {"id": id, "label": label, "clue": clue}
	_refresh_strip()
	Sfx.play("success")

func _reject(message: String = NOT_QUITE) -> void:
	_feedback.add_theme_color_override("font_color", UI.BRICK)
	_feedback.text = message
	if _buttons.has(_selected):
		var b: Button = _buttons[_selected]
		b.disabled = true
		b.button_pressed = false
	_selected = ""
	_confirm.disabled = true
	Sfx.play("error")

func _lock_all() -> void:
	_locked = true
	_confirm.disabled = true
	for k in _buttons.keys():
		(_buttons[k] as Button).disabled = true

func _advance_later() -> void:
	var tw := create_tween()
	tw.tween_interval(ADVANCE_DELAY)
	tw.tween_callback(_advance)

func _advance() -> void:
	if not is_inside_tree():
		return
	if _step + 1 >= STEPS.size():
		_feedback.add_theme_color_override("font_color", UI.TEAL)
		_feedback.text = "The chain is linked. Now design the fix."
		completed.emit()
		return
	_step += 1
	_render_step()

## For tests and screenshots: pick an option on the current step and confirm it.
func answer(option_id: String) -> void:
	_select(option_id)
	_on_confirm()

func request_close() -> void:
	closed.emit()
