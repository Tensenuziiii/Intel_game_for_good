"""Every tunable of the AI service in one place.

Priority (later wins): built-in defaults < ai/settings.json < CITY_AI_* environment
variables < command-line flags. The installer writes ai/settings.json; on a dev
machine you normally use flags or nothing at all.

The device is a setting on purpose: "CPU" today, "GPU" or "NPU" later with no code
change. Whatever is set here is only reported in /health once a model has really
run on it.
"""
import argparse
import json
import os
import sys
from dataclasses import dataclass, fields
from pathlib import Path

AI_DIR = Path(__file__).resolve().parent.parent          # .../ai
ROOT = AI_DIR.parent                                     # repo root (or install dir)

CORE_TYPES = ("ANY_CORE", "PCORE_ONLY", "ECORE_ONLY")
DEVICES = ("CPU", "GPU", "NPU")


def default_log_dir():
    # Program Files is read-only for normal users, so installed builds log to LocalAppData.
    local = os.environ.get("LOCALAPPDATA")
    if sys.platform == "win32" and local:
        return Path(local) / "CityGame" / "logs"
    return AI_DIR / "logs"


@dataclass
class Settings:
    host: str = "127.0.0.1"          # loopback only, never exposed to the network
    port: int = 8765
    level_dir: Path = ROOT / "content" / "levels"
    model_dir: Path = None           # None = pick the model in ai/models/ automatically
    models_root: Path = AI_DIR / "models"
    llm: bool = True                 # False = scripted/template only (the "AI off" switch)
    device: str = "CPU"
    threads: int = 4                 # OpenVINO INFERENCE_NUM_THREADS; 0 = OpenVINO decides
    core_type: str = "ANY_CORE"      # OpenVINO SCHEDULING_CORE_TYPE
    hyper_threading: str = "auto"    # auto | on | off (OpenVINO ENABLE_HYPER_THREADING)
    chat_timeout_s: float = 6.0      # the game gives up at 8 s, so answer before that
    feedback_timeout_s: float = 2.2  # the game gives up at 3 s for /solution/evaluate
    chat_max_new_tokens: int = 60
    feedback_max_new_tokens: int = 80
    temperature: float = 0.7
    low_priority: bool = True        # below-normal process priority, so the game wins
    log_dir: Path = None
    playtest_log: Path = None        # JSONL file; None = off
    playtest_tag: str = ""
    parent_pid: int = 0              # exit when this process dies (the launcher or the game)

    def __post_init__(self):
        if self.log_dir is None:
            self.log_dir = default_log_dir()


_BOOL = {"1": True, "true": True, "yes": True, "on": True,
         "0": False, "false": False, "no": False, "off": False}


def _coerce(name, value, base_dir=None):
    kind = {f.name: f.type for f in fields(Settings)}[name]
    if value is None or value == "":
        return None if kind is Path else value
    if kind is bool:
        return value if isinstance(value, bool) else _BOOL[str(value).strip().lower()]
    if kind is int:
        return int(value)
    if kind is float:
        return float(value)
    if kind is Path:
        p = Path(os.path.expandvars(str(value))).expanduser()
        if not p.is_absolute() and base_dir is not None:
            p = (base_dir / p).resolve()
        return p
    return str(value)


def _validate(s):
    s.device = s.device.upper()
    s.core_type = s.core_type.upper()
    if s.device not in DEVICES:
        raise SystemExit(f"device must be one of {DEVICES}, got {s.device!r}")
    if s.core_type not in CORE_TYPES:
        raise SystemExit(f"core_type must be one of {CORE_TYPES}, got {s.core_type!r}")
    if s.hyper_threading not in ("auto", "on", "off"):
        raise SystemExit("hyper_threading must be auto, on or off")
    if s.threads == 1:
        # INFERENCE_NUM_THREADS=1 crashed OpenVINO 2026.5's CPU plugin (SIGFPE, the whole
        # process dies) in testing. Two threads is the smallest safe setting.
        s.threads = 2
    return s


def build_arg_parser():
    p = argparse.ArgumentParser(description="City game AI service (contract v1)")
    p.add_argument("--port", type=int)
    p.add_argument("--model", dest="model_dir", help="folder with openvino_model.xml")
    p.add_argument("--levels", dest="level_dir", help="folder with level JSON files")
    p.add_argument("--device", choices=DEVICES)
    p.add_argument("--threads", type=int, help="inference threads (0 = OpenVINO default)")
    p.add_argument("--core-type", dest="core_type", choices=CORE_TYPES)
    p.add_argument("--hyper-threading", dest="hyper_threading", choices=("auto", "on", "off"))
    p.add_argument("--no-llm", dest="llm", action="store_false", default=None,
                   help="scripted lines and template feedback only")
    p.add_argument("--chat-timeout", dest="chat_timeout_s", type=float)
    p.add_argument("--feedback-timeout", dest="feedback_timeout_s", type=float)
    p.add_argument("--normal-priority", dest="low_priority", action="store_false", default=None)
    p.add_argument("--log-dir", dest="log_dir")
    p.add_argument("--playtest-log", dest="playtest_log", help="append plays to this JSONL file")
    p.add_argument("--playtest-tag", dest="playtest_tag", help="e.g. tester1")
    p.add_argument("--parent-pid", dest="parent_pid", type=int)
    p.add_argument("--settings", help="settings JSON (default: ai/settings.json if it exists)")
    return p


def load(argv=None):
    args = build_arg_parser().parse_args(argv)
    values = {}

    settings_file = Path(args.settings) if args.settings else AI_DIR / "settings.json"
    if settings_file.is_file():
        with open(settings_file, encoding="utf-8") as f:
            for k, v in json.load(f).items():
                if k in {fl.name for fl in fields(Settings)}:
                    values[k] = _coerce(k, v, settings_file.parent)

    for fl in fields(Settings):
        env = os.environ.get(f"CITY_AI_{fl.name.upper()}")
        if env is not None:
            values[fl.name] = _coerce(fl.name, env, Path.cwd())

    for k, v in vars(args).items():
        if k != "settings" and v is not None:
            values[k] = _coerce(k, v, Path.cwd())

    return _validate(Settings(**values))


def find_model_dir(settings):
    """The model folder to load, or None if there is none.

    An explicit model_dir wins. Otherwise use the only model in ai/models/; with
    several, take the first by name (the log says which, set --model to choose).
    """
    if settings.model_dir:
        return settings.model_dir if (settings.model_dir / "openvino_model.xml").is_file() else None
    root = settings.models_root
    if not root.is_dir():
        return None
    found = sorted({p.parent for p in root.glob("*/openvino_model.xml")})
    return found[0] if found else None


def list_models(models_root):
    return sorted({p.parent for p in Path(models_root).glob("*/openvino_model.xml")})
