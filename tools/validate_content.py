#!/usr/bin/env python3
"""Check level files in content/levels/ against the contract.

    python tools/validate_content.py                 # check every level
    python tools/validate_content.py content/levels/krm_l1.json

Standard library only. If the 'jsonschema' package is installed it also checks
contracts/level.schema.json. Exit code 1 if any ERROR is found (warnings do not fail).
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LEVEL_DIR = ROOT / "content" / "levels"
SCHEMA = ROOT / "contracts" / "level.schema.json"
WORLD_PROPS = ROOT / "contracts" / "world_props.json"
BANNED_IN_CITIZEN_TEXT = ("points", "budget", "score", "card", "unlock")

# The AI service's keyword checks (standard library only), so the validator flags the
# same will_not_say problems the service would reject at run time.
sys.path.insert(0, str(ROOT / "ai"))
try:
    from cityai import textcheck
except ImportError:  # the ai/ folder isn't there; skip those checks
    textcheck = None


def duplicates(items):
    seen, dup = set(), set()
    for x in items:
        (dup if x in seen else seen).add(x)
    return sorted(dup)


def sol_zones_early(level):
    return level["solution"]["zones"]


def check_schema(level, errors):
    try:
        import jsonschema  # optional
    except ImportError:
        return
    with open(SCHEMA, encoding="utf-8") as f:
        schema = json.load(f)
    for err in jsonschema.Draft202012Validator(schema).iter_errors(level):
        where = "/".join(str(p) for p in err.absolute_path) or "(top level)"
        errors.append(f"schema: {where}: {err.message}")


def check_level(path):
    errors, warnings = [], []
    try:
        with open(path, encoding="utf-8") as f:
            level = json.load(f)
    except json.JSONDecodeError as e:
        return [f"not valid JSON: {e}"], []

    check_schema(level, errors)
    if errors:  # structure is wrong, cross-checks would only crash
        return errors, warnings

    if level["id"] != Path(path).stem:
        errors.append(f"id '{level['id']}' does not match file name '{Path(path).stem}'")

    cards = {c["id"]: c for c in level["solution"]["cards"]}

    # NPCs and clues
    npc_ids = [n["id"] for n in level["npcs"]]
    if len(npc_ids) != len(set(npc_ids)):
        errors.append("duplicate npc ids")
    revealed = set()
    for npc in level["npcs"]:
        shard_ids = [s["id"] for s in npc["knowledge_shards"]]
        if len(shard_ids) != len(set(shard_ids)):
            errors.append(f"npc '{npc['id']}': duplicate shard ids")
        for s in npc["knowledge_shards"]:
            if s.get("reveals_clue"):
                revealed.add(s["reveals_clue"])
        if len(npc["scripted_lines"]) < 3:
            warnings.append(f"npc '{npc['id']}': fewer than 3 scripted_lines (they repeat quickly)")
        if textcheck:
            # A citizen's own lines must not break their own will_not_say list: the AI
            # service would reject the model saying it, and the scripted fallback says
            # these lines word for word.
            for topic in npc["will_not_say"]:
                for s in npc["knowledge_shards"]:
                    if textcheck.mentions_topic(s["text"], topic):
                        warnings.append(f"npc '{npc['id']}': shard '{s['id']}' touches its own will_not_say "
                                        f"topic '{topic}'")
                for line in npc["scripted_lines"] + npc.get("greetings", []) + npc.get("barks", []):
                    if textcheck.mentions_topic(line, topic):
                        warnings.append(f"npc '{npc['id']}': scripted line touches its own will_not_say "
                                        f"topic '{topic}': \"{line}\"")
    for ev_id in duplicates(ev["id"] for ev in level["events"]):
        errors.append(f"duplicate event id '{ev_id}'")
    for ev in level["events"]:
        if ev.get("reveals_clue"):
            revealed.add(ev["reveals_clue"])
    # E-key inspection stations (optional): each one reveals a clue when the player inspects it
    stations = level.get("stations", [])
    for st_id in duplicates(st["id"] for st in stations):
        errors.append(f"duplicate station id '{st_id}'")
    for st in stations:
        for key in ("id", "name", "prompt", "text", "reveals_clue"):
            if not st.get(key):
                errors.append(f"station '{st.get('id', '?')}': missing '{key}'")
        if st.get("reveals_clue"):
            revealed.add(st["reveals_clue"])
    # Lens tags and reaction link clues are optional clues: they can be presented but never required
    lens = level.get("lens", [])
    event_ids = {ev["id"] for ev in level["events"]}
    for v_id in duplicates(v["id"] for v in lens):
        errors.append(f"duplicate lens vector id '{v_id}'")
    tags = set()
    for v in lens:
        if v["event"] not in event_ids:
            errors.append(f"lens vector '{v['id']}': unknown event '{v['event']}'")
        if v["reveals_tag"] != "tag_" + v["id"]:
            errors.append(f"lens vector '{v['id']}': reveals_tag must be 'tag_{v['id']}'")
        tags.add(v["reveals_tag"])
    links = set()
    for npc in level["npcs"]:
        for r in npc.get("clue_reactions", []):
            if r.get("reveals_clue"):
                if r["reveals_clue"] in links or r["reveals_clue"] in revealed:
                    errors.append(f"npc '{npc['id']}': link clue '{r['reveals_clue']}' is not unique")
                if not r["reveals_clue"].startswith("link_"):
                    errors.append(f"npc '{npc['id']}': link clue '{r['reveals_clue']}' must start with 'link_'")
                links.add(r["reveals_clue"])
    own_clues = {}
    for npc in level["npcs"]:
        own_clues[npc["id"]] = {s2["reveals_clue"] for s2 in npc["knowledge_shards"] if s2.get("reveals_clue")}
    for npc in level["npcs"]:
        reactions = npc.get("clue_reactions", [])
        if not 1 <= len(reactions) <= 2:
            warnings.append(f"npc '{npc['id']}': has {len(reactions)} clue_reactions (aim for 1 or 2)")
        seen_when = set()
        for r in reactions:
            w = r["when_presented"]
            if w in seen_when:
                errors.append(f"npc '{npc['id']}': two reactions to '{w}'")
            seen_when.add(w)
            if w not in revealed and w not in tags:
                errors.append(f"npc '{npc['id']}': reaction to unknown clue '{w}'")
            if w in own_clues[npc["id"]]:
                errors.append(f"npc '{npc['id']}': reacts to its own clue '{w}' (it must come from somewhere else)")
            low = r["says"].lower()
            for word in BANNED_IN_CITIZEN_TEXT:
                if word in low.split() or word + "s" in low.split():
                    errors.append(f"npc '{npc['id']}': reaction says '{word}' (no game words in a citizen's mouth)")
            for c_id in cards:
                if c_id in low or c_id.replace("_", " ") in low:
                    errors.append(f"npc '{npc['id']}': reaction names the card '{c_id}'")
            for z_id in sol_zones_early(level):
                if "_" in z_id and z_id in low:   # the raw id: ordinary words like "borewell" are fine
                    errors.append(f"npc '{npc['id']}': reaction names the zone '{z_id}'")
            if textcheck and len(r["says"]) > 220:
                warnings.append(f"npc '{npc['id']}': reaction to '{w}' is long ({len(r['says'])} chars)")
    for clue in level["diagnosis"]["required_clues"]:
        if clue not in revealed:
            errors.append(f"required clue '{clue}' is never revealed by any shard or event")
    any_of = level["diagnosis"].get("required_any_of", [])
    plain = set(level["diagnosis"]["required_clues"])
    for group in any_of:
        for clue in group:
            if clue not in revealed:
                errors.append(f"required_any_of clue '{clue}' is never revealed by any shard or event")
            if clue in plain:
                errors.append(f"required_any_of clue '{clue}' is also in required_clues (it would not be a choice)")

    # Diagnosis
    correct = [c for c in level["diagnosis"]["causes"] if c["correct"]]
    if len(correct) != 1:
        errors.append(f"diagnosis must have exactly one correct cause (found {len(correct)})")

    # Cause chain (optional): the notebook's 3-step builder. A level without it keeps the single pick.
    chain = level["diagnosis"].get("chain_builder")
    if chain is not None:
        required_clues = set(level["diagnosis"]["required_clues"]) | {c for g in any_of for c in g}
        for step in ("bottleneck", "symptom"):
            block = chain.get(step)
            if not block or not block.get("prompt") or not block.get("options"):
                errors.append(f"chain_builder.{step}: needs a prompt and options")
                continue
            opts = block["options"]
            if not 3 <= len(opts) <= 4:
                errors.append(f"chain_builder.{step}: needs 3 or 4 options (found {len(opts)})")
            if duplicates([o["id"] for o in opts]):
                errors.append(f"chain_builder.{step}: duplicate option ids")
            right = [o for o in opts if o.get("correct")]
            if len(right) != 1:
                errors.append(f"chain_builder.{step}: needs exactly one correct option (found {len(right)})")
            for o in opts:
                if o.get("correct") and o.get("clue") not in required_clues:
                    errors.append(f"chain_builder.{step}: the correct option must cite one of the required clues")
                if not o.get("correct") and "clue" in o:
                    errors.append(f"chain_builder.{step}: option '{o['id']}' is wrong but cites a clue")

    # Repair steps (optional): each one must name a real requirement
    req_ids = {r["id"] for r in level["solution"]["requirements"]}
    for step in level.get("repair_steps", []):
        if step["requirement"] not in req_ids:
            errors.append(f"repair_steps: unknown requirement '{step['requirement']}'")

    # Solution
    sol = level["solution"]
    if len(cards) != len(sol["cards"]):
        errors.append("duplicate card ids")
    zones = set(sol["zones"])
    for z in duplicates(sol["zones"]):
        errors.append(f"duplicate zone '{z}'")
    for r_id in duplicates(r["id"] for r in sol["requirements"]):
        errors.append(f"duplicate requirement id '{r_id}'")
    for rule in duplicates((r["rule"]["card"], r["rule"]["zone"]) for r in sol["requirements"]):
        errors.append(f"two requirements share the rule {rule[0]} -> {rule[1]}: one card would score twice")
    needed_cost = 0
    seen_needed = set()
    for r in sol["requirements"]:
        card, zone = r["rule"]["card"], r["rule"]["zone"]
        if card not in cards:
            errors.append(f"requirement {r['id']}: unknown card '{card}'")
            continue
        if zone not in zones:
            errors.append(f"requirement {r['id']}: unknown zone '{zone}'")
        if cards[card].get("decoy"):
            errors.append(f"requirement {r['id']}: needs card '{card}' which is marked decoy")
        if card not in seen_needed:
            seen_needed.add(card)
            needed_cost += cards[card]["cost"]
    if not any(c.get("decoy") for c in sol["cards"]):
        warnings.append("no decoy cards: the choice is too easy")
    if needed_cost > sol["budget"]:
        errors.append(f"a perfect plan costs {needed_cost} but the budget is {sol['budget']}")
    total_cost = sum(c["cost"] for c in sol["cards"])
    if total_cost <= sol["budget"]:
        warnings.append("budget covers every card: the budget is not a real constraint")

    # Decoy behaviour: every decoy has one (and only decoys do)
    for c in sol["cards"]:
        beh = c.get("decoy_behavior")
        if c.get("decoy") and not beh:
            errors.append(f"decoy card '{c['id']}' has no decoy_behavior")
        if beh and not c.get("decoy"):
            errors.append(f"card '{c['id']}' has decoy_behavior but is not a decoy")
        if beh:
            for key in ("short_term", "evening_peak"):
                low = beh[key].lower()
                for need in sol["requirements"]:
                    if need["rule"]["card"] in low or cards[need["rule"]["card"]]["label"].lower() in low:
                        errors.append(f"decoy '{c['id']}' {key} names a needed card")

    # Counter-arguments: a citizen's one-line reaction when a decoy, or a right card in a wrong place, is
    # placed. Written lines only; they may never name the card or zone the plan is still missing.
    npc_by_id = {n["id"]: n for n in level["npcs"]}
    seen_ca = set()
    req_cards = {need["rule"]["card"] for need in sol["requirements"]}
    for ca in sol.get("counter_arguments", []):
        key = (ca.get("kind"), ca.get("card"))
        where = f"counter_argument {ca.get('kind')}/{ca.get('card')}"
        if key in seen_ca:
            errors.append(f"{where}: duplicate")
        seen_ca.add(key)
        if ca.get("npc_id") not in npc_by_id:
            errors.append(f"{where}: unknown npc '{ca.get('npc_id')}'")
            continue
        if ca.get("kind") not in ("decoy", "wrong_zone"):
            errors.append(f"{where}: kind must be 'decoy' or 'wrong_zone'")
        card = cards.get(ca.get("card"))
        if card is None:
            errors.append(f"{where}: unknown card")
        elif ca["kind"] == "decoy" and not card.get("decoy"):
            errors.append(f"{where}: card is not a decoy")
        elif ca["kind"] == "wrong_zone" and ca["card"] not in req_cards:
            errors.append(f"{where}: card is not one a requirement needs")
        low = ca.get("says", "").lower()
        if not low or len(low) > 200:
            errors.append(f"{where}: 'says' must be 1 to 200 characters")
        if len(re.findall(r"[.!?](?:\s|$)", ca.get("says", "").strip())) > 1:
            errors.append(f"{where}: 'says' must be ONE sentence")
        for word in BANNED_IN_CITIZEN_TEXT:
            if word in low.split() or word + "s" in low.split():
                errors.append(f"{where}: says '{word}' (no game words in a citizen's mouth)")
        for need in sol["requirements"]:
            if need["rule"]["card"] != ca.get("card") and (need["rule"]["card"] in low or need["rule"]["card"].replace("_", " ") in low
                                                         or cards[need["rule"]["card"]]["label"].lower() in low):
                errors.append(f"{where}: names a card the plan still needs")
            if need["rule"]["zone"] in low or need["rule"]["zone"].replace("_", " ") in low:
                errors.append(f"{where}: names the zone '{need['rule']['zone']}'")
        if textcheck:
            for topic in npc_by_id[ca["npc_id"]].get("will_not_say", []):
                if textcheck.mentions_topic(ca.get("says", ""), topic):
                    errors.append(f"{where}: touches the citizen's will_not_say topic '{topic}'")
    for dc in (c["id"] for c in sol["cards"] if c.get("decoy")):
        if sol.get("counter_arguments") and ("decoy", dc) not in seen_ca:
            warnings.append(f"counter_arguments: no line for decoy '{dc}'")
    for rc in sorted(req_cards):
        if sol.get("counter_arguments") and ("wrong_zone", rc) not in seen_ca:
            warnings.append(f"counter_arguments: no wrong_zone line for '{rc}'")

    # Ripple model for the planning board preview
    ripple = sol.get("ripple")
    if ripple is None:
        errors.append("solution.ripple is missing (the planning board preview needs it)")
    else:
        for z in zones:
            if z not in ripple["zone_stress"]:
                errors.append(f"ripple: zone '{z}' has no zone_stress")
        for z in ripple["zone_stress"]:
            if z not in zones:
                errors.append(f"ripple: zone_stress for unknown zone '{z}'")
        for link in ripple["zone_links"]:
            for end in (link["from"], link["to"]):
                if end not in zones:
                    errors.append(f"ripple: link uses unknown zone '{end}'")
            if link["from"] == link["to"]:
                errors.append(f"ripple: link from '{link['from']}' to itself")
        # the simulation walks the links in order, so they must not form a loop
        graph: dict[str, list[str]] = {}
        for link in ripple["zone_links"]:
            graph.setdefault(link["from"], []).append(link["to"])
        state: dict[str, int] = {}

        def _loops(node: str) -> bool:
            state[node] = 1
            for nxt in graph.get(node, []):
                if state.get(nxt, 0) == 1 or (state.get(nxt, 0) == 0 and _loops(nxt)):
                    return True
            state[node] = 2
            return False

        if any(state.get(n, 0) == 0 and _loops(n) for n in list(graph)):
            errors.append("ripple: the zone links form a loop (they must run one way)")

    # World effects: one per requirement, matching its card and zone, using known prop groups
    try:
        with open(WORLD_PROPS, encoding="utf-8") as f:
            known_props = set(json.load(f).get(level["id"], []))
    except (OSError, json.JSONDecodeError):
        known_props = set()
        errors.append("contracts/world_props.json is missing or not valid JSON")
    effects = level.get("world_effects", [])
    by_req = {e["requirement"]: e for e in effects}
    if len(by_req) != len(effects):
        errors.append("world_effects: a requirement appears twice")
    for r in sol["requirements"]:
        e = by_req.get(r["id"])
        if e is None:
            errors.append(f"world_effects: nothing for requirement {r['id']}")
            continue
        if e["card"] != r["rule"]["card"] or e["zone"] != r["rule"]["zone"]:
            errors.append(f"world_effects {r['id']}: card/zone do not match the requirement's rule")
        if not e["hide_props"] and not e["show_props"]:
            errors.append(f"world_effects {r['id']}: changes nothing")
        for name in e["hide_props"] + e["show_props"]:
            if name not in known_props:
                errors.append(f"world_effects {r['id']}: prop group '{name}' is not listed in contracts/world_props.json")
        low = e["caption"].lower()
        for c_id, c in cards.items():
            if c.get("decoy") and (c_id in low or c["label"].lower() in low):
                errors.append(f"world_effects {r['id']}: caption mentions a decoy card")
    for e in effects:
        if e["requirement"] not in {r["id"] for r in sol["requirements"]}:
            errors.append(f"world_effects: unknown requirement '{e['requirement']}'")

    # Scoring
    sc = level["scoring"]
    if sc["unlock_next_at"] > sc["x"] + sc["y"] + sc["z"]:
        errors.append("unlock_next_at is higher than the maximum possible points")

    # Content to-dos
    card = level.get("real_world_card")
    if card is None:
        warnings.append("no real_world_card")
    elif "TODO" in card.get("text", "") or "TODO" in card.get("source", ""):
        warnings.append("real_world_card still has a TODO (needs a verified fact and source)")

    return errors, warnings


def main():
    args = sys.argv[1:]
    paths = [Path(a) for a in args] if args else sorted(LEVEL_DIR.glob("*.json"))
    if not paths:
        print("No level files found.")
        return 1
    failed = False
    for p in paths:
        errors, warnings = check_level(p)
        status = "FAIL" if errors else "ok"
        print(f"[{status}] {p.name}")
        for e in errors:
            print(f"    ERROR: {e}")
        for w in warnings:
            print(f"    warning: {w}")
        failed = failed or bool(errors)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
