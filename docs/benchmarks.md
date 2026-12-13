# Benchmarks

**Nothing measured yet.** This file is written by `ai/bench_compare.py` on the demo
laptop (plugged in, then again on battery). Until then every [NUMBER] in
`docs/demo_script.md` and `docs/pitch_outline.md` stays blank. No numbers from any
other machine go here.

How to fill it (Windows PowerShell, from the repo folder; details in `ai/README.md`):

```powershell
pip install -r ai\requirements-bench.txt
python ai\get_model.py hf Qwen/Qwen2.5-1.5B-Instruct
python ai\get_model.py ov OpenVINO/Qwen2.5-1.5B-Instruct-int4-ov
python ai\bench_compare.py --hf-model ai\models\hf\Qwen2.5-1.5B-Instruct --ov-model ai\models\Qwen2.5-1.5B-Instruct-int4-ov
```

## Numbers for the demo script and pitch

| Where | Blank | Value | From |
|---|---|---|---|
| docs/demo_script.md, 0:45-1:45 | That reply took **[NUMBER] ms** | not measured | median 30-token citizen reply, recommended setting (section 3). On stage, read the live value from the overlay instead. |
| docs/demo_script.md, 4:05-4:45 | Unoptimised: **[NUMBER] tokens/s, [NUMBER] s per reply** | not measured | section 1, Transformers row |
| docs/demo_script.md, 4:05-4:45 | Optimised with OpenVINO: **[NUMBER] tokens/s, [NUMBER] s per reply** | not measured | section 1, OpenVINO row |
| docs/demo_script.md, 4:05-4:45 and pitch_outline.md §4 | game stays at **[NUMBER] fps** | not measured by this script | read it from the game's demo overlay while a citizen replies (Vignesh) |
| docs/pitch_outline.md §4 | unoptimised **[NUMBER] tokens/s** → OpenVINO **[NUMBER] tokens/s** | not measured | section 1 |
| docs/pitch_outline.md §4 | citizen reply **[NUMBER] s** | not measured | section 3 |
| docs/demo_script.md, judge questions | [model name, size, INT4/INT8] | not measured | section 1 |
| docs/demo_script.md, if something goes wrong | Restart ≈ [NUMBER] s | not measured | model load + warm-up; time the full game restart by hand |
| docs/organiser_questions.md Q5 | installer size (a few GB?) | not measured | plus Python and libraries; build/build.ps1 prints the real installer size |
