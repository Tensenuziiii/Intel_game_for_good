extends RefCounted
## The Hint button (H key): tells the player the NEXT STEP, never the answer.
## It only uses what the player could already find out: who they haven't talked to,
## the event clock, the notebook, and the planning board. It never names the cause,
## a clue's content, a card or a zone.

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
