extends RefCounted
## Screenshot-tool helper: turns the F3 demo overlay on, then waits long enough for it to poll the AI service.

static func setup(scene: Node, tree: SceneTree) -> void:
	var overlay: Node = tree.root.get_node("Overlay")
	overlay._panel.visible = true
	overlay._refresh()
	await tree.create_timer(6.0).timeout
