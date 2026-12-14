# Look baseline (Phase 0d)

Measured with `tools/look_stats.py` on the three debug cameras at the **medium tier, Forward+**, `krm_l1`, layout
`baseline`, software Vulkan. Same camera set later phases will re-measure. HUD hidden. Screenshots:
`docs/shots/baseline/CAM_{GATE,FLOWERS,STREET}_{dry,rain}_medium.png`.

## Targets (from the brief; the tool reproduces them on g2 and g3: g2 39.8 / 20.9 / 6.5 / 82.4 / 0.37, g3 48.9 / 21.4 / 14.8 / 93.2 / 0.33)

| Stat | Target | Meaning |
|---|---|---|
| L median | 40-50 | mid-tone brightness |
| L std | about 21 | contrast |
| L p2 | 6-15 | lifted but present blacks |
| L p98 | 82-94 | highlights |
| Saturation | about 0.35 | mean HSV saturation |
| Shadow / highlight b* | cool shadows (b* <= 0), warm highlights (b* > 0) | |

## Baseline dry (the lit evening look)

| Camera | L med | L std | L p2 | L p98 | Sat | Shadow b* | Highlight b* |
|---|---|---|---|---|---|---|---|
| CAM_GATE | 56.2 | 15.0 | 28.3 | 93.4 | 0.498 | +20.0 | +29.3 |
| CAM_FLOWERS | 44.5 | 18.7 | 23.8 | 89.6 | 0.483 | +18.9 | +34.8 |
| CAM_STREET | 53.9 | 17.0 | 30.6 | 93.4 | 0.467 | +18.9 | +26.5 |

## Baseline rain

| Camera | L med | L std | L p2 | L p98 | Sat | Shadow b* | Highlight b* |
|---|---|---|---|---|---|---|---|
| CAM_GATE | 66.4 | 11.0 | 39.8 | 90.6 | 0.121 | -4.2 | -0.1 |
| CAM_FLOWERS | 52.4 | 15.7 | 33.4 | 88.6 | 0.176 | +0.4 | +18.5 |
| CAM_STREET | 64.2 | 11.5 | 44.6 | 89.2 | 0.089 | -1.7 | +2.7 |

## Verdict against the targets

- **Dry:** saturation is ~0.47-0.50 against 0.35 (too saturated), contrast L std 15-19 against 21 (too flat), blacks
  p2 24-31 against 6-15 (blacks lifted far too much: it reads washed out), and **shadows are warm** (b* about +19)
  where the reference has cool shadows. Median is slightly high at the gate and street.
- **Rain:** saturation collapses to 0.09-0.18 and contrast to L std 11, with p2 33-45: the rain look is a grey wash.
  The brief asks for only -10% saturation and -5% contrast, with blacks still lifted but defined.
- These match what the screenshots show: pastel facades, a uniform orange haze (dry), a flat milky grey (rain).
- Largest levers, in order: lower fog / haze and ambient lift (p2, std), pull saturation of the facade palette toward
  0.35, make shadows cool through a cool sky ambient against a warm sun.

Tables with the full per-tier numbers: `docs/look/00_baseline_tables.md`.
