extends Control
## Start screen: title, the city map, society select, then level select.
## Only unlocked levels can be played; locked ones say why.

const MapCanvas := preload("res://scripts/ui/map_canvas.gd")
const MapPin := preload("res://scripts/ui/map_pin.gd")
const OptionsPanel := preload("res://scripts/ui/options_panel.gd")
const LEVEL_SCENE := "res://scenes/level_scene.tscn"

var selected_society := "markets_general"
var _pins: Dictionary = {}
var _detail: VBoxContainer
var _status_chip: Label
var _ai_button: Button

func _ready() -> void:
	UI.fill(self)
	_build()
	_refresh_all()
	AiClient.health_changed.connect(func(_info: Dictionary) -> void: _refresh_status())
	Settings.ai_mode_changed.connect(func(_on: bool) -> void: _refresh_status())
	AiClient.check_health()
	Sfx.market(true, -24.0)
	Sfx.rain(false)

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = UI.INK
	UI.fill(bg)
	add_child(bg)

	var margin := MarginContainer.new()
	UI.fill(margin)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	add_child(margin)
	var root := UI.vbox(14)
	margin.add_child(root)

	# Title block
	var title := UI.label("The City Doesn't Tell You What's Wrong", 40, UI.SAFFRON, true)
	root.add_child(title)
	root.add_child(UI.label("Find the problem. Then fix it.", 20, UI.MIST))

	# Main row: map on the left, details on the right
	var row := UI.hbox(20)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(row)

	var left := UI.vbox(8)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.55
	row.add_child(left)
	left.add_child(UI.label("Choose a part of the city", 22, UI.JASMINE, true))

	var map_frame := UI.panel(Color("0f1830"), UI.SLATE, 16, 2, 0)
	map_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(map_frame)
	var map_area := Control.new()
	map_area.custom_minimum_size = Vector2(420, 300)
	map_area.clip_contents = true
	map_frame.add_child(map_area)
	var canvas := MapCanvas.new()
	UI.fill(canvas)
	map_area.add_child(canvas)
	for soc in GameState.SOCIETIES:
		var pin := MapPin.new()
		pin.society = soc
		var p: Vector2 = soc["pin"]
		pin.anchor_left = p.x
		pin.anchor_right = p.x
		pin.anchor_top = p.y
		pin.anchor_bottom = p.y
		pin.offset_left = -110.0
		pin.offset_right = 110.0
		pin.offset_top = -34.0
		pin.offset_bottom = 76.0
		pin.chosen.connect(_on_society_chosen)
		map_area.add_child(pin)
		_pins[soc["id"]] = pin

	# Right: detail panel
	var right := UI.panel(UI.NIGHT, UI.SLATE, 16, 2, 20)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.0
	row.add_child(right)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	_detail = UI.vbox(12)
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_detail)

	# Bottom bar
	var bar := UI.hbox(12)
	root.add_child(bar)
	_ai_button = UI.button("", "ghost", 16)
	_ai_button.tooltip_text = "AI: citizens answer in their own words using the local model.\nScripted: citizens speak from their notes."
	_ai_button.pressed.connect(func() -> void:
		Settings.set_ai_enabled(not Settings.ai_enabled)
		Sfx.play("click"))
	bar.add_child(_ai_button)
	_status_chip = UI.label("", 15, UI.MIST)
	_status_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(_status_chip)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(sp)
	bar.add_child(UI.label("F3  demo overlay", 14, UI.MIST))
	var opt := UI.button("Options", "ghost", 16)
	opt.pressed.connect(func() -> void:
		var o := OptionsPanel.new()
		add_child(o)
		o.closed.connect(_refresh_all))
	bar.add_child(opt)
	var quit := UI.button("Quit", "ghost", 16)
	quit.pressed.connect(func() -> void: get_tree().quit())
	bar.add_child(quit)

func _society_state(soc: Dictionary) -> String:
	var levels: Array = GameState.society_levels(str(soc["id"]))
	if levels.is_empty():
		return "soon"
	for lv in levels:
		if GameState.is_unlocked(str(lv["id"])):
			return "open"
	return "locked"

func _refresh_all() -> void:
	for soc in GameState.SOCIETIES:
		var pin: Control = _pins[soc["id"]]
		pin.state = _society_state(soc)
		pin.selected = (soc["id"] == selected_society)
		match pin.state:
			"soon":
				pin.tooltip_text = "Coming soon"
			"locked":
				var first: Array = GameState.society_levels(str(soc["id"]))
				pin.tooltip_text = GameState.locked_reason(str(first[0]["id"]))
			_:
				pin.tooltip_text = "%s: %s" % [soc["name"], soc["place"]]
	_fill_detail()
	_refresh_status()

func _refresh_status() -> void:
	_ai_button.text = "Citizens: AI" if Settings.ai_enabled else "Citizens: Scripted"
	if not Settings.ai_enabled:
		_status_chip.text = "People will speak from their notes."
	elif AiClient.service_up:
		_status_chip.text = "AI service running on this PC."
	else:
		_status_chip.text = "AI service not running. People will speak from their notes."

func _on_society_chosen(id: String) -> void:
	selected_society = id
	_refresh_all()

func _fill_detail() -> void:
	for c in _detail.get_children():
		c.queue_free()
	var soc: Dictionary = {}
	for s in GameState.SOCIETIES:
		if s["id"] == selected_society:
			soc = s
	if soc.is_empty():
		return
	_detail.add_child(UI.label(str(soc["name"]), 28, UI.SAFFRON, true))
	_detail.add_child(UI.label(str(soc["place"]), 17, UI.JASMINE))
	var blurb := UI.label(str(soc["blurb"]), 15, UI.MIST)
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(blurb)
	_detail.add_child(UI.spacer(6))
	var levels: Array = GameState.society_levels(selected_society)
	if levels.is_empty():
		var soon := UI.panel(Color("141c31"), UI.SLATE, 12, 1, 14)
		var l := UI.label("Coming soon. This part of the city is still being written.", 16, UI.MIST)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		soon.add_child(l)
		_detail.add_child(soon)
		return
	for lv in levels:
		_detail.add_child(_level_card(lv))

func _level_card(lv: Dictionary) -> Control:
	var id := str(lv["id"])
	var unlocked: bool = GameState.is_unlocked(id)
	var best: int = GameState.best_score(id)
	var threshold := int(lv.get("scoring", {}).get("unlock_next_at", 0))
	var card := UI.panel(Color("1c2744") if unlocked else Color("141c31"), UI.SAFFRON if unlocked else UI.SLATE, 14, 2 if unlocked else 1, 16)
	var v := UI.vbox(8)
	card.add_child(v)
	var action: bool = bool(lv.get("action_level", false))
	var t := UI.label(str(lv["title"]), 21, UI.JASMINE if unlocked else UI.MIST, true)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)
	if action and unlocked:
		v.add_child(UI.label("ACTION LEVEL  ·  a fight, no planning", 14, UI.SAFFRON, true))
		var b := UI.label(str(lv.get("blurb", "")) + "  " + str(lv.get("controls", "")), 15, UI.MIST)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(b)
		if best > 0:
			v.add_child(UI.label("Cleared", 15, UI.TEAL, true))
		var go := UI.button("Fight" if best == 0 else "Fight again", "primary")
		go.pressed.connect(func() -> void: _start(id))
		v.add_child(go)
	elif unlocked:
		if best > 0:
			var passed := threshold > 0 and best >= threshold
			var line := "Best score %d" % best
			if threshold > 0:
				line += "  ·  %d to unlock the next level" % threshold
			var l := UI.label(line + ("   (passed)" if passed else ""), 15, UI.TEAL if passed else UI.MIST)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(l)
			v.add_child(UI.progress(float(mini(best, threshold)), float(maxi(threshold, 1)), 10.0, UI.TEAL if passed else UI.SAFFRON))
		else:
			v.add_child(UI.label("Not played yet", 15, UI.MIST))
		var play := UI.button("Play" if best == 0 else "Play again", "primary")
		play.pressed.connect(func() -> void: _start(id))
		v.add_child(play)
	else:
		var why := UI.label(GameState.locked_reason(id), 15, UI.MIST)
		why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(why)
		var lock := UI.button("Locked", "ghost")
		lock.disabled = true
		lock.tooltip_text = GameState.locked_reason(id)
		v.add_child(lock)
	card.tooltip_text = "" if unlocked else GameState.locked_reason(id)
	return card

func _start(level_id: String) -> void:
	Sfx.play("click")
	GameState.start_level(level_id)
	if GameState.is_action_level(level_id):
		get_tree().change_scene_to_file(str(GameState.ACTION_LEVELS[level_id]["scene"]))
		return
	get_tree().change_scene_to_file(LEVEL_SCENE)
