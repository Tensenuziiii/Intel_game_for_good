extends SceneTree
## The front panel opens and PLAY leads to the map screen.
## Run: godot --path game -s res://tests/title_test.gd

var _fails := 0

func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1

func _initialize() -> void:
	await process_frame   # let the autoloads (Juice, Sfx...) register first
	var scene: Control = load("res://scenes/title_screen.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await create_timer(1.5).timeout
	var menus := scene.find_children("*", "Control", true, false).filter(func(n: Node) -> bool: return n.get_script() != null and n.get_script().resource_path.ends_with("juice_menu.gd"))
	_check(menus.size() == 1, "title screen has a menu")
	var menu = menus[0]
	_check(menu.button_count() == 3, "menu has PLAY, OPTIONS and QUIT")
	_check(menu.get_button(0).text == "PLAY", "first button is PLAY")
	menu.get_button(0).press()
	await create_timer(3.0).timeout
	_check(current_scene != null and current_scene.scene_file_path.ends_with("map_screen.tscn"), "PLAY opens the map screen")
	quit(_fails)
