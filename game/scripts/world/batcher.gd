extends RefCounted
## Cuts draw calls so the street holds ~30 fps on an Intel laptop's integrated graphics.
##
## Every prop is built from primitives with a flat colour. This merges them: meshes that are plain
## lit, opaque colours are baked into vertex colours and joined into one mesh per street slice, so
## thousands of separate objects become a few dozen draw calls. Glowing, see-through and animated
## things keep their own material and are only joined with identical ones.

const CHUNK := 16.0   # merged meshes are cut into slices along the street so off-screen ones are culled
const PERSON := "res://scripts/world/person.gd"
const Surface := preload("res://scripts/world/surface_shader.gd")

## Merge a whole static scene. Skipped: people, anything hidden (event props), and every node or
## material the level keeps a reference to in `keep` (flood water, manholes, the road...), because
## those move or change later.
static func merge_static(root: Node3D, keep: Dictionary = {}) -> void:
	var protect: Dictionary = {}
	_protect(keep, root, protect)
	var groups: Dictionary = {}
	var victims: Array[Node] = []
	var inv := root.global_transform.affine_inverse()
	_collect(root, inv, groups, victims, protect)
	_emit(root, groups, victims)

## Merge the direct mesh children of one node (a limb, the head) in its own space. People use this so
## each moving part stays separate but costs only a draw call or two.
static func merge_direct(parent: Node3D) -> void:
	var groups: Dictionary = {}
	var victims: Array[Node] = []
	for c in parent.get_children():
		if c is MeshInstance3D and not c.has_meta("no_merge"):
			_add(groups, victims, c as MeshInstance3D, (c as MeshInstance3D).transform, -9999, {}, false)
	_emit(parent, groups, victims)

## Bake everything visible under `root` (a person who has stopped for good) into one mesh per material,
## in the root's own space. The parts must not move any more. A person drops from ~8 draw calls to 1-2.
static func merge_frozen(root: Node3D) -> void:
	var groups: Dictionary = {}
	var victims: Array[Node] = []
	var inv := root.global_transform.affine_inverse()
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			if c is Node3D and not (c as Node3D).visible:
				continue
			stack.append(c)
			if c is MeshInstance3D:
				var mi := c as MeshInstance3D
				if mi.mesh == null or mi.material_override == null or mi.has_meta("no_merge"):
					continue
				var key := "f%d" % mi.material_override.get_instance_id()
				if not groups.has(key):
					groups[key] = {"mat": mi.material_override, "parts": [], "layers": mi.layers}
				(groups[key]["parts"] as Array).append([mi.mesh, inv * mi.global_transform, mi])
				victims.append(mi)
	_emit(root, groups, victims)

# ---------------------------------------------------------------------------------------------------
static func _emit(into: Node3D, groups: Dictionary, victims: Array[Node]) -> void:
	for key in groups.keys():
		var g: Dictionary = groups[key]
		var parts: Array = g["parts"]
		if parts.size() < 2:
			victims.erase(parts[0][2])   # a lone mesh stays exactly as it was
			continue
		var st := SurfaceTool.new()
		for p in parts:
			st.append_from(p[0] as Mesh, 0, p[1] as Transform3D)
		var merged := MeshInstance3D.new()
		merged.mesh = st.commit()
		merged.material_override = g["mat"]
		merged.layers = int(g.get("layers", 1))
		# the group keeps casting sun shadows; glowing or see-through groups do not
		var gm: Material = g["mat"]
		var glowing := gm is StandardMaterial3D and ((gm as StandardMaterial3D).emission_enabled or (gm as StandardMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED)
		if glowing:
			merged.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		into.add_child(merged)
	for v in victims:
		v.get_parent().remove_child(v)
		v.free()

static func _protect(v: Variant, root: Node, out: Dictionary) -> void:
	if v is Node:
		if v != root:
			out[v] = true
	elif v is Material:
		out[v] = true
	elif v is Array:
		for i in v:
			_protect(i, root, out)
	elif v is Dictionary:
		for k in v.keys():
			_protect(v[k], root, out)

static func _collect(node: Node, inv: Transform3D, groups: Dictionary, victims: Array[Node], protect: Dictionary) -> void:
	for c in node.get_children():
		if protect.has(c) or c.has_meta("no_merge"):
			continue
		if c is Node3D and not (c as Node3D).visible:
			continue
		var sc: Script = c.get_script()
		if sc != null and sc.resource_path == PERSON:
			continue
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			var t: Transform3D = inv * mi.global_transform
			_add(groups, victims, mi, t, int(floor(t.origin.x / CHUNK)), protect)
		_collect(c, inv, groups, victims, protect)

static func _add(groups: Dictionary, victims: Array[Node], mi: MeshInstance3D, t: Transform3D, chunk: int, protect: Dictionary, textured: bool = true) -> void:
	if not (mi.mesh is PrimitiveMesh or mi.mesh is ArrayMesh) or mi.mesh.get_surface_count() != 1 or mi.material_override == null or mi.get_surface_override_material_count() > 1:
		return
	var mat: Material = mi.material_override
	if protect.has(mat):
		return
	var mesh: Mesh = mi.mesh
	var key: String
	var use_mat: Material = mat
	if _is_plain(mat):
		var sm := mat as StandardMaterial3D
		mesh = _coloured(mi.mesh, sm.albedo_color)
		use_mat = _vertex_material(sm, textured)
		key = "vc%d|%.2f|%d" % [1 if textured else 0, sm.roughness, chunk]
	else:
		key = "m%d|%d" % [mat.get_instance_id(), chunk]
	key += "|L%d" % mi.layers   # meshes on another render layer (the rooms, which the sun must not light) stay together
	if not groups.has(key):
		groups[key] = {"mat": use_mat, "parts": [], "layers": mi.layers}
	(groups[key]["parts"] as Array).append([mesh, t, mi])
	victims.append(mi)

## Plain = an opaque, lit, untextured colour that doesn't glow. Those can share one vertex-colour material.
static func _is_plain(mat: Material) -> bool:
	if not (mat is StandardMaterial3D):
		return false
	var m := mat as StandardMaterial3D
	return not m.emission_enabled and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED \
		and m.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL and m.albedo_texture == null \
		and m.cull_mode == BaseMaterial3D.CULL_BACK and m.metallic < 0.05

static var _vc_mats: Dictionary = {}

## Scenery gets the textured surface shader (walls, ground, props). People do not: wall grime on legs looks wrong.
static func _vertex_material(src: StandardMaterial3D, textured: bool) -> Material:
	if textured:
		return Surface.material(src.roughness, src.metallic_specular)
	var key := "%.2f" % src.roughness
	if _vc_mats.has(key):
		return _vc_mats[key]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = src.roughness
	m.metallic_specular = src.metallic_specular
	_vc_mats[key] = m
	return m

## A copy of the mesh with one colour written into every vertex.
static func _coloured(mesh: Mesh, c: Color) -> ArrayMesh:
	var arrays: Array = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var cols := PackedColorArray()
	cols.resize(verts.size())
	cols.fill(c)
	arrays[Mesh.ARRAY_COLOR] = cols
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am
