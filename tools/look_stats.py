#!/usr/bin/env python3
"""Colour-grade statistics for screenshots and reference photos.

  python tools/look_stats.py docs/shots/baseline/*.png [--mask x0,y0,x1,y1 ...] [--json out.json]

Per image: median / std / p2 / p98 of CIE L* (0-100), mean HSV saturation (0-1) and the mean Lab a*, b* of
shadows (darkest 20% of pixels) and highlights (brightest 20%). Warm highlights + cool shadows show as
highlight b* > shadow b*. Masks are fractions of the image (x0,y0,x1,y1 in 0..1) and are excluded, e.g. a
watermark or UI: --mask 0.70,0.88,1.0,1.0  (g2/g3 carry a logo at the bottom right).
Needs numpy and Pillow only.
"""
import argparse, json, sys
import numpy as np
from PIL import Image

def srgb_to_lab(rgb):
    c = rgb / 255.0
    lin = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    m = np.array([[0.4124564, 0.3575761, 0.1804375], [0.2126729, 0.7151522, 0.0721750], [0.0193339, 0.1191920, 0.9503041]])
    xyz = lin @ m.T / np.array([0.95047, 1.0, 1.08883])
    f = np.where(xyz > 216 / 24389, np.cbrt(xyz), (24389 / 27 * xyz + 16) / 116)
    return 116 * f[:, 1] - 16, 500 * (f[:, 0] - f[:, 1]), 200 * (f[:, 1] - f[:, 2])

def stats(path, masks):
    im = Image.open(path).convert("RGB")
    a = np.asarray(im)
    h, w = a.shape[:2]
    keep = np.ones((h, w), bool)
    for x0, y0, x1, y1 in masks:
        keep[int(y0 * h):int(y1 * h), int(x0 * w):int(x1 * w)] = False
    px = a[keep].reshape(-1, 3).astype(np.float64)
    L, A, B = srgb_to_lab(px)
    mx, mn = px.max(1), px.min(1)
    sat = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-9), 0.0)
    lo, hi = np.percentile(L, 20), np.percentile(L, 80)
    sh, hl = L <= lo, L >= hi
    return {
        "file": str(path), "size": f"{w}x{h}", "pixels_used": int(px.shape[0]),
        "L_median": round(float(np.median(L)), 1), "L_std": round(float(L.std()), 1),
        "L_p2": round(float(np.percentile(L, 2)), 1), "L_p98": round(float(np.percentile(L, 98)), 1),
        "sat_mean": round(float(sat.mean()), 3),
        "shadow_a": round(float(A[sh].mean()), 1), "shadow_b": round(float(B[sh].mean()), 1),
        "highlight_a": round(float(A[hl].mean()), 1), "highlight_b": round(float(B[hl].mean()), 1),
    }

def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("images", nargs="+")
    ap.add_argument("--mask", action="append", default=[], help="x0,y0,x1,y1 as fractions; repeatable")
    ap.add_argument("--json", help="also write the results here")
    ns = ap.parse_args()
    masks = [tuple(float(v) for v in m.split(",")) for m in ns.mask]
    rows = [stats(p, masks) for p in ns.images]
    cols = ["L_median", "L_std", "L_p2", "L_p98", "sat_mean", "shadow_a", "shadow_b", "highlight_a", "highlight_b"]
    print(f"{'file':44s} " + " ".join(f"{c:>11s}" for c in cols))
    for r in rows:
        print(f"{r['file'][-44:]:44s} " + " ".join(f"{r[c]:11.2f}" for c in cols))
    if ns.json:
        with open(ns.json, "w") as f:
            json.dump(rows, f, indent=2)

if __name__ == "__main__":
    sys.exit(main())
