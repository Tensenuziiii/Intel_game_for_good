"""Loads level files from content/levels/ (Hitesh's single source of truth).

Files are cached by modification time, so an edit shows up on the next request
without restarting the service (the mock server behaves the same way).
"""
import json
import re
import threading
from pathlib import Path

_ID = re.compile(r"^[a-z0-9_]+$")


class LevelStore:
    def __init__(self, level_dir):
        self.level_dir = Path(level_dir)
        self._cache = {}  # level_id -> (mtime, level dict)
        self._lock = threading.Lock()

    def get(self, level_id):
        """The level dict, or None if the id is unknown or not a plain id.

        Ids are checked against the schema pattern so a request can never read a
        file outside content/levels (for example "../../something").
        """
        if not isinstance(level_id, str) or not _ID.match(level_id):
            return None
        path = self.level_dir / f"{level_id}.json"
        try:
            mtime = path.stat().st_mtime
        except OSError:
            return None
        with self._lock:
            cached = self._cache.get(level_id)
            if cached and cached[0] == mtime:
                return cached[1]
        with open(path, encoding="utf-8") as f:
            level = json.load(f)
        with self._lock:
            self._cache[level_id] = (mtime, level)
        return level

    def ids(self):
        return sorted(p.stem for p in self.level_dir.glob("*.json"))


def find_npc(level, npc_id):
    return next((n for n in level.get("npcs", []) if n.get("id") == npc_id), None)


def correct_cause(level):
    return next((c for c in level["diagnosis"]["causes"] if c.get("correct")), None)
