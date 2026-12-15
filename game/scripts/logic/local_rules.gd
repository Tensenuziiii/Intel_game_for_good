extends RefCounted
## What the game does by itself when the AI service is down, slow or switched off.
## Mirrors ai/cityai/rules.py and the scripted citizens, so the level is finishable offline.
## Points are plain code, never a language model.

const GREETINGS: Array[String] = [
	"hi", "hello", "hey", "hii", "hiii", "namaste", "namaskara", "vanakkam", "good", "morning",
	"afternoon", "evening", "thanks", "thank", "you", "bye", "goodbye", "see", "later", "ok",
	"okay", "cool", "nice", "fine", "yes", "no", "hmm", "sure", "alright", "how", "are", "what's",
	"up", "whats", "sup",
]

static func points_for(met_count: int, scoring: Dictionary) -> int:
	var x: int = int(scoring.get("x", 0))
	var y: int = int(scoring.get("y", 0))
	var z: int = int(scoring.get("z", 0))
	var table: Array[int] = [0, x, x + y, x + y + z]
	return table[clampi(met_count, 0, 3)]

## Score a plan against the level's requirements. Same shape as POST /solution/evaluate.
static func evaluate(level: Dictionary, placements: Array) -> Dictionary:
	var sol: Dictionary = level.get("solution", {})
	var cards: Dictionary = {}
	for c in sol.get("cards", []):
		cards[c["id"]] = c
	var zones: Array = sol.get("zones", [])
	var problems: Array[String] = []
	var cost := 0
	var placed_pairs: Dictionary = {}
	var placed_cards: Dictionary = {}
	for p in placements:
		var card_id: String = str(p.get("card", ""))
		var zone_id: String = str(p.get("zone", ""))
		if not cards.has(card_id):
			problems.append("Unknown card: %s" % card_id)
		else:
			cost += int(cards[card_id].get("cost", 0))
		if not (zone_id in zones):
			problems.append("Unknown zone: %s" % zone_id)
		placed_pairs[card_id + "|" + zone_id] = true
		placed_cards[card_id] = true
	var budget: int = int(sol.get("budget", 0))
	if cost > budget:
		problems.append("Over budget: %d spent, %d available" % [cost, budget])

	var reqs: Array = []
	var met_count := 0
	var near := 0
	for r in sol.get("requirements", []):
		var rule: Dictionary = r.get("rule", {})
		var rc: String = str(rule.get("card", ""))
		var rz: String = str(rule.get("zone", ""))
		var met: bool = placed_pairs.has(rc + "|" + rz)
		var why := "Nothing in your plan covers this yet."
		if met:
			why = "Your plan covers this."
			met_count += 1
		elif placed_cards.has(rc):
			why = "Part of your plan points at this, but not in the place that needs it."
			near += 1
		reqs.append({"id": r.get("id", ""), "text": r.get("text", ""), "met": met, "why": why})

	var decoy_used := false
	for card_id in placed_cards.keys():
		if cards.has(card_id) and bool(cards[card_id].get("decoy", false)):
			decoy_used = true
	var valid := problems.is_empty()
	var points := points_for(met_count, level.get("scoring", {})) if valid else 0
	return {
		"valid": valid,
		"problems": problems,
		"requirements": reqs,
		"met_count": met_count,
		"points": points,
		"feedback": _feedback(valid, met_count, near, decoy_used),
		"latency_ms": 0,
		"source": "local",
		"cost": cost,
		"decoy_used": decoy_used,
	}

static func _feedback(valid: bool, met: int, near: int, decoy: bool) -> String:
	if not valid:
		return "That plan can't go ahead as it stands. Check the budget and try again."
	var s := ""
	match met:
		0: s = "None of this reaches what the people here actually need. Think about what your clues have in common."
		1: s = "A real start. Two things this place needs are still open."
		2: s = "You are most of the way there. One thing this place needs is still not covered."
		_: s = "You found the cause and your plan covers every need here."
	if near > 0 and met < 3:
		s += " Where a card goes matters as much as which card it is."
	if decoy:
		s += " Some of what you spent didn't help with the cause."
	return s

# ---- scripted citizens -------------------------------------------------------------------
static func is_small_talk(text: String) -> bool:
	var words: PackedStringArray = text.to_lower().replace("?", " ").replace("!", " ").replace(",", " ").replace(".", " ").split(" ", false)
	if words.size() == 0 or words.size() > 4:
		return false
	var any_greeting := false
	for w in words:
		if w in GREETINGS:
			any_greeting = true
		else:
			return false
	return any_greeting

## Said when the player shows a clue the citizen has no reaction to. Same lines as
## ai/cityai/npc.py NO_REACTION_LINES (a pytest keeps the two in step).
const NO_REACTION_LINES: Array[String] = [
	"I don't see what that has to do with me. Ask me about what I know.",
	"Hmm. That is not something I can say much about. What else do you want to ask?",
	"I cannot tell you anything about that. Ask me about my own day.",
]

## Cross-examination, offline: the citizen's written reaction to a clue the player holds. The link clue
## comes from the level file, exactly like the AI service does it.
static func presented_chat(npc: Dictionary, clues_found: Array, history: Array, presented: String) -> Dictionary:
	for r in npc.get("clue_reactions", []):
		if str((r as Dictionary).get("when_presented", "")) == presented:
			var link: String = str(r.get("reveals_clue", ""))
			var rev: Array = [link] if link != "" and not (link in clues_found) else []
			return {"reply": str(r["says"]), "reveals_clues": rev, "source": "scripted", "latency_ms": 0, "presented_matched": true}
	return {"reply": NO_REACTION_LINES[(history.size() / 2) % NO_REACTION_LINES.size()], "reveals_clues": [],
		"source": "scripted", "latency_ms": 0, "presented_matched": false}

## Same idea as the real service's scripted reply: a real question gets the next fact the
## player has not heard yet, otherwise the citizen's lines take turns.
static func scripted_chat(npc: Dictionary, clues_found: Array, history: Array, player_text: String) -> Dictionary:
	if not is_small_talk(player_text):
		for shard in npc.get("knowledge_shards", []):
			var clue: String = str(shard.get("reveals_clue", ""))
			if clue != "" and not (clue in clues_found):
				return {"reply": shard["text"], "reveals_clues": [clue], "source": "scripted", "latency_ms": 0}
		# Nothing new to reveal: share colour (shards without a clue) before repeating lines.
		var colour: Array = []
		for shard in npc.get("knowledge_shards", []):
			if str(shard.get("reveals_clue", "")) == "":
				colour.append(shard["text"])
		if colour.size() > 0:
			return {"reply": colour[(history.size() / 2) % colour.size()], "reveals_clues": [], "source": "scripted", "latency_ms": 0}
	# "hi" / "hello" gets a greeting back, never the sales pitch they opened with.
	var greetings: Array = npc.get("greetings", [])
	if is_small_talk(player_text) and greetings.size() > 0:
		return {"reply": greetings[(history.size() / 2) % greetings.size()], "reveals_clues": [], "source": "scripted", "latency_ms": 0}
	var lines: Array = npc.get("scripted_lines", ["..."])
	# The first "hi" gets the citizen's opening line; after that the lines take turns.
	var turn := 0 if (is_small_talk(player_text) and history.is_empty()) else (history.size() / 2) % lines.size()
	return {"reply": lines[turn], "reveals_clues": [], "source": "scripted", "latency_ms": 0}

## What a citizen should push back on when this card is put in this zone. Same rule as
## cityai.rules.counter_argument_kind (tests check the two agree):
##   "decoy"       the card is a decoy
##   "wrong_zone"  a card some requirement needs, but this zone is not where it counts
##   ""            right place, or an unknown card or zone
static func counter_argument_kind(level: Dictionary, card_id: String, zone_id: String) -> String:
	var sol: Dictionary = level.get("solution", {})
	var card: Dictionary = {}
	for c in sol.get("cards", []):
		if str(c.get("id", "")) == card_id:
			card = c
	if card.is_empty() or not (zone_id in sol.get("zones", [])):
		return ""
	if bool(card.get("decoy", false)):
		return "decoy"
	var needed := false
	for r in sol.get("requirements", []):
		var rule: Dictionary = r.get("rule", {})
		if str(rule.get("card", "")) == card_id:
			needed = true
			if str(rule.get("zone", "")) == zone_id:
				return ""
	return "wrong_zone" if needed else ""

## The written one-line reaction: {"kind", "npc_id", "npc_name", "says"}, or {} when nobody objects.
## Used when the AI service is off, and shown at once while the AI rewords it. Never touches points.
static func counter_argument(level: Dictionary, card_id: String, zone_id: String) -> Dictionary:
	var kind := counter_argument_kind(level, card_id, zone_id)
	if kind == "":
		return {}
	for e in level.get("solution", {}).get("counter_arguments", []):
		if str(e.get("kind", "")) == kind and str(e.get("card", "")) == card_id:
			var name := str(e.get("npc_id", ""))
			for n in level.get("npcs", []):
				if str(n.get("id", "")) == name:
					name = str(n.get("name", name))
			return {"kind": kind, "npc_id": str(e.get("npc_id", "")), "npc_name": name, "says": str(e.get("says", ""))}
	return {}
