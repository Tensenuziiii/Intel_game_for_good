"""POST /scenario/seed: event timings that vary per playthrough.

The same (level, seed) always gives the same result, on any machine and any Python
version, because the numbers come from SHA-256 rather than Python's random module.
Events keep their designed order (e.g. in krm_l2 the van always unloads before the
drizzle), each moves by at most 15% (at least 5 s), and none fires before 10 s.
"""
import hashlib

MIN_SECONDS = 10
MIN_GAP = 5


def _unit(level_id, seed, event_id):
    """A number in [-1, 1) that depends only on the inputs."""
    digest = hashlib.sha256(f"{level_id}|{seed}|{event_id}".encode()).digest()
    return int.from_bytes(digest[:8], "big") / 2**63 - 1.0


def event_seconds(level, seed):
    timed = [ev for ev in level.get("events", []) if ev.get("trigger", {}).get("type") == "timer"]
    timed.sort(key=lambda ev: ev["trigger"]["seconds"])
    out, previous = {}, None
    for ev in timed:
        base = int(ev["trigger"]["seconds"])
        spread = max(5, round(base * 0.15))
        value = max(MIN_SECONDS, base + round(_unit(level["id"], seed, ev["id"]) * spread))
        if previous is not None and value < previous + MIN_GAP:
            value = previous + MIN_GAP
        out[ev["id"]] = value
        previous = value
    return out
