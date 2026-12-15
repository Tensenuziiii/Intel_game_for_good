extends RefCounted
## Screenshot-tool helper that sets up UI states. Pick one with the SHOT_UI environment variable:
##   map_unlocked  map screen with every level unlocked and some scores saved
##   options       the Options panel on the map
##   pause         the pause menu inside a level
##   first_person  first-person camera in a level
##   tutorial      a first-play tutorial pop-up in KR Market level 1
##   board_wrong   planning board with a decoy placed

static func setup(scene: Node, tree: SceneTree) -> void:
	var gs: Node = tree.root.get_node("GameState")
	var settings: Node = tree.root.get_node("Settings")
	match OS.get_environment("SHOT_UI"):
		"map_unlocked":
			gs.unlocked_levels.assign(["krm_l1", "krm_l2", "krm_l3", "spr_l1", "cmr_l1", "cmr_l2", "cmr_l3"])
			gs.best_scores = {"krm_l1": 500, "krm_l2": 275}
			if OS.get_environment("SHOT_SOCIETY") != "":
				scene.selected_society = OS.get_environment("SHOT_SOCIETY")
			scene._refresh_all()
		"options":
			var o: Node = load("res://scripts/ui/options_panel.gd").new()
			scene.add_child(o)
		"pause":
			scene._open_pause()
		"first_person":
			scene.player.first_person = true
			scene.player._apply_view()
			scene._hud_root.visible = true
		"tutorial":
			settings.tutorial_done = false
			scene.tutorial.configure(true)
			scene.tutorial.trigger("T1")
			await tree.create_timer(0.8).timeout
