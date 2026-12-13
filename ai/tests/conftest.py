import json
import sys
from pathlib import Path

import pytest

AI_DIR = Path(__file__).resolve().parent.parent
ROOT = AI_DIR.parent
sys.path.insert(0, str(AI_DIR))

LEVEL_DIR = ROOT / "content" / "levels"
LEVEL_IDS = sorted(p.stem for p in LEVEL_DIR.glob("*.json"))


def load_level(level_id):
    with open(LEVEL_DIR / f"{level_id}.json", encoding="utf-8") as f:
        return json.load(f)


@pytest.fixture
def krm_l1():
    return load_level("krm_l1")


class FakeEngine:
    """Stands in for LLMEngine: returns canned model text, or None (timeout/failure)."""

    def __init__(self, outputs=None, ready=True, device="CPU"):
        self.outputs = list(outputs or [])
        self.state = "ready" if ready else "disabled"
        self.forced_off = False
        self.device = device
        self.model_name = "fake-model"
        self.model_dir = None
        self.error = None
        self.load_seconds = 0.0
        self.warmup = None
        self.calls = []

    @property
    def ready(self):
        return self.state == "ready" and not self.forced_off

    def device_in_use(self):
        return self.device if self.ready else "SCRIPTED"

    def model_in_use(self):
        return self.model_name if self.ready else "none"

    def start(self):
        pass

    def generate(self, messages, max_new_tokens, timeout_s, stop_strings=None, **kw):
        from cityai.llm import GenResult
        self.calls.append(messages)
        text = self.outputs.pop(0) if self.outputs else None
        if text is None:
            return None
        return GenResult(text=text, ttft_ms=120.0, total_ms=900.0, n_tokens=20,
                         tokens_per_sec=21.1, timed_out=False)
