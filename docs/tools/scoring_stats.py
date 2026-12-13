#!/usr/bin/env python3
"""Difficulty numbers for each level's planning board (Hitesh's balancing helper).

    python docs/tools/scoring_stats.py

For every level it enumerates every plan a player could afford (each card used at
most once, placed in any zone) and reports how many plans meet 0/1/2/3 requirements.
This is a property of the level data, NOT a prediction of how real players behave;
real numbers come from playtests (docs/playtest_sheet.md).
"""
import itertools, json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

def points(sc, met):
    return [0, sc["x"], sc["x"] + sc["y"], sc["x"] + sc["y"] + sc["z"]][met]

for path in sorted((ROOT / "content" / "levels").glob("*.json")):
    lv = json.loads(path.read_text(encoding="utf-8"))
    sol, sc = lv["solution"], lv["scoring"]
    cards, zones = sol["cards"], sol["zones"]
    rules = {(r["rule"]["card"], r["rule"]["zone"]) for r in sol["requirements"]}
    counts = [0, 0, 0, 0]
    for k in range(1, len(cards) + 1):
        for subset in itertools.combinations(cards, k):
            if sum(c["cost"] for c in subset) > sol["budget"]:
                continue
            for zs in itertools.product(zones, repeat=k):
                met = sum((c["id"], z) in rules for c, z in zip(subset, zs))
                counts[met] += 1
    total = sum(counts)
    perfect = sum(c["cost"] for c in cards if any(c["id"] == r[0] for r in rules))
    unlock_needs = next(m for m in range(4) if points(sc, m) >= sc["unlock_next_at"])
    print(f"{lv['id']}: budget {sol['budget']}, perfect plan costs {perfect}, "
          f"{len(cards)} cards ({sum(1 for c in cards if c.get('decoy'))} decoys), {len(zones)} zones")
    print(f"   points for 1/2/3 met: {points(sc,1)}/{points(sc,2)}/{points(sc,3)}, "
          f"unlock at {sc['unlock_next_at']} -> needs {unlock_needs} of 3")
    print(f"   affordable plans: {total}; meeting 0/1/2/3: " +
          "/".join(str(c) for c in counts) + f"  (3 of 3 = {counts[3]/total:.3%} of plans)")
