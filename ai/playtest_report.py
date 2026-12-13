#!/usr/bin/env python3
"""Turn playtest logs into the numbers docs/scoring_balance.md asks for.

During a playtest, start the service with a log and a tag per tester:

    python ai/server.py --playtest-log ai/logs/playtest.jsonl --playtest-tag tester1

Afterwards:

    python ai/playtest_report.py ai/logs/playtest.jsonl

Prints, per tester and level: planning-board tries until unlock (best single attempt
rule), first-try score, decoys used; then the targets from scoring_balance.md next to
the measured values; then every citizen reply the post-checks rejected (possible
leaks to fix in the level files). Standard library only.
"""
import argparse
import collections
import json
import statistics
import sys
from pathlib import Path


def load(paths):
    rows = []
    for p in paths:
        with open(p, encoding="utf-8") as f:
            for n, line in enumerate(f, 1):
                line = line.strip()
                if line:
                    try:
                        rows.append(json.loads(line))
                    except json.JSONDecodeError:
                        print(f"skipping bad line {p}:{n}", file=sys.stderr)
    return rows


def who(row):
    return row.get("tag") or row.get("session") or "?"


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("logs", nargs="+", type=Path)
    args = ap.parse_args(argv)
    rows = load(args.logs)
    if not rows:
        print("No rows found.")
        return 1

    evals = collections.defaultdict(list)  # (tester, level) -> evaluate rows in order
    for r in rows:
        if r.get("type") == "evaluate":
            evals[(who(r), r["level_id"])].append(r)

    print("## Planning board, per tester and level\n")
    print("| Tester | Level | Tries | Unlocked on try | First-try score | Best score | Decoys used |")
    print("|---|---|---|---|---|---|---|")
    per_level = collections.defaultdict(list)
    decoy_players, players = set(), set()
    first_scores = []
    for (tester, level), es in sorted(evals.items()):
        unlock_try = next((i for i, e in enumerate(es, 1)
                           if e.get("valid") and e["points"] >= e["unlock_next_at"]), None)
        decoys = sorted({d for e in es for d in e.get("decoys_used") or []})
        players.add((tester, level))
        if decoys:
            decoy_players.add((tester, level))
        first_scores.append(es[0]["points"])
        if unlock_try:
            per_level[level].append(unlock_try)
        print(f"| {tester} | {level} | {len(es)} | {unlock_try or 'not yet'} | {es[0]['points']} | "
              f"{max(e['points'] for e in es)} | {', '.join(decoys) or '-'} |")

    print("\n## Against the targets in docs/scoring_balance.md\n")
    print("| Measure | Target | Measured |")
    print("|---|---|---|")
    all_tries = [t for ts in per_level.values() for t in ts]
    if all_tries:
        print(f"| Tries to unlock | median 2, max 4 | median {statistics.median(all_tries)}, max {max(all_tries)} "
              f"({len(all_tries)} unlocks) |")
    else:
        print("| Tries to unlock | median 2, max 4 | nobody unlocked yet |")
    if first_scores:
        print(f"| First-try score | usually 100 or 250 | {sorted(first_scores)} |")
    if players:
        share = 100 * len(decoy_players) / len(players)
        print(f"| Players who used a decoy at least once | 50-80% | "
              f"{share:.0f}% ({len(decoy_players)} of {len(players)}) |")

    chats = [r for r in rows if r.get("type") == "chat"]
    if chats:
        llm = sum(1 for c in chats if c.get("source") == "llm")
        print(f"\n## Citizens\n\n{len(chats)} chat turns, {llm} written by the model, "
              f"{len(chats) - llm} scripted.")
        rejected = [c for c in chats if c.get("rejected")]
        reasons = collections.Counter(c["rejected"] for c in rejected)
        if rejected:
            print("\nRejected model replies (the player saw a scripted line instead):\n")
            for reason, n in reasons.most_common():
                print(f"- {n} x {reason}")
            print("\nExamples worth checking against the level's will_not_say lists:\n")
            for c in rejected[:15]:
                print(f"- {c['level_id']}/{c['npc_id']}: asked {c.get('player_text')!r} -> "
                      f"model said {c.get('raw_model_text')!r} ({c['rejected']})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
