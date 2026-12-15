extends RefCounted
## What stands where in each level, who the citizens look like, and the background crowd.
## Everything is keyed by level id / npc id from the level files, so new levels fall back
## to sensible defaults (an unknown citizen gets a generated look and a free spot).

const Kit := preload("res://scripts/world/kit.gd")
const Pal := preload("res://scripts/world/palette.gd")
const CmrInterior := preload("res://scripts/world/cmr_interiors.gd")
const Props := preload("res://scripts/world/props.gd")
const Street := preload("res://scripts/world/street.gd")
const WorldFx := preload("res://scripts/world/world_fx.gd")
const KrmWorld := preload("res://scripts/world/krm_world.gd")
const Scatter := preload("res://scripts/world/scatter.gd")
const KrmBlock := preload("res://scripts/world/krm_block.gd")
const WalkClear := preload("res://scripts/world/walk_clear.gd")
const Weather := preload("res://scripts/world/weather.gd")

## How each citizen looks. Names and what they say come from the level files, never from here.
const LOOKS: Dictionary = {
	"flower_seller": {"skin": Color("a8704a"), "hair": Color("6b6b6b"), "hair_style": "bun", "top": Color("e8b020"), "bottom": Color("2e8b57"), "outfit": "saree", "female": true, "accessories": ["gajra", "bindi", "garland", "apron"]},
	"auto_driver": {"skin": Color("9a6440"), "hair": Color("15110e"), "hair_style": "short", "top": Color("8a8f5a"), "bottom": Color("2a2d3a"), "outfit": "shirt", "accessories": ["towel", "moustache"]},
	"vegetable_vendor": {"skin": Color("8a5a38"), "hair": Color("1a1410"), "hair_style": "short", "top": Color("c0392b"), "bottom": Color("e8e4d6"), "outfit": "lungi", "stocky": true, "accessories": ["moustache", "towel"]},
	"tempo_driver": {"skin": Color("a06b46"), "hair": Color("1a1410"), "hair_style": "short", "top": Color("3f6fb0"), "bottom": Color("2a2d3a"), "outfit": "shirt", "accessories": ["moustache", "glasses"]},
	"student_shopper": {"skin": Color("c08a62"), "hair": Color("15110e"), "hair_style": "long", "top": Color("e07aa0"), "bottom": Color("3b4a8a"), "outfit": "kurta", "female": true, "height": 0.95, "accessories": ["bag", "dupatta", "bindi"]},
	"pourakarmika": {"skin": Color("8a5a38"), "hair": Color("2a2420"), "hair_style": "bun", "top": Color("4a8a5a"), "bottom": Color("4a8a5a"), "outfit": "saree", "female": true, "accessories": ["hivis", "gloves", "bindi"]},
	"flower_trader": {"skin": Color("b57a52"), "hair": Color("15110e"), "hair_style": "none", "top": Color("2a9d8f"), "bottom": Color("24776e"), "outfit": "kurta", "female": true, "accessories": ["headscarf", "garland"]},
	"truck_driver": {"skin": Color("96613c"), "hair": Color("15110e"), "hair_style": "cap", "top": Color("5a6b7a"), "bottom": Color("2a2d3a"), "outfit": "shirt", "stocky": true, "accessories": ["towel", "moustache"]},
	"repair_counter": {"skin": Color("b98258"), "hair": Color("15110e"), "hair_style": "long", "top": Color("7d4fa3"), "bottom": Color("2a2d3a"), "outfit": "kurta", "female": true, "accessories": ["glasses", "dupatta", "lanyard"]},
	"cart_puller": {"skin": Color("7a4c30"), "hair": Color("15110e"), "hair_style": "none", "top": Color("d8d2c0"), "bottom": Color("3a4a6a"), "outfit": "vest_tee", "accessories": ["towel"]},
	"tea_stall": {"skin": Color("a06b46"), "hair": Color("9a9a9a"), "hair_style": "bun", "top": Color("c44a3a"), "bottom": Color("e0b43a"), "outfit": "saree", "female": true, "accessories": ["bindi", "apron"]},
	"student_commuter": {"skin": Color("c08a62"), "hair": Color("15110e"), "hair_style": "long", "top": Color("7a5ad0"), "bottom": Color("2d3a5a"), "outfit": "kurta", "female": true, "height": 0.95, "accessories": ["bag", "lanyard", "dupatta"]},
	"canteen_cook": {"skin": Color("a06b46"), "hair": Color("9a9a9a"), "hair_style": "bun", "top": Color("e8e4d6"), "bottom": Color("c44a3a"), "outfit": "saree", "female": true, "accessories": ["apron", "bindi", "headscarf"]},
	"maintenance_supervisor": {"skin": Color("8a5a38"), "hair": Color("2a2420"), "hair_style": "short", "top": Color("3a6a8a"), "bottom": Color("30343c"), "outfit": "shirt", "accessories": ["moustache", "lanyard", "towel"]},
	"hostel_student": {"skin": Color("b98258"), "hair": Color("15110e"), "hair_style": "short", "top": Color("d8742a"), "bottom": Color("2d3a5a"), "outfit": "shirt", "accessories": ["bag", "lanyard"]},
	"faculty_advisor": {"skin": Color("a06b46"), "hair": Color("2a2420"), "hair_style": "short", "top": Color("e8e4d6"), "bottom": Color("30343c"), "outfit": "shirt", "accessories": ["glasses", "lanyard", "bag"]},
	"librarian": {"skin": Color("b98258"), "hair": Color("6b6b6b"), "hair_style": "bun", "top": Color("7d4fa3"), "bottom": Color("2a2d3a"), "outfit": "kurta", "female": true, "accessories": ["glasses", "dupatta", "lanyard"]},
	"lab_assistant": {"skin": Color("96613c"), "hair": Color("15110e"), "hair_style": "short", "top": Color("3a6fd0"), "bottom": Color("2a2d3a"), "outfit": "shirt", "accessories": ["lanyard"]},
	"student_coordinator": {"skin": Color("c08a62"), "hair": Color("15110e"), "hair_style": "long", "top": Color("e07aa0"), "bottom": Color("3b4a8a"), "outfit": "kurta", "female": true, "height": 0.95, "accessories": ["bag", "lanyard", "dupatta"]},
	"prof_anita": {"skin": Color("b98258"), "hair": Color("15110e"), "hair_style": "bun", "top": Color("5f7f8a"), "bottom": Color("2a2d3a"), "outfit": "saree", "female": true, "accessories": ["glasses", "lanyard", "bindi"]},
	"raghu_tech": {"skin": Color("96613c"), "hair": Color("15110e"), "hair_style": "short", "top": Color("3a6fd0"), "bottom": Color("2a2d3a"), "outfit": "shirt", "accessories": ["lanyard", "towel"]},
	"divya_student": {"skin": Color("c08a62"), "hair": Color("15110e"), "hair_style": "long", "top": Color("d8742a"), "bottom": Color("3b4a8a"), "outfit": "kurta", "female": true, "height": 0.95, "accessories": ["bag", "lanyard"]},
	"prakash_purchase": {"skin": Color("a06b46"), "hair": Color("6b6b6b"), "hair_style": "short", "top": Color("e8e4d6"), "bottom": Color("30343c"), "outfit": "shirt", "stocky": true, "accessories": ["glasses", "lanyard", "moustache"]},
	"gate_guard": {"skin": Color("8a5a38"), "hair": Color("2a2420"), "hair_style": "cap", "top": Color("3a4f7a"), "bottom": Color("2a2d3a"), "outfit": "shirt", "stocky": true, "accessories": ["moustache", "lanyard"]},
	"bus_driver": {"skin": Color("9a6440"), "hair": Color("15110e"), "hair_style": "short", "top": Color("b9a46a"), "bottom": Color("3a3f4a"), "outfit": "shirt", "accessories": ["moustache", "towel"]},
	"wholesaler": {"skin": Color("b07850"), "hair": Color("222222"), "hair_style": "short", "top": Color("e8e4d6"), "bottom": Color("30343c"), "outfit": "shirt", "stocky": true, "accessories": ["glasses", "lanyard", "moustache"]},
}

const PLAYER_LOOK := {"model": "male_adventurer", "priority": true, "skin": Color("b98258"), "hair": Color("15110e"), "hair_style": "short", "top": Color("1f8f94"), "bottom": Color("2d3a5a"), "outfit": "kurta", "accessories": ["jhola", "glasses", "notebook"]}   # a field researcher: teal cotton kurta shirt, jeans, a cloth shoulder bag, round glasses, a notebook

const BG_LOOKS: Array = [
	{"skin": Color("b07850"), "hair": Color("15110e"), "hair_style": "short", "top": Color("5a7ab0"), "bottom": Color("2a2d3a"), "outfit": "shirt"},
	{"skin": Color("a06b46"), "hair": Color("15110e"), "hair_style": "long", "top": Color("d85a7a"), "bottom": Color("2a3a6a"), "outfit": "kurta", "female": true, "accessories": ["dupatta", "bag"]},
	{"skin": Color("8a5a38"), "hair": Color("222222"), "hair_style": "cap", "top": Color("e8d27a"), "bottom": Color("30343c"), "outfit": "shirt", "accessories": ["bag"]},
	{"skin": Color("c08a62"), "hair": Color("15110e"), "hair_style": "bun", "top": Color("3aa08a"), "bottom": Color("d8a02a"), "outfit": "saree", "female": true, "accessories": ["bindi"]},
	{"skin": Color("96613c"), "hair": Color("1a1410"), "hair_style": "short", "top": Color("c0c0c8"), "bottom": Color("3a4a6a"), "outfit": "shirt", "stocky": true},
	{"skin": Color("b98258"), "hair": Color("15110e"), "hair_style": "long", "top": Color("7d4fa3"), "bottom": Color("2a2d3a"), "outfit": "kurta", "female": true, "accessories": ["dupatta"]},
]

## Camera bookmarks for the solution cutscene: level -> zone -> where the camera stands and what it looks at.
## One per planning-board zone (zones with no requirement are used for a decoy that was placed there).
## Each pose was checked on screen: the camera stays on the street or plaza, never inside a building.
const CAM_BOOKMARKS := {
	"cmr_l3": {
		"teacher_pc": {"pos": Vector3(304.0, 1.5, -4.5), "target": Vector3(302.7, 0.95, -6.45)},
		"classroom": {"pos": Vector3(300.0, 2.4, 1.8), "target": Vector3(300.0, 1.6, -7.0)},
		"purchase_office": {"pos": Vector3(309.6, 1.9, 7.2), "target": Vector3(312.0, 0.95, 5.0)},
	},
	"krm_l1": {
		"market_street": {"pos": Vector3(-8, 5, 1), "target": Vector3(-12, 0.9, -8.5)},
		"market_street:r3": {"pos": Vector3(-3, 4.5, 2), "target": Vector3(-6.5, 1.2, -9)},
		"vendor_area": {"pos": Vector3(-9.5, 3.8, 0), "target": Vector3(-7, 0.9, -8.5)},
		"junction": {"pos": Vector3(0.5, 4.5, 0.5), "target": Vector3(10, 0.9, 1.8)},
	},
	"krm_l2": {
		"main_road": {"pos": Vector3(2.5, 4.6, 0.8), "target": Vector3(12, 0.9, -1.5)},
		"service_lane": {"pos": Vector3(9, 4.6, 0.8), "target": Vector3(17.5, 0.9, -2.5)},
		"basement_parking": {"pos": Vector3(10.5, 3.8, -4), "target": Vector3(13, 0.9, 4.5)},
		"junction": {"pos": Vector3(-3, 4.6, -2.5), "target": Vector3(4, 0.9, 1.5)},
	},
	"krm_l3": {
		"stalls": {"pos": Vector3(-0.5, 3.8, -4), "target": Vector3(2, 0.9, 4.5)},
		"back_yard": {"pos": Vector3(1.5, 3.8, 2.5), "target": Vector3(4, 0.9, -5.5)},
		"collection_point": {"pos": Vector3(3.5, 4.5, 1.2), "target": Vector3(9, 0.9, -2.5)},
		"main_road": {"pos": Vector3(6, 4.5, 0.8), "target": Vector3(15, 0.9, 0.5)},
	},
	"cmr_l1": {
		"academic_corridor": {"pos": Vector3(-14.5, 3.8, 5.5), "target": Vector3(-12, 0.9, -3)},
		"central_library": {"pos": Vector3(-5.5, 3.8, 5.5), "target": Vector3(-3, 0.9, -3)},
		"makerspace_lab": {"pos": Vector3(10.5, 3.8, 5.5), "target": Vector3(8, 0.9, -3)},
		"cafeteria_courtyard": {"pos": Vector3(21, 3.8, 4.5), "target": Vector3(18, 0.9, -4)},
	},
	"cmr_l2": {
		"courtyard": {"pos": Vector3(13.5, 3.8, 5), "target": Vector3(16, 0.9, -3.5)},
		"water_tank": {"pos": Vector3(-3.5, 3.8, 3.5), "target": Vector3(-1, 0.9, -5)},
		"canteen": {"pos": Vector3(6.5, 3.8, -3.5), "target": Vector3(9, 0.9, 5)},
		"borewell": {"pos": Vector3(-11.5, 3.8, 3.5), "target": Vector3(-9, 0.9, -5)},
	},
	"spr_l1": {
		"main_road": {"pos": Vector3(-4.5, 3.8, -7), "target": Vector3(-2, 0.9, 1.5)},
		"manholes": {"pos": Vector3(2, 4.6, 7.3), "target": Vector3(4.5, 0.9, -1.2)},
		"side_lanes": {"pos": Vector3(-10.5, 3.8, -3.5), "target": Vector3(-8, 0.9, 5)},
		"shop_fronts": {"pos": Vector3(2.5, 3.8, -3.5), "target": Vector3(5, 0.9, 5)},
	},
}

## The bookmark for a zone ({"pos", "target"}), or {} if the level has none for it. A bookmark named
## "<zone>:<requirement id>" (e.g. "market_street:r3") wins for that requirement when a zone holds two needs.
static func bookmark(level_id: String, zone_id: String, req_id: String = "") -> Dictionary:
	var marks: Dictionary = CAM_BOOKMARKS.get(level_id, {})
	if req_id != "" and marks.has(zone_id + ":" + req_id):
		return marks[zone_id + ":" + req_id]
	return marks.get(zone_id, {})

## Look for any citizen id. Known ids use LOOKS; others get a stable generated look.
static func look_for(npc_id: String) -> Dictionary:
	if LOOKS.has(npc_id):
		return LOOKS[npc_id]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(npc_id)
	var base: Dictionary = (BG_LOOKS[rng.randi() % BG_LOOKS.size()] as Dictionary).duplicate()
	base["top"] = Color.from_hsv(rng.randf(), 0.5, 0.8)
	return base

## Builds the level-specific dressing. Returns {"npc_spots": {npc_id: {pos, face}}, "spawn": Vector3, ...}.
static func build(level_id: String, root: Node3D, refs: Dictionary) -> Dictionary:
	refs["fx_groups"] = {}
	match level_id:
		"krm_l2": return _krm_l2(root, refs)
		"krm_l3": return _krm_l3(root, refs)
		"spr_l1": return _spr_l1(root, refs)
		"cmr_l1": return _cmr_l1(root, refs)
		"cmr_l2": return _cmr_l2(root, refs)
		"cmr_l3": return _cmr_l3(root, refs)
		_: return _krm_l1(root, refs)

static func _spot(pos: Vector3, face: Vector3) -> Dictionary:
	return {"pos": pos, "face": face}

# ---- shared market dressing ---------------------------------------------------------------------------
static func _gate(root: Node3D, x: float, text: String) -> void:
	for sz in [-6.4, 6.4]:
		Kit.box(root, Vector3(x, 3.0, sz), Vector3(1.3, 6.0, 1.3), Color("c9553d"))
		Kit.box(root, Vector3(x, 0.25, sz), Vector3(1.6, 0.5, 1.6), Color("8a3a28"))
		Kit.box(root, Vector3(x, 6.1, sz), Vector3(1.6, 0.3, 1.6), Color("f2b134"))
		Kit.collider(root, Vector3(x, 3.0, sz), Vector3(1.4, 6.0, 1.4))
	Kit.box(root, Vector3(x, 6.0, 0), Vector3(1.0, 1.5, 15.0), Color("a8442f"))
	Kit.box(root, Vector3(x, 6.85, 0), Vector3(1.2, 0.3, 15.4), Color("f2b134"))
	var kn_gate := Settings.quality > 1 and text == "KR MARKET" and Kit.kn_font() != null   # High: bilingual gate
	for sgn in [-1.0, 1.0]:
		if kn_gate:
			Kit.label3d(root, Vector3(x + sgn * 0.55, 6.32, 0), text, 72, Color("ffe6a8"), PI / 2.0 * (-sgn), 0.012)
			Kit.label3d(root, Vector3(x + sgn * 0.55, 5.62, 0), "ಕೆ.ಆರ್. ಮಾರುಕಟ್ಟೆ", 72, Color("ffe6a8"), PI / 2.0 * (-sgn), 0.012, Kit.kn_font())
		else:
			Kit.label3d(root, Vector3(x + sgn * 0.55, 6.05, 0), text, 120, Color("ffe6a8"), PI / 2.0 * (-sgn), 0.012)
	# marigold bunting on the arch
	for i in 24:
		var z := -7.0 + i * 0.6
		Kit.sphere(root, Vector3(x - 0.55, 5.1 - absf(sin(i * 0.5)) * 0.25, z), 0.11, Color("ff9a1f") if i % 2 == 0 else Color("fffaf0"), 1.0, 6, 0.6, 0.3)

static func _bg_vendor(root: Node3D, pos: Vector3, face_z: float, idx: int, refs: Dictionary, face_x: float = 0.0) -> void:
	var look: Dictionary = BG_LOOKS[idx % BG_LOOKS.size()]
	var p := preload("res://scripts/world/person.gd").new()
	root.add_child(p)
	p.build(look)
	if Settings.quality > 0 and idx % 2 == 0:
		p.pose = "sort"
	p.position = pos
	p.rotation.y = Kit.yaw_to(face_x, face_z)

static func _walkers(root: Node3D, refs: Dictionary, count: int, seed_i: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_i
	var list: Array = []
	var total := maxi(2, int(round(count * [0.5, 1.0, 1.3][Settings.quality])))   # full-rig walkers by quality
	for i in total:
		var p := preload("res://scripts/world/person.gd").new()
		root.add_child(p)
		var look: Dictionary = BG_LOOKS[i % BG_LOOKS.size()]
		var carries := Settings.quality > 0 and i % 3 == 1
		if carries:
			look = look.duplicate(true)
			var acc: Array = look.get("accessories", []).duplicate()
			acc.append("bundle")
			look["accessories"] = acc
		p.build(look)
		if carries:
			p.pose = "headload"
		var side := -1.0 if i % 2 == 0 else 1.0
		var z := side * rng.randf_range(5.3, 6.0)
		var z0 := minf(side * 5.3, side * 6.0)
		var z1 := maxf(side * 5.3, side * 6.0)
		var px := rng.randf_range(-22.0, 22.0)
		var x0 := -23.0
		var x1 := 23.0
		var y := 0.12
		var lanes: Array = refs.get("lanes", [])
		if not lanes.is_empty():   # a layout that defines walking lanes keeps walkers inside them (flat ground)
			var ln: Dictionary = lanes[i % lanes.size()]
			x0 = float(ln["x0"])
			x1 = float(ln["x1"])
			z0 = float(ln["z0"])
			z1 = float(ln["z1"])
			z = rng.randf_range(z0, z1)
			px = rng.randf_range(x0, x1)
			y = 0.0
		var dir := 1.0 if rng.randf() < 0.5 else -1.0
		p.position = Vector3(px, y, z)
		p.walk_amount = 1.0
		list.append({"node": p, "speed": rng.randf_range(0.9, 1.4) * dir, "z": z, "x0": x0, "x1": x1, "z0": z0, "z1": z1})
	refs["walkers"] = list

## After the whole level is built: nobody walks through a vehicle, a stall or any other solid prop. Each walker keeps to the
## free part of its lane (it turns round at a box instead of wrapping, so nobody pops out of thin air next to a vehicle),
## a walker with no free line takes another lane, and one with none at all is dropped. Also leaves the boxes in
## refs["blockers"] for the crowd. `reserved` is where the vehicles of the level's events will stand (Weather.reserved).
static func keep_walkers_clear(root: Node3D, refs: Dictionary, reserved: Array) -> void:
	var boxes: Array = WalkClear.collect(root, refs, reserved)
	refs["blockers"] = boxes
	var lanes: Array = refs.get("lanes", [])
	if lanes.is_empty():
		lanes = [{"x0": -23.0, "x1": 23.0, "z0": 5.3, "z1": 6.0}, {"x0": -23.0, "x1": 23.0, "z0": -6.0, "z1": -5.3}]
	var kept: Array = []
	var idx := 0
	for w in refs.get("walkers", []):
		var n: Node3D = w["node"]
		var x0 := float(w["x0"])
		var x1 := float(w["x1"])
		var zr := float(w["z"])
		var pick := WalkClear.pick_lane(boxes, x0, x1, float(w.get("z0", zr)), float(w.get("z1", zr)), n.position.x, zr, 3.0)
		if pick.is_empty() and w.has("z0"):   # a street walker whose own lane is blocked everywhere: try the other lanes
			for k in lanes.size():
				var ln: Dictionary = lanes[(idx + k) % lanes.size()]
				pick = WalkClear.pick_lane(boxes, float(ln["x0"]), float(ln["x1"]), float(ln["z0"]), float(ln["z1"]), n.position.x, 0.5 * (float(ln["z0"]) + float(ln["z1"])), 6.0)
				if not pick.is_empty():
					break
		idx += 1
		if pick.is_empty():
			n.queue_free()
			continue
		var lo := float(pick["lo"])
		var hi := float(pick["hi"])
		w["z"] = float(pick["z"])
		w["x0"] = lo
		w["x1"] = hi
		w["bounce"] = not bool(pick["full"])
		if n.position.x < lo or n.position.x > hi:
			n.position.x = lerpf(lo, hi, fposmod(float(idx) * 0.37, 1.0))
		n.position.z = float(pick["z"])
		kept.append(w)
	refs["walkers"] = kept

static func update_walkers(refs: Dictionary, delta: float) -> void:
	for w in refs.get("walkers", []):
		var n: Node3D = w["node"]
		var wait := float(w.get("wait", 0.0))
		if wait > 0.0:   # stopped at a vehicle: stands a moment, then turns and walks back
			wait -= delta
			w["wait"] = wait
			if wait <= 0.0:
				n.walk_amount = 1.0
				n.rotation.y = Kit.yaw_to(signf(float(w["speed"])), 0.0)
			continue
		n.position.x += float(w["speed"]) * delta
		var lo := float(w.get("x0", -23.0))
		var hi := float(w.get("x1", 23.0))
		if bool(w.get("bounce", false)):
			if n.position.x > hi or n.position.x < lo:
				n.position.x = clampf(n.position.x, lo, hi)
				w["speed"] = -float(w["speed"])
				w["wait"] = 0.7
				n.walk_amount = 0.0
				continue
		elif n.position.x > hi:
			n.position.x = lo
		elif n.position.x < lo:
			n.position.x = hi
		n.rotation.y = Kit.yaw_to(signf(float(w["speed"])), 0.0)

## The Level 1 queue, sized for the 6.6 m lane of the narrowed approach street (the standard group needs a 9 m road).
static func _jam_krm(root: Node3D, refs: Dictionary, with_van: bool = true) -> void:
	var jam := Node3D.new()
	jam.name = "Jam"
	jam.visible = false
	root.add_child(jam)
	Props.auto(jam, Vector3(19.0, 0, -1.4), PI / 2.0, Color("f0b21a"), Color("2f7a4a"))
	Props.auto(jam, Vector3(21.5, 0, 0.9), -PI / 2.0, Color("e0a010"), Color("2f7a4a"))
	Props.auto(jam, Vector3(23.6, 0, -1.2), PI / 2.0, Color("f0b21a"), Color("2f7a4a"))
	Props.scooter(jam, Vector3(17.0, 0, 1.6), PI / 2.0, Color("2563b8"))
	Props.scooter(jam, Vector3(17.6, 0, 0.4), PI / 2.0 + 0.3, Color("c0392b"))
	Props.scooter(jam, Vector3(25.0, 0, 0.2), -PI / 2.0, Color("2f9e8f"))
	if with_van:
		Props.van(jam, Vector3(14.0, 0, -0.2), PI / 2.0, Color("eceff4"), "")
	Kit.set_solid(jam, false)
	refs["jam"] = jam

static func _jam(root: Node3D, refs: Dictionary, with_van: bool) -> void:
	var jam := Node3D.new()
	jam.name = "Jam"
	jam.visible = false
	root.add_child(jam)
	Props.auto(jam, Vector3(13.5, 0, -1.6), PI / 2.0, Color("f0b21a"))
	Props.auto(jam, Vector3(17.5, 0, 0.9), -PI / 2.0, Color("e0a010"))
	Props.auto(jam, Vector3(20.5, 0, -2.0), PI / 2.0, Color("f0b21a"))
	Props.scooter(jam, Vector3(15.0, 0, 3.4), PI / 2.0, Color("2563b8"))
	Props.scooter(jam, Vector3(16.0, 0, 2.4), PI / 2.0 + 0.3, Color("c0392b"))
	Props.scooter(jam, Vector3(22.0, 0, 0.0), -PI / 2.0, Color("2f9e8f"))
	if with_van:
		Props.van(jam, Vector3(11.0, 0, 1.6), PI / 2.0, Color("eceff4"), "")
	Kit.set_solid(jam, false)   # solid only once it shows up (see weather.gd)
	refs["jam"] = jam

# ---- KR Market, level 1: evening after the rain ----------------------------------------------------------------------
static func _krm_l1(root: Node3D, refs: Dictionary) -> Dictionary:
	var spots: Dictionary = {}
	# Lakshmi: the flower stall right under the flyover, where the plaza meets the flower market
	Props.stall(root, Vector3(-4.0, 0.0, 14.6), 0.0, "flowers", 1)
	spots["flower_seller"] = _spot(Vector3(-4.0, 0.0, 15.2), Vector3(-4.0, 0.0, 9.0))
	# Suresh: vegetable cart against the plaza's north wall, leftovers pushed to the wall drain beside him
	Props.cart(root, Vector3(-9.0, 0.0, -8.1), PI, "veg", 4)
	spots["vegetable_vendor"] = _spot(Vector3(-9.0, 0.0, -9.3), Vector3(-9.0, 0.0, -4.0))
	Props.drain_grate(WorldFx.group(root, refs, "clogged_wall_drain"), Vector3(-12.2, 0.005, -9.3), 1.3, 0.0, true)
	var leftovers := WorldFx.group(root, refs, "leftover_heap_at_drain")
	Props.heap(leftovers, Vector3(-12.0, 0.0, -9.2), 0.75, 70, 7)
	Props.scatter(leftovers, Vector3(-12.0, 0.0, -8.4), Vector2(1.3, 0.7), 14, 3)
	Props.crate_stack(root, Vector3(-6.0, 0.0, -9.0), 0.2, 4, 2)
	# Ravi: the auto stand where the approach street meets the plaza
	Props.auto(root, Vector3(2.6, 0.0, 4.6), PI / 2.0)
	Props.auto(root, Vector3(-0.4, 0.0, 6.6), PI / 2.0 + 0.04, Color("e0a010"))
	spots["auto_driver"] = _spot(Vector3(0.9, 0.0, 3.5), Vector3(0.9, 0.0, 0.0))
	# approach street (Z3): 11 m between facades, a 6.6 m lane, stalls on both sides with autos nose-in, lean-tos against the walls
	var rng3 := RandomNumberGenerator.new()
	rng3.seed = 33
	var extra: Array = []   # things the margin scatter must keep clear of: Vector2(x, z)
	for sx in [23.0, 18.0, 12.5, 8.5]:                       # south side, front to the lane (-Z)
		Props.stall(root, Vector3(sx, 0.0, 3.9), 0.0, ["veg", "fruit", "flowers", "veg"][int(sx) % 4], 5 + int(sx))
		extra.append(Vector2(sx, 3.9))
	for sx in [22.0, 17.5, 13.0, 8.5, 4.0, 0.0]:             # north side, front to the lane (+Z)
		Props.stall(root, Vector3(sx, 0.0, -3.9), PI, ["fruit", "veg", "flowers", "fruit", "veg", "flowers"][int(sx) % 6], 9 + int(sx))
		extra.append(Vector2(sx, -3.9))
	for v in [Vector3(23.0, 0.0, 4.8), Vector3(12.5, 0.0, 4.8)]:
		_bg_vendor(root, v, -1.0, int(v.x) % 6, refs)
	for v in [Vector3(22.0, 0.0, -4.8), Vector3(13.0, 0.0, -4.8), Vector3(4.0, 0.0, -4.8)]:
		_bg_vendor(root, v, 1.0, (int(v.x) + 2) % 6, refs)
	var boss: bool = bool(refs.get("boss_level", false))   # the boss fight keeps the lane clear: no autos, no cart in the road
	if not boss:
		Props.auto(root, Vector3(5.5, 0.0, 1.9), PI, Color("f0b21a"), Color("2f7a4a"))      # nose-in to the south side
		Props.auto(root, Vector3(10.9, 0.0, -1.9), 0.0, Color("e8a817"), Color("2f7a4a"))   # and to the north side
		Props.auto(root, Vector3(15.2, 0.0, 1.9), PI, Color("f0b21a"), Color("2f7a4a"))
		extra.append_array([Vector2(5.5, 1.9), Vector2(10.9, -1.9), Vector2(15.2, 1.9)])
	for lx in [19.75, 15.25, 6.25]:
		KrmBlock.lean_to(root, Vector3(lx, 0.0, -5.4), 0.0, 1.6, rng3)     # north wall: front toward +Z (the lane)
		extra.append(Vector2(lx, -4.4))
	for lx in [20.5, 14.0]:
		KrmBlock.lean_to(root, Vector3(lx, 0.0, 5.4), PI, 1.9, rng3)       # south wall: front toward -Z
		extra.append(Vector2(lx, 4.4))
	Props.van(root, Vector3(-4.6, 0.0, -7.9), PI / 2.0, Color("eceff4"), "")           # a white goods van on the plaza's north side
	Props.tempo(root, Vector3(2.6, 0.0, 17.6), PI / 2.0)                                # a three-wheel goods tempo at the market lane's end
	if not boss:
		Props.cart(root, Vector3(18.2, 0.0, 0.2), 0.3, "cargo", 31)      # a goods carrier with a load, parked in the lane
	Props.scooter(root, Vector3(24.2, 0.0, 3.0), 0.4, Color("2f9e8f"))
	Scatter.street(root, extra, 21)
	# the flower market under the flyover: two rows of stalls, sacks and crates
	for k in 4:
		var sx := -12.0 - k * 8.0
		Props.stall(root, Vector3(sx, 0.0, 14.6), 0.0, "flowers" if k < 3 else "veg", 12 + k)
		_bg_vendor(root, Vector3(sx, 0.0, 15.5), -1.0, 3 + k, refs)
	for k in 2:
		var sx2 := -9.0 - k * 15.0
		Props.stall(root, Vector3(sx2, 0.0, 20.6), PI, "flowers", 20 + k)
		_bg_vendor(root, Vector3(sx2, 0.0, 19.7), 1.0, 5 + k, refs)
	Props.sacks(root, Vector3(-16.0, 0.0, 11.5), 4, 8)
	Props.sacks(root, Vector3(-30.0, 0.0, 11.8), 4, 9)
	Props.crate_stack(root, Vector3(-26.0, 0.0, 12.0), 0.3, 3, 6)
	# plaza clutter, and two flower stalls along the gate wall (they face the plaza, vendors stand against the wall)
	Props.cart(root, Vector3(-7.5, 0.0, 5.0), 0.3, "fruit", 17)
	Props.cart(root, Vector3(-5.0, 0.0, -5.2), -0.4, "veg", 18)
	for sz in [-6.2, 6.2]:
		Props.stall(root, Vector3(-12.1, 0.0, sz), -PI / 2.0, "flowers", 50 + int(sz))
		_bg_vendor(root, Vector3(-13.1, 0.0, sz), 0.0, 3 if sz < 0.0 else 5, refs, 1.0)
	for sp in [Vector3(-3.0, 0.0, 7.6), Vector3(25.2, 0.0, -2.9), Vector3(-26.0, 0.0, 12.6)]:
		KrmWorld.sign_pole(root, sp, ["AUTO STAND", "NO HORN ZONE", "MARKET ENTRY"][int(absf(sp.x)) % 3])
	# yellow-over-green autos parked at the edge of the market, and handcarts with loads
	Props.auto(root, Vector3(-26.0, 0.0, 10.3), PI / 2.0, Color("f0b21a"), Color("2f7a4a"))
	Props.auto(root, Vector3(-34.5, 0.0, 10.4), -PI / 2.0, Color("f0b21a"), Color("2f7a4a"))
	Props.auto(root, Vector3(-41.0, 0.0, 17.5), 0.0, Color("e8a817"), Color("2f7a4a"))
	Props.cart(root, Vector3(-17.0, 0.0, 12.3), 0.15, "cargo", 19)
	Props.cart(root, Vector3(-37.0, 0.0, 12.4), -0.2, "veg", 20)
	Scatter.forecourt(root, spots, 7)
	Scatter.market(root, refs, spots, 11, BG_LOOKS)
	KrmWorld.decals(root, refs, "krm_l1")
	# the hall behind the gate: stalls along both walls, an aisle down the middle
	for k in 3:
		var hx := -22.0 - k * 8.0
		Props.stall(root, Vector3(hx, 0.0, -6.6), PI, "veg", 30 + k)
		_bg_vendor(root, Vector3(hx, 0.0, -7.5), 1.0, k, refs)
		Props.stall(root, Vector3(hx, 0.0, 6.6), 0.0, "fruit", 40 + k)
		_bg_vendor(root, Vector3(hx, 0.0, 7.5), -1.0, k + 3, refs)
	if not boss:
		_jam_krm(root, refs)
		_walkers(root, refs, 7, 11)
	return {"npc_spots": spots, "spawn": Vector3(23.0, 0.0, 0.5), "spawn_face": Vector3(-1, 0, 0)}

# ---- KR Market levels 2 and 3 share the market, gate forecourt and hall with level 1 ----------------------------------------
## Everything that is the same on all KR Market levels: the flower stall under the flyover (`flower_npc` stands behind it),
## the market's two stall rows, the stalls along the gate wall, the hall stalls, signs, walkers, scatter and decals.
static func _krm_shared(root: Node3D, refs: Dictionary, spots: Dictionary, flower_npc: String) -> void:
	Props.stall(root, Vector3(-4.0, 0.0, 14.6), 0.0, "flowers", 1)
	spots[flower_npc] = _spot(Vector3(-4.0, 0.0, 15.2), Vector3(-4.0, 0.0, 9.0))
	for k in 4:
		var sx := -12.0 - k * 8.0
		Props.stall(root, Vector3(sx, 0.0, 14.6), 0.0, "flowers" if k < 3 else "veg", 12 + k)
		_bg_vendor(root, Vector3(sx, 0.0, 15.5), -1.0, 3 + k, refs)
	for k in 2:
		var sx2 := -9.0 - k * 15.0
		Props.stall(root, Vector3(sx2, 0.0, 20.6), PI, "flowers", 20 + k)
		_bg_vendor(root, Vector3(sx2, 0.0, 19.7), 1.0, 5 + k, refs)
	Props.sacks(root, Vector3(-16.0, 0.0, 11.5), 4, 8)
	Props.sacks(root, Vector3(-30.0, 0.0, 11.8), 4, 9)
	Props.crate_stack(root, Vector3(-26.0, 0.0, 12.0), 0.3, 3, 6)
	Props.auto(root, Vector3(-26.0, 0.0, 10.3), PI / 2.0, Color("f0b21a"), Color("2f7a4a"))
	Props.auto(root, Vector3(-34.5, 0.0, 10.4), -PI / 2.0, Color("f0b21a"), Color("2f7a4a"))
	Props.cart(root, Vector3(-17.0, 0.0, 12.3), 0.15, "cargo", 19)
	Props.cart(root, Vector3(-7.5, 0.0, 5.0), 0.3, "fruit", 17)
	for sz in [-6.2, 6.2]:
		Props.stall(root, Vector3(-12.1, 0.0, sz), -PI / 2.0, "flowers", 50 + int(sz))
		_bg_vendor(root, Vector3(-13.1, 0.0, sz), 0.0, 3 if sz < 0.0 else 5, refs, 1.0)
	for k in 3:
		var hx := -22.0 - k * 8.0
		Props.stall(root, Vector3(hx, 0.0, -6.6), PI, "veg", 30 + k)
		_bg_vendor(root, Vector3(hx, 0.0, -7.5), 1.0, k, refs)
		Props.stall(root, Vector3(hx, 0.0, 6.6), 0.0, "fruit", 40 + k)
		_bg_vendor(root, Vector3(hx, 0.0, 7.5), -1.0, k + 3, refs)
	for sp in [Vector3(-3.0, 0.0, 7.6), Vector3(25.2, 0.0, -2.9), Vector3(-26.0, 0.0, 12.6)]:
		KrmWorld.sign_pole(root, sp, ["AUTO STAND", "NO HORN ZONE", "MARKET ENTRY"][int(absf(sp.x)) % 3])
	_walkers(root, refs, 7, 11)

## Scatter, decals: after the level's own props, so they know what to keep clear of.
static func _krm_finish(root: Node3D, refs: Dictionary, spots: Dictionary, extra: Array) -> void:
	Scatter.street(root, extra, 21)
	Scatter.forecourt(root, spots, 7)
	Scatter.market(root, refs, spots, 11, BG_LOOKS)
	KrmWorld.decals(root, refs, "krm_l1")

# ---- KR Market, level 2: the jam that stayed ---------------------------------------------------------------------------
## The painted service lane runs along the north side of the lane; Manjunath's tempo is parked in it, the queue is already standing
## (solid, visible) east of the plaza, and at 75 s the van pulls into the service lane at x 7.5 (weather.gd, `van_z` / `van_stop`).
## The player starts at the west end of the street and walks east toward the queue.
static func _krm_l2(root: Node3D, refs: Dictionary) -> Dictionary:
	var spots: Dictionary = {}
	var extra: Array = []
	for i in 10:   # service lane hatching and its edge line
		Kit.box(root, Vector3(6.0 + i * 1.7, 0.009, -2.55), Vector3(1.1, 0.012, 0.1), Color("f2c230"))
	Kit.box(root, Vector3(13.5, 0.008, -1.75), Vector3(16.0, 0.012, 0.08), Color("f2c230"))
	var lane_label := Kit.label3d(root, Vector3(15.5, 0.02, -2.25), "SERVICE LANE", 60, Color("f2c230"), 0.0, 0.012)
	lane_label.rotation_degrees = Vector3(-90, 0, 0)
	lane_label.double_sided = true
	Props.tempo(WorldFx.group(root, refs, "tempo_in_lane"), Vector3(17.5, 0.0, -2.4), PI / 2.0)   # Manjunath's tempo in the service lane
	spots["tempo_driver"] = _spot(Vector3(20.5, 0.0, -2.7), Vector3(17.5, 0.0, -2.4))   # beside the tempo, clear of the queue that drives in along the lane
	extra.append(Vector2(17.5, -2.4))
	Props.bus_stop(root, Vector3(0.5, 0.0, 6.9), 0.0)                                    # Kavya at the bus stop
	spots["student_shopper"] = _spot(Vector3(0.5, 0.0, 5.6), Vector3(0.5, 0.0, 0.0))
	extra.append(Vector2(0.5, 6.4))
	spots["auto_driver"] = _spot(Vector3(13.0, 0.0, 1.5), Vector3(19.0, 0.0, 0.0))      # Ravi, caught in the queue
	# basement parking, shut, with scooters crowding the pavement instead
	Kit.box(root, Vector3(13.0, 1.5, 5.38), Vector3(4.2, 3.0, 0.12), Color("14110f"))
	Kit.box(root, Vector3(13.0, 2.6, 5.3), Vector3(4.2, 0.8, 0.1), Color("8a3a28"))
	Kit.label3d(root, Vector3(13.0, 2.6, 5.23), "BASEMENT PARKING", 50, Color("ffe6a8"), PI, 0.011)
	var shutter := WorldFx.group(root, refs, "parking_shutter_closed")
	Kit.box(shutter, Vector3(13.0, 1.0, 5.25), Vector3(3.8, 2.0, 0.08), Color("5a5f68"))
	Kit.label3d(shutter, Vector3(13.0, 1.0, 5.17), "CLOSED FOR\nRENOVATION", 30, Color("ffd27a"), PI, 0.011)
	var scoots := WorldFx.group(root, refs, "scooters_on_pavement")
	for i in 5:
		Props.scooter(scoots, Vector3(10.4 + i * 1.1, 0.0, 4.5), PI + (i % 2) * 0.2, [Color("c0392b"), Color("2563b8"), Color("e8e4d6"), Color("2f9e8f"), Color("d8a02a")][i])
	extra.append(Vector2(13.0, 4.5))
	for sx in [23.0, 18.0]:   # south stalls and vendors
		Props.stall(root, Vector3(sx, 0.0, 3.9), 0.0, ["veg", "fruit"][int(sx) % 2], 5 + int(sx))
		extra.append(Vector2(sx, 3.9))
	_bg_vendor(root, Vector3(23.0, 0.0, 4.8), -1.0, 0, refs)
	for sx in [22.0, 4.0, 0.0]:   # north stalls
		Props.stall(root, Vector3(sx, 0.0, -3.9), PI, ["fruit", "veg", "flowers"][int(sx) % 3], 9 + int(sx))
		extra.append(Vector2(sx, -3.9))
	_bg_vendor(root, Vector3(22.0, 0.0, -4.8), 1.0, 1, refs)
	_jam_krm(root, refs, false)
	(refs["jam"] as Node3D).visible = true
	(refs["jam"] as Node3D).position = Vector3.ZERO
	Kit.set_solid(refs["jam"], true)
	_krm_shared(root, refs, spots, "flower_seller")
	_krm_finish(root, refs, spots, extra)
	return {"npc_spots": spots, "spawn": Vector3(3.0, 0.0, 0.5), "spawn_face": Vector3(1, 0, 0)}

# ---- KR Market, level 3: seventy tonnes a day ---------------------------------------------------------------------------
## The heap stands against the north wall of the street with its barrow, bins and a drain; the garbage truck is parked in the lane;
## at 90 s a corner of the heap slumps onto the road (the hidden `spill` group grows) and at 200 s water pools around the heap and drain
## (the small flood box around it rises, `pool_offset`).
static func _krm_l3(root: Node3D, refs: Dictionary) -> Dictionary:
	var spots: Dictionary = {}
	var extra: Array = []
	Props.heap(WorldFx.group(root, refs, "mixed_waste_heap"), Vector3(9.0, 0.0, -4.5), 1.7, 260, 31)
	Props.cart(root, Vector3(6.2, 0.0, -3.9), PI + 0.3, "cargo", 12)
	Props.bin(root, Vector3(12.6, 0.0, -4.9), 0.0, Color("2f8f5f"))
	Props.bin(root, Vector3(13.6, 0.0, -4.9), 0.0, Color("2f6fb0"))
	Props.drain_grate(root, Vector3(10.9, 0.005, -3.0), 1.3, 0.0, true)
	spots["pourakarmika"] = _spot(Vector3(6.9, 0.0, -2.2), Vector3(9.0, 0.0, -4.5))
	extra.append_array([Vector2(9.0, -4.5), Vector2(6.2, -3.9), Vector2(13.1, -4.9)])
	Props.truck(root, Vector3(18.5, 0.0, -2.0), PI / 2.0)                                # the garbage truck, parked in the lane
	spots["truck_driver"] = _spot(Vector3(13.4, 0.0, -1.6), Vector3(18.5, 0.0, -2.0))
	extra.append(Vector2(18.5, -2.0))
	for sx in [23.0, 18.0, 12.5]:   # south stalls: Suresh's vegetable stall first
		Props.stall(root, Vector3(sx, 0.0, 3.9), 0.0, ["veg", "fruit", "fruit"][int(sx) % 3], 5 + int(sx))
		extra.append(Vector2(sx, 3.9))
	spots["vegetable_vendor"] = _spot(Vector3(23.0, 0.0, 4.8), Vector3(23.0, 0.0, 1.5))
	_bg_vendor(root, Vector3(12.5, 0.0, 4.8), -1.0, 4, refs)
	for i in 5:
		Props.sacks(root, Vector3(-1.0 + i * 3.4, 0.0, 4.7), 4, i + 1)                   # sacks stacked along the south side
	var spill := Props.scatter(root, Vector3(9.0, 0.0, -2.4), Vector2(2.8, 1.0), 40, 9)
	spill.visible = false
	refs["spill"] = spill
	refs["heap"] = root
	_krm_shared(root, refs, spots, "flower_trader")
	_krm_finish(root, refs, spots, extra)
	return {"npc_spots": spots, "spawn": Vector3(23.0, 0.0, 0.5), "spawn_face": Vector3(-1, 0, 0)}

# ---- SP Road, level 1: black water ----------------------------------------------------------------------------------------
static func _spr_l1(root: Node3D, refs: Dictionary) -> Dictionary:
	_gate(root, 25.0, "SP ROAD")
	var spots: Dictionary = {}
	var manholes: Array = []
	manholes.append(Props.manhole(root, Vector3(-6.0, 0.0, 1.2)))
	manholes.append(Props.manhole(root, Vector3(4.5, 0.0, -1.2)))
	manholes.append(Props.manhole(root, Vector3(14.0, 0.0, 0.9)))
	refs["manholes"] = manholes
	# the manhole that overflows: a dark, glossy pool that grows from it
	var pool_mat := StandardMaterial3D.new()
	pool_mat.albedo_color = Color(0.03, 0.03, 0.04, 0.9)
	pool_mat.roughness = 0.04
	pool_mat.metallic = 0.3
	pool_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var pool := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 0.02
	cm.radial_segments = 18
	pool.mesh = cm
	pool.material_override = pool_mat
	pool.position = Vector3(4.5, 0.02, -1.2)
	pool.scale = Vector3(0.05, 1.0, 0.05)
	pool.visible = false
	root.add_child(pool)
	refs["pool"] = pool
	# Farida: repair counter with laptops
	Props.stall(root, Vector3(-12.0, 0.12, 6.2), 0.0, "electronics", 41)
	spots["repair_counter"] = _spot(Vector3(-12.0, 0.12, 7.1), Vector3(-12.0, 0, 3.0))
	# Gowramma: tea stall with stools
	Props.stall(root, Vector3(1.0, 0.12, 6.2), 0.0, "tea", 42)
	Props.stool_set(root, Vector3(1.0, 0.12, 4.9), 0.0)
	spots["tea_stall"] = _spot(Vector3(1.0, 0.12, 7.1), Vector3(1.0, 0, 3.0))
	# Manju: handcart with cartons
	Props.cart(root, Vector3(-3.0, 0.12, -5.7), PI, "cargo", 43)
	spots["cart_puller"] = _spot(Vector3(-3.0, 0.12, -7.2), Vector3(-3.0, 0, -3.0))
	# Arjun: wholesaler in front of a stacked shop
	for i in 5:
		Props.crate_stack(root, Vector3(9.0 + i * 0.9, 0.12, -7.0), 0.0, 6, i + 1)
	spots["wholesaler"] = _spot(Vector3(10.0, 0.12, -5.8), Vector3(10.0, 0, -2.0))
	# more shops and crowds
	Props.stall(root, Vector3(12.0, 0.12, 6.2), 0.0, "electronics", 44)
	_bg_vendor(root, Vector3(12.0, 0.12, 7.1), -1.0, 4, refs)
	Props.stall(root, Vector3(-17.0, 0.12, -6.0), PI, "electronics", 45)
	_bg_vendor(root, Vector3(-17.0, 0.12, -7.1), 1.0, 1, refs)
	Props.scooter(root, Vector3(18.0, 0.12, -5.4), 0.2, Color("2563b8"))
	Props.scooter(root, Vector3(19.0, 0.12, -5.6), -0.1, Color("c0392b"))
	_walkers(root, refs, 6, 41)
	return {"npc_spots": spots, "spawn": Vector3(-20.0, 0.0, 0.5), "spawn_face": Vector3(1, 0, 0)}

# ---- CMR IT College, level 1: nine o'clock at the gate ----------------------------------------------------
## The college (wall and gate, built in street.gd) is on the north side, z < 0. The bus stop, shops and
## the broken, bike-blocked footpath are on the south side. A city bus is already stopped in the lane.
## A flat sign board on two posts. `facing_z` is the side the text faces: +1 = towards +z, -1 = towards -z.
static func _board(root: Node3D, pos: Vector3, size: Vector2, facing_z: float, text: String, font_size: int, back: Color, fore: Color) -> Label3D:
	Kit.box(root, Vector3(pos.x - size.x * 0.5 + 0.1, pos.y * 0.5, pos.z), Vector3(0.06, pos.y, 0.06), Color("5a606c"))
	Kit.box(root, Vector3(pos.x + size.x * 0.5 - 0.1, pos.y * 0.5, pos.z), Vector3(0.06, pos.y, 0.06), Color("5a606c"))
	Kit.box(root, pos, Vector3(size.x, size.y, 0.06), back)
	return Kit.label3d(root, Vector3(pos.x, pos.y, pos.z + facing_z * 0.04), text, font_size, fore, 0.0 if facing_z > 0.0 else PI, 0.011)

## An archway over the walkway with the zone name on both faces, so the four areas are easy to tell apart.
static func _arch(root: Node3D, x: float, title: String) -> void:
	for sz in [-1.0, 1.0]:
		Kit.box(root, Vector3(x, 1.7, sz * 7.2), Vector3(0.2, 3.4, 0.2), Color("5a606c"))
	Kit.box(root, Vector3(x, 3.55, 0.0), Vector3(0.3, 0.9, 14.6), Color("23407a"))
	Kit.label3d(root, Vector3(x - 0.17, 3.55, 0.0), title, 54, Color("fff4d9"), -PI / 2.0, 0.012)
	Kit.label3d(root, Vector3(x + 0.17, 3.55, 0.0), title, 54, Color("fff4d9"), PI / 2.0, 0.012)

## A small walk-up station the player can inspect with E: a stand with a glowing screen.
static func _kiosk(root: Node3D, pos: Vector3, facing_z: float, title: String, glow: Color) -> void:
	Kit.box(root, pos + Vector3(0, 0.55, 0), Vector3(0.9, 1.1, 0.5), Color("3b4251"))
	var screen := Kit.box(root, pos + Vector3(0, 1.25, facing_z * 0.1), Vector3(0.8, 0.5, 0.06), glow, 0.0, 0.5, 0.9)
	screen.rotation.x = -0.25 * facing_z
	Kit.label3d(root, pos + Vector3(0, 1.62, facing_z * 0.05), title, 26, Color("fff4d9"), 0.0 if facing_z > 0.0 else PI, 0.008)

## CMR IT College, inside the campus: four zones along one covered walkway.
## academic_corridor (x -22..-10), central_library (-9..2), makerspace_lab (3..13), cafeteria_courtyard (14..24).
static func _cmr_l1(root: Node3D, refs: Dictionary) -> Dictionary:
	var spots: Dictionary = {}
	var stations: Dictionary = {}
	var wood := Pal.WEATHERED_WOOD
	var inner: Dictionary = CmrInterior.story_props(root, refs, "cmr_l1")   # timetable, lecture screen, terminal, lab bench: in their rooms

	# --- academic corridor -------------------------------------------------------------------
	# the one staircase (north side) that every block uses
	for k in 6:
		Kit.box(root, Vector3(-12.0, Street.KERB_H + 0.12 * float(k + 1) * 0.5, -5.6 - 0.28 * float(k)), Vector3(2.6, 0.12 * float(k + 1), 0.28), Pal.LIMEWASH.darkened(0.08))
	Kit.collider(root, Vector3(-12.0, 0.8, -6.3), Vector3(2.6, 1.6, 1.6))
	stations["timetable_board"] = (inner["stations"] as Dictionary)["timetable_board"]
	spots["faculty_advisor"] = _spot(Vector3(-15.0, 0.12, -6.3), Vector3(-15.0, 0, -3.0))
	# noticeboards and a few benches
	for i in 3:
		Kit.box(root, Vector3(-21.0 + i * 1.9, 0.3, 6.8), Vector3(1.4, 0.08, 0.45), wood)
		Kit.box(root, Vector3(-21.0 + i * 1.9, 0.15, 6.8), Vector3(1.3, 0.3, 0.38), Pal.SHUTTER_GREY)

	# --- central library ------------------------------------------------------------------------
	for i in 4:
		var bx := -8.0 + i * 2.2
		Kit.box(root, Vector3(bx, 1.15, -7.35), Vector3(1.8, 2.3, 0.5), wood)
		for row in 4:
			Kit.box(root, Vector3(bx, 0.45 + row * 0.55, -7.08), Vector3(1.7, 0.4, 0.06), Pal.soften([Pal.TOMATO, Pal.TARP_BLUE, Pal.MARIGOLD, Color("5f8f86")][(i + row) % 4]))
	Kit.collider(root, Vector3(-4.0, 1.2, -7.35), Vector3(9.0, 2.4, 0.6))
	for i in 3:
		Kit.cyl(root, Vector3(-7.5 + i * 2.6, 0.5, 6.3), 0.45, 0.07, Pal.LIMEWASH, -1.0, 10)
		Kit.cyl(root, Vector3(-7.5 + i * 2.6, 0.25, 6.3), 0.06, 0.5, Pal.SHUTTER_GREY, -1.0, 6)
		for ang in [0.0, PI]:
			Kit.box(root, Vector3(-7.5 + i * 2.6 + cos(ang) * 0.75, 0.3, 6.3), Vector3(0.4, 0.06, 0.4), Pal.TARP_BLUE)
	stations["library_terminal"] = (inner["stations"] as Dictionary)["library_terminal"]
	spots["librarian"] = _spot(Vector3(-5.8, 0.12, 6.0), Vector3(-5.8, 0, 3.0))
	# new access points: hidden until the plan fixes the network
	var aps := Node3D.new()
	aps.visible = false
	root.add_child(aps)
	for ax in [-7.0, -3.0, 0.5]:
		Kit.box(aps, Vector3(ax, 1.7, 4.2), Vector3(0.07, 3.4, 0.07), Pal.SHUTTER_GREY)
		Kit.cyl(aps, Vector3(ax, 3.4, 4.2), 0.3, 0.09, Color("f2f4f8"), -1.0, 10)
		Kit.cyl(aps, Vector3(ax, 3.33, 4.2), 0.12, 0.05, Color("45e08a"), -1.0, 8, 0.9, 1.4)
	refs["fix_aps"] = aps

	# --- makerspace lab ---------------------------------------------------------------------------
	for i in 3:
		var bx2 := 5.0 + i * 2.6
		Kit.box(root, Vector3(bx2, 0.8, 6.4), Vector3(2.2, 0.08, 1.0), Pal.LIMEWASH.darkened(0.08))
		Kit.box(root, Vector3(bx2, 0.4, 6.4), Vector3(2.0, 0.8, 0.9), Pal.SHUTTER_GREY)
		for pcx in [-0.6, 0.6]:
			Kit.box(root, Vector3(bx2 + pcx, 1.15, 6.3), Vector3(0.55, 0.4, 0.05), Color("9ad7ff"), 0.0, 0.5, 0.8)
	spots["lab_assistant"] = _spot(Vector3(8.0, 0.12, -6.3), Vector3(8.0, 0, -3.0))
	Kit.box(root, Vector3(9.8, 0.55, -7.0), Vector3(1.2, 1.1, 0.8), Pal.LIMEWASH.darkened(0.08))   # table with a 3D printer
	Kit.box(root, Vector3(9.8, 1.35, -7.0), Vector3(0.6, 0.5, 0.6), Pal.FADED_OCHRE)
	stations["lab_power_strip"] = (inner["stations"] as Dictionary)["lab_power_strip"]
	refs["net_warn"] = refs.get("net_warn", [])

	# --- cafeteria courtyard -----------------------------------------------------------------------
	for i in 3:
		var cx := 15.8 + i * 3.6
		Kit.box(root, Vector3(cx, 0.55, -6.9), Vector3(2.6, 1.1, 0.8), wood)
		Kit.box(root, Vector3(cx, 1.12, -6.9), Vector3(2.7, 0.06, 0.9), Pal.LIMEWASH)
		Kit.box(root, Vector3(cx, 2.3, -7.1), Vector3(2.9, 0.1, 1.3), Pal.TOMATO if i == 0 else Pal.SHUTTER_GREY)
	Kit.collider(root, Vector3(19.4, 0.6, -6.9), Vector3(10.6, 1.2, 0.9))
	var opened := Kit.box(root, Vector3(19.4, 2.05, -6.4), Vector3(0.9, 0.22, 0.06), Color("45e08a"), 0.0, 0.5, 1.2)   # a green lamp: the second counter is open
	opened.visible = false
	refs["counter2_open"] = opened
	for i in 4:
		Kit.cyl(root, Vector3(15.5 + i * 1.9, 0.5, 6.0), 0.4, 0.06, Pal.LIMEWASH, -1.0, 8)
		Kit.cyl(root, Vector3(15.5 + i * 1.9, 0.25, 6.0), 0.05, 0.5, Pal.SHUTTER_GREY, -1.0, 6)
	spots["student_coordinator"] = _spot(Vector3(18.0, 0.12, 6.0), Vector3(18.0, 0, 3.0))
	for bx3 in [14.8, 18.0, 21.2]:   # the ordinary bins
		Kit.cyl(root, Vector3(bx3, 0.4, -5.6), 0.28, 0.8, Pal.TARP_BLUE, -1.0, 8)
	# overflowing rubbish (shown by the lunch rush), and sorting bins (shown once the plan fixes lunch)
	var trash := Node3D.new()
	trash.visible = false
	root.add_child(trash)
	var junk: Array[Color] = [Pal.LIMEWASH, Pal.TOMATO, Pal.TARP_BLUE, Pal.MARIGOLD]
	for k in 18:
		Kit.box(trash, Vector3(14.4 + (k % 9) * 0.95, 0.14, -5.1 + float(k % 3) * 0.3), Vector3(0.3, 0.2, 0.26), junk[k % 4], 0.5 * float(k % 5))
	refs["overflow_trash"] = trash
	var sorting := Node3D.new()
	sorting.visible = false
	root.add_child(sorting)
	for k in 4:
		Kit.cyl(sorting, Vector3(15.6 + k * 0.6, 0.45, 5.0), 0.25, 0.9, [Pal.AUTO_GREEN, Pal.TARP_BLUE, Pal.MARIGOLD, Pal.TOMATO][k], -1.0, 8)
	refs["fix_bins"] = sorting
	for i in 4:
		Props.scooter(root, Vector3(-21.0 + i * 1.2, Street.KERB_H, -6.0), 0.2 * float(i % 2), [Pal.TOMATO, Pal.TARP_BLUE, Pal.JASMINE, Color("5f8f86")][i])
	_walkers(root, refs, 6, 61)
	CmrInterior.add_people(root, refs, BG_LOOKS)
	return {"npc_spots": spots, "station_spots": stations, "spawn": Vector3(-20.0, 0.0, 0.5), "spawn_face": Vector3(1, 0, 0)}

## The classroom PC that gets hot: the story happens in the middle classroom and the Purchase desk in the corridor beside it;
## the campus street outside is just the way in (the player starts there).
static func _cmr_l3(root: Node3D, refs: Dictionary) -> Dictionary:
	var spots: Dictionary = {}
	var inner: Dictionary = CmrInterior.story_props(root, refs, "cmr_l3")
	var o: Vector3 = CmrInterior.origin("classrooms")
	spots["prof_anita"] = _spot(o + Vector3(-1.0, 0.0, -5.7), o + Vector3(-1.0, 0.0, -2.0))
	spots["raghu_tech"] = _spot(o + Vector3(1.0, 0.0, -5.7), o + Vector3(1.0, 0.0, -2.0))
	spots["divya_student"] = _spot(o + Vector3(-2.0, 0.0, -0.3), o + Vector3(-2.0, 0.0, -6.0))
	spots["prakash_purchase"] = _spot(o + Vector3(12.2, 0.0, 3.95), o + Vector3(12.2, 0.0, 6.0))
	var stations: Dictionary = inner["stations"]
	CmrInterior.class_students(root, refs, BG_LOOKS)   # a full class in the classroom
	Weather.video_mode(refs, "stutter")                # the video starts out struggling: some hands up, the fan loud
	# daily life on the street outside: a few bikes in the shade and students walking
	var bike_cols: Array[Color] = [Pal.TOMATO, Pal.TARP_BLUE, Pal.JASMINE, Pal.AUTO_GREEN]
	for i in 4:
		Props.scooter(root, Vector3(-21.0 + i * 1.2, Street.KERB_H, -6.0), 0.2 * float(i % 2), bike_cols[i])
	_walkers(root, refs, 6, 93)
	CmrInterior.add_people(root, refs, BG_LOOKS, false)
	return {"npc_spots": spots, "station_spots": stations, "spawn": Vector3(-20.0, 0.0, 0.5), "spawn_face": Vector3(1, 0, 0)}

## Show what the plan fixed on the campus. `met` is the list of requirement ids that were met.
static func show_fixes(level_id: String, refs: Dictionary, met: Array) -> void:
	## Kept for callers that only want the instant version (tests, screenshots): every met need's
	## prop changes at once, no camera sweep. The game itself uses WorldFx.play().
	WorldFx.apply_instant(level_id, refs, met)

## Inside the CMRIT campus at lunch time, in summer: blocks on both sides, a canteen, a hostel tank.
static func _cmr_l2(root: Node3D, refs: Dictionary) -> Dictionary:
	var spots: Dictionary = {}
	# Janaki at the canteen counter (south side)
	spots["canteen_cook"] = _spot(Vector3(9.0, 0.12, 6.7), Vector3(9.0, 0, 3.0))
	Kit.box(root, Vector3(9.0, 0.62, 7.45), Vector3(3.2, 0.9, 0.7), Pal.WEATHERED_WOOD)   # counter
	Kit.box(root, Vector3(9.0, 1.1, 7.45), Vector3(3.3, 0.06, 0.8), Pal.LIMEWASH)
	Kit.box(root, Vector3(9.0, 2.1, 7.2), Vector3(3.6, 0.1, 1.2), Pal.TOMATO)   # awning
	for i in 3:
		Kit.cyl(root, Vector3(7.6 + i * 1.4, 0.5, 6.0), 0.3, 0.06, Pal.LIMEWASH, -1.0, 8)   # tables
		Kit.cyl(root, Vector3(7.6 + i * 1.4, 0.25, 6.0), 0.05, 0.5, Pal.SHUTTER_GREY, -1.0, 6)
	CmrInterior.story_props(root, refs, "cmr_l2")   # the hand-written water notice hangs in the cafeteria
	# Prasad by the borewell pump house (north side)
	spots["maintenance_supervisor"] = _spot(Vector3(-9.0, 0.12, -6.7), Vector3(-9.0, 0, -3.0))
	Kit.box(root, Vector3(-11.8, 1.1, -6.6), Vector3(1.8, 2.2, 1.6), Pal.LIMEWASH.darkened(0.08))   # pump house
	Kit.box(root, Vector3(-11.8, 2.3, -6.6), Vector3(2.0, 0.12, 1.8), Color("6a5a4a"))
	Kit.cyl(root, Vector3(-10.4, 0.5, -6.2), 0.08, 1.0, Color("9aa0ac"), -1.0, 6)
	Kit.collider(root, Vector3(-11.8, 1.1, -6.6), Vector3(1.8, 2.2, 1.6))
	# the hostel tank, overflowing, and Karthik waiting near it (north side)
	Props.water_tank(root, Vector3(-1.0, 0.0, -7.2), false)
	var spill := WorldFx.group(root, refs, "tank_overflow_stream")
	var wet := Kit.cyl(spill, Vector3(-1.0, 0.012, -8.4), 1.1, 0.01, Color("3a6a90"), -1.0, 14, 0.2)
	wet.scale = Vector3(1.0, 1.0, 0.7)
	Kit.box(spill, Vector3(-1.0, 1.9, -8.22), Vector3(0.06, 2.0, 0.02), Color("6fb4e8"), 0.0, 0.2)
	# the canteen's wash-water runs along the pavement into the drain behind the kitchen
	var wash := WorldFx.group(root, refs, "canteen_wash_runoff")
	Kit.box(wash, Vector3(12.6, 0.135, 6.5), Vector3(3.6, 0.012, 0.28), Color("4f6f86"), 0.0, 0.2)
	Kit.box(wash, Vector3(14.6, 0.135, 6.8), Vector3(0.5, 0.012, 0.9), Color("4f6f86"), 0.0, 0.2)
	Props.drain_grate(wash, Vector3(14.6, 0.13, 7.3), 0.9, 0.0, false)
	spots["hostel_student"] = _spot(Vector3(-4.0, 0.12, -6.2), Vector3(-4.0, 0, -3.0))
	# the courtyard drain by the gate end, where the rain goes
	for i in 6:
		Kit.box(root, Vector3(15.0 + i * 0.35, Street.KERB_H + 0.004, -4.4), Vector3(0.12, 0.012, 0.5), Color("14161c"))
	# daily life: students walking, a few bikes parked in the shade
	var bike_cols: Array[Color] = [Pal.TOMATO, Pal.TARP_BLUE, Pal.JASMINE, Color("5f8f86")]
	for i in 4:
		Props.scooter(root, Vector3(-18.0 + i * 1.3, Street.KERB_H, 5.6), PI + 0.2 * float(i % 2), bike_cols[i % bike_cols.size()])
	_walkers(root, refs, 8, 77)
	CmrInterior.add_people(root, refs, BG_LOOKS)
	return {"npc_spots": spots, "spawn": Vector3(-20.0, 0.0, 0.5), "spawn_face": Vector3(1, 0, 0)}
