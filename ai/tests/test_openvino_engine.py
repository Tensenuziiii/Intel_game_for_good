"""The real OpenVINO GenAI path. Runs only when a model folder is given:

    $env:CITY_AI_TEST_MODEL = "ai\\models\\Qwen2.5-1.5B-Instruct-int4-ov"   # PowerShell
    python -m pytest ai/tests/test_openvino_engine.py -v

Any OpenVINO model works (even a tiny random one); this checks the plumbing, not
the quality of the replies.
"""
import os
import time
from pathlib import Path

import pytest
from conftest import LEVEL_DIR

from cityai.llm import LLMEngine
from cityai.settings import Settings

MODEL = os.environ.get("CITY_AI_TEST_MODEL")
pytestmark = pytest.mark.skipif(not MODEL, reason="set CITY_AI_TEST_MODEL to an OpenVINO model folder")


@pytest.fixture(scope="module")
def engine():
    e = LLMEngine(Settings(level_dir=LEVEL_DIR, threads=2), Path(MODEL))
    e.load_blocking()
    assert e.state == "ready", e.error
    return e


def test_reports_device_only_after_a_real_run(engine):
    assert engine.warmup.n_tokens > 0
    assert engine.device_in_use() == "CPU"


def test_generate_measures_speed(engine):
    res = engine.generate([{"role": "user", "content": "Hello there, how is the market today?"}],
                          max_new_tokens=20, timeout_s=30)
    assert res is not None and 0 < res.n_tokens <= 20
    assert res.ttft_ms > 0 and res.total_ms >= res.ttft_ms


def test_hard_deadline_stops_generation(engine):
    t = time.perf_counter()
    res = engine.generate([{"role": "user", "content": "Tell me a very long story."}],
                          max_new_tokens=100000, timeout_s=0.3, ignore_eos=True)
    took = time.perf_counter() - t
    assert took < 0.3 + 1.0  # deadline plus the grace period, never "forever"
    assert res is None or res.timed_out


def test_engine_state_without_model():
    e = LLMEngine(Settings(level_dir=LEVEL_DIR), None)
    assert e.state == "disabled" and e.device_in_use() == "SCRIPTED"
    assert e.generate([{"role": "user", "content": "hi"}], 5, 1) is None


def test_missing_openvino_or_bad_folder_fails_softly(tmp_path):
    (tmp_path / "openvino_model.xml").write_text("not a model")
    e = LLMEngine(Settings(level_dir=LEVEL_DIR), tmp_path)
    e.load_blocking()
    assert e.state == "failed" and e.error
    assert e.device_in_use() == "SCRIPTED"
