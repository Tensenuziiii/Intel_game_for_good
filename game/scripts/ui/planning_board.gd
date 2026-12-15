extends Control
## The planning board: drag action cards onto zones of the place, within a budget.
## Click a card then click a zone works too. The board never reads the `decoy` flag.

signal submitted(placements: Array, rationale: String)
signal closed
signal first_card_placed
signal rationale_focused

const CardChip := preload("res://scripts/ui/card_chip.gd")
const ZonePanel := preload("res://scripts/ui/zone_panel.gd")
const RipplePanel := preload("res://scripts/ui/ripple_panel.gd")
const LocalRules := preload("res://scripts/logic/local_rules.gd")

const ZONE_HINTS: Dictionary = {
	"market_street": "The main street through the market.",
	"vendor_area": "Where vendors set up and clear away each day.",
	"junction": "Where the roads meet at the end of the street.",
	"main_road": "The main carriageway.",
	"service_lane": "The side lane used for loading and delivery.",
	"basement_parking": "The parking below the buildings.",
	"stalls": "The market stalls themselves.",
	"collection_point": "Where waste is gathered for pickup.",
	"back_yard": "The yard behind the market.",
	"manholes": "The sewer manholes in the road.",
	"side_lanes": "The narrow lanes off the main road.",
	"shop_fronts": "The shop fronts and their customers.",
	"footpath": "The footpath from the bus stop to the college gate.",
	"gate_crossing": "The stretch of road in front of the college gate.",
	"bus_stop": "The bus stop across the road from the college.",
	"courtyard": "The open paved ground between the blocks.",
	"water_tank": "The storage tanks, taps and pipes.",
	"canteen": "The canteen kitchen and wash area.",
	"borewell": "The borewell and its pump.",
}

var level: Dictionary = {}
var placements: Dictionary = {}     # card_id -> zone_id
var budget := 0
var _cards: Dictionary = {}         # card_id -> card dict
var _zones: Dictionary = {}         # zone_id -> ZonePanel
var _tray: PanelContainer
var _selected := ""
var _spent_label: Label
var _coins: Control
var _submit: Button
var _toast: Label
var _rationale: TextEdit
var _placed_once := false
var _ripple: PanelContainer
var _left_label: Label
var _react_box: PanelContainer
var _react_name: Label
var _react_text: Label
var _react_token := 0          # bumps on every placement, so a late AI reply for an old one is dropped
var _react_tween: Tween
var last_reaction: Dictionary = {}   # what the bubble last showed (tests read it)

func setup(level_data: Dictionary) -> void:
	level = level_data
	var sol: Dictionary = level.get("solution", {})
	budget = int(sol.get("budget", 0))
	for c in sol.get("cards", []):
		_cards[str(c["id"])] = c
	UI.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.07, 0.13, 0.97)
	UI.fill(bg)
	add_child(bg)
	var margin := MarginContainer.new()
	UI.fill(margin)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	var root := UI.vbox(12)
	margin.add_child(root)

	# header
	var head := UI.hbox(16)
	root.add_child(head)
	var t := UI.vbox(2)
	head.add_child(t)
	t.add_child(UI.label("Design the fix", 32, UI.SAFFRON, true))
	t.add_child(UI.label(str(level.get("title", "")), 16, UI.MIST))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	# a citizen's reaction to the card just placed (a decoy, or a right card in the wrong place)
	_react_box = UI.panel(Color("1c2744"), UI.SAFFRON, 12, 2, 12)
	_react_box.visible = false
	_react_box.custom_minimum_size = Vector2(480, 0)
	_react_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var rv := UI.vbox(2)
	_react_box.add_child(rv)
	_react_name = UI.label("", 15, UI.SAFFRON, true)
	rv.add_child(_react_name)
	_react_text = UI.label("", 19, UI.JASMINE)
	_react_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(_react_text)
	head.add_child(_react_box)

	var bud := UI.vbox(4)
	head.add_child(bud)
	_spent_label = UI.label("", 18, UI.JASMINE, true)
	_spent_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bud.add_child(_spent_label)
	_left_label = UI.label("", 24, UI.TEAL, true)
	_left_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bud.add_child(_left_label)
	_coins = Control.new()
	_coins.custom_minimum_size = Vector2(maxf(200.0, budget * 30.0), 28)
	_coins.draw.connect(_draw_coins)
	bud.add_child(_coins)

	# body: tray on the left, zones on the right
	var body := UI.hbox(18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	var left := UI.vbox(8)
	left.custom_minimum_size = Vector2(330, 0)
	body.add_child(left)
	left.add_child(UI.label("Action cards", 20, UI.JASMINE, true))
	left.add_child(UI.label("Drag a card onto a place. Each one costs money.", 14, UI.MIST))
	var tray_scroll := ScrollContainer.new()
	tray_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tray_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(tray_scroll)
	_tray = ZonePanel.new()
	_tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tray.setup("", "", "", false)
	_tray.dropped.connect(_on_dropped)
	_tray.clicked.connect(_on_zone_clicked)
	tray_scroll.add_child(_tray)

	var right := UI.vbox(8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	right.add_child(UI.label("The place", 20, UI.JASMINE, true))
	var zones: Array = sol_zones()
	var grid := GridContainer.new()
	grid.columns = 2 if zones.size() <= 4 else 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(grid)
	for z in zones:
		var zid := str(z)
		var zp := ZonePanel.new()
		zp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		zp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		zp.setup(zid, UI.pretty(zid), str(ZONE_HINTS.get(zid, "")), true)
		zp.dropped.connect(_on_dropped)
		zp.clicked.connect(_on_zone_clicked)
		grid.add_child(zp)
		_zones[zid] = zp
	if level.get("solution", {}).has("ripple"):
		_ripple = RipplePanel.new()
		_ripple.setup(level)
		right.add_child(_ripple)

	# footer
	_rationale = TextEdit.new()
	_rationale.placeholder_text = "Optional: why does your plan work? One line is plenty."
	_rationale.custom_minimum_size = Vector2(0, 56)
	_rationale.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_rationale.add_theme_font_size_override("font_size", 17)
	_rationale.focus_entered.connect(func() -> void: rationale_focused.emit())
	root.add_child(_rationale)
	var foot := UI.hbox(12)
	root.add_child(foot)
	var back := UI.button("Back to investigating", "ghost")
	back.pressed.connect(func() -> void: request_close())
	foot.add_child(back)
	_toast = UI.label("", 17, UI.BRICK)
	_toast.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_child(_toast)
	_submit = UI.button("Check my plan", "primary", 20)
	_submit.pressed.connect(submit)
	foot.add_child(_submit)
	_rebuild()

func sol_zones() -> Array:
	return level.get("solution", {}).get("zones", [])

# ---- placing cards ---------------------------------------------------------------------------
func spent() -> int:
	var total := 0
	for cid in placements.keys():
		total += int(_cards[cid].get("cost", 0))
	return total

## Put a card in a zone (or back in the tray with zone ""). Returns false if it was refused.
func place(card_id: String, zone_id: String) -> bool:
	if not _cards.has(card_id):
		return false
	if zone_id == "":
		placements.erase(card_id)
		_rebuild()
		_hide_reaction()
		return true
	if not _zones.has(zone_id):
		return false
	var cost := int(_cards[card_id].get("cost", 0))
	var others := spent() - (cost if placements.has(card_id) else 0)
	if others + cost > budget:
		_say("Not enough budget for that card. Take something out first.")
		Sfx.play("error")
		return false
	placements[card_id] = zone_id
	_selected = ""
	Sfx.play("pop")
	if not _placed_once:
		_placed_once = true
		first_card_placed.emit()
	_rebuild()
	_react(card_id, zone_id)
	return true

func remove(card_id: String) -> void:
	placements.erase(card_id)
	_rebuild()
	_hide_reaction()

func _on_dropped(card_id: String, zone_id: String) -> void:
	place(card_id, zone_id)

func _on_zone_clicked(zone_id: String) -> void:
	if _selected != "":
		place(_selected, zone_id)

func _on_card_clicked(card_id: String) -> void:
	_selected = "" if _selected == card_id else card_id
	Sfx.play("click")
	_rebuild()

func _say(msg: String) -> void:
	_toast.text = msg
	var tw := create_tween()
	tw.tween_interval(3.0)
	tw.tween_callback(func() -> void: _toast.text = "")

# ---- citizen counter-arguments ---------------------------------------------------------------------
## One sentence from a citizen who is not convinced. It shows at once from the level file (the same
## text the AI service starts from), and is swapped for the AI's wording if that arrives in time.
## It never names the card or place the plan still needs and never changes the score.
func _react(card_id: String, zone_id: String) -> void:
	_react_token += 1
	var ca := LocalRules.counter_argument(level, card_id, zone_id)
	if ca.is_empty():
		_hide_reaction()
		return
	_show_reaction(ca)
	if Settings.ai_enabled and AiClient.service_up:
		var token := _react_token
		var body := {"level_id": str(level.get("id", "")), "plan_reaction": {"card": card_id, "zone": zone_id}}
		var res: Dictionary = await AiClient.post_json("/npc/chat", body, AiClient.CHAT_TIMEOUT)
		if not is_instance_valid(self) or token != _react_token:
			return
		if bool(res.get("ok", false)) and str(res.get("source", "")) == "llm" and str(res.get("reply", "")).strip_edges() != "":
			_show_reaction({"kind": ca["kind"], "npc_id": ca["npc_id"], "npc_name": ca["npc_name"], "says": str(res["reply"]).strip_edges()}, false)

func _show_reaction(ca: Dictionary, animate: bool = true) -> void:
	last_reaction = ca
	_react_name.text = str(ca.get("npc_name", ""))
	_react_text.text = "\"%s\"" % str(ca.get("says", ""))
	_react_box.visible = true
	if _react_tween != null and _react_tween.is_valid():
		_react_tween.kill()
	_react_tween = create_tween()
	if animate:
		_react_box.modulate.a = 0.0
		_react_tween.tween_property(_react_box, "modulate:a", 1.0, 0.18)
	else:
		_react_box.modulate.a = 1.0
	_react_tween.tween_interval(9.0)
	_react_tween.tween_property(_react_box, "modulate:a", 0.0, 0.6)
	_react_tween.tween_callback(func() -> void: _react_box.visible = false)

func _hide_reaction() -> void:
	_react_token += 1
	last_reaction = {}
	if _react_tween != null and _react_tween.is_valid():
		_react_tween.kill()
	if _react_box != null:
		_react_box.visible = false

# ---- drawing the board ------------------------------------------------------------------------
func _rebuild() -> void:
	for c in _tray.holder.get_children():
		c.queue_free()
	for zp in _zones.values():
		for c in (zp as PanelContainer).holder.get_children():
			c.queue_free()
	for cid in _cards.keys():
		var chip := CardChip.new()
		var zid: String = str(placements.get(cid, ""))
		chip.setup(_cards[cid], zid != "")
		chip.selected = (cid == _selected)
		chip.clicked.connect(_on_card_clicked)
		chip.remove_pressed.connect(func(id: String) -> void: remove(id))
		if zid == "":
			_tray.holder.add_child(chip)
		else:
			(_zones[zid] as PanelContainer).holder.add_child(chip)
	var s := spent()
	_spent_label.text = "Budget: %d of %d spent" % [s, budget]
	_spent_label.add_theme_color_override("font_color", UI.JASMINE if s <= budget else UI.BRICK)
	var left := budget - s
	if left < 0:
		_left_label.text = "Over budget by %d" % -left
		_left_label.add_theme_color_override("font_color", UI.BRICK)
	elif left == 0:
		_left_label.text = "Budget fully used"
		_left_label.add_theme_color_override("font_color", UI.JASMINE)
	else:
		_left_label.text = "%d left to spend" % left
		_left_label.add_theme_color_override("font_color", UI.TEAL if left > 1 else UI.SAFFRON)
	_coins.queue_redraw()
	_submit.disabled = placements.is_empty()
	if _ripple != null:
		_ripple.refresh(placements)

func _draw_coins() -> void:
	var s := spent()
	for i in budget:
		var c := Vector2(14 + i * 30, 14)
		if i < s:
			_coins.draw_circle(c, 12, UI.SAFFRON)
			_coins.draw_arc(c, 12, 0, TAU, 20, Color("e89a2c"), 2.0, true)
		else:
			_coins.draw_arc(c, 11, 0, TAU, 20, UI.SLATE, 2.5, true)

# ---- finishing -----------------------------------------------------------------------------------
func placements_list() -> Array:
	var out: Array = []
	for cid in placements.keys():
		out.append({"card": cid, "zone": placements[cid]})
	return out

func submit() -> void:
	if placements.is_empty():
		return
	Sfx.play("click")
	submitted.emit(placements_list(), _rationale.text.strip_edges())

## Shown while the plan is being checked (the AI service may take a moment).
func set_busy(on: bool) -> void:
	_submit.disabled = on
	_submit.text = "Checking..." if on else "Check my plan"

func request_close() -> void:
	closed.emit()
