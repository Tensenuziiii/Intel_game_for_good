#!/usr/bin/env python3
"""Check the Field Days parts of level files against the design constraints (see docs/FIELD_DAYS_BUILD_PLAN.md).

    python tools/validate_field_days.py                  # every level that has flow "field_days"
    python tools/validate_field_days.py content/levels/krm_l2.json

Standard library only. Exit code 1 if any ERROR is found. The checks are about whether a level can be finished fairly:
every required clue can be had (and is not lost for good), the time budget is enough, nothing a rule needs is a rumour,
the trust gate opens both ways, the chain and the meeting use real clues, texts are safe, and the numbers are complete.
"""
import json
import math
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LEVEL_DIR = ROOT / "content" / "levels"
SLOTS = ["morning", "noon", "evening"]
SCHEDULE_KEY = re.compile(r"^(default|morning|noon|evening|d\d+_(morning|noon|evening))$")
VERDICTS = ("strong", "weak", "hearsay", "none")
BANNED = ("points", "budget", "score", "card", "unlock")          # same words the citizen text check bans
MEETING_BANNED = re.compile(r"\b(score|scored|points?|marks?|grade|rating|percent|out of)\b|\d", re.I)
PATTERN_KINDS = {"chain_complete", "strong_answers", "decoy_patched", "stakeholders_ok", "shocks_held"}
POLITE_STEP = 4


def sentences(text):
    return re.findall(r"[^.!?]+[.!?]+", text.strip())


def clue_sources(level):
    """clue id -> list of (kind, owner, extra) where it can come from: shard (npc), station, event, reaction."""
    src = {}
    for n in level["npcs"]:
        for sh in n["knowledge_shards"]:
            c = sh.get("reveals_clue")
            if c:
                src.setdefault(c, []).append(("shard", n["id"], sh))
        for r in n.get("clue_reactions", []):
            c = r.get("reveals_clue")
            if c:
                src.setdefault(c, []).append(("reaction", n["id"], r))
    for s in level.get("stations", []):
        if s.get("reveals_clue"):
            src.setdefault(s["reveals_clue"], []).append(("station", s["id"], s))
    for e in level["events"]:
        if e.get("reveals_clue"):
            src.setdefault(e["reveals_clue"], []).append(("event", e["id"], e))
    for v in level.get("lens", []):
        if v.get("reveals_tag"):
            src.setdefault(v["reveals_tag"], []).append(("lens", v["id"], v))
    return src


def present_slots(npc, days):
    """Absolute slot indices (0-based) when the citizen is around."""
    sched = npc.get("schedule")
    out = []
    for i in range(days * 3):
        d, s = i // 3 + 1, SLOTS[i % 3]
        if not sched:
            out.append(i)
            continue
        entry = sched.get(f"d{d}_{s}") or sched.get(s) or sched.get("default")
        if entry is None or not entry.get("absent"):
            out.append(i)
    return out


def check_level(path, all_pattern_ids):
    level = json.loads(Path(path).read_text(encoding="utf-8"))
    errors, warnings = [], []
    lid = level["id"]
    if level.get("flow") != "field_days":
        return lid, None, errors, warnings
    err = errors.append
    fd = level.get("field_days")
    if not fd:
        err("flow is field_days but there is no field_days block")
        return lid, True, errors, warnings
    days, units = int(fd.get("days", 3)), int(fd.get("units_per_slot", 2))
    total_units = days * 3 * units
    if not (1 <= days <= 7 and 1 <= units <= 6):
        err(f"field_days: days {days} / units_per_slot {units} out of range")
    if not str(fd.get("briefing", "")).strip():
        warnings.append("field_days: no briefing")
    diag = level["diagnosis"]
    required = list(diag.get("required_clues", []))
    any_of = [list(g) for g in diag.get("required_any_of", [])]
    src = clue_sources(level)
    npc_by_id = {n["id"]: n for n in level["npcs"]}
    rumour_clues = {sh["reveals_clue"] for n in level["npcs"] for sh in n["knowledge_shards"] if sh.get("rumour") and sh.get("reveals_clue")}

    # --- schedules ---------------------------------------------------------------------------------------------------
    for n in level["npcs"]:
        sched = n.get("schedule")
        if sched:
            for k, v in sched.items():
                if not SCHEDULE_KEY.match(k):
                    err(f"npc {n['id']}: schedule key {k!r} is not default/morning/noon/evening/dN_slot")
                elif not v.get("absent") and not all(isinstance(v.get(a), (int, float)) for a in ("x", "z")):
                    err(f"npc {n['id']}: schedule {k!r} needs x and z (or absent)")
                m = re.match(r"d(\d+)_", k)
                if m and int(m.group(1)) > days:
                    err(f"npc {n['id']}: schedule key {k!r} is after the last day")
        if not present_slots(n, days):
            err(f"npc {n['id']} is never around in the {days} days")
        t = n.get("trust")
        if t and not (0 <= int(t.get("start", 30)) <= 100):
            err(f"npc {n['id']}: trust start must be 0 to 100")

    # --- events ------------------------------------------------------------------------------------------------------
    for e in level["events"]:
        if "day" not in e or "slot" not in e:
            err(f"event {e['id']}: no day/slot, so it never happens in Field Days")
            continue
        if not 1 <= int(e["day"]) <= days:
            err(f"event {e['id']}: day {e['day']} is outside the {days} days")
        if e["slot"] not in SLOTS:
            err(f"event {e['id']}: bad slot {e['slot']!r}")
        near = e.get("near")
        if not near or "x" not in near or "z" not in near:
            err(f"event {e['id']}: needs near {{x, z, radius}} so it can be witnessed")

    # --- every required clue can be had, and is not lost for good -----------------------------------------------------
    def obtainable(clue, banned_shards=()):
        outs = []
        for kind, owner, extra in src.get(clue, []):
            if kind == "shard" and (extra.get("rumour") or id(extra) in banned_shards):
                continue
            outs.append((kind, owner, extra))
        return outs

    needed = list(required) + [c for g in any_of for c in g]
    for c in needed:
        if not obtainable(c):
            err(f"clue {c} is required but nothing in the level gives it (a rumour does not count)")
    for c in required:
        kinds = [k for k, _, _ in obtainable(c)]
        if kinds and set(kinds) == {"event"}:
            # an event-only clue is lost for good to a player who was away: it needs a second-hand telling
            if not any(sh.get("after_event") for _, _, sh in src.get(c, []) if _ == "x"):
                pass
        if kinds and all(k == "event" for k in kinds):
            if not any(k == "shard" and x.get("after_event") for k, _, x in src.get(c, [])):
                err(f"clue {c} comes only from an event: a player who missed it is stuck (add a shard with after_event)")
    ev_by_id = {e["id"]: e for e in level["events"]}
    for n in level["npcs"]:
        for sh in n["knowledge_shards"]:
            ae = sh.get("after_event")
            if not ae:
                continue
            if ae not in ev_by_id:
                err(f"npc {n['id']} shard {sh['id']}: after_event {ae!r} is not an event of this level")
                continue
            e = ev_by_id[ae]
            if "day" in e and "slot" in e:
                at = (int(e["day"]) - 1) * 3 + SLOTS.index(e["slot"])
                if not [i for i in present_slots(n, days) if i >= at]:
                    err(f"npc {n['id']} shard {sh['id']}: the citizen is never around after {ae} has happened")
            if not sh.get("reveals_clue"):
                warnings.append(f"npc {n['id']} shard {sh['id']}: after_event on a shard that gives no clue")

    # --- the trust gate opens both ways, and is not a cycle -----------------------------------------------------------
    gated = 0
    for n in level["npcs"]:
        start = int((n.get("trust") or {}).get("start", 30))
        for sh in n["knowledge_shards"]:
            if "min_trust" not in sh:
                continue
            gated += 1
            mt = int(sh["min_trust"])
            if mt <= start:
                warnings.append(f"npc {n['id']} shard {sh['id']}: min_trust {mt} is not above the start {start}, so it is never held back")
            need = math.ceil((mt - start) / POLITE_STEP)
            if need > 8:
                err(f"npc {n['id']} shard {sh['id']}: patience needs {need} polite questions (more than 8)")
            unl = sh.get("unlocked_by")
            if not unl:
                warnings.append(f"npc {n['id']} shard {sh['id']}: gated by trust only, no clue unlocks it")
            else:
                if unl in rumour_clues:
                    err(f"npc {n['id']} shard {sh['id']}: unlocked_by is a rumour")
                if not [s for s in obtainable(unl) if not (s[0] == "shard" and s[1] == n["id"] and s[2] is sh)]:
                    err(f"npc {n['id']} shard {sh['id']}: unlocked_by {unl} cannot be found elsewhere (a cycle)")
    if gated == 0:
        warnings.append("no citizen holds a fact back (the trust mechanic is unused here)")
    if not rumour_clues:
        warnings.append("no rumour shard on this level")
    for rc in rumour_clues:
        if rc in required or any(rc in g for g in any_of):
            err(f"rumour clue {rc} is in the required clues")

    # --- time budget: can the needed conversations fit? ---------------------------------------------------------------
    need_npcs = set()
    for c in required:
        outs = obtainable(c)
        if outs and all(k == "shard" for k, _, _ in outs):
            need_npcs.add(outs[0][1])
    slots_for = {nid: present_slots(npc_by_id[nid], days) for nid in need_npcs}
    cap = [units] * (days * 3)
    assigned = 0
    for nid in sorted(need_npcs, key=lambda x: len(slots_for[x])):
        for i in slots_for[nid]:
            if cap[i] > 0:
                cap[i] -= 1
                assigned += 1
                break
    if assigned < len(need_npcs):
        err(f"time budget: {len(need_npcs)} citizens must be spoken to but there is room for only {assigned} in {total_units} time units")
    stations = [s for s in level.get("stations", []) if s.get("reveals_clue") in required]
    if len(need_npcs) + len(stations) > total_units * 0.6:
        warnings.append(f"time budget is tight: {len(need_npcs)} citizens and {len(stations)} stations for {total_units} units")

    # --- the chain ---------------------------------------------------------------------------------------------------
    links = diag.get("chain_links", [])
    if not links:
        err("diagnosis.chain_links is missing (Field Days needs the chain)")
    else:
        seen, graph = set(), {}
        for l in links:
            a, b = l["from"], l["to"]
            if a == b:
                err(f"chain link {a} -> {b} is a self-link")
            if (a, b) in seen:
                err(f"chain link {a} -> {b} is listed twice")
            seen.add((a, b))
            graph.setdefault(a, set()).add(b)
            for c in (a, b):
                if c in rumour_clues:
                    err(f"chain link uses the rumour {c}")
                elif not obtainable(c):
                    err(f"chain link uses {c}, which nothing in the level gives")
        # no cycles
        state = {}
        def dfs(u):
            state[u] = 1
            for v in graph.get(u, ()):
                if state.get(v) == 1 or (state.get(v) is None and dfs(v)):
                    return True
            state[u] = 2
            return False
        if any(state.get(u) is None and dfs(u) for u in list(graph)):
            err("the chain has a cycle")
        mc = int(diag.get("max_checks", 6))
        if mc < math.ceil(len(links) / 3) + 2:
            err(f"max_checks {mc} is too few for a chain of {len(links)} links")

    # --- the shocks, groups and cards --------------------------------------------------------------------------------
    sol = level["solution"]
    zones = set(sol["zones"])
    shocks, groups = sol.get("shocks", []), sol.get("stakeholders", [])
    if not shocks:
        err("solution.shocks is missing")
    if not 0 < float(sol.get("stress_limit", 0)) <= 100:
        err("solution.stress_limit is missing or out of range")
    for s in shocks:
        if not 6 <= int(s.get("hour", 0)) <= 22:
            err(f"shock {s.get('id')}: hour must be 6 to 22")
        for z in s.get("zone_mult", {}):
            if z not in zones:
                err(f"shock {s.get('id')}: zone {z} is not a zone of this level")
        for k in ("tests", "held_text", "broke_text", "label"):
            if not str(s.get(k, "")).strip():
                err(f"shock {s.get('id')}: no {k}")
    gids = [g["id"] for g in groups]
    if len(gids) < 2:
        err("fewer than two stakeholder groups")
    for g in groups:
        if not 0 <= float(g.get("floor", 35)) <= 100:
            err(f"group {g['id']}: floor out of range")
        if not str(g.get("low_text", "")).strip():
            err(f"group {g['id']}: no low_text")
    for c in sol["cards"]:
        eff = c.get("effects")
        if eff is None or set(eff) != set(gids):
            err(f"card {c['id']}: effects must cover exactly the groups {gids}")
        elif any(not -12 <= float(v) <= 10 for v in eff.values()):
            err(f"card {c['id']}: an effect is outside -12..10")
        if not str(c.get("aftermath", "")).strip():
            err(f"card {c['id']}: no aftermath text")

    # --- the ward meeting --------------------------------------------------------------------------------------------
    wm = level.get("ward_meeting", {})
    members = wm.get("members", [])
    if not members:
        err("ward_meeting has no members")
    for m in members:
        if not str(m.get("question", "")).strip():
            err(f"meeting member {m.get('id')}: no question")
        for c in m.get("expects", []):
            if c in rumour_clues:
                err(f"meeting member {m['id']}: expects the rumour {c}")
            elif not obtainable(c):
                err(f"meeting member {m['id']}: expects {c}, which nothing in the level gives")
        if not m.get("expects"):
            err(f"meeting member {m['id']}: expects nothing")
        for v in VERDICTS:
            r = (m.get("replies") or {}).get(v, "")
            if not r.strip():
                err(f"meeting member {m['id']}: no written reply for {v}")
                continue
            if len(sentences(r)) > 2 or len(r) > 300:
                err(f"meeting member {m['id']} reply {v}: more than 2 sentences or 300 characters")
            if MEETING_BANNED.search(r):
                err(f"meeting member {m['id']} reply {v}: mentions a number or a score")
        if any(w in m.get("question", "").lower() for w in BANNED):
            err(f"meeting member {m['id']}: the question uses a game word")
    # --- aftermath, patterns -----------------------------------------------------------------------------------------
    ep = level.get("epilogue", {})
    for k in ("good", "mixed", "bad"):
        if not str(ep.get(k, "")).strip():
            err(f"epilogue.{k} is missing")
    pats = level.get("patterns", [])
    if not pats:
        err("no patterns")
    for p in pats:
        if p["id"] in all_pattern_ids and all_pattern_ids[p["id"]] != lid:
            err(f"pattern id {p['id']} is also used by {all_pattern_ids[p['id']]}")
        if p["earned_by"].get("kind") not in PATTERN_KINDS:
            err(f"pattern {p['id']}: unknown earned_by kind")
    return lid, True, errors, warnings


def main():
    paths = [Path(a) for a in sys.argv[1:]] or sorted(LEVEL_DIR.glob("*.json"))
    all_ids = {}
    for p in sorted(LEVEL_DIR.glob("*.json")):
        d = json.loads(p.read_text(encoding="utf-8"))
        for pat in d.get("patterns", []):
            all_ids.setdefault(pat["id"], d["id"])
    failed = 0
    for p in paths:
        lid, fd, errors, warnings = check_level(p, all_ids)
        if fd is None:
            continue
        status = "ERROR" if errors else "ok"
        print(f"[{status}] {lid} (field days)")
        for e in errors:
            print("   ERROR:", e)
        for w in warnings:
            print("   warning:", w)
        failed += bool(errors)
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
