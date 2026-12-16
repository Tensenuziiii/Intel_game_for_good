extends RefCounted
## What the player knows, and how well they know it.
##
## A clue is *heard* with one source, *confirmed* when it was seen with your own eyes or two independent sources
## say it, and a *rumour* when a source is marked wrong. The evidence board checks the player's cause-and-effect
## links a few at a time and says only how many are right, so guessing one link at a time does not work.

const UNKNOWN := "unknown"
const HEARD := "heard"
const CONFIRMED := "confirmed"
const RUMOUR := "rumour"

var _clues: Dictionary = {}     # id -> {"sources": Array[String], "seen": bool, "rumour": bool}
var checks_used := 0
var rumour_links := 0         # how many times the player drew a link that uses a rumour (never part of the true chain)
var max_checks := 6
var batch_size := 3

func setup(cfg: Dictionary) -> void:
	_clues.clear()
	checks_used = 0
	rumour_links = 0
	max_checks = int(cfg.get("max_checks", 6))

## Record that the player learned a clue from `source` (a citizen or station id). `seen` is true for things
## the player saw happen. Returns true if the clue was new or its state improved.
func add(clue_id: String, source: String, seen: bool = false) -> bool:
	var before := state(clue_id)
	if not _clues.has(clue_id):
		_clues[clue_id] = {"sources": [], "seen": false, "rumour": false}
	var c: Dictionary = _clues[clue_id]
	if source != "" and not (source in c["sources"]):
		c["sources"].append(source)
	if seen:
		c["seen"] = true
	return state(clue_id) != before

func mark_rumour(clue_id: String) -> void:
	if _clues.has(clue_id):
		(_clues[clue_id] as Dictionary)["rumour"] = true

func has(clue_id: String) -> bool:
	return _clues.has(clue_id)

func state(clue_id: String) -> String:
	if not _clues.has(clue_id):
		return UNKNOWN
	var c: Dictionary = _clues[clue_id]
	if bool(c["rumour"]):
		return RUMOUR
	if bool(c["seen"]) or (c["sources"] as Array).size() >= 2:
		return CONFIRMED
	return HEARD

func sources(clue_id: String) -> Array:
	return (_clues[clue_id]["sources"] as Array).duplicate() if _clues.has(clue_id) else []

func confirmed_ids() -> Array:
	var out: Array = []
	for id in _clues.keys():
		if state(str(id)) == CONFIRMED:
			out.append(id)
	return out

## Give the player more checks (a new day, or a new clue after the first check).
func grant(n: int) -> void:
	max_checks += maxi(0, n)

## The player drew a link on the board. Counts it if it leans on a rumour.
func note_link(from_id: String, to_id: String) -> void:
	if state(from_id) == RUMOUR or state(to_id) == RUMOUR:
		rumour_links += 1

func checks_left() -> int:
	return maxi(0, max_checks - checks_used)

## Check a batch of the player's links against the true links. `player` and `truth` are Arrays of
## {"from", "to"}. Takes at most `batch_size` links, spends one check, and reports only counts.
## Links that use a clue the player does not have, or a rumour, are always wrong.
## Returns {"ok": bool, "checked": int, "right": int, "complete": bool, "checks_left": int}.
func check_links(player: Array, truth: Array) -> Dictionary:
	if checks_left() <= 0 or player.is_empty():
		return {"ok": false, "checked": 0, "right": 0, "complete": false, "checks_left": checks_left()}
	checks_used += 1
	var truth_keys: Dictionary = {}
	for t in truth:
		truth_keys[_key(t)] = true
	var right := 0
	var checked := mini(player.size(), batch_size)
	for i in checked:
		var l: Dictionary = player[i]
		if state(str(l["from"])) in [UNKNOWN, RUMOUR] or state(str(l["to"])) in [UNKNOWN, RUMOUR]:
			continue
		if truth_keys.has(_key(l)):
			right += 1
	var complete := _same_set(player, truth)
	return {"ok": true, "checked": checked, "right": right, "complete": complete, "checks_left": checks_left()}

func _key(l: Dictionary) -> String:
	return "%s>%s" % [str(l["from"]), str(l["to"])]

func _same_set(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	var keys: Dictionary = {}
	for t in b:
		keys[_key(t)] = true
	for l in a:
		if not keys.has(_key(l)):
			return false
		if state(str(l["from"])) in [UNKNOWN, RUMOUR] or state(str(l["to"])) in [UNKNOWN, RUMOUR]:
			return false
	return true
