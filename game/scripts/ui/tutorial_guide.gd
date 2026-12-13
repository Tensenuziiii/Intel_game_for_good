extends CanvasLayer
## First-play tips T1..T11 from docs/tutorial_and_text.md, shown once and skippable.
## Tips never block the game: Enter dismisses one, T skips them all, or just wait.

const TEXTS := {
	"T1": "Cities rarely announce their problems. In this game nobody gives you a mission. Your job is to [b]find out what's really wrong[/b], then fix it.",
	"T2": "Walk up to people and talk. Ask anything, in your own words. Each person only knows a small part of the story.",
	"T3": "That went into your [b]notebook[/b]. Clues are things you've heard or seen. You'll need several before the picture makes sense.",
	"T4": "Something is happening. Watch closely: some clues aren't told, they're seen.",
	"T5": "You've heard enough to make a call. Open your notebook and choose [b]what's really wrong[/b].",
	"T6": "Not quite. Look at your clues again: which one explains the others?",
	"T7": "Now design the fix. Drag cards onto the map. Each costs money and your budget is limited. Not every card helps.",
	"T8": "Where you place a card matters as much as which card it is.",
	"T9": "Optional: write one line about why your plan works. The city's advisor will comment on it.",
	"T10": "Your plan was checked against three things this place needs. Meet all three to unlock the next level. You can try again as often as you like.",
	"T11": "The city's people are speaking from their notes right now. Everything still works, they're just a little less chatty.",
}
const SHOW_SECONDS := 11.0

var active := false          # tutorial T1..T10 on (first play of the first level)
var _shown: Dictionary = {}
var _queue: Array[String] = []
var _panel: PanelContainer
var _label: RichTextLabel
var _timer := 0.0
var _current := ""

func _ready() -> void:
	layer = 30
	_panel = UI.panel(Color(0.07, 0.10, 0.19, 0.96), UI.SKY, 14, 2, 16)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_panel.custom_minimum_size = Vector2(720, 0)
	_panel.offset_top = 96
	_panel.offset_left = -360
	_panel.offset_right = 360
	_panel.visible = false
	add_child(_panel)
	var v := UI.vbox(6)
	_panel.add_child(v)
	_label = UI.rich("", 19)
	v.add_child(_label)
	var row := UI.hbox(10)
	v.add_child(row)
	var ok := UI.button("Got it  (Enter)", "ghost", 14)
	ok.pressed.connect(_dismiss)
	row.add_child(ok)
	var skip := UI.button("Skip tips  (T)", "ghost", 14)
	skip.pressed.connect(skip_all)
	row.add_child(skip)

func configure(first_level_play: bool) -> void:
	active = first_level_play and not Settings.tutorial_done

## Ask for tip `id`. Tutorial tips (T1..T10) only show while the tutorial is active; T11 any time, once.
func trigger(id: String) -> void:
	if _shown.has(id):
		return
	if id != "T11" and not active:
		return
	if id == "T11":
		if Settings.offline_note_seen:
			return
		Settings.offline_note_seen = true
		Settings.save_settings()
	_shown[id] = true
	_queue.append(id)
	if _current == "":
		_next()

func _next() -> void:
	if _queue.is_empty():
		_current = ""
		_panel.visible = false
		return
	_current = _queue.pop_front()
	_label.text = TEXTS[_current]
	_panel.visible = true
	UI.fade_in(_panel, 0.25)
	_timer = SHOW_SECONDS

func _dismiss() -> void:
	if _current == "T10":
		Settings.tutorial_done = true
		Settings.save_settings()
	_next()

func skip_all() -> void:
	_queue.clear()
	_panel.visible = false
	_current = ""
	active = false
	Settings.tutorial_done = true
	Settings.save_settings()

func _process(delta: float) -> void:
	if _current != "":
		_timer -= delta
		if _timer <= 0.0:
			_dismiss()

func _unhandled_input(event: InputEvent) -> void:
	if _current == "":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			_dismiss()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_T:
			skip_all()
			get_viewport().set_input_as_handled()
