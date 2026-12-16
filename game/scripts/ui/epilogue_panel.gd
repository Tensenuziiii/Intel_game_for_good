extends Control
## "Months later" (Field Days): what became of the plan. Sections come from scripts/logic/aftermath.gd.

signal closed

func setup(sections: Array) -> void:
	UI.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.05, 0.1, 0.97)
	UI.fill(bg)
	add_child(bg)
	var scroll := ScrollContainer.new()
	UI.fill(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	margin.add_theme_constant_override("margin_left", 140)
	margin.add_theme_constant_override("margin_right", 140)
	scroll.add_child(margin)
	var v := UI.vbox(14)
	margin.add_child(v)
	v.add_child(UI.label("Months later", 34, UI.SAFFRON, true))
	for sec in sections:
		v.add_child(UI.label(str(sec["title"]), 22, UI.SAFFRON, true))
		for it in sec["items"]:
			var box := UI.vbox(2)
			if str(it["title"]) != "":
				box.add_child(UI.label(str(it["title"]), 17, UI.JASMINE, true))
			var t := UI.label(str(it["text"]), 18, UI.JASMINE if str(sec["title"]) == "A year later" else UI.MIST)
			t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			box.add_child(t)
			v.add_child(box)
	v.add_child(UI.spacer(8))
	var back := UI.button("Back to the results", "primary", 20)
	back.pressed.connect(func() -> void: closed.emit())
	v.add_child(back)
	UI.fade_in(self, 0.3)
