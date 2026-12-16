#!/usr/bin/env python3
"""Mock AI service for the city game (contract v1, see contracts/API.md).

Standard library only, so it runs anywhere:

    python ai/mock_server.py            # listens on http://127.0.0.1:8765
    python ai/mock_server.py --port 9000

It reads the level files in content/levels/ on every request, so edits by
Hitesh show up without a restart. It does NOT use a language model:
  * /npc/chat reveals the NPC's next unfound knowledge shard (ignores what the
    player typed), then cycles the NPC's scripted_lines.
  * /solution/evaluate applies the real scoring rules and writes a template
    feedback paragraph.

Anirudh's real service must keep the same request and response shapes.
"""
import argparse
import json
import random
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LEVEL_DIR = ROOT / "content" / "levels"

STATE = {"last_latency_ms": 0}


def load_level(level_id):
    path = LEVEL_DIR / f"{level_id}.json"
    if not path.is_file():
        return None
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def points_for(met_count, scoring):
    x, y, z = scoring["x"], scoring["y"], scoring["z"]
    if met_count <= 0:
        return 0
    if met_count == 1:
        return x
    if met_count == 2:
        return x + y
    return x + y + z


def plan_reaction(level, pr):
    """Same decision as cityai.rules.counter_argument_kind, kept stdlib-only for the mock."""
    sol = level["solution"]
    cards = {c["id"]: c for c in sol["cards"]}
    card, zone = pr.get("card"), pr.get("zone")
    kind = None
    if card in cards and zone in sol["zones"]:
        if cards[card].get("decoy"):
            kind = "decoy"
        else:
            rules = [r["rule"] for r in sol["requirements"] if r["rule"]["card"] == card]
            if rules and not any(r["zone"] == zone for r in rules):
                kind = "wrong_zone"
    entry = next((e for e in sol.get("counter_arguments", []) if e["kind"] == kind and e["card"] == card), None) if kind else None
    if entry is None:
        return 200, {"reply": "", "reveals_clues": [], "source": "none", "kind": kind}
    npc = next(n for n in level["npcs"] if n["id"] == entry["npc_id"])
    return 200, {"reply": entry["says"], "reveals_clues": [], "source": "scripted", "kind": kind,
                 "npc_id": npc["id"], "npc_name": npc["name"]}


def npc_chat(body):
    level = load_level(body.get("level_id", ""))
    if level is None:
        return 404, {"error": "unknown level_id"}
    if isinstance(body.get("plan_reaction"), dict):
        return plan_reaction(level, body["plan_reaction"])
    npc = next((n for n in level["npcs"] if n["id"] == body.get("npc_id")), None)
    if npc is None:
        return 404, {"error": "unknown npc_id"}
    found = set(body.get("clues_found", []))
    history = body.get("history", [])
    presented = body.get("presented_clue_id")
    if presented and presented in found:   # the player shows a clue from their notebook
        for r in npc.get("clue_reactions", []):
            if r["when_presented"] == presented:
                link = r.get("reveals_clue")
                return 200, {"reply": r["says"], "reveals_clues": [link] if link and link not in found else [],
                             "source": "scripted", "presented_matched": True}
        return 200, {"reply": "I don't see what that has to do with me. Ask me about what I know.",
                     "reveals_clues": [], "source": "scripted", "presented_matched": False}
    withheld = set(body.get("withheld_shards") or [])          # Field Days: facts not to share yet
    fired = set(body.get("fired_events") or [])                # Field Days: events that have happened
    for shard in npc["knowledge_shards"]:
        if shard["id"] in withheld or (shard.get("after_event") and shard["after_event"] not in fired):
            continue
        clue = shard.get("reveals_clue")
        if clue and clue not in found:
            return 200, {"reply": shard["text"], "reveals_clues": [clue], "source": "scripted"}
    lines = npc["scripted_lines"]
    return 200, {"reply": lines[len(history) % len(lines)], "reveals_clues": [], "source": "scripted"}


def solution_evaluate(body):
    level = load_level(body.get("level_id", ""))
    if level is None:
        return 404, {"error": "unknown level_id"}
    sol = level["solution"]
    cards = {c["id"]: c for c in sol["cards"]}
    zones = set(sol["zones"])
    placements = body.get("placements", [])

    problems = []
    cost = 0
    for p in placements:
        card, zone = p.get("card"), p.get("zone")
        if card not in cards:
            problems.append(f"Unknown card: {card}")
        else:
            cost += cards[card]["cost"]
        if zone not in zones:
            problems.append(f"Unknown zone: {zone}")
    if cost > sol["budget"]:
        problems.append(f"Over budget: {cost} spent, {sol['budget']} available")

    reqs = []
    for r in sol["requirements"]:
        rule = r["rule"]
        met = any(p.get("card") == rule["card"] and p.get("zone") == rule["zone"] for p in placements)
        why = "This requirement is covered." if met else "Nothing in your plan covers this yet."
        reqs.append({"id": r["id"], "text": r["text"], "met": met, "why": why})

    valid = not problems
    met_count = sum(1 for r in reqs if r["met"])
    points = points_for(met_count, level["scoring"]) if valid else 0

    if not valid:
        feedback = "This plan can't be scored: " + "; ".join(problems) + "."
    elif met_count == len(reqs):
        feedback = "Well done. Your plan covers every requirement."
    else:
        missed = [r["text"] for r in reqs if not r["met"]]
        feedback = f"You met {met_count} of {len(reqs)} requirements. Still open: " + "; ".join(missed) + "."

    return 200, {
        "valid": valid,
        "problems": problems,
        "requirements": reqs,
        "met_count": met_count,
        "points": points,
        "feedback": feedback,
        "source": "template",
    }


def scenario_seed(body):
    level = load_level(body.get("level_id", ""))
    if level is None:
        return 404, {"error": "unknown level_id"}
    seed = body.get("seed", 0)
    rng = random.Random(f"{level['id']}:{seed}")
    event_seconds = {}
    for ev in level.get("events", []):
        base = ev["trigger"]["seconds"]
        event_seconds[ev["id"]] = max(10, base + rng.randint(-20, 20))
    return 200, {"seed": seed, "event_seconds": event_seconds}


def meeting_reply(body):
    """Field Days: a ward-meeting member reacts to the player's answer. The mock always uses the written reply."""
    level = load_level(body.get("level_id", ""))
    if level is None:
        return 404, {"error": "unknown level_id"}
    member = next((m for m in level.get("ward_meeting", {}).get("members", []) if m["id"] == body.get("member_id")), None)
    if member is None:
        return 404, {"error": "unknown member_id"}
    verdict = body.get("verdict")
    if verdict not in ("strong", "weak", "hearsay", "none"):
        return 400, {"error": "verdict must be one of strong, weak, hearsay, none"}
    return 200, {"reply": (member.get("replies") or {}).get(verdict, "I see."), "source": "scripted"}


POST_ROUTES = {
    "/meeting/reply": meeting_reply,
    "/npc/chat": npc_chat,
    "/solution/evaluate": solution_evaluate,
    "/scenario/seed": scenario_seed,
}


class Handler(BaseHTTPRequestHandler):
    def _send(self, status, payload):
        data = json.dumps(payload).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        if self.path == "/health":
            self._send(200, {"status": "ok", "device": "SCRIPTED", "model": "mock", "mode": "mock"})
        elif self.path == "/telemetry":
            self._send(200, {
                "device": "SCRIPTED",
                "model": "mock",
                "last_latency_ms": STATE["last_latency_ms"],
                "tokens_per_sec": 0,
                "offline": True,
            })
        else:
            self._send(404, {"error": "not found"})

    def do_POST(self):
        handler = POST_ROUTES.get(self.path)
        if handler is None:
            self._send(404, {"error": "not found"})
            return
        try:
            length = int(self.headers.get("Content-Length", "0"))
            body = json.loads(self.rfile.read(length) or b"{}")
        except (ValueError, json.JSONDecodeError):
            self._send(400, {"error": "body must be valid JSON"})
            return
        start = time.perf_counter()
        status, payload = handler(body)
        latency = int((time.perf_counter() - start) * 1000)
        STATE["last_latency_ms"] = latency
        if status == 200 and self.path != "/scenario/seed":
            payload["latency_ms"] = latency
        self._send(status, payload)

    def log_message(self, fmt, *args):
        print(f"[mock] {self.address_string()} {fmt % args}")


def main():
    parser = argparse.ArgumentParser(description="Mock AI service for the city game")
    parser.add_argument("--port", type=int, default=8765)
    args = parser.parse_args()
    server = ThreadingHTTPServer(("127.0.0.1", args.port), Handler)
    print(f"Mock AI service on http://127.0.0.1:{args.port}  (levels: {LEVEL_DIR})")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nstopped")


if __name__ == "__main__":
    main()
