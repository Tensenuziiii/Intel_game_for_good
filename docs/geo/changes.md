# Design changes log

Every change to the existing design (move, resize, replace or delete buildings, props, streets, lighting, materials,
environment, scene structure) is logged here: **what | why (which reference) | contracts affected | how verified**.

| ID | What | Why (reference) | Contracts affected | How verified |
|---|---|---|---|---|
| P0-1 | Added `game/tools/capture.tscn`, `capture.gd`, `capture_rig.gd` (3 debug cameras, metrics, PNGs) and an F10 in-game hook (editor builds only; F9 stays `debug_skip_event`) | Phase 0 baseline | none (tools; F10 is a new input action `capture_shots`) | `tools/run_capture_matrix.sh baseline` ran; PNGs and metrics.json written |
| P0-2 | Baseline captured on merged HEAD; found and fixed a capture-file collision (renderer now suffixes non-Forward+ files) | Phase 0 | none | `docs/shots/baseline/metrics.json` has 24 rows, 12 PNGs (medium) |
