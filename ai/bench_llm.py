#!/usr/bin/env python3
"""Step 1: which model size is fast enough? Compare 2-3 OpenVINO models on this CPU.

    python ai/bench_llm.py                          # every model in ai/models/
    python ai/bench_llm.py ai/models/A ai/models/B  # just these
    python ai/bench_llm.py --threads 4 --out ai/logs/model_comparison.md

For each model: load time, then the 5 demo-script citizen prompts with each reply
forced to 30 new tokens (about one citizen sentence or two). Reports median time to
first token, tokens/s and reply time, and whether it meets the 2-3 s goal (an
estimate from the brief, not a measured fact). It also runs the same questions
through the real citizen post-checks and counts how many model replies would have
been used, because a fast model that keeps failing the checks is no good either.

Every number printed was measured on this machine just now. Pick the biggest model
that meets the goal, then measure again on the demo laptop.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
os.environ["OPENVINO_TELEMETRY_OPTOUT"] = "1"  # OpenVINO reports usage by default; see README

import argparse  # noqa: E402
import time  # noqa: E402
from pathlib import Path  # noqa: E402

from cityai import benchutil as bu  # noqa: E402
from cityai import npc as npc_mod  # noqa: E402
from cityai.llm import LLMEngine  # noqa: E402
from cityai.settings import AI_DIR, Settings, list_models  # noqa: E402

GOAL_S = 3.0


def bench_model(model_dir, args, level):
    settings = Settings(device=args.device, threads=args.threads, core_type=args.core_type, temperature=0)
    engine = LLMEngine(settings, Path(model_dir))
    t = time.perf_counter()
    engine.load_blocking()
    if engine.state != "ready":
        return {"model": Path(model_dir).name, "error": engine.error}
    ready_s = time.perf_counter() - t

    runs = []
    for messages in bu.citizen_prompts(level):
        res = engine._generate_now(messages, max_new_tokens=args.tokens, deadline=time.monotonic() + 600,
                                   temperature=0, ignore_eos=True)
        runs.append(res)

    # Quality check: natural replies (not forced), through the real post-checks.
    passed, examples = 0, []
    for npc_id, question in bu.DEMO_QUESTIONS:
        npc = next(n for n in level["npcs"] if n["id"] == npc_id)
        messages, tags = npc_mod.build_messages(level, npc, question, [], [])
        res = engine._generate_now(messages, max_new_tokens=60, deadline=time.monotonic() + 600,
                                   temperature=0)
        try:
            reply, clues = npc_mod.process_model_reply(res.text, npc, level, tags, question)
            passed += 1
            examples.append(f"{npc['name']} <- {question!r}: {reply!r} {clues or ''}")
        except npc_mod.Rejected as e:
            examples.append(f"{npc['name']} <- {question!r}: REJECTED ({e}) raw={res.text[:120]!r}")

    return {
        "model": Path(model_dir).name,
        "size_gb": bu.folder_size_gb(model_dir),
        "load_s": engine.load_seconds,
        "ready_s": ready_s,
        "ttft_ms": bu.median([r.ttft_ms for r in runs]),
        "tps": bu.median([r.tokens_per_sec for r in runs]),
        "reply_s": bu.median([r.total_ms for r in runs]) / 1000,
        "tokens": runs[0].n_tokens,
        "passed": passed,
        "examples": examples,
    }


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("models", nargs="*", help="model folders (default: all in ai/models/)")
    ap.add_argument("--device", default="CPU")
    ap.add_argument("--threads", type=int, default=0, help="0 = OpenVINO default")
    ap.add_argument("--core-type", default="ANY_CORE", choices=("ANY_CORE", "PCORE_ONLY", "ECORE_ONLY"))
    ap.add_argument("--tokens", type=int, default=30)
    ap.add_argument("--out", type=Path, help="also write the table to this markdown file")
    args = ap.parse_args(argv)

    models = [Path(m) for m in args.models] or list_models(AI_DIR / "models")
    if not models:
        print("No models found. Download some first, e.g.\n"
              "  python ai/get_model.py ov OpenVINO/Qwen2.5-1.5B-Instruct-int4-ov")
        return 1

    info = bu.machine_info()
    print(f"CPU: {info.get('cpu')} | power: {info.get('power')} | threads: {args.threads or 'auto'} "
          f"| cores: {args.core_type}\n")
    level = bu.load_level()
    results = []
    for m in models:
        print(f"benchmarking {m} ...", flush=True)
        r = bench_model(m, args, level)
        results.append(r)
        for line in r.get("examples", []):
            print("   ", line)

    lines = [f"Measured {info['date']} on {info.get('cpu')}, {info.get('power')}, "
             f"threads={args.threads or 'auto'}, cores={args.core_type}, {args.tokens}-token replies.", "",
             "| Model | Size on disk | Load (s) | First token (ms) | Tokens/s | Reply (s) | Meets ≤3 s goal? "
             "| Replies passing checks |",
             "|---|---|---|---|---|---|---|---|"]
    for r in results:
        if "error" in r:
            lines.append(f"| {r['model']} | failed to load: {r['error']} | | | | | | |")
            continue
        lines.append(f"| {r['model']} | {r['size_gb']:.2f} GB | {r['load_s']:.1f} | {r['ttft_ms']:.0f} | "
                     f"{r['tps']:.1f} | {r['reply_s']:.2f} | {'yes' if r['reply_s'] <= GOAL_S else 'no'} | "
                     f"{r['passed']} of {len(bu.DEMO_QUESTIONS)} |")
    table = "\n".join(lines)
    print("\n" + table)
    if args.out:
        args.out.parent.mkdir(parents=True, exist_ok=True)
        args.out.write_text(table + "\n", encoding="utf-8")
        print(f"\nwritten to {args.out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
