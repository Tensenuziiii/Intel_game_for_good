"""Shared pieces of the benchmark scripts (bench_llm.py, bench_compare.py).

Method (the same everywhere, written into docs/benchmarks.md):
  * Prompts are real citizen prompts, built exactly as /npc/chat builds them.
  * Each reply is forced to the same number of new tokens (greedy, EOS ignored), so
    every setup does identical work.
  * Reply time: wall clock from the generate call to the last token.
    First token: when the first text is streamed.
    Tokens/s: (tokens - 1) / (reply time - first token), see llm.decode_speed.
  * One warm-up run first, then the median over the prompts.
"""
import json
import multiprocessing as mp
import os
import platform
import statistics
import time
from pathlib import Path

from . import npc as npc_mod
from .settings import ROOT

# The questions from docs/demo_script.md, plus two more, against krm_l1.
DEMO_QUESTIONS = [
    ("flower_seller", "Why do you look worried?"),
    ("auto_driver", "Is traffic always like this?"),
    ("vegetable_vendor", "Where does the leftover stuff go?"),
    ("flower_seller", "How is business on rainy days?"),
    ("auto_driver", "Do your passengers come back?"),
]


def load_level(level_id="krm_l1", level_dir=None):
    path = Path(level_dir or ROOT / "content" / "levels") / f"{level_id}.json"
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def citizen_prompts(level=None):
    """Chat messages for each demo question, as the service would send them."""
    level = level or load_level()
    out = []
    for npc_id, question in DEMO_QUESTIONS:
        npc = next(n for n in level["npcs"] if n["id"] == npc_id)
        messages, _ = npc_mod.build_messages(level, npc, question, [], [])
        out.append(messages)
    return out


def median(values):
    values = [v for v in values if v is not None]
    return statistics.median(values) if values else 0.0


def folder_size_gb(path):
    total = sum(f.stat().st_size for f in Path(path).rglob("*") if f.is_file())
    return total / 1e9


def machine_info():
    info = {"date": time.strftime("%Y-%m-%d %H:%M"), "os": platform.platform(),
            "python": platform.python_version(), "logical_cpus": os.cpu_count()}
    try:
        import openvino as ov
        info["cpu"] = ov.Core().get_property("CPU", "FULL_DEVICE_NAME")
        import openvino_genai as og
        info["openvino_genai"] = og.get_version()
    except Exception:
        info["cpu"] = platform.processor() or "unknown"
    try:
        import psutil
        info["physical_cores"] = psutil.cpu_count(logical=False)
        info["ram_gb"] = round(psutil.virtual_memory().total / 1e9, 1)
        battery = psutil.sensors_battery()
        if battery is None:
            info["power"] = "no battery reported"
        else:
            info["power"] = (f"plugged in ({battery.percent:.0f}%)" if battery.power_plugged
                             else f"ON BATTERY ({battery.percent:.0f}%)")
    except Exception:
        info["power"] = "unknown (pip install psutil)"
    return info


def machine_table(info):
    rows = [("CPU", info.get("cpu")), ("Physical cores / logical CPUs",
            f"{info.get('physical_cores', '?')} / {info.get('logical_cpus')}"),
            ("RAM", f"{info.get('ram_gb', '?')} GB"), ("Power", info.get("power")),
            ("OS", info.get("os")), ("Python", info.get("python")),
            ("OpenVINO GenAI", info.get("openvino_genai", "-")), ("Measured", info.get("date"))]
    return "\n".join(["| | |", "|---|---|"] + [f"| {k} | {v} |" for k, v in rows])


# ---- game-like CPU load probe -------------------------------------------------------
# Not the real game. Two processes each do a fixed slice of CPU work per frame at
# 30 fps, like a game's main and render threads. If the AI hogs the CPU, the same
# work takes longer and frames run over the 33.3 ms budget. Real fps must still be
# read from the game's own overlay.
FRAME_S = 1 / 30


def _spin(n):
    x = 0
    for i in range(n):
        x += i * i
    return x


def calibrate_work(target_ms=10.0):
    n = 20000
    while True:
        t = time.perf_counter()
        _spin(n)
        took = (time.perf_counter() - t) * 1000
        if took > 2:
            return max(1000, int(n * target_ms / took))
        n *= 2


def _probe(work_n, stop, out):
    frames = []
    next_t = time.perf_counter()
    while not stop.is_set():
        t = time.perf_counter()
        _spin(work_n)
        frames.append((time.perf_counter() - t) * 1000)
        next_t += FRAME_S
        pause = next_t - time.perf_counter()
        if pause > 0:
            time.sleep(pause)
        else:
            next_t = time.perf_counter()
    out.put(frames)


class GameProbe:
    def __init__(self, work_n, threads=2):
        self.work_n, self.threads = work_n, threads
        self.ctx = mp.get_context("spawn")

    def __enter__(self):
        self.stop = self.ctx.Event()
        self.out = self.ctx.Queue()
        self.procs = [self.ctx.Process(target=_probe, args=(self.work_n, self.stop, self.out), daemon=True)
                      for _ in range(self.threads)]
        for p in self.procs:
            p.start()
        time.sleep(0.5)  # let them settle before measuring
        return self

    def __exit__(self, *exc):
        self.stop.set()
        self.frames = []
        for _ in self.procs:
            self.frames += self.out.get(timeout=30)
        for p in self.procs:
            p.join(timeout=5)
        return False

    def summary(self):
        f = sorted(self.frames)
        if not f:
            return {"p95_ms": 0.0, "over_budget_pct": 0.0, "frames": 0}
        p95 = f[min(len(f) - 1, int(len(f) * 0.95))]
        over = 100 * sum(1 for x in f if x > FRAME_S * 1000) / len(f)
        return {"p95_ms": round(p95, 1), "over_budget_pct": round(over, 1), "frames": len(f)}


# ---- where each [NUMBER] in Hitesh's docs comes from ----------------------------------
def fill_in_rows(m):
    """m: dict of measured values (missing keys are shown as 'not measured')."""
    def v(key, fmt="{}"):
        return fmt.format(m[key]) if m.get(key) is not None else "not measured"

    def both(k1, f1, k2, f2, sep):
        if m.get(k1) is None or m.get(k2) is None:
            return "not measured"
        return f"{f1.format(m[k1])}{sep}{f2.format(m[k2])}"

    return [
        ("docs/demo_script.md, 0:45-1:45", "That reply took **[NUMBER] ms**",
         v("chat_reply_ms", "{:.0f} ms"), "median 30-token citizen reply, recommended setting (section 3). "
         "On stage, read the live value from the overlay instead."),
        ("docs/demo_script.md, 4:05-4:45", "Unoptimised: **[NUMBER] tokens/s, [NUMBER] s per reply**",
         both("base_tps", "{:.1f} tokens/s", "base_reply_s", "{:.2f} s", ", "), "section 1, Transformers row"),
        ("docs/demo_script.md, 4:05-4:45", "Optimised with OpenVINO: **[NUMBER] tokens/s, [NUMBER] s per reply**",
         both("ov_tps", "{:.1f} tokens/s", "ov_reply_s", "{:.2f} s", ", "), "section 1, OpenVINO row"),
        ("docs/demo_script.md, 4:05-4:45 and pitch_outline.md §4", "game stays at **[NUMBER] fps**",
         "not measured by this script", "read it from the game's demo overlay while a citizen replies (Vignesh)"),
        ("docs/pitch_outline.md §4", "unoptimised **[NUMBER] tokens/s** → OpenVINO **[NUMBER] tokens/s**",
         both("base_tps", "{:.1f}", "ov_tps", "{:.1f}", " → "), "section 1"),
        ("docs/pitch_outline.md §4", "citizen reply **[NUMBER] s**", v("chat_reply_s", "{:.1f} s"), "section 3"),
        ("docs/demo_script.md, judge questions", "[model name, size, INT4/INT8]", v("model_desc"), "section 1"),
        ("docs/demo_script.md, if something goes wrong", "Restart ≈ [NUMBER] s",
         v("ai_ready_s", "AI part only: {:.1f} s"), "model load + warm-up; time the full game restart by hand"),
        ("docs/organiser_questions.md Q5", "installer size (a few GB?)", v("model_gb", "model {:.2f} GB on disk"),
         "plus Python and libraries; build/build.ps1 prints the real installer size"),
    ]


def fill_in_table(m):
    lines = ["| Where | Blank | Value | From |", "|---|---|---|---|"]
    lines += [f"| {a} | {b} | {c} | {d} |" for a, b, c, d in fill_in_rows(m)]
    return "\n".join(lines)
