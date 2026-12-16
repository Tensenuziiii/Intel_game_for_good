extends Control
## Results: points, what each requirement needed, the advisor's note, progress toward the
## unlock, and (only after all three are met) how the whole thing connected plus the real story.

signal retry
signal back_to_map
signal play_next(level_id: String)
signal epilogue_requested

const MESSAGES := {
	"none": "None of that reached the real problem. Go back to your notebook: what do your clues have in common?",
	"one": "{points} points. You found a real fix. Something is still missing.",
	"two": "{points} points. Close. Two of the three things this place needs are covered.",
	"three_first": "{points} points. All three, first time. The people here will notice.",
	"three": "{points} points. Every need covered.",
	"invalid": "That plan costs more than you have. Take something out.",
	"decoy": "Some of what you spent didn't help here.",
}
const REVEALS := {
	"krm_l1": "There was nowhere for the leftovers to go, so they went into the drains. The drains choked, a drizzle became a flood, the flood became a jam, and the jam kept the customers away.",
	"krm_l2": "The drains were fixed, but the road kept shrinking. Vans unloading in the lane at rush hour and scooters with nowhere else to park turned two lanes into one.",
	"krm_l3": "Seventy tonnes a day is mostly vegetables and flowers. Mixed with plastic it's garbage; kept apart it's compost or biogas. The heap was a sorting problem and a timing problem.",
	"cmr_l3": "The classroom PC was an old office machine. Dust and dried paste kept its heat in, so it slowed itself down. Hardware video decoding was off, and the newer lecture videos were in a form its graphics could not decode in hardware. Cleaning bought a few minutes. A machine whose graphics decode the video in dedicated hardware fixed the cause, and it only made sense because the log, the retry and the quotes all said so.",
	"spr_l1": "SP Road had nowhere for rainwater to go except the sewer. The sewer overflowed into shops full of electronics. And fixing it means digging up the street those shops live on.",
}

var _level: Dictionary = {}
var _sources_box: RichTextLabel
var _chain_nodes: Array = []

## result: the /solution/evaluate shape. `used_decoy` is computed by the level from its own data.
## `extra` is only given in Field Days: {plan_points, met_count, insight, resilience, total} (see scripts/logic/field_score.gd).
func setup(level: Dictionary, result: Dictionary, best: int, newly_unlocked: Array, first_try: bool, used_decoy: bool, extra: Dictionary = {}) -> void:
	_level = level
	UI.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.07, 0.13, 0.98)
	UI.fill(bg)
	add_child(bg)
	var scroll := ScrollContainer.new()
	UI.fill(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	margin.add_theme_constant_override("margin_left", 120)
	margin.add_theme_constant_override("margin_right", 120)
	scroll.add_child(margin)
	var v := UI.vbox(16)
	margin.add_child(v)

	var valid: bool = bool(result.get("valid", false))
	var met: int = int(result.get("met_count", 0))
	var points: int = int(result.get("points", 0))
	v.add_child(UI.label(str(level.get("title", "")), 18, UI.MIST))

	# headline
	var key := "none"
	if not valid:
		key = "invalid"
	elif met == 1:
		key = "one"
	elif met == 2:
		key = "two"
	elif met >= 3:
		key = "three_first" if first_try else "three"
	var headline: String = str(MESSAGES[key]).replace("{points}", str(points))
	if valid and used_decoy:
		headline += " " + MESSAGES["decoy"]
	var head := UI.label(headline, 28, UI.TEAL if met >= 3 else UI.JASMINE, true)
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(head)
	if is_zero_waste(result, used_decoy):
		v.add_child(_zero_waste_badge())

	if valid:
		var score_row := UI.hbox(14)
		v.add_child(score_row)
		var score := UI.label("0", 64, UI.SAFFRON, true)
		score_row.add_child(score)
		var tw := create_tween()
		tw.tween_method(func(x: float) -> void: score.text = str(int(x)), 0.0, float(points), 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		var pts := UI.label("points this attempt", 18, UI.MIST)
		pts.size_flags_vertical = Control.SIZE_SHRINK_END
		score_row.add_child(pts)
		if not extra.is_empty():
			v.add_child(_breakdown(extra))
			v.add_child(_progress_fd(level, int(extra.get("plan_points", 0))))
		else:
			v.add_child(_progress(level, best))
		if newly_unlocked.size() > 0:
			var titles: Array = []
			for id in newly_unlocked:
				titles.append(GameState.level_title(str(id)))
			var ban := UI.panel(Color("1d4a44"), UI.TEAL, 12, 2, 14)
			var bl := UI.rich("[b]New level unlocked:[/b] %s" % ", ".join(titles), 20)
			ban.add_child(bl)
			v.add_child(ban)
	else:
		for p in result.get("problems", []):
			v.add_child(UI.label(str(p), 17, UI.BRICK))

	# lessons learned (Field Days)
	var learned: Array = extra.get("patterns_new", [])
	if valid and not learned.is_empty():
		var lp := UI.panel(Color("1d3a44"), UI.TEAL, 12, 2, 14)
		lp.name = "PatternsLearned"
		var lv := UI.vbox(4)
		lp.add_child(lv)
		lv.add_child(UI.label("What you learned (you will carry this to the next place)", 18, UI.TEAL, true))
		for pt in learned:
			var tl := UI.label("%s: %s" % [str(pt["label"]), str(pt["text"])], 15, UI.JASMINE)
			tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lv.add_child(tl)
		v.add_child(lp)

	# what this place needed
	if valid:
		v.add_child(UI.label("What this place needed", 22, UI.SAFFRON, true))
		for r in result.get("requirements", []):
			v.add_child(_req_row(r))
		var fb_text := str(result.get("feedback", ""))
		if fb_text != "":
			v.add_child(_advisor(fb_text, str(result.get("source", ""))))

	# the full story only after everything was found
	if valid and met >= 3:
		v.add_child(UI.spacer(6))
		v.add_child(UI.label("How it all connected", 22, UI.SAFFRON, true))
		var chain: Array = level.get("hidden_problem", {}).get("chain", [])
		for i in chain.size():
			var step := _chain_step(i + 1, str(chain[i]))
			step.modulate.a = 0.0
			v.add_child(step)
			_chain_nodes.append(step)
		var reveal := UI.label(str(REVEALS.get(str(level.get("id", "")), "")), 20, UI.JASMINE)
		reveal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		reveal.modulate.a = 0.0
		v.add_child(reveal)
		_chain_nodes.append(reveal)
		var card_data: Dictionary = level.get("real_world_card", {})
		if not card_data.is_empty():
			var rw := _real_world(card_data)
			rw.modulate.a = 0.0
			v.add_child(rw)
			_chain_nodes.append(rw)
		var seq := create_tween()
		seq.tween_interval(0.8)
		for n in _chain_nodes:
			var node: CanvasItem = n
			seq.tween_property(node, "modulate:a", 1.0, 0.5)
			seq.tween_interval(0.45)

	# buttons
	v.add_child(UI.spacer(10))
	var row := UI.hbox(12)
	v.add_child(row)
	var again := UI.button("Try again", "primary", 20)
	again.pressed.connect(func() -> void: retry.emit())
	row.add_child(again)
	if valid and bool(extra.get("has_epilogue", false)):
		var months := UI.button("Months later...", "ghost", 20)
		months.pressed.connect(func() -> void: epilogue_requested.emit())
		row.add_child(months)
	var map := UI.button("Back to map", "ghost", 20)
	map.pressed.connect(func() -> void: back_to_map.emit())
	row.add_child(map)
	for id in newly_unlocked:
		var next_id: String = str(id)
		var nb := UI.button("Play: " + GameState.level_title(next_id), "good", 20)
		nb.pressed.connect(func() -> void: play_next.emit(next_id))
		row.add_child(nb)
	if valid and met >= 3:
		Sfx.play("success")

## All three needs met and not one decoy placed. Plain code on the same result the points come from.
static func is_zero_waste(result: Dictionary, used_decoy: bool) -> bool:
	return bool(result.get("valid", false)) and int(result.get("met_count", 0)) >= 3 and not used_decoy

func _zero_waste_badge() -> Control:
	var badge := UI.panel(Color("3a2f12"), UI.SAFFRON, 14, 3, 14)
	badge.name = "ZeroWasteBadge"
	var row := UI.hbox(14)
	badge.add_child(row)
	row.add_child(UI.label("★", 44, UI.SAFFRON, true))
	var col := UI.vbox(2)
	row.add_child(col)
	col.add_child(UI.label("Zero-Waste / Optimal Plan", 26, UI.SAFFRON, true))
	var sub := UI.label("Every need met, and not a single coin spent on a card that did not help.", 16, UI.JASMINE)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(sub)
	return badge

## Field Days: how the points add up (Plan, Resilience, Insight), with the evidence lines under Insight.
func _breakdown(extra: Dictionary) -> Control:
	var card := UI.panel(Color("182138"), UI.SLATE, 12, 1, 14)
	card.name = "ScoreBreakdown"
	var v := UI.vbox(6)
	card.add_child(v)
	v.add_child(UI.label("How the score adds up", 20, UI.SAFFRON, true))
	var plan := int(extra.get("plan_points", 0))
	v.add_child(UI.label("Plan: %d   (the needs your plan met)" % plan, 17, UI.JASMINE))
	var res: Dictionary = extra.get("resilience", {})
	if int(res.get("max", 0)) > 0:
		v.add_child(UI.label("Resilience: %d of %d   (held %d of %d shocks)" % [int(res["points"]), int(res["max"]), int(res["held"]), int(res["total"])], 17, UI.JASMINE))
	var dfn: Dictionary = extra.get("defence", {})
	if int(dfn.get("max", 0)) > 0:
		v.add_child(UI.label("Defence: %d of %d   (the ward meeting)" % [int(dfn["points"]), int(dfn["max"])], 17, UI.JASMINE))
		var names: Dictionary = {}
		for m in _level.get("ward_meeting", {}).get("members", []):
			names[str(m["id"])] = str(m["name"])
		var words: Dictionary = {"strong": "a strong answer", "weak": "partly convinced", "hearsay": "hearsay", "none": "no answer"}
		for a in dfn.get("answers", []):
			v.add_child(UI.label("   %s: %s" % [str(names.get(str(a["member"]), a["member"])), str(words.get(str(a["verdict"]), ""))], 14, UI.MIST))
	var ins: Dictionary = extra.get("insight", {})
	v.add_child(UI.label("Insight: %d of %d   (how good your evidence was)" % [int(ins.get("points", 0)), int(ins.get("max", 0))], 17, UI.JASMINE))
	for p in ins.get("parts", []):
		var line := UI.label("   %s: %d of %d" % [str(p["label"]), int(p["points"]), int(p["max"])], 14, UI.MIST)
		v.add_child(line)
	if int(extra.get("met_count", 0)) <= 0:
		v.add_child(UI.label("Resilience, Insight and Defence are only paid on a plan that fixes at least one need.", 14, UI.BRICK))
	return card

## Field Days: unlocking the next level depends on the Plan points of this attempt alone.
func _progress_fd(level: Dictionary, plan_points: int) -> Control:
	var threshold: int = int(level.get("scoring", {}).get("unlock_next_at", 0))
	var v := UI.vbox(4)
	if threshold <= 0 or not GameState.UNLOCK_AFTER.values().has(str(level.get("id", ""))):
		return v
	var done := plan_points >= threshold
	var line := "Plan points this attempt: %d.  %s" % [plan_points, "That is enough to unlock the next level." if done else "You need %d plan points in one attempt to unlock the next level." % threshold]
	var l := UI.label(line, 17, UI.TEAL if done else UI.MIST)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	return v

func _progress(level: Dictionary, best: int) -> Control:
	var threshold: int = int(level.get("scoring", {}).get("unlock_next_at", 0))
	var v := UI.vbox(4)
	if threshold <= 0:
		return v
	if not GameState.UNLOCK_AFTER.values().has(str(level.get("id", ""))):
		# nothing comes after this level (e.g. krm_l3, cmr_l1), so don't promise one
		var last := UI.label("Your best attempt: %d.  This is the last level here for now." % best, 17, UI.TEAL)
		last.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(last)
		return v
	var line := "Your best attempt: %d.  Score %d in one attempt to unlock the next level." % [best, threshold]
	if best >= threshold:
		line = "Your best attempt: %d.  That is enough to unlock the next level." % best
	var l := UI.label(line, 17, UI.TEAL if best >= threshold else UI.MIST)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	v.add_child(UI.progress(float(mini(best, threshold)), float(threshold), 14.0, UI.TEAL if best >= threshold else UI.SAFFRON))
	return v

func _req_row(r: Dictionary) -> Control:
	var met: bool = bool(r.get("met", false))
	var card := UI.panel(Color("14302f") if met else Color("2e1c22"), UI.TEAL if met else UI.BRICK, 12, 2, 14)
	var row := UI.hbox(14)
	card.add_child(row)
	var badge := UI.label("MET" if met else "MISSED", 15, UI.INK, true)
	var bp := PanelContainer.new()
	bp.add_theme_stylebox_override("panel", UI.box(UI.TEAL if met else UI.BRICK, Color(0, 0, 0, 0), 8, 0, 8))
	bp.custom_minimum_size = Vector2(86, 0)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bp.add_child(badge)
	row.add_child(bp)
	var col := UI.vbox(2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var t := UI.label(str(r.get("text", "")), 19, UI.JASMINE, true)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(t)
	var w := UI.label(str(r.get("why", "")), 15, UI.MIST)
	w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(w)
	return card

func _advisor(text: String, source: String) -> Control:
	var p := UI.panel(Color("1c2744"), UI.SKY, 12, 1, 14)
	var v := UI.vbox(4)
	p.add_child(v)
	var tag := "Standard feedback"
	match source:
		"llm": tag = "Written by the local AI model"
		"local": tag = "Offline rules (AI service not running)"
		"template": tag = "Standard feedback"
	v.add_child(UI.label("The city's advisor  ·  " + tag, 13, UI.SKY))
	var l := UI.label(text, 18, UI.JASMINE)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	return p

func _chain_step(n: int, text: String) -> Control:
	var row := UI.hbox(12)
	var num := PanelContainer.new()
	num.add_theme_stylebox_override("panel", UI.box(UI.SAFFRON, Color(0, 0, 0, 0), 16, 0, 6))
	num.custom_minimum_size = Vector2(34, 34)
	var nl := UI.label(str(n), 17, UI.INK, true)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	num.add_child(nl)
	row.add_child(num)
	var t := UI.label(text.substr(0, 1).to_upper() + text.substr(1) + ".", 18, UI.JASMINE)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(t)
	return row

func _real_world(card_data: Dictionary) -> Control:
	var p := UI.panel(Color("261e12"), UI.SAFFRON, 14, 2, 18)
	var v := UI.vbox(8)
	p.add_child(v)
	v.add_child(UI.label("What really happened in Bengaluru", 24, UI.SAFFRON, true))
	var body := UI.label(str(card_data.get("text", "")), 18, UI.JASMINE)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(body)
	var toggle := UI.button("Sources (tap to see)", "ghost", 14)
	v.add_child(toggle)
	_sources_box = RichTextLabel.new()
	_sources_box.fit_content = true
	_sources_box.scroll_active = false
	_sources_box.add_theme_font_size_override("normal_font_size", 13)
	_sources_box.add_theme_color_override("default_color", UI.MIST)
	_sources_box.text = str(card_data.get("source", ""))
	_sources_box.visible = false
	v.add_child(_sources_box)
	toggle.pressed.connect(func() -> void:
		_sources_box.visible = not _sources_box.visible)
	return p
