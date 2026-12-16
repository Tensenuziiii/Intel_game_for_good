extends Control
## The ward meeting (Field Days): each member of the panel asks one question; the player answers by pointing to up to two
## clues from their notebook and, if they like, adds a few words. The verdict and the points come from
## scripts/logic/meeting_rules.gd (plain code). The member's reaction is worded by the AI service when it is up, and read
## from the level file when it is not (the `reply_for` callable the scene passes in decides which).

signal finished(result: Dictionary)

const MeetingRules := preload("res://scripts/logic/meeting_rules.gd")

var _data: Dictionary = {}
var _members: Array = []
var _cards: Array = []
var _evidence
var _reply_for: Callable
var _i := 0
var _cited: Array = []
var _answers: Array = []
var _shares: Array = []
var _busy := false
var _answered := false
var _box: VBoxContainer
var _chips: Dictionary = {}
var _text: LineEdit
var _reaction: Label
var _verdict_lbl: Label
var _answer_btn: Button
var _next_btn: Button
var _count: Label
var _question: Label
var _who: Label

## data: the level's ward_meeting. cards: the clues the player holds (Field Days board cards). reply_for: Callable
## (member, verdict, cited_labels, player_text) -> Dictionary {"reply", "source"}; may be awaited.
func setup(data: Dictionary, cards: Array, evidence, reply_for: Callable) -> void:
	_data = data
	_members = data.get("members", [])
	_cards = cards
	_evidence = evidence
	_reply_for = reply_for
	UI.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.09, 0.9)
	UI.fill(dim)
	add_child(dim)
	var centre := CenterContainer.new()
	UI.fill(centre)
	add_child(centre)
	var panel := UI.panel(UI.NIGHT, UI.SAFFRON, 18, 2, 24)
	panel.custom_minimum_size = Vector2(980, 0)
	centre.add_child(panel)
	_box = UI.vbox(10)
	panel.add_child(_box)
	_box.add_child(UI.label("The ward meeting", 30, UI.SAFFRON, true))
	var intro := UI.label(str(data.get("intro", "")), 15, UI.MIST)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(intro)
	_count = UI.label("", 14, UI.MIST)
	_box.add_child(_count)
	_who = UI.label("", 20, UI.JASMINE, true)
	_box.add_child(_who)
	_question = UI.label("", 22, UI.JASMINE)
	_question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(_question)
	_box.add_child(UI.label("Point to what backs your answer (up to %d):" % MeetingRules.MAX_CITED, 15, UI.MIST))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	_box.add_child(flow)
	for c in _cards:
		var chip := _make_chip(c)
		flow.add_child(chip)
		_chips[str(c["id"])] = chip
	_text = LineEdit.new()
	_text.placeholder_text = "A few words of your own (optional)"
	_text.custom_minimum_size = Vector2(0, 38)
	_box.add_child(_text)
	_reaction = UI.label("", 19, UI.JASMINE)
	_reaction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(_reaction)
	_verdict_lbl = UI.label("", 15, UI.MIST)
	_box.add_child(_verdict_lbl)
	var row := UI.hbox(10)
	_box.add_child(row)
	_answer_btn = UI.button("Answer", "primary")
	_answer_btn.pressed.connect(func() -> void: submit_answer())
	row.add_child(_answer_btn)
	_next_btn = UI.button("Next", "ghost")
	_next_btn.pressed.connect(next)
	_next_btn.visible = false
	row.add_child(_next_btn)
	_show_member()
	UI.fade_in(panel, 0.18)

func _make_chip(c: Dictionary) -> Button:
	var state := str(c.get("state", "heard"))
	var words: String = {"confirmed": "Confirmed", "heard": "Heard once", "rumour": "Rumour"}.get(state, "")
	var b := UI.button("%s  ·  %s" % [str(c["label"]), words], "ghost", 14)
	b.toggle_mode = true
	b.tooltip_text = str(c.get("text", ""))
	var cid := str(c["id"])
	b.pressed.connect(func() -> void: toggle(cid))
	return b

func _show_member() -> void:
	var m: Dictionary = _members[_i]
	_count.text = "Question %d of %d" % [_i + 1, _members.size()]
	_who.text = "%s, %s" % [str(m["name"]), str(m["role"])]
	_question.text = "\"%s\"" % str(m["question"])
	_cited.clear()
	_answered = false
	_reaction.text = ""
	_verdict_lbl.text = ""
	_text.text = ""
	_text.editable = true
	for id in _chips.keys():
		(_chips[id] as Button).button_pressed = false
		(_chips[id] as Button).disabled = false
	_answer_btn.visible = true
	_answer_btn.disabled = false
	_next_btn.visible = false

## Point to a clue (or take the pointing back). At most MAX_CITED at a time.
func toggle(clue_id: String) -> void:
	if _answered or _busy:
		return
	if clue_id in _cited:
		_cited.erase(clue_id)
	elif _cited.size() < MeetingRules.MAX_CITED:
		_cited.append(clue_id)
	for id in _chips.keys():
		(_chips[id] as Button).button_pressed = str(id) in _cited

func cited() -> Array:
	return _cited.duplicate()

## Give the answer. Works out the verdict in code, then asks for the member's reaction. Returns the reaction text.
func submit_answer() -> String:
	if _answered or _busy:
		return ""
	_busy = true
	_answer_btn.disabled = true
	var m: Dictionary = _members[_i]
	var v: Dictionary = MeetingRules.verdict(m, _cited, _evidence)
	var labels: Array = []
	for c in _cards:
		if str(c["id"]) in _cited:
			labels.append(str(c["label"]))
	_reaction.text = "..."
	var res: Dictionary = await _reply_for.call(m, str(v["verdict"]), labels, _text.text.strip_edges())
	var reply := str(res.get("reply", ""))
	_reaction.text = "%s: \"%s\"" % [str(m["name"]), reply]
	_verdict_lbl.text = {"strong": "A strong answer: it rests on evidence you confirmed.", "weak": "Partly: what you pointed to was only heard once.", "hearsay": "Hearsay: the room does not trust a rumour.", "none": "That did not answer the question."}.get(str(v["verdict"]), "")
	_verdict_lbl.add_theme_color_override("font_color", {"strong": UI.TEAL, "weak": UI.SAFFRON, "hearsay": UI.BRICK, "none": UI.BRICK}.get(str(v["verdict"]), UI.MIST))
	_shares.append(float(v["share"]))
	_answers.append({"member": str(m["id"]), "verdict": str(v["verdict"]), "cited": _cited.duplicate(), "source": str(res.get("source", "scripted"))})
	_answered = true
	_busy = false
	_text.editable = false
	for id in _chips.keys():
		(_chips[id] as Button).disabled = true
	_answer_btn.visible = false
	_next_btn.text = "Next question" if _i + 1 < _members.size() else "Finish the meeting"
	_next_btn.visible = true
	return reply

func next() -> void:
	if not _answered:
		return
	if _i + 1 < _members.size():
		_i += 1
		_show_member()
	else:
		finished.emit({"points": MeetingRules.points(_shares), "max": MeetingRules.MAX_POINTS, "answers": _answers.duplicate(true)})
