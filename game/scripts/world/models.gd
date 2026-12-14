extends RefCounted
## Loads a mesh out of a .glb in assets/models/ (built by tools/blender/*.py). Meshes are cached.
## Returns null when the file is missing or not imported, so callers can fall back to primitive shapes.

const DIR := "res://assets/models/"
static var _cache: Dictionary = {}

## `file` without extension ("crate"); `node_name` = the mesh node inside it ("crate", "wood", "hoops").
static func mesh(file: String, node_name: String) -> Mesh:
	var key := file + "/" + node_name
	if _cache.has(key):
		return _cache[key]
	var found: Mesh = null
	var path := DIR + file + ".glb"
	if ResourceLoader.exists(path):
		var ps := load(path) as PackedScene
		if ps != null:
			var root := ps.instantiate()
			var stack: Array = [root]
			while not stack.is_empty():
				var n: Node = stack.pop_back()
				if n is MeshInstance3D and n.name == node_name:
					found = (n as MeshInstance3D).mesh
					break
				stack.append_array(n.get_children())
			root.free()
	_cache[key] = found
	return found
