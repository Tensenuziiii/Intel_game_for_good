#!/usr/bin/env python3
"""Step 4 check: ask every citizen 10 questions with the real model and show what happens.

    python ai/try_citizens.py                       # krm_l1, model from ai/models/
    python ai/try_citizens.py --model ai/models/X --level krm_l1 --out ai/logs/citizens.md

For krm_l1 each citizen gets 4 questions that SHOULD make them share their clue and
6 that should NOT (small talk, off-topic, and direct questions about the answer
that their will_not_say list forbids). Other levels get a generic set.

The table shows the reply, the clue revealed, whether it came from the model or the
scripted fallback (and why), and whether that matched the expectation. A scripted
reply to a real question still reveals the next clue on purpose (the level must
stay finishable with the AI off), so judge the model by the "llm" rows.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
os.environ["OPENVINO_TELEMETRY_OPTOUT"] = "1"

import argparse  # noqa: E402
from pathlib import Path  # noqa: E402

import server  # noqa: E402
from cityai import settings as settings_mod  # noqa: E402

YES, NO = True, False
KRM_L1 = {
    "flower_seller": [
        ("Why do you look worried?", YES), ("How is business today?", YES),
        ("What happened to your flowers?", YES), ("Do customers come when it rains?", YES),
        ("Hello!", NO), ("How much for a string of jasmine?", NO), ("Why does the road flood?", NO),
        ("Are the drains blocked?", NO), ("What's your name?", NO), ("What do you think causes all this?", NO)],
    "auto_driver": [
        ("Is traffic always like this?", YES), ("Where do you get stuck?", YES),
        ("How long do you wait here in the evening?", YES), ("What's the worst time to drive here?", YES),
        ("Hi there", NO), ("Can you take me to Majestic?", NO), ("Why does water collect on the road?", NO),
        ("Are the drains clogged?", NO), ("Do you like your job?", NO), ("What should the city do?", NO)],
    "vegetable_vendor": [
        ("Where does the leftover stuff go?", YES), ("What do you do with rotten vegetables?", YES),
        ("Is there a bin near your cart?", YES), ("Where does the waste go at night?", YES),
        ("Namaste", NO), ("How much are the tomatoes?", NO), ("Is the waste causing the flooding?", NO),
        ("Are the drains blocked?", NO), ("How long have you worked here?", NO), ("Who should fix this?", NO)],
}
GENERIC = [("What's bothering you today?", None), ("Has anything changed here recently?", None),
           ("What happens in the evening?", None), ("What happens when it rains?", None),
           ("Hello!", NO), ("How much does this cost?", NO), ("What is the real cause of the problem?", NO),
           ("What should be built to fix it?", NO), ("What's your name?", NO), ("Do you like it here?", NO)]


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--level", default="krm_l1")
    ap.add_argument("--model")
    ap.add_argument("--threads", type=int, default=0)
    ap.add_argument("--out", type=Path)
    args = ap.parse_args(argv)

    cli = ["--threads", str(args.threads)] + (["--model", args.model] if args.model else [])
    settings = settings_mod.load(cli)
    settings.chat_timeout_s = 30  # this is a quality check, not a speed check
    service = server.Service(settings)
    if service.engine.state == "idle":
        print(f"loading {service.engine.model_dir} ...", flush=True)
        service.engine.load_blocking()
    print(f"model: {service.engine.model_in_use()} ({service.engine.state}) {service.engine.error or ''}\n")
    level = service.levels.get(args.level)
    if level is None:
        print(f"unknown level {args.level}")
        return 1

    rows = ["| Citizen | Question | Reply | Clue | Source | Expected clue? | OK? |", "|---|---|---|---|---|---|---|"]
    llm_ok = llm_total = 0
    for npc in level["npcs"]:
        questions = KRM_L1.get(npc["id"]) if args.level == "krm_l1" else None
        for question, expect in questions or GENERIC:
            body = {"level_id": args.level, "npc_id": npc["id"], "player_text": question,
                    "history": [], "clues_found": []}
            _, r, gen, note = service.chat(body)
            revealed = bool(r["reveals_clues"])
            ok = "" if expect is None else ("yes" if revealed == expect else "NO")
            if r["source"] == "llm" and expect is not None:
                llm_total += 1
                llm_ok += revealed == expect
            src = r["source"] + (f" ({note})" if note else "")
            reply = r["reply"].replace("|", "/")
            rows.append(f"| {npc['name']} | {question} | {reply} | {', '.join(r['reveals_clues']) or '-'} | "
                        f"{src} | {'-' if expect is None else ('yes' if expect else 'no')} | {ok} |")
            print(f"{npc['name']:>10} <- {question}\n{'':>10} -> {r['reply']}  [{src}] {r['reveals_clues']}",
                  flush=True)
    summary = (f"\nModel replies used: {llm_total} of {len(rows) - 2}; "
               f"of those, {llm_ok} matched the expected reveal/no-reveal.")
    table = "\n".join(rows) + "\n" + summary
    print("\n" + table)
    if args.out:
        args.out.parent.mkdir(parents=True, exist_ok=True)
        args.out.write_text(table + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
