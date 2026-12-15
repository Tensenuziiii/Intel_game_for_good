extends RefCounted
## A student drawn with the same rigged models as the named citizens (Quaternius, CC0), but posed once and baked.
##
## The rigged people are about 6,000 triangles each with a 62-bone skeleton and are capped per level (see person.gd). A class
## needs many more, so a student is made like this: load the model, put its skeleton in a pose (sitting writing, sitting with a hand
## up, or standing), skin the meshes once on the CPU into plain static meshes, recolour them (skin, hair, shirt, trousers), and throw
## the skeleton away. All the students of a class are then merged (`Batcher.merge_direct`: flat colours become vertex colours), so a
## whole class is a draw call or two and there is no skinning at run time.
##
## The model faces +Z; the returned node is turned so that it faces -Z (toward the board) like every other person in the game.

const Kit := preload("res://scripts/world/kit.gd")

const DIR := "res://assets/characters/"
const HEIGHT := 1.74 / 1.85   # the same scale as person.gd's rigged people

## What each surface of each model is, so it can be recoloured: material name -> role.
const ROLES := {
	"male_casual_2": {"Skin": "skin", "Skin_Darker": "skin", "Hair": "hair", "Eyebrows": "hair", "LightBrown": "top", "LightBlue": "bottom", "Red_Dark": "shoe"},
	"male_casual_hoodie": {"Skin": "skin", "Hair": "hair", "Eyebrows": "hair", "Purple": "top", "LightBlue": "bottom"},
	"female_casual": {"Skin": "skin", "Hair_Brown": "hair", "Hair_Blond": "hair", "White": "top", "Orange": "bottom"},
	"female_formal": {"Skin": "skin", "Brown": "hair", "LimeGreen": "top"},
}
## Parts that must not be drawn (props some models carry).
const SKIP := ["Pistol", "Sword", "Gun"]
const SIT_DROP := 0.46   # how far the hips come down to a 45 cm seat

static func _find(n: Node, cls: String) -> Node:
	if n.get_class() == cls:
		return n
	for c in n.get_children():
		var r := _find(c, cls)
		if r != null:
			return r
	return null

## The skeleton as plain data: each bone's local transform (taken after the idle animation was applied) and its parent. Poses are
## made by editing these transforms and the global ones are computed here, so nothing depends on the skeleton node's own caching.
class Rig:
	var sk: Skeleton3D
	var loc: Array[Transform3D] = []
	var par := PackedInt32Array()

	func _init(s: Skeleton3D) -> void:
		sk = s
		for i in s.get_bone_count():
			loc.append(s.get_bone_pose(i))
			par.append(s.get_bone_parent(i))

	func global(i: int) -> Transform3D:
		var t := loc[i]
		var p := par[i]
		while p >= 0:
			t = loc[p] * t
			p = par[p]
		return t

	func idx(bone: String) -> int:
		return sk.find_bone(bone)

	## Turn a bone so that the line from it to `tip` points along `dir` (model space), with as little twist as possible.
	func aim(bone: String, tip: String, dir: Vector3) -> void:
		var i := idx(bone)
		var t := idx(tip)
		if i < 0 or t < 0:
			return
		var g := global(i)
		var cur := (global(t).origin - g.origin).normalized()
		var want := dir.normalized()
		if cur.dot(want) > 0.9999:
			return
		var ng := Transform3D(Basis(Quaternion(cur, want)) * g.basis, g.origin)
		var p := par[i]
		loc[i] = (global(p).affine_inverse() * ng) if p >= 0 else ng

	## The direction from a bone to another point, written in the bone's own axes, so it can be rebuilt after the bone has moved.
	func local_dir(bone: String, tip: String) -> Vector3:
		var g := global(idx(bone))
		return (g.basis.inverse() * (global(idx(tip)).origin - g.origin)).normalized()

	## Like aim(), for a bone whose tip is not a child: `axis` is the bone's own line, from local_dir() taken before posing.
	func aim_local(bone: String, axis: Vector3, dir: Vector3) -> void:
		var i := idx(bone)
		var g := global(i)
		var cur := (g.basis * axis).normalized()
		var want := dir.normalized()
		if cur.dot(want) > 0.9999:
			return
		var ng := Transform3D(Basis(Quaternion(cur, want)) * g.basis, g.origin)
		var p := par[i]
		loc[i] = (global(p).affine_inverse() * ng) if p >= 0 else ng

	## Put a free-standing bone (a foot control, whose parent is the root) at a world point, keeping its orientation.
	func place(bone: String, at: Vector3) -> void:
		var i := idx(bone)
		var g := global(i)
		var ng := Transform3D(g.basis, at)
		var p := par[i]
		loc[i] = (global(p).affine_inverse() * ng) if p >= 0 else ng

	## Rotate a bone about the model's X axis (the side-to-side axis) by `angle`, around the bone's own head.
	func pitch(bone: String, angle: float) -> void:
		var i := idx(bone)
		if i < 0:
			return
		var g := global(i)
		var ng := Transform3D(Basis(Vector3.RIGHT, angle) * g.basis, g.origin)
		var p := par[i]
		loc[i] = (global(p).affine_inverse() * ng) if p >= 0 else ng

	## Move a bone straight down by `drop` (the hips, when sitting).
	func drop(bone: String, amount: float) -> void:
		var i := idx(bone)
		var g := global(i)
		var ng := Transform3D(g.basis, g.origin + Vector3(0, -amount, 0))
		var p := par[i]
		loc[i] = (global(p).affine_inverse() * ng) if p >= 0 else ng

## pose: "write" (sitting, writing), "hand_up" (sitting, right hand raised), "stand" (the idle stance).
static func _apply_pose(r: Rig, pose: String, lean: float) -> void:
	if pose == "stand":
		return
	var shin_l := r.local_dir("LowerLeg.L", "Foot.L")
	var shin_r := r.local_dir("LowerLeg.R", "Foot.R")
	var len_l: float = (r.global(r.idx("Foot.L")).origin - r.global(r.idx("LowerLeg.L")).origin).length()
	var len_r: float = (r.global(r.idx("Foot.R")).origin - r.global(r.idx("LowerLeg.R")).origin).length()
	var foot_y_l: float = r.global(r.idx("Foot.L")).origin.y
	var foot_y_r: float = r.global(r.idx("Foot.R")).origin.y
	# the hips drop to seat height, and the thigh bones (which hang off the body bone, not the hips) drop with them
	r.drop("Hips", SIT_DROP)
	r.drop("UpperLeg.L", SIT_DROP)
	r.drop("UpperLeg.R", SIT_DROP)
	# thighs forward, shins straight down, feet flat under the knees
	r.aim("UpperLeg.L", "LowerLeg.L", Vector3(0.08, -0.02, 1.0))
	r.aim("UpperLeg.R", "LowerLeg.R", Vector3(-0.08, -0.02, 1.0))
	r.aim_local("LowerLeg.L", shin_l, Vector3(0.0, -1.0, 0.04))
	r.aim_local("LowerLeg.R", shin_r, Vector3(0.0, -1.0, 0.04))
	var knee_l := r.global(r.idx("LowerLeg.L")).origin
	var knee_r := r.global(r.idx("LowerLeg.R")).origin
	r.place("Foot.L", Vector3(knee_l.x, foot_y_l, knee_l.z + len_l * 0.04))
	r.place("Foot.R", Vector3(knee_r.x, foot_y_r, knee_r.z + len_r * 0.04))
	# the back leans toward the desk a little (a positive pitch is forward)
	r.pitch("Abdomen", lean)
	# both forearms rest forward on the desk; the right hand writes, or goes up
	r.aim("UpperArm.L", "LowerArm.L", Vector3(0.1, -0.9, 0.3))
	r.aim("LowerArm.L", "Wrist.L", Vector3(-0.05, -0.42, 0.9))
	if pose == "hand_up":
		r.aim("UpperArm.R", "LowerArm.R", Vector3(-0.3, 0.9, 0.25))
		r.aim("LowerArm.R", "Wrist.R", Vector3(-0.1, 1.0, 0.15))
	else:
		r.aim("UpperArm.R", "LowerArm.R", Vector3(-0.1, -0.9, 0.3))
		r.aim("LowerArm.R", "Wrist.R", Vector3(0.05, -0.42, 0.9))
		r.pitch("Head", 0.2)   # looking down at the work

## tint: {skin, hair, top, bottom, shoe} colours (any may be missing). Builds the student under `parent` at `pos`, facing -Z turned by `yaw`.
## `scratch` must be a node inside the scene tree (the model is loaded under it for the moment of posing, then freed).
static func make(parent: Node3D, scratch: Node, model: String, tint: Dictionary, pose: String, pos: Vector3, yaw: float, lean: float = 0.12) -> Node3D:
	# the baked meshes are direct children of `parent`, each carrying the student's placement, so Batcher.merge_direct can fold the
	# whole class into vertex-coloured meshes (one draw call per roughness)
	var place := Transform3D(Basis(Vector3.UP, PI + yaw).scaled(Vector3.ONE * HEIGHT), pos)   # the model faces +Z; the person's front is -Z
	var holder := parent
	var path := DIR + model + ".glb"
	if not ResourceLoader.exists(path):
		return holder
	var inst: Node3D = (load(path) as PackedScene).instantiate()
	scratch.add_child(inst)
	var sk := _find(inst, "Skeleton3D") as Skeleton3D
	var ap := _find(inst, "AnimationPlayer") as AnimationPlayer
	if sk == null or ap == null:
		inst.queue_free()
		return holder
	ap.play("Idle_Neutral")
	ap.seek(0.0, true)
	ap.stop()
	var rig := Rig.new(sk)
	_apply_pose(rig, pose, lean)
	var roles: Dictionary = ROLES.get(model, {})
	for c in sk.get_children():
		if not (c is MeshInstance3D) or str(c.name) in SKIP:
			continue
		var mi := c as MeshInstance3D
		_bake(mi, rig, roles, tint, holder, place)
	inst.queue_free()
	return holder

static func _bake(mi: MeshInstance3D, rig: Rig, roles: Dictionary, tint: Dictionary, holder: Node3D, place: Transform3D) -> void:
	var skin: Skin = mi.skin
	if skin == null:
		return
	var mats: Array[Transform3D] = []
	for j in skin.get_bind_count():
		var b := skin.get_bind_bone(j)
		if b < 0:
			b = rig.sk.find_bone(skin.get_bind_name(j))
		var m := Transform3D.IDENTITY
		if b >= 0:
			m = rig.global(b) * skin.get_bind_pose(j)
		mats.append(m)
	for s in mi.mesh.get_surface_count():
		var arrays: Array = mi.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		if verts.is_empty() or bones.is_empty():
			continue
		var per := bones.size() / verts.size()
		var ov := PackedVector3Array()
		var on := PackedVector3Array()
		ov.resize(verts.size())
		on.resize(verts.size())
		for v in verts.size():
			var pv := Vector3.ZERO
			var pn := Vector3.ZERO
			var wsum := 0.0
			for k in per:
				var w := weights[v * per + k]
				if w <= 0.0:
					continue
				var m: Transform3D = mats[bones[v * per + k]]
				pv += (m * verts[v]) * w
				pn += (m.basis * norms[v]) * w
				wsum += w
			if wsum <= 0.0:
				pv = verts[v]
				pn = norms[v]
			ov[v] = pv
			on[v] = pn.normalized()
		var out: Array = []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = ov
		out[Mesh.ARRAY_NORMAL] = on
		out[Mesh.ARRAY_INDEX] = arrays[Mesh.ARRAY_INDEX]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
		var src: Material = mi.get_active_material(s)
		var col := Color("808080")
		var mname := ""
		if src is BaseMaterial3D:
			col = (src as BaseMaterial3D).albedo_color
			mname = src.resource_name
		var role: String = str(roles.get(mname, ""))
		if role != "" and tint.has(role):
			col = tint[role]
		var inst := Kit.mesh(holder, am, Vector3.ZERO, col, 0.0, 0.85)   # a flat colour: the merge turns it into a vertex colour
		inst.transform = place
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
