#!/usr/bin/env python3
"""Step 6: the Intel benchmark. Same model, same prompts, same CPU, two setups.

    python ai/bench_compare.py --hf-model ai/models/hf/Qwen2.5-1.5B-Instruct ^
                               --ov-model ai/models/Qwen2.5-1.5B-Instruct-int4-ov

  (a) unoptimised baseline: Hugging Face Transformers + PyTorch, FP32, on the CPU
  (b) optimised: OpenVINO GenAI with the INT4 OpenVINO model, on the CPU
  (c) thread / core-type sweep for (b) while a game-like CPU load runs, to find the
      setting that leaves the most CPU for the game
and writes docs/benchmarks.md, including a table that says which number goes into
each [NUMBER] blank in docs/demo_script.md and docs/pitch_outline.md.

Run it on the demo laptop, plugged in, Windows power mode "Best performance", other
apps closed. Then unplug and run again with --tag battery (the demo checklist asks
for both). Nothing in the output is estimated: what wasn't measured says so.

Options: --skip-baseline (no PyTorch installed), --skip-sweep, --quick (fewer sweep
settings), --tokens 30 (reply length), --out PATH.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
os.environ["OPENVINO_TELEMETRY_OPTOUT"] = "1"  # OpenVINO reports usage by default; see README
os.environ.setdefault("HF_HUB_OFFLINE", "1")

import argparse  # noqa: E402
import multiprocessing as mp  # noqa: E402
import time  # noqa: E402
from pathlib import Path  # noqa: E402

from cityai import benchutil as bu  # noqa: E402
from cityai.llm import LLMEngine, decode_speed  # noqa: E402
from cityai.settings import ROOT, Settings  # noqa: E402

GOAL_S = 3.0


# ---- (a) Transformers baseline --------------------------------------------------------
def run_transformers(model_dir, prompts, tokens):
    import torch
    from transformers import AutoModelForCausalLM, AutoTokenizer
    from transformers.generation.streamers import BaseStreamer

    class FirstToken(BaseStreamer):
        def __init__(self):
            self.puts, self.first = 0, None

        def put(self, value):
            self.puts += 1
            if self.puts == 2 and self.first is None:  # put #1 is the prompt itself
                self.first = time.perf_counter()

        def end(self):
            pass

    t = time.perf_counter()
    tok = AutoTokenizer.from_pretrained(model_dir)
    model = AutoModelForCausalLM.from_pretrained(model_dir, torch_dtype=torch.float32)
    model.eval()
    load_s = time.perf_counter() - t

    def one(messages):
        text = tok.apply_chat_template(messages, add_generation_prompt=True, tokenize=False)
        inputs = tok(text, return_tensors="pt")
        s = FirstToken()
        t0 = time.perf_counter()
        with torch.inference_mode():
            out = model.generate(**inputs, max_new_tokens=tokens, min_new_tokens=tokens,
                                 do_sample=False, streamer=s, pad_token_id=tok.eos_token_id)
        t1 = time.perf_counter()
        n = out.shape[1] - inputs["input_ids"].shape[1]
        ttft = (s.first or t1) - t0
        return {"ttft_ms": ttft * 1000, "reply_s": t1 - t0, "tps": decode_speed(n, ttft, t1 - t0), "n": n}

    one(prompts[0])  # warm-up
    runs = [one(m) for m in prompts]
    import transformers
    return {"load_s": load_s, "threads": torch.get_num_threads(), "runs": runs,
            "size_gb": bu.folder_size_gb(model_dir), "torch": torch.__version__,
            "transformers": transformers.__version__}


# ---- (b) OpenVINO ----------------------------------------------------------------------
def run_openvino(model_dir, prompts, tokens, threads=0, core_type="ANY_CORE"):
    engine = LLMEngine(Settings(threads=threads, core_type=core_type, temperature=0), Path(model_dir))
    t = time.perf_counter()
    engine.load_blocking()
    if engine.state != "ready":
        raise RuntimeError(engine.error)
    ready_s = time.perf_counter() - t
    runs = []
    for m in prompts:
        r = engine._generate_now(m, max_new_tokens=tokens, deadline=time.monotonic() + 600,
                                 temperature=0, ignore_eos=True)
        runs.append({"ttft_ms": r.ttft_ms, "reply_s": r.total_ms / 1000, "tps": r.tokens_per_sec, "n": r.n_tokens})
    return {"load_s": engine.load_seconds, "ready_s": ready_s, "runs": runs,
            "size_gb": bu.folder_size_gb(model_dir)}


def summarise(result):
    runs = result["runs"]
    return {"ttft_ms": bu.median([r["ttft_ms"] for r in runs]), "tps": bu.median([r["tps"] for r in runs]),
            "reply_s": bu.median([r["reply_s"] for r in runs]), "n": runs[0]["n"]}


# ---- (c) sweep: the AI runs in its own low-priority process, like the real service ----
def _ai_worker(model_dir, tokens, threads, core_type, low_priority, ready, go, out):
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from cityai import winproc
    if low_priority:
        winproc.lower_own_priority()  # only this process: the probe processes stay normal
    try:
        prompts = bu.citizen_prompts()
        engine = LLMEngine(Settings(threads=threads, core_type=core_type, temperature=0), Path(model_dir))
        engine.load_blocking()
        if engine.state != "ready":
            out.put({"error": engine.error})
            ready.set()
            return
        ready.set()
        go.wait()
        runs = []
        for m in prompts:
            r = engine._generate_now(m, max_new_tokens=tokens, deadline=time.monotonic() + 600,
                                     temperature=0, ignore_eos=True)
            runs.append({"ttft_ms": r.ttft_ms, "reply_s": r.total_ms / 1000, "tps": r.tokens_per_sec, "n": r.n_tokens})
        out.put({"runs": runs})
    except Exception as e:
        out.put({"error": f"{type(e).__name__}: {e}"})
        ready.set()


def _get_while_alive(proc, queue, timeout_s):
    """A result from the worker, or an error if it crashed (a native crash in OpenVINO
    kills the process without any Python exception, so don't wait forever)."""
    import queue as queue_mod
    end = time.monotonic() + timeout_s
    while time.monotonic() < end:
        try:
            return queue.get(timeout=0.5)
        except queue_mod.Empty:
            if not proc.is_alive():
                try:
                    return queue.get(timeout=0.5)
                except queue_mod.Empty:
                    return {"error": f"AI process crashed (exit code {proc.exitcode})"}
    return {"error": "timed out"}


def sweep_one(model_dir, tokens, threads, core_type, work_n, low_priority):
    ctx = mp.get_context("spawn")
    ready, go, out = ctx.Event(), ctx.Event(), ctx.Queue()
    p = ctx.Process(target=_ai_worker, args=(model_dir, tokens, threads, core_type, low_priority, ready, go, out))
    p.start()
    end = time.monotonic() + 600
    while not ready.wait(0.5):
        if not p.is_alive() or time.monotonic() > end:
            p.join(1)
            return {"error": f"AI process crashed while loading (exit code {p.exitcode})"}
    if not out.empty():  # the worker reported a load error
        res = out.get()
        p.join(5)
        return res
    with bu.GameProbe(work_n) as probe:
        go.set()
        res = _get_while_alive(p, out, 1200)
    p.join(10)
    if "error" not in res:
        res["probe"] = probe.summary()
    return res


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--hf-model", type=Path, help="original Hugging Face model folder (baseline)")
    ap.add_argument("--ov-model", type=Path, required=True, help="OpenVINO model folder (INT4/INT8)")
    ap.add_argument("--tokens", type=int, default=30)
    ap.add_argument("--skip-baseline", action="store_true")
    ap.add_argument("--skip-sweep", action="store_true")
    ap.add_argument("--quick", action="store_true", help="sweep fewer settings")
    ap.add_argument("--threads", default="2,4,6,8,0", help="sweep thread counts (0 = OpenVINO default)")
    ap.add_argument("--core-types", default="ANY_CORE,PCORE_ONLY,ECORE_ONLY")
    ap.add_argument("--normal-priority", action="store_true", help="don't lower the AI's priority in the sweep")
    ap.add_argument("--tag", default="", help="e.g. 'plugged in' or 'battery', added to the title")
    ap.add_argument("--out", type=Path, default=ROOT / "docs" / "benchmarks.md")
    args = ap.parse_args(argv)

    info = bu.machine_info()
    prompts = bu.citizen_prompts()
    measured = {}
    print(f"CPU: {info.get('cpu')} | power: {info.get('power')}")
    if "BATTERY" in str(info.get("power")) and not args.tag:
        args.tag = "on battery"

    # (a) + (b)
    base = None
    if not args.skip_baseline:
        if not args.hf_model:
            print("no --hf-model given; skipping the baseline (use --skip-baseline to silence this)")
        else:
            print("baseline: Transformers FP32 ...", flush=True)
            base = run_transformers(args.hf_model, prompts, args.tokens)
    print("optimised: OpenVINO, default settings ...", flush=True)
    ov_default = run_openvino(args.ov_model, prompts, args.tokens)
    sb, so = (summarise(base) if base else None), summarise(ov_default)
    measured.update(ov_tps=so["tps"], ov_reply_s=so["reply_s"], ai_ready_s=ov_default["ready_s"],
                    model_gb=ov_default["size_gb"], model_desc=args.ov_model.name)
    if sb:
        measured.update(base_tps=sb["tps"], base_reply_s=sb["reply_s"])

    # (c)
    sweep_rows, best = [], None
    if not args.skip_sweep:
        threads = [int(x) for x in args.threads.split(",")]
        cores = args.core_types.split(",")
        if args.quick:
            threads, cores = [2, 4, 0], ["ANY_CORE", "PCORE_ONLY"]
        print("calibrating the game-like load ...", flush=True)
        work_n = bu.calibrate_work(10.0)
        with bu.GameProbe(work_n) as idle:
            time.sleep(4)
        idle_s = idle.summary()
        for c in cores:
            for t in threads:
                print(f"sweep: threads={t or 'auto'} cores={c} ...", flush=True)
                res = sweep_one(args.ov_model, args.tokens, t, c, work_n, not args.normal_priority)
                if "error" in res:
                    sweep_rows.append({"threads": t, "core": c, "error": res["error"]})
                    continue
                s = summarise(res)
                sweep_rows.append({"threads": t, "core": c, **s, **res["probe"]})
        ok = [r for r in sweep_rows if "error" not in r]
        meeting = [r for r in ok if r["reply_s"] <= GOAL_S] or ok
        if meeting:
            best = min(meeting, key=lambda r: (r["over_budget_pct"], r["p95_ms"], r["reply_s"]))
            measured.update(chat_reply_ms=best["reply_s"] * 1000, chat_reply_s=best["reply_s"])
    else:
        measured.update(chat_reply_ms=so["reply_s"] * 1000, chat_reply_s=so["reply_s"])

    # ---- write docs/benchmarks.md ----
    title = "# Benchmarks" + (f" ({args.tag})" if args.tag else "")
    md = [title, "",
          f"Generated by `ai/bench_compare.py`. **Every number here was measured on the machine below on "
          f"{info['date']}.** Re-run on the demo laptop before quoting anything; don't mix numbers from "
          "different machines.", "", "## Machine", "", bu.machine_table(info), "", "## Method", "",
          f"- Prompts: the {len(prompts)} citizen questions from `docs/demo_script.md`, built exactly as "
          "`/npc/chat` builds them (persona, facts, rules).",
          f"- Every reply is forced to {args.tokens} new tokens (greedy decoding, end-of-text ignored), "
          "so each setup does the same work.",
          "- Reply time: from the generate call to the last token. First token: when the first text is "
          "streamed. Tokens/s: (tokens - 1) / (reply time - first token).",
          "- One warm-up run, then the median of the prompts.", "",
          "## 1. Before and after: same model, same prompts, same CPU", "",
          "| Setup | Model on disk | Load (s) | First token (ms) | Tokens/s | Reply time (s) |",
          "|---|---|---|---|---|---|"]
    if sb:
        md.append(f"| Unoptimised: Hugging Face Transformers {base['transformers']}, PyTorch {base['torch']} FP32, "
                  f"{base['threads']} threads (`{args.hf_model.name}`) | {base['size_gb']:.2f} GB | "
                  f"{base['load_s']:.1f} | {sb['ttft_ms']:.0f} | {sb['tps']:.1f} | {sb['reply_s']:.2f} |")
    else:
        md.append("| Unoptimised baseline | not measured | | | | |")
    md.append(f"| Optimised: OpenVINO GenAI, default CPU settings (`{args.ov_model.name}`) | "
              f"{ov_default['size_gb']:.2f} GB | {ov_default['load_s']:.1f} | {so['ttft_ms']:.0f} | "
              f"{so['tps']:.1f} | {so['reply_s']:.2f} |")
    if sb and sb["tps"] > 0 and so["reply_s"] > 0:
        md += ["", f"Speed-up on this CPU: **{so['tps'] / sb['tps']:.1f}x tokens per second**, "
               f"**{sb['reply_s'] / so['reply_s']:.1f}x faster reply**. Smaller files too: "
               f"{base['size_gb']:.2f} GB -> {ov_default['size_gb']:.2f} GB."]
    md += ["", f"AI ready after start (model load + warm-up): **{ov_default['ready_s']:.1f} s**."]

    md += ["", "## 2. Thread and core settings while a game-like load runs", ""]
    if sweep_rows:
        md += [f"The AI runs in its own {'normal' if args.normal_priority else 'below-normal'}-priority "
               "process, like the service. Meanwhile two processes each do a fixed slice of CPU work per "
               "frame at 30 fps, like a game's main and render threads (a synthetic probe, not the real "
               "game; real fps comes from the game overlay). Without the AI their p95 frame work was "
               f"**{idle_s['p95_ms']} ms** with {idle_s['over_budget_pct']}% of frames over the 33.3 ms budget.", "",
               "| Threads | Cores | First token (ms) | Tokens/s | Reply (s) | Probe p95 frame (ms) | "
               "Probe frames over budget |", "|---|---|---|---|---|---|---|"]
        for r in sweep_rows:
            if "error" in r:
                md.append(f"| {r['threads'] or 'auto'} | {r['core']} | failed: {r['error']} | | | | |")
            else:
                md.append(f"| {r['threads'] or 'auto'} | {r['core']} | {r['ttft_ms']:.0f} | {r['tps']:.1f} | "
                          f"{r['reply_s']:.2f} | {r['p95_ms']} | {r['over_budget_pct']}% |")
    else:
        md.append("Not run (`--skip-sweep`).")

    md += ["", "## 3. Recommended service setting", ""]
    if best:
        goal = "meets" if best["reply_s"] <= GOAL_S else "does NOT meet (none did)"
        md += [f"`threads={best['threads']}`, `core_type={best['core']}`: the fewest slow game frames among "
               f"settings with a reply of {GOAL_S:.0f} s or less; it {goal} the {GOAL_S:.0f} s goal "
               f"({best['reply_s']:.2f} s reply, {best['tps']:.1f} tokens/s).", "",
               "Put it in `ai/settings.json` (the installer copies it):", "", "```json",
               f'{{"threads": {best["threads"]}, "core_type": "{best["core"]}"}}', "```"]
    else:
        md.append("No sweep, so no recommendation. The service default is threads=4, ANY_CORE.")

    md += ["", "## 4. Numbers for the demo script and pitch", "",
           "Copy these into the [NUMBER] blanks. Anything marked *not measured* stays blank.", "",
           bu.fill_in_table(measured), ""]

    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text("\n".join(md), encoding="utf-8")
    print("\n".join(md))
    print(f"\nwritten to {args.out}")
    return 0


if __name__ == "__main__":
    mp.freeze_support()
    sys.exit(main())
