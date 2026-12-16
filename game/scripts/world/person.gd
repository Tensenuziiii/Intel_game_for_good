extends Node3D
## A low-poly person built from primitives, with idle, walk and talk animation.
## `spec` keys (all optional): skin, hair, hair_style, top, bottom, shoe, outfit,
## accessories (Array of String), female, height, stocky.
##   hair_style: short, bun, long, cap, turban, none, bald
##   outfit:     shirt, kurta, saree, lungi, vest_tee, jacket
##   accessories: apron, scarf, glasses, bag, garland, hivis, towel, moustache,
##                dupatta, headscarf, gloves, lanyard, gajra, notebook, bindi

const Kit := preload("res://scripts/world/kit.gd")
const Batcher := preload("res://scripts/world/batcher.gd")
const Models := preload("res://scripts/world/models.gd")
const Pal := preload("res://scripts/world/palette.gd")
const FaceRig := preload("res://scripts/world/face_rig.gd")

var spec: Dictionary = {}
var walk_amount := 0.0      # 0 idle .. 1 walking
var talking := false
var pose := ""              # "" | "sort" (bent over goods) | "headload" (bundle on the head) | "sit" (cross-legged seller on the ground)
var look_at_point: Variant = null   # Vector3 or null
var _t := 0.0
var _phase := 0.0
var _head: Node3D
var _torso: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _body_root: Node3D
var _base_y := 0.0
var _rigged := false         # true when this person is a Quaternius rigged model (see _build_rigged)
var _skel: Skeleton3D
var _mouth: Node3D          # the face's mouth (opens and closes while the person talks)
var _anim: AnimationPlayer
var _anim_now := ""
var _wave_left := 0.0
var _gesture_n := 0
var action_lock := false     # true while a fight/cutscene is driving the animation (see play_action)

func build(s: Dictionary) -> Node3D:
	spec = s
	_phase = randf() * TAU
	if bool(s.get("rig", true)) and _build_rigged(s):
		return self
	var skin: Color = s.get("skin", Color("b07850"))
	var hair: Color = s.get("hair", Color("1e1612"))
	var top: Color = Pal.soften(s.get("top", Color("4f7fb8")))        # worn cotton: a little more muted than the paint on the walls
	var bottom: Color = Pal.soften(s.get("bottom", Color("2c3350")))
	var shoe: Color = s.get("shoe", Color("1a1612"))
	var outfit: String = s.get("outfit", "shirt")
	var acc: Array = s.get("accessories", [])
	var female: bool = s.get("female", false)
	var h: float = s.get("height", 1.0)
	var stocky: float = 1.18 if s.get("stocky", false) else 1.0

	_body_root = Node3D.new()
	_body_root.scale = Vector3(1.0, h, 1.0)
	# The model is modelled facing +Z; turn it so the person's front is -Z like every other node.
	_body_root.rotation.y = PI
	add_child(_body_root)
	Kit.blob_shadow(self, Vector3.ZERO, 0.55, 0.5)

	# Legs (pivot at the hip so they can swing)
	_leg_l = _limb_pivot(Vector3(-0.1, 0.86, 0))
	_leg_r = _limb_pivot(Vector3(0.1, 0.86, 0))
	var leg_color: Color = bottom if outfit != "saree" else Color(skin.r * 0.9, skin.g * 0.9, skin.b * 0.9)
	if outfit == "lungi":
		leg_color = skin
	# body parts from tools/blender/build_person.py (tapered limbs, a shaped torso and head); capsules are the fallback
	var m_leg := Models.mesh("person", "leg")
	var m_shoe := Models.mesh("person", "shoe")
	var m_torso := Models.mesh("person", "torso_f" if female else "torso_m")
	var m_arm := Models.mesh("person", "arm")
	var m_hand := Models.mesh("person", "hand")
	var m_head := Models.mesh("person", "head")
	var modelled := m_leg != null and m_shoe != null and m_torso != null and m_arm != null and m_hand != null and m_head != null
	for leg in [_leg_l, _leg_r]:
		if modelled:
			Kit.mesh(leg, m_leg, Vector3.ZERO, leg_color).scale = Vector3(stocky, 1.0, stocky)
			Kit.mesh(leg, m_shoe, Vector3(0, -0.84, 0.03), shoe)
		else:
			Kit.capsule(leg, Vector3(0, -0.4, 0), 0.075 * stocky, 0.8, leg_color, 8)
			Kit.box(leg, Vector3(0, -0.82, 0.04), Vector3(0.12, 0.07, 0.24), shoe)

	# Torso
	_torso = Node3D.new()
	_torso.position = Vector3(0, 1.13, 0)
	_body_root.add_child(_torso)
	var torso_w := (0.2 if female else 0.23) * stocky
	if modelled:
		Kit.mesh(_torso, m_torso, Vector3.ZERO, top).scale = Vector3(stocky, 1.0, stocky)
	else:
		var t := Kit.capsule(_torso, Vector3.ZERO, torso_w, 0.62, top, 10)
		t.scale = Vector3(1.0, 1.0, 0.72)
	# hips / lower garment
	match outfit:
		"saree":
			var g_sari := Models.mesh("garments", "sari_skirt")   # pleated wrap from tools/blender/build_garments.py
			if g_sari != null:
				Kit.mesh(_body_root, g_sari, Vector3(0, 0.55, 0), bottom)
			else:
				var skirt := Kit.cyl(_body_root, Vector3(0, 0.55, 0), 0.27, 0.78, bottom, 0.17, 10)
				skirt.scale = Vector3(1.0, 1.0, 0.85)
			# the pallu: a drape over one shoulder
			var pallu := Kit.box(_torso, Vector3(-0.1, 0.0, 0.02), Vector3(0.18, 0.58, 0.3), bottom)
			pallu.rotation.z = 0.15
			# gold border along the hem and down the edge of the pallu, as on a real sari
			var hem := Kit.cyl(_body_root, Vector3(0, 0.2, 0), 0.292, 0.07, Color("d9a441"), 0.285, 18)
			hem.scale = Vector3(1.0, 1.0, 0.85)
			var edge := Kit.box(_torso, Vector3(-0.018, 0.0, 0.17), Vector3(0.025, 0.58, 0.32), Color("d9a441"))
			edge.rotation.z = 0.15
		"lungi":
			var g_lungi := Models.mesh("garments", "lungi")
			if g_lungi != null:
				Kit.mesh(_body_root, g_lungi, Vector3(0, 0.5, 0), bottom)
			else:
				var lg := Kit.cyl(_body_root, Vector3(0, 0.5, 0), 0.24, 0.62, bottom, 0.18, 10)
				lg.scale = Vector3(1.0, 1.0, 0.8)
		"kurta":
			var g_kurta := Models.mesh("garments", "kurta")
			if g_kurta != null:
				Kit.mesh(_body_root, g_kurta, Vector3(0, 0.74, 0), top)
			else:
				var k := Kit.cyl(_body_root, Vector3(0, 0.74, 0), 0.25, 0.45, top, 0.2, 10)
				k.scale = Vector3(1.0, 1.0, 0.8)
			Kit.box(_body_root, Vector3(0, 0.78, 0.2), Vector3(0.03, 0.36, 0.02), top.darkened(0.3))   # the button placket
		_:
			if modelled:   # the shaped torso ends at the hip, so the trouser top is a little smaller and lower
				Kit.capsule(_body_root, Vector3(0, 0.85, 0), 0.172 * stocky, 0.30, bottom, 10).scale = Vector3(1.0, 1.0, 0.68)
			else:
				Kit.capsule(_body_root, Vector3(0, 0.88, 0), 0.19 * stocky, 0.32, bottom, 10).scale = Vector3(1.0, 1.0, 0.75)

	# Arms (pivot at shoulder)
	_arm_l = _limb_pivot(Vector3(-torso_w - 0.05, 1.38, 0))
	_arm_r = _limb_pivot(Vector3(torso_w + 0.05, 1.38, 0))
	var sleeve: Color = top
	if outfit == "vest_tee" or "hivis" in acc:
		sleeve = skin if outfit == "vest_tee" else top
	for arm in [_arm_l, _arm_r]:
		if modelled:
			Kit.mesh(arm, m_arm, Vector3.ZERO, sleeve).scale = Vector3(stocky, 1.0, stocky)
			Kit.mesh(arm, m_hand, Vector3(0, -0.5, 0.0), skin)
		else:
			Kit.capsule(arm, Vector3(0, -0.22, 0), 0.058 * stocky, 0.5, sleeve, 8)
			Kit.sphere(arm, Vector3(0, -0.5, 0), 0.055, skin, 1.0, 8)
		if "gloves" in acc:
			Kit.sphere(arm, Vector3(0, -0.5, 0), 0.07, Color("e8d24a"), 1.0, 8)
		if female:   # glass bangles: a gold and a red ring at each wrist
			Kit.torus(arm, Vector3(0, -0.44, 0), 0.052, 0.066, Color("d9a441"))
			Kit.torus(arm, Vector3(0, -0.47, 0), 0.052, 0.066, Color("c8303a"))

	# Neck + head
	Kit.cyl(_torso, Vector3(0, 0.36, 0), 0.055, 0.14, skin, -1.0, 8)
	_head = Node3D.new()
	_head.position = Vector3(0, 0.52, 0)
	_torso.add_child(_head)
	if modelled:
		Kit.mesh(_head, m_head, Vector3.ZERO, skin)
	else:
		var skull := Kit.sphere(_head, Vector3.ZERO, 0.15, skin, 1.08, 12)
		skull.scale = Vector3(0.95, 1.08, 1.0)
	# face: eyes, nose, brows
	for sx in [-1.0, 1.0]:
		if modelled:   # a white of the eye behind the dark pupil, and a heavier brow
			var white := Kit.sphere(_head, Vector3(0.052 * sx, 0.025, 0.122), 0.022, Color("f1ece0"), 1.0, 6)
			white.scale = Vector3(1.0, 0.75, 0.6)
			Kit.sphere(_head, Vector3(0.052 * sx, 0.024, 0.138), 0.012, Color("14110f"), 1.0, 6)
			Kit.box(_head, Vector3(0.052 * sx, 0.06, 0.134), Vector3(0.056, 0.012, 0.012), hair)
		else:
			Kit.sphere(_head, Vector3(0.052 * sx, 0.025, 0.128), 0.017, Color("14110f"), 1.0, 6)
			Kit.box(_head, Vector3(0.052 * sx, 0.06, 0.135), Vector3(0.05, 0.008, 0.01), hair)
	Kit.sphere(_head, Vector3(0, -0.015, 0.15), 0.02, Color(skin.r * 0.92, skin.g * 0.88, skin.b * 0.88), 1.0, 6)
	Kit.box(_head, Vector3(0, -0.06, 0.135), Vector3(0.05, 0.008, 0.01), Color(0.35, 0.12, 0.1))
	_hair(_head, s.get("hair_style", "short"), hair, skin)
	if female:   # small gold earrings
		for sx in [-1.0, 1.0]:
			Kit.sphere(_head, Vector3(0.148 * sx, -0.05, 0.0), 0.017, Color("e0b040"), 1.0, 6, 0.4)

	# Accessories
	for a in acc:
		_accessory(str(a), top, bottom, skin, hair, torso_w)
	# each moving part becomes one or two draw calls instead of a dozen
	for part in [_leg_l, _leg_r, _torso, _arm_l, _arm_r, _head]:
		Batcher.merge_direct(part)
	return self

## For someone who has stopped for good (a student standing in a queue): rest the limbs, bake the whole
## person into one or two meshes and stop animating. Cuts ~7 draw calls per person. Not for citizens
## you talk to, who keep their gestures.
func freeze() -> void:
	if _hidden_extra:
		return
	if _rigged:
		set_process(false)
		if _anim != null:
			_anim.pause()
		return
	set_process(false)
	walk_amount = 0.0
	talking = false
	if pose == "":
		for limb in [_leg_l, _leg_r, _arm_l, _arm_r]:
			if limb != null:
				limb.rotation = Vector3.ZERO
		if _head != null:
			_head.rotation = Vector3.ZERO
		if _torso != null:
			_torso.scale = Vector3.ONE
	Batcher.merge_frozen(self)

func _limb_pivot(p: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = p
	_body_root.add_child(n)
	return n

func _hair(head: Node3D, style: String, hair: Color, skin: Color) -> void:
	# hair meshes from tools/blender/build_hair.py; the old domes and boxes are the fallback
	var m_cap := Models.mesh("hair", "cap")
	var m_bun := Models.mesh("hair", "bun")
	var m_long := Models.mesh("hair", "long")
	var m_turban := Models.mesh("hair", "turban")
	var shaped := m_cap != null and m_bun != null and m_long != null and m_turban != null
	if Models.mesh("person", "head") == null:   # the shaped head has its own ears
		for sx in [-1.0, 1.0]:
			var ear := Kit.sphere(head, Vector3(0.146 * sx, -0.005, 0.0), 0.03, skin, 1.0, 6)
			ear.scale = Vector3(0.5, 1.0, 0.8)
	match style:
		"short":
			if shaped:
				Kit.mesh(head, m_cap, Vector3.ZERO, hair)
			else:
				Kit.dome(head, Vector3(0, 0.055, -0.012), 0.166, hair)
				Kit.box(head, Vector3(0, -0.01, -0.105), Vector3(0.27, 0.12, 0.07), hair)
		"bun":
			if shaped:
				Kit.mesh(head, m_cap, Vector3.ZERO, hair)
				Kit.mesh(head, m_bun, Vector3.ZERO, hair)
			else:
				Kit.dome(head, Vector3(0, 0.055, -0.012), 0.166, hair)
				Kit.box(head, Vector3(0, -0.01, -0.105), Vector3(0.27, 0.12, 0.07), hair)
				Kit.sphere(head, Vector3(0, 0.1, -0.14), 0.07, hair, 1.0, 8)
		"long":
			if shaped:
				Kit.mesh(head, m_cap, Vector3.ZERO, hair)
				Kit.mesh(head, m_long, Vector3.ZERO, hair)
			else:
				Kit.dome(head, Vector3(0, 0.055, -0.01), 0.17, hair)
				Kit.box(head, Vector3(0, -0.12, -0.105), Vector3(0.31, 0.36, 0.08), hair)
				Kit.box(head, Vector3(-0.15, -0.02, -0.03), Vector3(0.03, 0.2, 0.14), hair)
				Kit.box(head, Vector3(0.15, -0.02, -0.03), Vector3(0.03, 0.2, 0.14), hair)
		"cap":
			if shaped:
				var capm := Kit.mesh(head, m_cap, Vector3(0, 0.004, 0.004), Color("d8d2c0"))
				capm.scale = Vector3(1.07, 1.07, 1.06)
			else:
				Kit.dome(head, Vector3(0, 0.06, -0.005), 0.172, Color("d8d2c0"))
			Kit.box(head, Vector3(0, 0.07, 0.16), Vector3(0.22, 0.015, 0.13), Color("d8d2c0"))
			Kit.box(head, Vector3(0, -0.01, -0.105), Vector3(0.26, 0.1, 0.06), hair)
		"turban":
			if shaped:
				Kit.mesh(head, m_turban, Vector3.ZERO, Color("e8e2d0"))
			else:
				Kit.dome(head, Vector3(0, 0.05, -0.005), 0.185, Color("e8e2d0"))
				var band := Kit.torus(head, Vector3(0, 0.055, 0), 0.03, 0.17, Color("e8e2d0"))
				band.scale = Vector3(1.0, 1.0, 1.0)
		"bald":
			Kit.box(head, Vector3(0, -0.005, -0.105), Vector3(0.22, 0.06, 0.06), hair)

func _accessory(a: String, top: Color, bottom: Color, skin: Color, hair: Color, torso_w: float) -> void:
	match a:
		"apron":
			var ap := Kit.box(_torso, Vector3(0, -0.05, 0.145), Vector3(torso_w * 1.55, 0.6, 0.03), Color("e9e3d2"))
			ap.rotation.x = 0.03
		"scarf":
			var sc := Kit.torus(_torso, Vector3(0, 0.33, 0), 0.07, 0.15, Color("d94f3d"))
			sc.scale = Vector3(1.0, 1.0, 1.0)
		"glasses":
			for sx in [-1.0, 1.0]:
				var g := Kit.torus(_head, Vector3(0.052 * sx, 0.025, 0.145), 0.018, 0.034, Color("1a1a1a"))
				g.rotation.x = PI / 2.0
			Kit.box(_head, Vector3(0, 0.03, 0.15), Vector3(0.04, 0.008, 0.008), Color("1a1a1a"))
		"bag":
			Kit.box(_torso, Vector3(0, -0.02, -0.18), Vector3(0.3, 0.42, 0.14), Color("c26a2e"))
			Kit.box(_torso, Vector3(-0.12, 0.12, 0.02), Vector3(0.03, 0.36, 0.34), Color("8a4a1c"))
			Kit.box(_torso, Vector3(0.12, 0.12, 0.02), Vector3(0.03, 0.36, 0.34), Color("8a4a1c"))
		"jhola":
			# a cloth shoulder bag on a strap that crosses the chest and the back (the front of a person is +Z)
			var strap_f := Kit.box(_torso, Vector3(-0.01, -0.02, torso_w * 0.72 + 0.012), Vector3(0.045, 0.78, 0.016), Color("5a3a22"))
			strap_f.rotation.z = -0.55
			var strap_b := Kit.box(_torso, Vector3(-0.01, -0.02, -torso_w * 0.72 - 0.012), Vector3(0.045, 0.78, 0.016), Color("5a3a22"))
			strap_b.rotation.z = 0.55
			Kit.box(_torso, Vector3(-torso_w - 0.075, -0.40, -0.02), Vector3(0.13, 0.30, 0.32), Color("d49a2a"))          # the bag
			Kit.box(_torso, Vector3(-torso_w - 0.075, -0.27, -0.02), Vector3(0.145, 0.07, 0.335), Color("a8741c"))         # its flap
			Kit.box(_torso, Vector3(-torso_w - 0.145, -0.40, -0.02), Vector3(0.012, 0.12, 0.12), Color("b0301f"))          # a patch of red cloth
		"garland":
			var g2 := Kit.torus(_torso, Vector3(0, 0.22, 0.02), 0.04, 0.2, Color("ff9a1f"))
			g2.rotation.x = 0.5
		"hivis":
			var v := Kit.capsule(_torso, Vector3.ZERO, torso_w + 0.012, 0.6, Color("f08a1d"), 10)
			v.scale = Vector3(1.0, 1.0, 0.76)
			var strip := Kit.cyl(_torso, Vector3(0, -0.02, 0), torso_w + 0.02, 0.05, Color("e8f0c0"), -1.0, 10)
			strip.scale = Vector3(1.0, 1.0, 0.76)
		"towel":
			Kit.box(_torso, Vector3(0.12, 0.3, 0.0), Vector3(0.16, 0.05, 0.3), Color("e8e0cf"))
			Kit.box(_torso, Vector3(0.18, 0.12, 0.12), Vector3(0.05, 0.3, 0.08), Color("e8e0cf"))
		"moustache":
			Kit.box(_head, Vector3(0, -0.04, 0.14), Vector3(0.09, 0.02, 0.02), hair)
		"dupatta":
			var d := Kit.box(_torso, Vector3(0, 0.2, 0.0), Vector3(torso_w * 2.25, 0.07, 0.3), Color("e07aa0"))
			Kit.box(_torso, Vector3(0.12, -0.12, 0.17), Vector3(0.07, 0.6, 0.03), Color("e07aa0"))
			d.rotation.z = 0.0
		"headscarf":
			var hs := Kit.sphere(_head, Vector3(0, 0.03, -0.02), 0.175, Color("2a9d8f"), 0.9, 12)
			hs.scale = Vector3(1.0, 0.95, 1.05)
			Kit.box(_head, Vector3(0, -0.14, -0.08), Vector3(0.26, 0.2, 0.1), Color("2a9d8f"))
		"gloves":
			pass
		"lanyard":
			Kit.box(_torso, Vector3(0, 0.1, 0.15), Vector3(0.03, 0.32, 0.01), Color("2aa6e0"))
			Kit.box(_torso, Vector3(0, -0.06, 0.155), Vector3(0.07, 0.09, 0.01), Color("ffffff"))
		"gajra":
			for i in 6:
				Kit.sphere(_head, Vector3(-0.08 + i * 0.032, 0.13 - absf(i - 2.5) * 0.012, -0.12), 0.025, Color("fffaf0"), 1.0, 6, 0.6, 0.3)
		"bindi":
			Kit.sphere(_head, Vector3(0, 0.06, 0.145), 0.014, Color("c01818"), 1.0, 6)
		"bundle":
			Kit.sphere(_head, Vector3(0, 0.2, 0), 0.17, Color("c9a35a"), 0.7, 8)
			Kit.box(_head, Vector3(0, 0.3, 0), Vector3(0.16, 0.05, 0.16), Color("8a5a35"))
		"notebook":
			var nb := Kit.box(_arm_r, Vector3(0, -0.52, 0.06), Vector3(0.12, 0.16, 0.025), Color("f0c36a"))
			nb.rotation.x = -0.3

func _process(delta: float) -> void:
	_t += delta
	if _rigged:
		_process_rigged(delta)
		return
	var swing := sin(_t * 9.0 + _phase) * 0.7 * walk_amount
	if _leg_l:
		_leg_l.rotation.x = swing
		_leg_r.rotation.x = -swing
		_arm_l.rotation.x = -swing * 0.8
		_arm_r.rotation.x = swing * 0.8
	var breathe := sin(_t * 1.8 + _phase) * 0.012
	if _torso:
		_torso.scale.y = 1.0 + breathe
	if talking and walk_amount < 0.1:
		# gesture while talking: nod and a raised hand
		_head.rotation.x = sin(_t * 5.0) * 0.06
		_arm_r.rotation.x = -0.9 + sin(_t * 4.0) * 0.35
		_arm_r.rotation.z = -0.15
	elif walk_amount < 0.1:
		_arm_r.rotation.z = 0.0
		_head.rotation.x = lerpf(_head.rotation.x, 0.0, 0.1)
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, 0.0, 0.1)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, 0.0, 0.1)
	# idle variety: sorting goods, or carrying a bundle on the head
	if pose == "sort" and walk_amount < 0.1 and not talking:
		_torso.rotation.x = lerpf(_torso.rotation.x, 0.4, 0.1)
		_arm_l.rotation.x = -1.0 + sin(_t * 3.0 + _phase) * 0.3
		_arm_r.rotation.x = -1.0 + sin(_t * 3.0 + _phase + PI) * 0.3
		_head.rotation.x = 0.25
	elif pose == "headload":
		_arm_l.rotation.x = -2.7
		_arm_r.rotation.x = -2.7
	elif pose == "sit" and walk_amount < 0.1:
		_body_root.position.y = -0.43
		_leg_l.rotation = Vector3(-1.5, 0.0, 0.25)
		_leg_r.rotation = Vector3(-1.5, 0.0, -0.25)
		_torso.rotation.x = 0.15
		_arm_l.rotation.x = -0.9 + sin(_t * 2.6 + _phase) * 0.25
		_arm_r.rotation.x = -0.9 + sin(_t * 2.6 + _phase + PI) * 0.25
		_head.rotation.x = 0.3
	# head follows the look target (the player) a little
	if look_at_point != null and _head:
		var p: Vector3 = look_at_point
		var local := to_local(p)
		var yaw := clampf(atan2(-local.x, -local.z) , -1.0, 1.0)
		# our forward is -Z; a point in front has local.z < 0 so yaw ~ 0
		_head.rotation.y = lerpf(_head.rotation.y, yaw, 0.12)
	elif _head:
		_head.rotation.y = lerpf(_head.rotation.y, 0.0, 0.08)


# ---------------------------------------------------------------------------------------------
# Rigged people: the Quaternius "Ultimate Modular Men / Women" models (CC0), used exactly as made:
# no recolouring and no extra accessories. The player is the Male Adventurer; everyone else is one of
# the modern outfits below. A spec can force one with "model", or turn this off with "rig": false.
# ---------------------------------------------------------------------------------------------
const RIG_DIR := "res://assets/characters/"
const RIG_HEIGHT := 1.74            # the models are about 1.85 m; the street is built for people about this tall
const RIG_FAR := 42.0               # models fade out beyond this distance (keeps the Intel UHD happy)
const RIG_MALE: Array[String] = ["male_casual_2", "male_casual_hoodie", "male_farmer", "male_suit", "male_casual_2", "male_casual_hoodie", "male_punk"]
const RIG_FEMALE: Array[String] = ["female_casual", "female_formal", "female_casual", "female_suit", "female_formal"]

func _rig_name(s: Dictionary) -> String:
	if s.has("model"):
		return str(s["model"])
	var acc: Array = s.get("accessories", [])
	var female: bool = bool(s.get("female", false))
	if "hivis" in acc:
		return "female_worker" if female else "male_worker"
	# the same person always gets the same model
	var key := hash(str(s.get("skin", "")) + str(s.get("top", "")) + str(s.get("hair_style", "")) + str(s.get("outfit", "")))
	var list: Array[String] = RIG_FEMALE if female else RIG_MALE
	return list[absi(key) % list.size()]

## Extra background people are limited per level (Low / Medium / High), so the street stays light on an Intel UHD.
## The player and the named citizens ("priority") always get a model. Reset at the start of every level.
static var _rig_count := 0
const RIG_EXTRA_BUDGET: Array[int] = [4, 8, 12]
var _hidden_extra := false

static func reset_rig_budget() -> void:
	_rig_count = 0

func _build_rigged(s: Dictionary) -> bool:
	if not bool(s.get("priority", false)):
		if _rig_count >= RIG_EXTRA_BUDGET[clampi(Settings.quality, 0, 2)]:
			_hidden_extra = true      # no more room: this background person is simply not drawn
			visible = false
			set_process(false)
			return true
		_rig_count += 1
	var path := RIG_DIR + _rig_name(s) + ".glb"
	if not ResourceLoader.exists(path):
		return false
	var ps: PackedScene = load(path)
	if ps == null:
		return false
	var model: Node3D = ps.instantiate()
	_skel = _find_node(model, "Skeleton3D") as Skeleton3D
	_anim = _find_node(model, "AnimationPlayer") as AnimationPlayer
	if _skel == null or _anim == null:
		model.free()
		return false
	_body_root = Node3D.new()
	var k := RIG_HEIGHT / 1.85 * float(s.get("height", 1.0))
	_body_root.scale = Vector3(k, k, k)
	_body_root.rotation.y = PI           # the model faces +Z; our front is -Z
	add_child(_body_root)
	_body_root.add_child(model)
	Kit.blob_shadow(self, Vector3.ZERO, 0.55, 0.5)
	_rigged = true
	_mouth = FaceRig.attach(_skel, s)
	for c in _skel.get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).visibility_range_end = RIG_FAR
			(c as MeshInstance3D).visibility_range_end_margin = 4.0
			(c as MeshInstance3D).visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for a in ["Idle_Neutral", "Idle", "Walk"]:
		if _anim.has_animation(a):
			_anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	_play_rig("Idle_Neutral", 0.0)
	_anim.seek(randf() * 2.0, true)
	return true

func _find_node(n: Node, cls: String) -> Node:
	if n.get_class() == cls:
		return n
	for c in n.get_children():
		var r := _find_node(c, cls)
		if r != null:
			return r
	return null

func _play_rig(name: String, blend: float = 0.2) -> void:
	if _anim == null or not _anim.has_animation(name) or _anim_now == name:
		return
	_anim_now = name
	_anim.play(name, blend)

## True when this person is a rigged model that can play named animations.
func can_act() -> bool:
	return _rigged and _anim != null

## Take over the animation: play `anim_name` once (or looping) at `speed`. Returns its length in seconds
## (0.0 if the model has no such animation, so callers must not depend on it for timing).
## While a person is "locked" the idle/walk/talk logic leaves the animation alone. Call release_action() to give it back.
func play_action(anim_name: String, speed: float = 1.0, loop: bool = false, blend: float = 0.08) -> float:
	if not can_act() or not _anim.has_animation(anim_name):
		return 0.0
	action_lock = true
	_anim_now = ""
	var a: Animation = _anim.get_animation(anim_name)
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	_anim.speed_scale = 1.0
	_anim.play(anim_name, blend, speed)
	_anim_now = anim_name
	return a.length / maxf(absf(speed), 0.01)

## Play an animation backwards from its last frame (used for standing up after a fall).
func play_action_backwards(anim_name: String, speed: float = 1.0, blend: float = 0.0) -> float:
	if not can_act() or not _anim.has_animation(anim_name):
		return 0.0
	action_lock = true
	var a: Animation = _anim.get_animation(anim_name)
	a.loop_mode = Animation.LOOP_NONE
	_anim.speed_scale = 1.0
	_anim.play(anim_name, blend, -absf(speed), true)
	_anim_now = anim_name
	return a.length / maxf(absf(speed), 0.01)

func release_action() -> void:
	action_lock = false
	_anim_now = ""

func _process_rigged(delta: float) -> void:
	if _mouth != null:
		_mouth.scale.y = 1.0 + (absf(sin(_t * 11.0)) * 2.6 if talking else 0.0)
	if _anim == null or action_lock:
		return
	if walk_amount > 0.1:
		_play_rig("Walk")
		_anim.speed_scale = clampf(walk_amount, 0.6, 1.4)
	elif talking:
		_anim.speed_scale = 1.0
		# while talking: a hand gesture every few seconds (mostly "Interact", sometimes a wave)
		_wave_left -= delta
		var gesturing: bool = _anim_now == "Wave" or _anim_now == "Interact"
		if not gesturing and _wave_left <= 0.0:
			_wave_left = randf_range(6.0, 11.0)
			_gesture_n += 1
			# most of the time the hands stay still; roughly every other time a gesture
			if randf() < 0.5:
				_play_rig("Wave" if _gesture_n % 3 == 0 else "Interact")
		elif gesturing and not _anim.is_playing():
			_play_rig("Idle_Neutral")
	else:
		_anim.speed_scale = 1.0
		if (_anim_now == "Wave" or _anim_now == "Interact") and not _anim.is_playing():
			_anim_now = ""
		_play_rig("Idle_Neutral")
