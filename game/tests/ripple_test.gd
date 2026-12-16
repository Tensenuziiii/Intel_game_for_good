extends SceneTree
## The planning board's 24-hour preview is plain, deterministic code. Checks, for every level:
##  - no cards: the curves are exactly the authored baseline;
##  - a symptom-only decoy gives relief at first and ends above where it started;
##  - a root-cause card lowers its own zone AND the zones it feeds, all day;
##  - the preview never reads the requirements (changing them changes nothing), so it cannot show
##    which needs are met;
##  - the same plan always gives the same numbers.
## Run: godot --headless --path game -s res://tests/ripple_test.gd

const Ripple := preload("res://scripts/logic/ripple.gd")
var _fails := 0

func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1

func _initialize() -> void:
	await process_frame
	var db: Node = root.get_node("ContentDB")
	for id in ["krm_l1", "krm_l2", "krm_l3", "cmr_l1", "cmr_l2", "cmr_l3", "spr_l1"]:
		var level: Dictionary = db.get_level(id)
		var sol: Dictionary = level["solution"]
		var zones: Array = sol["zones"]
		var links: Array = sol["ripple"]["zone_links"]
		var cards: Array = sol["cards"]
		var none := Ripple.simulate(level, {})
		var same := true
		for z in zones:
			for i in Ripple.hours().size():
				if absf(float(none["zones"][z][i]) - float(none["base_zones"][z][i])) > 0.001:
					same = false
		_check(same, "%s: no cards gives the authored baseline" % id)
		_check(none["peak"] > 40.0, "%s: the baseline has a real peak (%d at %s)" % [id, int(none["peak"]), Ripple.hour_label(none["peak_hour"])])

		# a decoy: relief then rebound at its own zone
		var decoy: Dictionary = {}
		for c in cards:
			if bool(c.get("decoy", false)):
				decoy = c
				break
		var dz: String = str(links[0]["from"])
		var with_decoy := Ripple.simulate(level, {str(decoy["id"]): dz})
		var beh: Dictionary = decoy["decoy_behavior"]
		var h_early: int = Ripple.FIRST_HOUR + 3
		var h_late: int = mini(Ripple.LAST_HOUR, int(beh["relief_until"]) + 4)
		var e_i := h_early - Ripple.FIRST_HOUR
		var l_i := h_late - Ripple.FIRST_HOUR
		var early_ok: bool = float(with_decoy["zones"][dz][e_i]) <= float(none["zones"][dz][e_i]) + 0.001
		var late_ok: bool = float(with_decoy["zones"][dz][l_i]) > float(none["zones"][dz][l_i])
		_check(early_ok, "%s: decoy %s eases its zone early in the day" % [id, decoy["id"]])
		_check(late_ok, "%s: decoy %s rebounds above the baseline by %s" % [id, decoy["id"], Ripple.hour_label(h_late)])

		# a root card at the head of a link lowers the zone it feeds
		var root_card: Dictionary = {}
		for c in cards:
			if not bool(c.get("decoy", false)):
				root_card = c
				break
		var up: String = str(links[0]["from"])
		var down: String = str(links[0]["to"])
		var with_root := Ripple.simulate(level, {str(root_card["id"]): up})
		var lower_up := true
		var lower_down := true
		for i in range(4, Ripple.hours().size()):   # from 10 AM on
			if float(with_root["zones"][up][i]) > float(none["zones"][up][i]) + 0.001:
				lower_up = false
			if float(with_root["zones"][down][i]) > float(none["zones"][down][i]) + 0.001:
				lower_down = false
		_check(lower_up, "%s: a root card lowers the zone it is put in, all day" % id)
		_check(lower_down, "%s: ...and %s, the zone it feeds" % [id, down])
		_check(float(with_root["peak"]) < float(none["peak"]) - 0.5, "%s: ...and the worst hour improves (%d to %d)" % [id, int(none["peak"]), int(with_root["peak"])])

		# the preview can't tell which needs are met: it must not read the requirements
		var scrambled: Dictionary = level.duplicate(true)
		for r in scrambled["solution"]["requirements"]:
			r["rule"] = {"card": "nothing", "zone": "nowhere"}
		var plan := {str(root_card["id"]): up, str(decoy["id"]): dz}
		var a := Ripple.simulate(level, plan)
		var b := Ripple.simulate(scrambled, plan)
		_check(var_to_str(a) == var_to_str(b), "%s: changing the requirements changes nothing in the preview" % id)
		_check(var_to_str(a) == var_to_str(Ripple.simulate(level, plan)), "%s: same plan, same numbers" % id)
		_check(not a.has("met") and not a.has("points"), "%s: the result carries no met/points" % id)
	print("RESULT fails=%d" % _fails)
	quit(_fails)
