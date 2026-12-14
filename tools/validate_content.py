#!/usr/bin/env python3
"""Check level files in content/levels/ against the contract.

    python tools/validate_content.py                 # check every level
    python tools/validate_content.py content/levels/krm_l1.json

Standard library only. If the 'jsonschema' package is installed it also checks
contracts/level.schema.json. Exit code 1 if any ERROR is found (warnings do not fail).
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LEVEL_DIR = ROOT / "content" / "levels"
SCHEMA = ROOT / "contracts" / "level.schema.json"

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
                for line in npc["scripted_lines"]:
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
    for clue in level["diagnosis"]["required_clues"]:
        if clue not in revealed:
            errors.append(f"required clue '{clue}' is never revealed by any shard or event")

    # Diagnosis
    correct = [c for c in level["diagnosis"]["causes"] if c["correct"]]
    if len(correct) != 1:
        errors.append(f"diagnosis must have exactly one correct cause (found {len(correct)})")

    # Solution
    sol = level["solution"]
    cards = {c["id"]: c for c in sol["cards"]}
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
