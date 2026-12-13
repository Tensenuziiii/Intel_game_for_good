#!/usr/bin/env python3
"""Copy content/levels/*.json into game/data/levels/ so the Godot game can load them.

    python tools/sync_content.py

content/ is the single source of truth (Hitesh). Never edit game/data/levels/ by hand.
Run this before opening Godot or exporting a build.
"""
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "content" / "levels"
DST = ROOT / "game" / "data" / "levels"


def main():
    DST.mkdir(parents=True, exist_ok=True)
    for old in DST.glob("*.json"):
        old.unlink()
    files = sorted(SRC.glob("*.json"))
    for f in files:
        shutil.copy2(f, DST / f.name)
    print(f"Copied {len(files)} level file(s) to {DST}")


if __name__ == "__main__":
    main()
