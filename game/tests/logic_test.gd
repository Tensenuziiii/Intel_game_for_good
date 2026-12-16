extends SceneTree
## Headless tests for the Field Days logic (clock, evidence, trust, flow switch, stress-test shell).
## Run: godot --path game --headless -s res://tests/logic_test.gd
## Prints PASS / FAIL lines; exits 1 if anything failed.

const FieldDays := preload("res://scripts/logic/field_days.gd")
const Evidence := preload("res://scripts/logic/evidence.gd")
const Trust := preload("res://scripts/logic/trust.gd")
const FlowMode := preload("res://scripts/logic/flow_mode.gd")
const StressTest := preload("res://scripts/logic/stress_test.gd")
const Hints := preload("res://scripts/logic/hints.gd")
const FieldScore := preload("res://scripts/logic/field_score.gd")
const MeetingRules := preload("res://scripts/logic/meeting_rules.gd")
const Aftermath := preload("res://scripts/logic/aftermath.gd")
const Patterns := preload("res://scripts/logic/patterns.gd")

var _fails := 0

func _check(cond: bool, what: String) -> void:
	if cond:
		print("PASS  ", what)
	else:
		print("FAIL  ", what)
		_fails += 1

func _initialize() -> void:
	_test_clock()
	_test_schedule_and_events()
	_test_evidence()
	_test_links()
	_test_classify()
	_test_grant()
	_test_trust()
	_test_flow_and_shell()
	_test_field_days_hint()
	_test_stress()
	_test_field_score()
	_test_meeting()
	_test_aftermath_and_patterns()
	print("failures: ", _fails)
	quit(1 if _fails > 0 else 0)

func _test_clock() -> void:
	var c := FieldDays.new()
	c.setup({"days": 2, "units_per_slot": 2})
	_check(c.label() == "Day 1 of 2, morning" and c.units_left == 2, "the clock starts on day 1, morning")
	_check(not c.spend(), "one action does not end a slot of two")
	_check(c.spend() and c.slot_name() == "noon", "the second action moves to noon")
	c.advance_slot()
	_check(c.slot_name() == "evening", "passing the time moves on a slot")
	c.advance_slot()
	_check(c.day == 2 and c.slot_name() == "morning", "after the evening comes the next morning")
	_check(c.index() == 3 and c.total_slots() == 6, "the run is 6 slots long over 2 days")
	for i in 3:
		c.advance_slot()
	_check(c.over and c.day == 2, "the clock ends after the last evening and stays on day 2")
	_check(not c.spend(), "nothing can be spent once the run is over")

func _test_schedule_and_events() -> void:
	var c := FieldDays.new()
	c.setup({"days": 3, "units_per_slot": 1})
	var sch := {"default": {"zone": "home"}, "evening": {"zone": "corner"}, "d2_evening": {"absent": true}}
	_check(c.place_for(sch).get("zone") == "home", "a schedule falls back to its default")
	c.advance_slot()
	c.advance_slot()
	_check(c.place_for(sch).get("zone") == "corner", "a slot entry beats the default")
	for i in 3:
		c.advance_slot()
	_check(c.day == 2 and c.slot_name() == "evening" and c.is_absent(sch), "a day-and-slot entry beats both and can mean absent")
	_check(c.event_is_now({"day": 2, "slot": "evening"}), "an event tied to day 2 evening is due now")
	_check(not c.event_is_now({"day": 1, "slot": "evening"}), "an event on another day is not due")
	_check(not c.event_is_now({"trigger": {"type": "timer"}}), "an event with no day and no slot stays off the clock")
	_check(c.place_for({}).is_empty(), "a person with no schedule has no place")

func _test_evidence() -> void:
	var e := Evidence.new()
	e.setup({"max_checks": 4})
	_check(e.state("a") == Evidence.UNKNOWN, "an unseen clue is unknown")
	_check(e.add("a", "lakshmi"), "the first source makes it new")
	_check(e.state("a") == Evidence.HEARD, "one source: heard")
	_check(not e.add("a", "lakshmi"), "the same source twice changes nothing")
	_check(e.add("a", "ravi") and e.state("a") == Evidence.CONFIRMED, "a second source confirms it")
	e.add("b", "", true)
	_check(e.state("b") == Evidence.CONFIRMED, "a clue you saw yourself is confirmed")
	e.add("c", "suresh")
	e.mark_rumour("c")
	_check(e.state("c") == Evidence.RUMOUR, "a wrong source makes a rumour")
	e.add("c", "ravi")
	_check(e.state("c") == Evidence.RUMOUR, "more sources do not rescue a rumour")
	_check("a" in e.confirmed_ids() and "b" in e.confirmed_ids() and not ("c" in e.confirmed_ids()), "only confirmed clues are listed")

func _test_links() -> void:
	var e := Evidence.new()
	e.setup({"max_checks": 2})
	for id in ["bins", "drain", "flood", "jam"]:
		e.add(id, "x", true)
	e.add("rumour_clue", "y")
	e.mark_rumour("rumour_clue")
	var truth := [{"from": "bins", "to": "drain"}, {"from": "drain", "to": "flood"}, {"from": "flood", "to": "jam"}]
	var r := e.check_links([{"from": "bins", "to": "drain"}, {"from": "drain", "to": "jam"}, {"from": "flood", "to": "jam"}], truth)
	_check(r["ok"] and r["checked"] == 3 and r["right"] == 2 and not r["complete"], "three links checked, two right, and not which")
	_check(r["checks_left"] == 1, "a check is spent")
	var r2 := e.check_links([{"from": "bins", "to": "drain"}, {"from": "drain", "to": "flood"}, {"from": "flood", "to": "jam"}], truth)
	_check(r2["right"] == 3 and r2["complete"], "the true chain is complete")
	var r3 := e.check_links([{"from": "bins", "to": "drain"}], truth)
	_check(not r3["ok"], "no checks left: the board refuses")
	var e2 := Evidence.new()
	e2.setup({})
	e2.add("bins", "x", true)
	e2.add("rumour_clue", "y")
	e2.mark_rumour("rumour_clue")
	var r4 := e2.check_links([{"from": "bins", "to": "drain"}, {"from": "rumour_clue", "to": "bins"}], truth + [{"from": "rumour_clue", "to": "bins"}])
	_check(r4["right"] == 0, "a link that uses a clue you do not have, or a rumour, is never right")
	var e3 := Evidence.new()
	e3.setup({})
	for id in ["bins", "drain", "flood", "jam"]:
		e3.add(id, "x", true)
	var four := [{"from": "bins", "to": "drain"}, {"from": "drain", "to": "flood"}, {"from": "flood", "to": "jam"}, {"from": "bins", "to": "jam"}]
	var r5 := e3.check_links(four, truth)
	_check(r5["checked"] == 3 and r5["right"] == 3 and not r5["complete"], "only the first three are checked, and an extra link means not complete")

func _test_grant() -> void:
	var e := Evidence.new()
	e.setup({"max_checks": 1})
	e.add("a", "x", true)
	e.add("b", "x", true)
	e.check_links([{"from": "a", "to": "b"}], [{"from": "a", "to": "b"}])
	_check(e.checks_left() == 0, "the only check is spent")
	e.grant(2)
	_check(e.checks_left() == 2, "granted checks are added")
	e.grant(-5)
	_check(e.checks_left() == 2, "a grant never takes checks away")

func _test_trust() -> void:
	var t := Trust.new()
	t.setup([{"id": "a"}, {"id": "b", "trust": {"start": 60}}])
	_check(t.value("a") == 30 and t.value("b") == 60, "trust starts at the default or the level's value")
	t.apply("a", "accusing")
	t.apply("a", "pushy")
	_check(t.value("a") == 7, "accusing and pushy questions lower trust")
	for i in 20:
		t.apply("a", "favour")
	_check(t.value("a") == 100, "trust never goes above 100")
	for i in 20:
		t.apply("b", "accusing")
	_check(t.value("b") == 0, "trust never goes below 0")
	var shard := {"id": "s", "text": "x", "min_trust": 50, "unlocked_by": "clue_x"}
	t.setup([{"id": "a"}])
	_check(not t.would_say("a", shard), "low trust: the fact stays back")
	_check(t.would_say("a", shard, ["clue_x"]), "showing the right clue opens it")
	_check(not t.would_say("a", shard, ["other"]), "the wrong clue does not")
	t.change("a", 25)
	_check(t.would_say("a", shard), "enough trust opens it")
	_check(t.would_say("a", {"id": "plain", "text": "y"}), "a fact with no minimum is always said")

func _test_classify() -> void:
	_check(Trust.classify("Could you please tell me about the drain?") == "polite", "please and could you: polite")
	_check(Trust.classify("Where do the leftovers go?") == "neutral", "a plain question: neutral")
	_check(Trust.classify("Tell me now!!") == "pushy", "tell me now: pushy")
	_check(Trust.classify("It is your fault, you are lying") == "accusing", "you are lying: accusing")
	_check(Trust.classify("Please, you are lying to me") == "accusing", "the worst tone wins")

func _test_flow_and_shell() -> void:
	_check(FlowMode.of({}) == FlowMode.CLASSIC, "a level with no flow field plays the classic flow")
	_check(FlowMode.of({"flow": "field_days"}) == FlowMode.FIELD_DAYS, "flow field_days opts in")
	_check(FlowMode.of({"flow": "nonsense"}) == FlowMode.CLASSIC, "an unknown flow falls back to classic")
	_check(StressTest.run({}, {}).is_empty(), "a level with no shocks has no stress test")

func _test_field_days_hint() -> void:
	var level := {
		"npcs": [
			{"id": "a", "name": "A", "schedule": {"morning": {"x": 0, "z": 0}, "evening": {"absent": true}}, "knowledge_shards": [{"id": "s1", "text": "x", "reveals_clue": "c1"}]},
			{"id": "b", "name": "B", "schedule": {"default": {"absent": true}, "evening": {"x": 1, "z": 1}}, "knowledge_shards": [{"id": "s2", "text": "y", "reveals_clue": "c2"}]},
		],
		"events": [{"id": "e1", "slot": "evening", "day": 2, "reveals_clue": "c3"}],
		"diagnosis": {"required_clues": ["c1", "c2", "c3"]},
		"stations": [],
		"scoring": {"x": 100, "y": 150, "z": 250},
	}
	var c := FieldDays.new()
	c.setup({"days": 3, "units_per_slot": 2})
	var h := Hints.field_days_hint(level, c, {}, [], {}, false, 0, 0)
	_check("has not talked to you yet" in h and not ("A" == h), "morning: someone here has not talked to you yet (and is not named)")
	h = Hints.field_days_hint(level, c, {"a": true}, ["c1"], {}, false, 0, 0)
	_check("evening" in h and "Not everyone is here all day" in h, "morning, after meeting A: B is about in the evening")
	h = Hints.field_days_hint(level, c, {"a": true, "b": true}, ["c1", "c2"], {}, false, 0, 0)
	_check("set times of day" in h and "evening" in h, "with only the event left, the hint names the slot, not the day or the cause")
	h = Hints.field_days_hint(level, c, {"a": true, "b": true}, ["c1", "c2"], {"e1": true}, false, 0, 0)
	_check("while you were away" in h, "an event that already happened is flagged as missed")
	h = Hints.field_days_hint(level, c, {}, ["c1", "c2", "c3"], {}, false, 0, 0)
	_check("notebook" in h, "with every clue the hint sends you to the notebook")
	h = Hints.field_days_hint(level, c, {"a": true}, ["c1"], {}, false, 0, 0, ["a"])
	_check("holding something back" in h and not ("A" == h), "someone holding back: the hint says be patient, polite or show something, and names no one")

func _test_stress() -> void:
	var f := FileAccess.open("res://data/levels/krm_l1.json", FileAccess.READ)
	if f == null:
		_check(false, "krm_l1 data is there (run tools/sync_content.py)")
		return
	var level: Dictionary = JSON.parse_string(f.get_as_text())
	_check(StressTest.has_shocks(level), "krm_l1 has shocks")
	var perfect: Dictionary = StressTest.run(level, {"clear_drains": "market_street", "vendor_waste_plan": "vendor_area", "monsoon_plan": "market_street"})
	_check(perfect["held"] == 3 and perfect["all_ok"], "the root-cause plan holds against all three shocks and keeps everyone content")
	var decoys: Dictionary = StressTest.run(level, {"widen_road": "junction", "more_police": "market_street"})
	_check(decoys["held"] == 0, "a plan of decoys breaks under every shock")
	var none: Dictionary = StressTest.run(level, {})
	_check(none["held"] == 0 and none["meters_ok"], "no plan breaks under every shock (and nobody is upset yet)")
	var half: Dictionary = StressTest.run(level, {"clear_drains": "market_street"})
	_check(half["held"] < 3, "one root-cause card is not enough for the hardest shocks")
	var rich: Dictionary = StressTest.run(level, {"widen_road": "junction", "clear_drains": "market_street"})
	_check(not rich["meters_ok"], "widening the road upsets the officials below their floor")
	var again: Dictionary = StressTest.run(level, {"clear_drains": "market_street", "vendor_waste_plan": "vendor_area", "monsoon_plan": "market_street"})
	_check(again["shocks"][0]["worst"] == perfect["shocks"][0]["worst"], "the same plan gives the same result every time")

func _test_field_score() -> void:
	var links := [{"from": "a", "to": "b"}, {"from": "b", "to": "c"}, {"from": "c", "to": "d"}]
	_check(FieldScore.chain_clues(links) == ["a", "b", "c", "d"], "the chain runs through four clues")
	var e := Evidence.new()
	e.setup({})
	for id in ["a", "b", "c", "d"]:
		e.add(id, "x", true)
	e.checks_used = 1
	var ins: Dictionary = FieldScore.insight(e, links, true)
	_check(ins["points"] == 100 and ins["max"] == 100, "perfect evidence, one check, no hearsay: 100")
	e.checks_used = 4
	ins = FieldScore.insight(e, links, true)
	_check(ins["points"] == 88, "three extra checks cost 12")
	e.checks_used = 30
	ins = FieldScore.insight(e, links, true)
	_check(ins["points"] == 80, "the checks part never goes below 0")
	e.note_link("a", "b")
	_check(e.rumour_links == 0, "a link between real clues is not hearsay")
	var e2 := Evidence.new()
	e2.setup({})
	for id in ["a", "b", "c", "d"]:
		e2.add(id, "x")
	e2.add("r", "y")
	e2.mark_rumour("r")
	e2.checks_used = 1
	e2.note_link("r", "a")
	ins = FieldScore.insight(e2, links, true)
	_check(e2.rumour_links == 1 and ins["points"] == 40 + 0 + 20 + 0, "only heard clues and a rumour link: 40 + 0 + 20 + 0")
	_check(FieldScore.insight(e2, links, false)["points"] == 20, "no chain, no chain points")
	var held := FieldScore.resilience({"shocks": [1, 2, 3], "held": 2})
	_check(held["points"] == 67 and held["max"] == 100, "2 of 3 shocks held: 67 of 100")
	_check(FieldScore.resilience({})["max"] == 0, "a level with no shocks has no resilience part")
	_check(FieldScore.total(500, 3, 90, 100) == 690, "plan, insight and resilience add up")
	_check(FieldScore.total(0, 0, 100, 100) == 0, "a plan that fixes nothing gets no bonuses")

func _test_meeting() -> void:
	var e := Evidence.new()
	e.setup({})
	e.add("seen", "", true)          # confirmed
	e.add("told", "ravi")            # heard once
	e.add("told2", "a")
	e.add("told2", "b")              # confirmed by two people
	e.add("gossip", "x")
	e.mark_rumour("gossip")
	var m := {"expects": ["seen", "told2", "told"]}
	_check(MeetingRules.verdict(m, ["seen"], e)["verdict"] == "strong", "a confirmed clue that fits is a strong answer")
	_check(MeetingRules.verdict(m, ["told2"], e)["verdict"] == "strong", "so is one confirmed by two people")
	_check(MeetingRules.verdict(m, ["told"], e)["verdict"] == "weak" and MeetingRules.verdict(m, ["told"], e)["share"] == 0.6, "a clue heard once is a weak answer worth 60%")
	_check(MeetingRules.verdict(m, ["gossip", "seen"], e)["verdict"] == "hearsay", "a rumour spoils even a good answer")
	_check(MeetingRules.verdict(m, [], e)["verdict"] == "none", "pointing at nothing is no answer")
	_check(MeetingRules.verdict({"expects": ["other"]}, ["seen"], e)["verdict"] == "none", "a clue that does not bear on the question is no answer")
	_check(MeetingRules.verdict(m, ["told", "told2", "seen"], e)["verdict"] == "strong", "pointing at three clues: only the first two count, and the second is confirmed")
	_check(MeetingRules.verdict({"expects": ["seen"]}, ["told", "told2", "seen"], e)["verdict"] == "none", "the third clue is ignored")
	_check(MeetingRules.points([1.0, 0.6, 1.0]) == 87, "the meeting is worth 100, split evenly: 87")
	_check(MeetingRules.points([]) == 0 and MeetingRules.points([0.0, 0.0]) == 0, "no marks for no answers")
	_check(FieldScore.total(500, 3, 90, 100, 87) == 777, "defence adds to the total")
	_check(FieldScore.total(0, 0, 90, 100, 87) == 0, "and is not paid on a plan that fixes nothing")

func _test_aftermath_and_patterns() -> void:
	var f := FileAccess.open("res://data/levels/krm_l1.json", FileAccess.READ)
	var level: Dictionary = JSON.parse_string(f.get_as_text())
	var perfect := {"clear_drains": "market_street", "vendor_waste_plan": "vendor_area", "monsoon_plan": "market_street"}
	var good: Array = Aftermath.build(level, perfect, StressTest.run(level, perfect), 3)
	var titles: Array = []
	for sec in good:
		titles.append(sec["title"])
	_check(titles == ["What was built", "When the shocks came", "A year later"], "a plan that holds: what was built, the shocks, a year later (nobody upset)")
	_check(good[0]["items"].size() == 3 and "desilted" in good[0]["items"][0]["text"], "each placed card says what became of it")
	_check("market floods less" in good[2]["items"][0]["text"], "the good ending")
	var bad_plan := {"widen_road": "junction", "clear_drains": "market_street"}
	var bad: Array = Aftermath.build(level, bad_plan, StressTest.run(level, bad_plan), 1)
	var bt: Array = []
	for sec in bad:
		bt.append(sec["title"])
	_check("Who was not content" in bt, "widening the road: the officials were not content")
	_check("parts of the market are better" in bad[bad.size() - 1]["items"][0]["text"], "one need met: the mixed ending")
	var none_plan := {"more_police": "junction"}
	var nothing: Array = Aftermath.build(level, none_plan, StressTest.run(level, none_plan), 0)
	_check("little has changed" in nothing[nothing.size() - 1]["items"][0]["text"], "no need met: the bad ending")
	_check(Aftermath.build({}, {}, {}, 0).is_empty(), "a level with nothing written gives an empty epilogue")
	# patterns
	var all_facts := {"chain_complete": true, "strong_answers": 2, "decoy_patched": true, "stakeholders_ok": true, "shocks_held": 3}
	_check(Patterns.earned(level, all_facts).size() == 4, "all four patterns can be earned")
	_check(Patterns.earned(level, {"chain_complete": true, "strong_answers": 1}) == ["pattern_trace_back"], "one strong answer is not enough for the meeting pattern")
	_check(Patterns.new_ones(level, all_facts, ["pattern_trace_back"]).size() == 3, "a pattern already known is not new")
	_check(Patterns.bonus_checks([]) == 0 and Patterns.bonus_checks(["a", "b"]) == 1 and Patterns.bonus_checks(["a", "b", "c", "d", "e", "f"]) == 2, "two patterns give one more check, at most two")
	_check(Patterns.info("pattern_trace_back", [level])["label"] == "Trace it back" and Patterns.info("nope", [level]).is_empty(), "a pattern can be looked up by id")
	var hint := Hints.field_days_hint({"npcs": [], "events": [], "stations": [], "diagnosis": {"required_clues": []}, "scoring": {"x": 1, "y": 1, "z": 1}}, FieldDays.new(), {}, [], {}, true, 0, 0, [], ["pattern_relief_fades"])
	_check("symptom fix" in hint, "a learned pattern shows up in the planning hint")
