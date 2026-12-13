"""Optional local log of plays, for the playtests in docs/playtest_sheet.md.

Off unless started with --playtest-log FILE. Nothing leaves the machine. Each line is
one JSON object. ai/playtest_report.py turns the file into the numbers Hitesh's
scoring_balance.md asks for (tries to unlock, first-try score, decoy use), plus every
citizen reply the post-checks rejected, so leaks can be fixed in the level files.
"""
import json
import threading
import time
import uuid


class PlaytestLog:
    def __init__(self, path=None, tag=""):
        self.path = path
        self.tag = tag or ""
        self.session = uuid.uuid4().hex[:8]
        self._lock = threading.Lock()
        if path:
            path.parent.mkdir(parents=True, exist_ok=True)

    @property
    def enabled(self):
        return self.path is not None

    def write(self, kind, **fields):
        if not self.path:
            return
        record = {"t": time.strftime("%Y-%m-%dT%H:%M:%S"), "session": self.session,
                  "tag": self.tag, "type": kind, **fields}
        line = json.dumps(record, ensure_ascii=False)
        with self._lock, open(self.path, "a", encoding="utf-8") as f:
            f.write(line + "\n")
