extends RefCounted
## The ward meeting's scoring (Field Days): which evidence the player pointed to, and how good it is. Plain code, the same
## offline and online. The AI only words the members' reactions; it never decides any of this.
##
##   strong   the answer cites a clue the question expects, and that clue is confirmed   -> full marks for the question
##   weak     it cites an expected clue that was only heard once                          -> 60%
##   hearsay  it cites any rumour (the room catches it, even beside good evidence)       -> nothing
##   none     it cites nothing, or nothing that bears on the question                    -> nothing
## The meeting is worth 100 in all, split evenly between the members.

const MAX_POINTS := 100
const MAX_CITED := 2
const WEAK_SHARE := 0.6

## evidence: an Evidence instance (clue states). Returns {"verdict", "share"}.
static func verdict(member: Dictionary, cited: Array, evidence) -> Dictionary:
	var picked: Array = cited.slice(0, MAX_CITED)
	for c in picked:
		if evidence.state(str(c)) == "rumour":
			return {"verdict": "hearsay", "share": 0.0}
	var expects: Array = member.get("expects", [])
	var best := "none"
	for c in picked:
		if str(c) in expects:
			var st: String = evidence.state(str(c))
			if st == "confirmed":
				return {"verdict": "strong", "share": 1.0}
			if st == "heard":
				best = "weak"
	if best == "weak":
		return {"verdict": "weak", "share": WEAK_SHARE}
	return {"verdict": "none", "share": 0.0}

## shares: one 0..1 share per member, in order. Returns the meeting's points (0 to 100).
static func points(shares: Array) -> int:
	if shares.is_empty():
		return 0
	var total := 0.0
	for s in shares:
		total += float(s)
	return int(round(float(MAX_POINTS) * total / float(shares.size())))
