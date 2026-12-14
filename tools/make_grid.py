#!/usr/bin/env python3
"""Builds the comparison grids used by docs/final_report.md.

  python tools/make_grid.py          # writes docs/shots/final/grid_*.png

grid_before_after.png : rows = CAM_GATE / CAM_FLOWERS / CAM_STREET, columns = baseline (original street) and final, dry.
grid_tiers.png        : CAM_STREET dry, columns = Low / Medium / High (same grade, different cost).
grid_weather.png      : CAM_STREET, columns = dry / rain, medium tier.
"""
import os
from PIL import Image, ImageDraw

SHOTS = os.path.join("docs", "shots")
W, H = 640, 360

def load(label, cam, weather, tier, suffix=""):
    p = os.path.join(SHOTS, label, f"{cam}_{weather}_{tier}{suffix}.png")
    if not os.path.exists(p):
        return Image.new("RGB", (W, H), (60, 60, 60))
    return Image.open(p).convert("RGB").resize((W, H), Image.LANCZOS)

def grid(rows, cols, cells, path, row_labels=None, col_labels=None):
    top = 28 if col_labels else 0
    left = 0
    img = Image.new("RGB", (cols * W, rows * H + top), (20, 20, 24))
    d = ImageDraw.Draw(img)
    for i, (r, c, im, label) in enumerate(cells):
        img.paste(im, (c * W, top + r * H))
        d.rectangle((c * W + 4, top + r * H + 4, c * W + 4 + 8 * len(label) + 8, top + r * H + 22), fill=(0, 0, 0))
        d.text((c * W + 8, top + r * H + 7), label, fill=(255, 255, 255))
    if col_labels:
        for c, t in enumerate(col_labels):
            d.text((c * W + 8, 8), t, fill=(255, 255, 255))
    img.save(path)
    print("wrote", path)

def main():
    out = os.path.join(SHOTS, "final")
    os.makedirs(out, exist_ok=True)
    cams = ["CAM_GATE", "CAM_FLOWERS", "CAM_STREET"]
    cells = []
    for r, cam in enumerate(cams):
        cells.append((r, 0, load("baseline", cam, "dry", "medium"), f"{cam}  before"))
        cells.append((r, 1, load("final", cam, "dry", "medium"), f"{cam}  after"))
    grid(3, 2, cells, os.path.join(out, "grid_before_after.png"), col_labels=["before: original wide street (baseline)", "after: Phase 4 final"])
    cells = [(0, c, load("final", "CAM_STREET", "dry", t), f"CAM_STREET dry {t}") for c, t in enumerate(["low", "medium", "high"])]
    grid(1, 3, cells, os.path.join(out, "grid_tiers.png"), col_labels=["Low", "Medium", "High"])
    cells = [(0, 0, load("final", "CAM_STREET", "dry", "medium"), "dry"), (0, 1, load("final", "CAM_STREET", "rain", "medium"), "rain (old grade: Phase 3 not done)")]
    grid(1, 2, cells, os.path.join(out, "grid_weather.png"), col_labels=["dry", "rain"])

if __name__ == "__main__":
    main()
