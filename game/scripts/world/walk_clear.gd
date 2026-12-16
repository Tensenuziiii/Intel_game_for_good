extends RefCounted
## Keeps people out of vehicles and other solid props.
##
## The player cannot walk through a vehicle: it has a collider. The street's walkers, the crowd and the event crowds
## are not physics bodies; they slide along lines and tweens, so they used to cross parked autos, the traffic jam and
## the tanker. This reads the solid boxes the level has built (and where the vehicles that arrive later will stand) and
## gives people three things:
##   free_span / pick_lane   the stretch of a walking line a person can use before it hits a box,
##   push_out                the nearest free spot for someone who would start inside a box,
##   route                   the waypoints that go round the boxes between two points.
## It works on the ground plane (x, z); a box is a rectangle turned by its yaw. Nothing here touches the score.

const BODY := 0.4        ## a walking person's centre keeps this far from a box: body radius and a little air
const MIN_TOP := 0.5     ## lower things (kerbs, floor plates) are stepped over
const MAX_HALF := 30.0   ## wider boxes are the edge of the world
const SWEEP_TO := 45.0   ## vehicles that drive in come along x from beyond the end of the street

static func _rect(c: Vector2, u: Vector2, v: Vector2, hu: float, hv: float) -> Dictionary:
	return {"c": c, "u": u, "v": v, "hu": hu, "hv": hv}

## A box from a collision shape's world transform and its half size ({} if it is low or is the edge of the world).
static func from_shape(xf: Transform3D, half: Vector3) -> Dictionary:
	var sx := xf.basis.x.length()
	var sy := xf.basis.y.length()
	var sz := xf.basis.z.length()
	if xf.origin.y + half.y * sy < MIN_TOP or half.x * sx > MAX_HALF or half.z * sz > MAX_HALF:
		return {}
	var u := Vector2(xf.basis.x.x, xf.basis.x.z)
	var v := Vector2(xf.basis.z.x, xf.basis.z.z)
	if u.length() < 0.001 or v.length() < 0.001:
		return {}
	return _rect(Vector2(xf.origin.x, xf.origin.z), u.normalized(), v.normalized(), half.x * sx, half.z * sz)

## The whole strip a vehicle sweeps while it drives in along x: its final box and everything out to the end of the street.
static func swept(b: Dictionary) -> Dictionary:
	var c: Vector2 = b["c"]
	var u: Vector2 = b["u"]
	var v: Vector2 = b["v"]
	var ex := absf(u.x) * float(b["hu"]) + absf(v.x) * float(b["hv"])
	var ez := absf(u.y) * float(b["hu"]) + absf(v.y) * float(b["hv"])
	var x0 := c.x - ex
	var x1 := maxf(c.x + ex, SWEEP_TO)
	return _rect(Vector2((x0 + x1) * 0.5, c.y), Vector2(1.0, 0.0), Vector2(0.0, 1.0), (x1 - x0) * 0.5, ez)

## The boxes of a prop built under no parent (not in the tree), set down at `pos` with `yaw`, as swept strips.
static func swept_prop(prop: Node3D, pos: Vector3, yaw: float) -> Array:
	var out: Array = []
	var place := Transform3D(Basis(Vector3.UP, yaw), pos)
	for body in prop.find_children("*", "StaticBody3D", true, false):
		for cs in body.get_children():
			if cs is CollisionShape3D and (cs as CollisionShape3D).shape is BoxShape3D:
				var local := Transform3D(Basis.IDENTITY, (body as Node3D).position + (cs as CollisionShape3D).position)
				var b := from_shape(place * local, ((cs as CollisionShape3D).shape as BoxShape3D).size * 0.5)
				if not b.is_empty():
					out.append(swept(b))
	return out

## Every solid box under `root` that a walking person could run into. The traffic jam (hidden and not solid until it
## arrives) counts as the strip it drives in along; `extra` is more boxes, for example from Weather.reserved().
static func collect(root: Node, refs: Dictionary = {}, extra: Array = []) -> Array:
	var out: Array = []
	var jam: Node = refs.get("jam")
	if jam != null and not is_instance_valid(jam):
		jam = null
	for body in root.find_children("*", "StaticBody3D", true, false):
		if jam != null and jam.is_ancestor_of(body):
			continue
		for cs in body.get_children():
			if cs is CollisionShape3D and (cs as CollisionShape3D).shape is BoxShape3D:
				var c := cs as CollisionShape3D
				if c.disabled or not c.is_visible_in_tree():
					continue
				var b := from_shape(c.global_transform, (c.shape as BoxShape3D).size * 0.5)
				if not b.is_empty():
					out.append(b)
	if jam != null:
		var dx := float(refs.get("jam_to", 0.0)) - (jam as Node3D).position.x
		for body in jam.find_children("*", "StaticBody3D", true, false):
			for cs in body.get_children():
				if cs is CollisionShape3D and (cs as CollisionShape3D).shape is BoxShape3D:
					var xf: Transform3D = (cs as CollisionShape3D).global_transform
					xf.origin.x += dx
					var b := from_shape(xf, ((cs as CollisionShape3D).shape as BoxShape3D).size * 0.5)
					if not b.is_empty():
						out.append(swept(b))
	out.append_array(extra)
	return out

# ---- points ---------------------------------------------------------------------------------------
static func _in(b: Dictionary, p: Vector2, m: float) -> bool:
	var d: Vector2 = p - (b["c"] as Vector2)
	return absf(d.dot(b["u"])) < float(b["hu"]) + m and absf(d.dot(b["v"])) < float(b["hv"]) + m

static func inside(boxes: Array, p: Vector2, margin: float = BODY) -> bool:
	for b in boxes:
		if _in(b, p, margin):
			return true
	return false

## The nearest spot outside every box (stays where it is if it already is).
static func push_out(boxes: Array, p: Vector2, margin: float = BODY) -> Vector2:
	for _i in 6:
		var moved := false
		for b in boxes:
			if _in(b, p, margin):
				var d: Vector2 = p - (b["c"] as Vector2)
				var su := d.dot(b["u"])
				var sv := d.dot(b["v"])
				var pu := float(b["hu"]) + margin - absf(su)
				var pv := float(b["hv"]) + margin - absf(sv)
				if pu < pv:
					p += (b["u"] as Vector2) * (1.0 if su >= 0.0 else -1.0) * (pu + 0.02)
				else:
					p += (b["v"] as Vector2) * (1.0 if sv >= 0.0 else -1.0) * (pv + 0.02)
				moved = true
		if not moved:
			break
	return p

# ---- walking lines --------------------------------------------------------------------------------
## The x range where the line z = `z` passes through box `b` grown by `m` (Vector2(INF, -INF) if it misses).
static func blocked_x(b: Dictionary, z: float, m: float) -> Vector2:
	var c: Vector2 = b["c"]
	var u: Vector2 = b["u"]
	var v: Vector2 = b["v"]
	var lo := -INF
	var hi := INF
	var dz := z - c.y
	for k in 2:
		var ax: Vector2 = u if k == 0 else v
		var half := (float(b["hu"]) if k == 0 else float(b["hv"])) + m
		# s(x) = (x - c.x) * ax.x + dz * ax.y must stay within +-half
		var base := dz * ax.y
		if absf(ax.x) < 0.000001:
			if absf(base) > half:
				return Vector2(INF, -INF)
		else:
			var a := c.x + (-half - base) / ax.x
			var e := c.x + (half - base) / ax.x
			lo = maxf(lo, minf(a, e))
			hi = minf(hi, maxf(a, e))
	if lo >= hi:
		return Vector2(INF, -INF)
	return Vector2(lo, hi)

## The stretch of the line z = `z`, inside x0..x1, that a person can walk: the one holding `near_x`, or the longest
## if `near_x` is blocked. Vector2(lo, hi); hi <= lo when nothing is free.
static func free_span(boxes: Array, z: float, x0: float, x1: float, near_x: float, margin: float = BODY) -> Vector2:
	var cuts: Array = []
	for b in boxes:
		var iv := blocked_x(b, z, margin)
		if iv.x < iv.y and iv.y > x0 and iv.x < x1:
			cuts.append(iv)
	cuts.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.x < q.x)
	var spans: Array = []
	var cur := x0
	for iv in cuts:
		if iv.x > cur:
			spans.append(Vector2(cur, iv.x))
		cur = maxf(cur, iv.y)
	if cur < x1:
		spans.append(Vector2(cur, x1))
	if spans.is_empty():
		return Vector2(near_x, near_x)
	var best: Vector2 = spans[0]
	for s in spans:
		if near_x >= s.x and near_x <= s.y:
			return s
		if s.y - s.x > best.y - best.x:
			best = s
	return best

## The best line inside the lane x0..x1 x z0..z1 for someone starting near `px`: {z, lo, hi, full} or {} if no line
## has `min_len` metres free. `full` means nothing cuts the lane, so the walker may wrap round at its ends as before.
static func pick_lane(boxes: Array, x0: float, x1: float, z0: float, z1: float, px: float, z_pref: float, min_len: float, margin: float = BODY) -> Dictionary:
	var best: Dictionary = {}
	var best_score := -INF
	var steps := 8 if z1 - z0 > 0.05 else 0
	for k in steps + 1:
		var z := z_pref if steps == 0 else lerpf(z0, z1, float(k) / float(steps))
		var sp := free_span(boxes, z, x0, x1, px, margin)
		var len := sp.y - sp.x
		if len < min_len:
			continue
		var score := len - 0.5 * absf(z - z_pref) + (2.0 if px >= sp.x and px <= sp.y else 0.0)
		if score > best_score:
			best_score = score
			best = {"z": z, "lo": sp.x, "hi": sp.y, "full": sp.x <= x0 + 0.001 and sp.y >= x1 - 0.001}
	return best

# ---- routes ---------------------------------------------------------------------------------------
## Where the segment a -> e first enters box `b` grown by `m`, as a fraction of its length (-1 if it never does).
static func _seg_hit(b: Dictionary, a: Vector2, e: Vector2, m: float) -> float:
	var c: Vector2 = b["c"]
	var u: Vector2 = b["u"]
	var v: Vector2 = b["v"]
	var a0 := Vector2((a - c).dot(u), (a - c).dot(v))
	var d := Vector2((e - c).dot(u), (e - c).dot(v)) - a0
	var t0 := 0.0
	var t1 := 1.0
	for k in 2:
		var half := (float(b["hu"]) if k == 0 else float(b["hv"])) + m
		var p0: float = a0.x if k == 0 else a0.y
		var dk: float = d.x if k == 0 else d.y
		if absf(dk) < 0.000001:
			if p0 < -half or p0 > half:
				return -1.0
		else:
			var ta := (-half - p0) / dk
			var tb := (half - p0) / dk
			t0 = maxf(t0, minf(ta, tb))
			t1 = minf(t1, maxf(ta, tb))
			if t0 > t1:
				return -1.0
	return t0

static func _first_hit(boxes: Array, a: Vector2, e: Vector2, m: float) -> Dictionary:
	var best := {}
	var best_t := INF
	for b in boxes:
		if _in(b, a, m):
			continue      # already standing in it: the caller has to push the start out
		var t := _seg_hit(b, a, e, m)
		if t >= 0.0 and t < best_t:
			best_t = t
			best = b
	return best

static func _path_len(a: Vector2, pts: Array) -> float:
	var total := 0.0
	var p := a
	for q in pts:
		total += p.distance_to(q)
		p = q
	return total

## Waypoints from `a` (not included) to `b` (the last one) that go round the boxes in between: the straight line if
## nothing is in the way, otherwise round the corners of the box in the way, the shorter side. If no way round is found
## it is the straight line.
static func route(boxes: Array, a: Vector2, b: Vector2, margin: float = BODY) -> Array:
	var near: Array = []                     # only boxes near the line matter: keeps this cheap
	var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(8.0, 8.0)
	var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(8.0, 8.0)
	for bx in boxes:
		var c: Vector2 = bx["c"]
		if c.x >= lo.x and c.x <= hi.x and c.y >= lo.y and c.y <= hi.y:
			near.append(bx)
	return _route(near, a, b, margin, 0)["path"]

static func _route(boxes: Array, a: Vector2, b: Vector2, m: float, depth: int) -> Dictionary:
	var hit := _first_hit(boxes, a, b, m)
	if hit.is_empty():
		return {"path": [b], "ok": true}
	var best := {"path": [b], "ok": false}
	if depth >= 3:
		return best
	var best_len := INF
	var c: Vector2 = hit["c"]
	var u: Vector2 = hit["u"]
	var v: Vector2 = hit["v"]
	var hu := float(hit["hu"]) + m + 0.15
	var hv := float(hit["hv"]) + m + 0.15
	for su in [-1.0, 1.0]:
		for sv in [-1.0, 1.0]:
			var corner: Vector2 = c + u * hu * su + v * hv * sv
			if a.distance_to(corner) < 0.05 or b.distance_to(corner) < 0.05 or inside(boxes, corner, m - 0.05):
				continue
			var first := _route(boxes, a, corner, m, depth + 1)
			if not bool(first["ok"]):
				continue
			var second := _route(boxes, corner, b, m, depth + 1)
			if not bool(second["ok"]):
				continue
			var path: Array = (first["path"] as Array).duplicate()
			path.append_array(second["path"])
			var len := _path_len(a, path)
			if len < best_len:
				best_len = len
				best = {"path": path, "ok": true}
	return best
