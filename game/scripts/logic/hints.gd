extends RefCounted
## The Hint button (H key): tells the player the NEXT STEP, never the answer.
## It only uses what the player could already find out: who they haven't talked to,
## the event clock, the notebook, and the planning board. It never names the cause,
## a clue's content, a card or a zone.

const FieldDaysLogic := preload("res://scripts/logic/field_days.gd")

## The clues the player still needs: every plain required clue not held, plus, for each `required_any_of` group where
## nothing is held yet, all members of that group (the player needs just one of them).
static func missing_clues(level: Dictionary, clues_found: Array) -> Array:
	var out: Array = []
	var diag: Dictionary = level.get("diagnosis", {})
	for c in diag.get("required_clues", []):
		if not (str(c) in clues_found):
			out.append(str(c))
	for group in diag.get("required_any_of", []):
		var held := false
		for c2 in group:
			if str(c2) in clues_found:
				held = true
		if not held:
			for c3 in group:
				out.append(str(c3))
	return out

static func next_hint(level: Dictionary, talked: Dictionary, clues_found: Array, events: Array,
		elapsed: float, diagnosed: bool, attempts: int, best: int) -> String:
	var required: Array = missing_clues(level, clues_found)   # what is still needed (one clue per either/or group)
	if not diagnosed:
		# 1. someone you haven't talked to yet
		for npc in level.get("npcs", []):
			if not bool(talked.get(str(npc.get("id", "")), false)):
				return "Talk to %s. Walk up to people with an orange dot above their head and press E." % str(npc.get("name", "someone"))
		# 2. someone who still knows a clue you need
		for npc in level.get("npcs", []):
			for shard in npc.get("knowledge_shards", []):
				var c := str(shard.get("reveals_clue", ""))
				if c != "" and c in required and not (c in clues_found):
					return "%s knows more. Go back and ask about their day, or what has changed lately." % str(npc.get("name", "Someone"))
		# 2b. something to inspect (a board, a screen, a bench), not only people
		for st in level.get("stations", []):
			var sc2 := str(st.get("reveals_clue", ""))
			if sc2 != "" and sc2 in required and not (sc2 in clues_found):
				return "Not every clue is something someone says. Look for a teal dot above a board or a screen, walk up to it and press E."
		# 3. something that is still going to happen on the street
		for ev in events:
			var ec := str(ev.get("clue", ""))
			if not bool(ev.get("fired", false)) and ec != "" and not (ec in clues_found):
				var secs := maxi(1, int(ceil(float(ev.get("at", 0.0)) - elapsed)))
				if str(ev.get("room", "")) != "":
					if secs > 1:
						return "Something is going to happen indoors, in about %d seconds. Be in the room where the work is being done." % secs
					return "It is time. Be in the room where the problem shows, and keep watching."
				return "Keep watching the street. Something will happen in about %d seconds." % secs
		# 4. ready to name the problem
		var have_all: bool = required.is_empty()
		if have_all:
			return "You have all the clues you need. Open your notebook (N) and name the real problem."
		return "Look around and talk to people again. Not every clue is something someone says."
	# planning the fix
	var sc: Dictionary = level.get("scoring", {})
	var max_points := int(sc.get("x", 0)) + int(sc.get("y", 0)) + int(sc.get("z", 0))
	if attempts == 0:
		return "Fix the cause, not what it causes. Each clue points to a place that needs one card. You don't have to spend all your money."
	if best < max_points:
		return "Check which needs say MISSED on the results screen. A card can be right but in the wrong place."
	return "You have the full score here. Go back to the map for the next level."

# ---- Field Days -----------------------------------------------------------------------------------------------------
## The hint in the Field Days flow. It says WHERE or WHEN to be, never who holds a clue and never what a clue says.
## `talked` is {npc id: true}; `fired` is {event id: true}.
static func field_days_hint(level: Dictionary, clock, talked: Dictionary, clues_found: Array, fired: Dictionary,
		diagnosed: bool, attempts: int, best: int, guarded: Array = [], patterns: Array = []) -> String:
	if diagnosed:
		if attempts == 0 and "pattern_relief_fades" in patterns:
			return "You have learned that relief which fades by evening is a symptom fix. Before you place a card, ask what it does at six o'clock, and then check the stress test."
		return next_hint(level, talked, clues_found, [], 0.0, true, attempts, best)
	var missing: Array = missing_clues(level, clues_found)   # plain required clues, and any-of groups that have nothing yet
	if missing.is_empty():
		return "You have all the clues you need. Open your notebook (N) and name the real problem."
	var npcs: Array = level.get("npcs", [])
	# 0. (urgent: the aftermath only lasts a little while) an event that already happened while you were away
	for ev in level.get("events", []):
		var ec := str(ev.get("reveals_clue", ""))
		if ec != "" and ec in missing and bool(fired.get(str(ev.get("id", "")), false)):
			return "Something happened on the street while you were away. Go back to where it happened and look around."
	# 1. someone here now who has not talked to you yet
	for npc in npcs:
		var id := str((npc as Dictionary).get("id", ""))
		if not bool(talked.get(id, false)) and _present(npc, clock, clock.index()):
			return "Someone here has not talked to you yet. Look for an orange dot above their head and press E."
	# 1b. someone you have met is holding something back
	if not guarded.is_empty():
		return "Someone is holding something back. Be polite and patient, come back another day, or show them something you have found."
	# 2. someone you have met, here now, who still knows something you need
	for npc in npcs:
		var id2 := str((npc as Dictionary).get("id", ""))
		if _present(npc, clock, clock.index()) and _knows_missing(npc, missing, fired):
			return "Someone you have already spoken to knows more. Ask about their day, or what has changed lately."
	# 3. something to inspect
	for st in level.get("stations", []):
		var sc := str(st.get("reveals_clue", ""))
		if sc != "" and sc in missing:
			return "Not every clue is something someone says. Look for a teal dot above a board or a screen, walk up to it and press E."
	# 5. someone who is not here now but will be later
	for k in range(clock.index() + 1, clock.total_slots()):
		for npc in npcs:
			var id3 := str((npc as Dictionary).get("id", ""))
			var needs := not bool(talked.get(id3, false)) or _knows_missing(npc, missing, fired)
			if needs and not _present(npc, clock, clock.index()) and _present(npc, clock, k):
				return "Not everyone is here all day. Someone you still need to hear from is about in the %s." % FieldDaysLogic.SLOTS[k % 3]
	# 6. an event that has not happened yet
	for ev2 in level.get("events", []):
		var ec2 := str(ev2.get("reveals_clue", ""))
		if ec2 != "" and ec2 in missing and not bool(fired.get(str(ev2.get("id", "")), false)) and ev2.has("slot"):
			return "Things happen on the street at set times of day. Be out on the street in the %s." % str(ev2["slot"])
	return "Look around, and talk to people again in a different part of the day. Not every clue is something someone says."

static func _present(npc: Dictionary, clock, index: int) -> bool:
	var sched: Dictionary = npc.get("schedule", {})
	if sched.is_empty():
		return true
	var probe := FieldDaysLogic.new()
	probe.days = clock.days
	probe.units_per_slot = clock.units_per_slot
	probe.day = index / 3 + 1
	probe.slot = index % 3
	return not probe.is_absent(sched)

static func _knows_missing(npc: Dictionary, missing: Array, fired: Dictionary = {}) -> bool:
	for shard in npc.get("knowledge_shards", []):
		var ae := str(shard.get("after_event", ""))
		if ae != "" and not bool(fired.get(ae, false)):
			continue   # they will only know this once the event has happened
		var c := str(shard.get("reveals_clue", ""))
		if c != "" and c in missing:
			return true
	return false
