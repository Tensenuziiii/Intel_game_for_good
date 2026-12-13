extends RefCounted
## Screenshot-tool helper: prints how heavy the current frame is for the renderer.
## Useful as a rough guide on the target Intel iGPU (software rendering here is NOT a speed test).

static func setup(scene: Node, tree: SceneTree) -> void:
	for ev in scene.events:
		scene._fire_event(ev)
	await tree.create_timer(2.0).timeout
	await tree.process_frame
	await RenderingServer.frame_post_draw
	var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var prims := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var objs := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	var nodes := 0
	var stack: Array = [scene]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		nodes += 1
		stack.append_array(n.get_children())
	var in_people := 0
	var other_mesh := 0
	var labels := 0
	var lights := 0
	var stack2: Array = [scene]
	while not stack2.is_empty():
		var n2: Node = stack2.pop_back()
		stack2.append_array(n2.get_children())
		if n2 is MeshInstance3D:
			var p: Node = n2
			var is_person := false
			while p != null:
				var sc: Script = p.get_script()
				if sc != null and sc.resource_path.ends_with("person.gd"):
					is_person = true
					break
				p = p.get_parent()
			if is_person:
				in_people += 1
			else:
				other_mesh += 1
		elif n2 is Label3D:
			labels += 1
		elif n2 is Light3D:
			lights += 1
	print("BREAKDOWN people_meshes=", in_people, " other_meshes=", other_mesh, " labels=", labels, " lights=", lights)
	print("PERF level=", scene.level["id"], " draw_calls=", draws, " primitives=", prims, " objects=", objs, " nodes=", nodes)
