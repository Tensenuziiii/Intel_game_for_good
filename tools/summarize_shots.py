#!/usr/bin/env python3
"""Turns docs/shots/<label>/ into markdown tables: performance (metrics.json) and look stats (the PNGs).

  python tools/summarize_shots.py baseline            # prints markdown
  python tools/summarize_shots.py baseline --out docs/look/00_baseline_tables.md

FPS from a software renderer (llvmpipe/lavapipe) is printed but flagged: only the Intel laptop's FPS counts.
"""
import argparse, json, os, sys
sys.path.insert(0, os.path.dirname(__file__))
import look_stats

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("label")
    ap.add_argument("--out")
    ns = ap.parse_args()
    d = os.path.join("docs", "shots", ns.label)
    rows = json.load(open(os.path.join(d, "metrics.json")))
    out = [f"### Performance ({ns.label})", "",
           "| renderer | tier | weather | camera | draw calls | primitives | video MB | FPS | adapter |", "|---|---|---|---|---|---|---|---|---|"]
    for r in sorted(rows, key=lambda r: (r["renderer"], r["tier"], r["weather"], r["camera"])):
        sw = " (software: ignore)" if "llvmpipe" in r["adapter"].lower() else ""
        out.append(f"| {r['renderer']} | {r['tier']} | {r['weather']} | {r['camera']} | {r['draw_calls']} | {r['primitives']} | {r['video_mem_mb']} | {r['fps']}{sw} | {r['adapter'][:28]} |")
    out += ["", f"### Look stats ({ns.label}, medium tier, forward_plus)", "",
            "| image | L median | L std | L p2 | L p98 | sat | shadow b* | highlight b* |", "|---|---|---|---|---|---|---|---|"]
    for r in sorted(rows, key=lambda r: (r["weather"], r["camera"])):
        if r["tier"] != "medium" or r["renderer"] != "forward_plus":
            continue
        s = look_stats.stats(os.path.join(d, r["file"]), [])
        out.append(f"| {r['file']} | {s['L_median']} | {s['L_std']} | {s['L_p2']} | {s['L_p98']} | {s['sat_mean']} | {s['shadow_b']} | {s['highlight_b']} |")
    text = "\n".join(out) + "\n"
    if ns.out:
        open(ns.out, "w").write(text)
    print(text)

if __name__ == "__main__":
    main()
