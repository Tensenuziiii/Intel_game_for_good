"""Writes the installed build's ai/settings.json (called by build.ps1).

    python compose_settings.py <template.json> <overlay.json> <model folder name> <out.json>

template: build/settings.installed.json. overlay: ai/settings.json if it exists (for
example the threads/core_type that ai/bench_compare.py recommended). Paths in the
result are relative to the installed ai/ folder.
"""
import json
import sys
from pathlib import Path

template, overlay, model_name, out = sys.argv[1:5]
settings = json.loads(Path(template).read_text(encoding="utf-8"))
if Path(overlay).is_file():
    settings.update(json.loads(Path(overlay).read_text(encoding="utf-8")))
settings["model_dir"] = f"models/{model_name}"
settings["level_dir"] = "../content/levels"
Path(out).write_text(json.dumps(settings, indent=2) + "\n", encoding="utf-8")
print(json.dumps(settings, indent=2))
