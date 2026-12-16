extends RefCounted
## Eyes, eyebrows, a nose and a mouth for the rigged people, whose models come without a face.
## The parts are tiny shared meshes attached to the Head bone, so they turn and nod with the head.
## Positions are in the model's own space, measured from the head meshes of the 11 character files
## (at eye height the face is about 0.17 m in front of the head's centre line for all of them).
## A person that has hair or a hat over the forehead simply hides part of the brows, which looks natural.

const EYE_Y: float = 1.71
const EYE_X: float = 0.043
const FACE_Z: float = 0.166

static var _mats: Dictionary = {}
static var _meshes: Dictionary = {}

static func _mat(c: Color) -> StandardMaterial3D:
	var key: String = c.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.6
		_mats[key] = m
	return _mats[key]

static func _sphere(r: float) -> SphereMesh:
	var key: String = "s%.3f" % r
	if not _meshes.has(key):
		var m := SphereMesh.new()
		m.radius = r
		m.height = r * 2.0
		m.radial_segments = 8
		m.rings = 4
		_meshes[key] = m
	return _meshes[key]

static func _box(size: Vector3) -> BoxMesh:
	var key: String = "b%s" % size
	if not _meshes.has(key):
		var m := BoxMesh.new()
		m.size = size
		_meshes[key] = m
	return _meshes[key]

## Adds a face to the skeleton's Head bone. Returns the mouth node (so the caller can open and close it
## while the person talks), or null if there is no Head bone.
static func attach(skel: Skeleton3D, spec: Dictionary) -> Node3D:
	var bone: int = skel.find_bone("Head")
	if bone < 0:
		return null
	var ba := BoneAttachment3D.new()
	ba.bone_name = "Head"
	skel.add_child(ba)
	var to_bone: Transform3D = skel.get_bone_global_rest(bone).affine_inverse()
	var female: bool = bool(spec.get("female", false))
	var brow_col := Color("2a1d16")
	var lip_col := Color("7a3a3a") if not female else Color("a24b57")
	var w: float = 0.9 if female else 1.0
	for side in [-1.0, 1.0]:
		var ex: float = EYE_X * side
		# eye: white, with a dark iris and pupil in front
		_part(ba, to_bone, _sphere(0.0165 * w), _mat(Color("f2eee8")), Vector3(ex, EYE_Y, FACE_Z - 0.006), Vector3(1.0, 0.8, 0.7))
		_part(ba, to_bone, _sphere(0.0095 * w), _mat(Color("3a2a1e")), Vector3(ex, EYE_Y, FACE_Z + 0.003), Vector3(1.0, 1.0, 0.6))
		# brow, tilted a little toward the middle
		var brow: MeshInstance3D = _part(ba, to_bone, _box(Vector3(0.042, 0.0075, 0.008)), _mat(brow_col), Vector3(ex, EYE_Y + 0.034, FACE_Z - 0.004), Vector3.ONE)
		brow.rotation.z += side * -0.12
	# nose: a soft bump
	_part(ba, to_bone, _sphere(0.013), _mat(Color("c79a78")), Vector3(0.0, EYE_Y - 0.045, FACE_Z + 0.004), Vector3(0.9, 1.1, 1.0))
	# mouth
	var mouth: MeshInstance3D = _part(ba, to_bone, _box(Vector3(0.044, 0.0065, 0.006)), _mat(lip_col), Vector3(0.0, EYE_Y - 0.085, FACE_Z - 0.003), Vector3.ONE)
	return mouth

static func _part(parent: Node3D, to_bone: Transform3D, mesh: Mesh, mat: Material, pos: Vector3, scl: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.transform = to_bone * Transform3D(Basis.from_scale(scl), pos)
	return mi

## A police cap (dark blue crown, brim, gold badge) on the Head bone, so officers are not mistaken for citizens.
static func police_cap(skel: Skeleton3D) -> void:
	var bone: int = skel.find_bone("Head")
	if bone < 0:
		return
	var ba := BoneAttachment3D.new()
	ba.bone_name = "Head"
	skel.add_child(ba)
	var to_bone: Transform3D = skel.get_bone_global_rest(bone).affine_inverse()
	var navy := Color("1b2a4a")
	var crown := CylinderMesh.new()
	crown.top_radius = 0.118
	crown.bottom_radius = 0.126
	crown.height = 0.07
	crown.radial_segments = 12
	_part(ba, to_bone, crown, _mat(navy), Vector3(0.0, 1.835, 0.03), Vector3.ONE)
	_part(ba, to_bone, _box(Vector3(0.2, 0.012, 0.09)), _mat(Color("101a30")), Vector3(0.0, 1.80, 0.15), Vector3.ONE)
	_part(ba, to_bone, _sphere(0.014), _mat(Color("e0b030")), Vector3(0.0, 1.835, 0.158), Vector3(1.0, 1.0, 0.4))
