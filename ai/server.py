#!/usr/bin/env python3
"""The real AI service for the city game (contract v1, see contracts/API.md).

    python ai/server.py                          # model from ai/models/, port 8765
    python ai/server.py --model ai/models/Qwen2.5-1.5B-Instruct-int4-ov
    python ai/server.py --no-llm                 # scripted/template only
    python ai/server.py --selftest               # load everything once, print, exit

Same requests and responses as ai/mock_server.py, so the game switches over with no
code change. The model loads in the background: until it is warm, /health says
mode "scripted" and citizens use their scripted lines.

Not in the contract (extras for benchmarks and the demo, safe for old clients to ignore):
    GET  /debug/telemetry   medians, per-call numbers, model state
    POST /admin/llm         {"enabled": false} turns the model off at runtime (the
                            demo's AI-off switch), {"enabled": true} back on
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
# "Works with no internet": OpenVINO GenAI counts runs and reports usage to Google
# Analytics by default (seen in testing, from native code). Forced off here, before import.
os.environ["OPENVINO_TELEMETRY_OPTOUT"] = "1"  # OpenVINO reports usage by default; see README
os.environ.setdefault("HF_HUB_OFFLINE", "1")
os.environ.setdefault("TRANSFORMERS_OFFLINE", "1")

# pythonw.exe (no console) starts with no stdout/stderr; give them somewhere to go.
if sys.stdout is None:
    sys.stdout = open(os.devnull, "w")
if sys.stderr is None:
    sys.stderr = open(os.devnull, "w")

import json  # noqa: E402
import logging  # noqa: E402
import logging.handlers  # noqa: E402
import socket  # noqa: E402
import threading  # noqa: E402
import time  # noqa: E402
import urllib.request  # noqa: E402
from contextlib import asynccontextmanager  # noqa: E402

from cityai import feedback as fb  # noqa: E402
from cityai import meeting as meeting_mod  # noqa: E402
from cityai import npc as npc_mod  # noqa: E402
from cityai import rules, scenario, winproc  # noqa: E402
from cityai import settings as settings_mod  # noqa: E402
from cityai.levels import LevelStore, find_npc  # noqa: E402
from cityai.llm import LLMEngine  # noqa: E402
from cityai.playtest_log import PlaytestLog  # noqa: E402
from cityai.telemetry import NetworkWatch, Telemetry  # noqa: E402

log = logging.getLogger("cityai.server")

EXIT_ALREADY_RUNNING = 3   # our service (or the mock) already answers on the port
EXIT_PORT_TAKEN = 4        # some other program holds the port


class Service:
    """All endpoint logic, independent of the web framework (easy to test)."""

    def __init__(self, settings, engine=None):
        self.settings = settings
        self.levels = LevelStore(settings.level_dir)
        self.engine = engine if engine is not None else LLMEngine(
            settings, settings_mod.find_model_dir(settings))
        self.telemetry = Telemetry()
        self.playlog = PlaytestLog(settings.playtest_log, settings.playtest_tag)

    # ---- GET ------------------------------------------------------------------------
    def health(self):
        return {"status": "ok", "device": self.engine.device_in_use(),
                "model": self.engine.model_in_use(),
                "mode": "llm" if self.engine.ready else "scripted"}

    def telemetry_view(self):
        return self.telemetry.contract_view(self.engine.device_in_use(), self.engine.model_in_use())

    def debug_view(self):
        e, s = self.engine, self.settings
        return {
            **self.telemetry.detail_view(),
            "engine": {"state": e.state, "forced_off": e.forced_off, "error": e.error,
                       "model_dir": str(e.model_dir) if e.model_dir else None,
                       "load_seconds": round(e.load_seconds, 2),
                       "warmup_ms": round(e.warmup.total_ms) if e.warmup else None},
            "settings": {"device": s.device, "threads": s.threads, "core_type": s.core_type,
                         "hyper_threading": s.hyper_threading, "chat_timeout_s": s.chat_timeout_s,
                         "feedback_timeout_s": s.feedback_timeout_s},
            "models_available": [p.name for p in settings_mod.list_models(s.models_root)],
        }

    # ---- POST /npc/chat -------------------------------------------------------------
    def chat(self, body):
        level = self.levels.get(body.get("level_id"))
        if level is None:
            return 404, {"error": "unknown level_id"}, None, None
        if body.get("plan_reaction") is not None:
            return self._chat_plan_reaction(body, level)
        npc = find_npc(level, body.get("npc_id"))
        if npc is None:
            return 404, {"error": "unknown npc_id"}, None, None
        player_text = body.get("player_text") or ""
        history = body.get("history") or []
        clues = body.get("clues_found") or []
        if not isinstance(player_text, str) or not isinstance(history, list) or not isinstance(clues, list):
            return 400, {"error": "player_text must be a string; history and clues_found lists"}, None, None
        clues = [c for c in clues if isinstance(c, str)]
        presented = body.get("presented_clue_id")
        if presented is not None and not isinstance(presented, str):
            return 400, {"error": "presented_clue_id must be a string"}, None, None
        withheld = body.get("withheld_shards")
        if withheld is not None and (not isinstance(withheld, list) or not all(isinstance(w, str) for w in withheld)):
            return 400, {"error": "withheld_shards must be a list of shard ids"}, None, None
        trust = body.get("trust")
        if trust is not None and (isinstance(trust, bool) or not isinstance(trust, (int, float))):
            return 400, {"error": "trust must be a number"}, None, None
        fired = body.get("fired_events")
        if fired is not None and (not isinstance(fired, list) or not all(isinstance(f, str) for f in fired)):
            return 400, {"error": "fired_events must be a list of event ids"}, None, None
        # a fact told only after an event (Field Days second-hand tellings) stays unsaid until that event has happened;
        # the classic flow never sends fired_events, so it never hears them (npc_mod ignores shards still marked after_event)
        npc = npc_mod.with_events(npc, fired)
        hidden = list(withheld or [])
        if hidden:
            npc = npc_mod.without_shards(npc, hidden)   # facts the citizen will not share (yet)
        if presented and presented not in clues:
            log.info("%s/%s: presented clue %r is not in clues_found; ignored", level["id"], npc["id"], presented)
            presented = None   # you cannot show what you have not found

        if presented:
            return self._chat_presented(body, level, npc, presented, player_text, history, clues)

        gen, note = None, None
        if self.engine.ready and player_text.strip():
            try:
                messages, tag_map = npc_mod.build_messages(level, npc, player_text, history, clues, trust)
                gen = self.engine.generate(messages, self.settings.chat_max_new_tokens,
                                           self.settings.chat_timeout_s,
                                           stop_strings={"\nVisitor:", "\nUser:", "\nPlayer:"})
                if gen is None:
                    note = "model unavailable, busy or too slow"
                else:
                    reply, reveals = npc_mod.process_model_reply(gen.text, npc, level, tag_map, player_text)
                    self._log_chat(body, npc, reply, reveals, "llm", gen, None)
                    return 200, {"reply": reply, "reveals_clues": reveals, "source": "llm"}, gen, None
            except npc_mod.Rejected as e:
                note = f"rejected: {e}"
                log.info("%s/%s reply rejected (%s): %r", level["id"], npc["id"], e, gen.text if gen else "")
            except Exception:  # never let a model problem break the conversation
                note = "error in model path"
                log.exception("chat model path failed; using scripted line")

        reply, reveals = npc_mod.scripted_reply(npc, clues, history, player_text)
        self._log_chat(body, npc, reply, reveals, "scripted", gen, note)
        return 200, {"reply": reply, "reveals_clues": reveals, "source": "scripted"}, gen, note

    def _chat_presented(self, body, level, npc, presented, player_text, history, clues):
        """The player showed the citizen a clue. A reaction is a fact plus (maybe) a link clue,
        both fixed in the level file; only the wording comes from the model."""
        reaction = npc_mod.find_reaction(npc, presented)
        if reaction is None:
            reply = npc_mod.scripted_no_reaction(npc, history)
            self._log_chat(body, npc, reply, [], "scripted", None, "no reaction to presented clue")
            return 200, {"reply": reply, "reveals_clues": [], "source": "scripted",
                         "presented_matched": False}, None, None
        reveals = npc_mod.reaction_reveals(reaction, clues)
        gen, note = None, None
        if self.engine.ready:
            try:
                messages = npc_mod.build_reaction_messages(level, npc, reaction, player_text, history)
                gen = self.engine.generate(messages, self.settings.chat_max_new_tokens,
                                           self.settings.chat_timeout_s,
                                           stop_strings={"\nVisitor:", "\nUser:", "\nPlayer:"})
                if gen is None:
                    note = "model unavailable, busy or too slow"
                else:
                    reply = npc_mod.process_reaction_reply(gen.text, npc, level, reaction)
                    self._log_chat(body, npc, reply, reveals, "llm", gen, None)
                    return 200, {"reply": reply, "reveals_clues": reveals, "source": "llm",
                                 "presented_matched": True}, gen, None
            except npc_mod.Rejected as e:
                note = f"rejected: {e}"
                log.info("%s/%s reaction rejected (%s): %r", level["id"], npc["id"], e, gen.text if gen else "")
            except Exception:
                note = "error in model path"
                log.exception("reaction model path failed; using the written reaction")
        reply = reaction["says"]
        self._log_chat(body, npc, reply, reveals, "scripted", gen, note)
        return 200, {"reply": reply, "reveals_clues": reveals, "source": "scripted",
                     "presented_matched": True}, gen, note

    def _chat_plan_reaction(self, body, level):
        """A citizen pushes back on a card the player just placed on the planning board.

        Whether a reaction happens, and which citizen speaks, comes from the level file and
        rules.counter_argument_kind. The model only rewords one written line. Nothing here
        reveals a clue or touches points."""
        pr = body.get("plan_reaction")
        if not isinstance(pr, dict) or not isinstance(pr.get("card"), str) or not isinstance(pr.get("zone"), str):
            return 400, {"error": "plan_reaction needs string card and zone"}, None, None
        kind = rules.counter_argument_kind(level, pr["card"], pr["zone"])
        entry = npc_mod.find_counter_argument(level, pr["card"], kind) if kind else None
        if entry is None:
            return 200, {"reply": "", "reveals_clues": [], "source": "none", "kind": kind}, None, None
        npc = find_npc(level, entry["npc_id"])
        if npc is None:
            return 404, {"error": "unknown npc_id in counter_arguments"}, None, None
        sol = level["solution"]
        card_label = next(c["label"] for c in sol["cards"] if c["id"] == pr["card"])
        zone_label = pr["zone"].replace("_", " ")
        base = {"reveals_clues": [], "kind": kind, "npc_id": npc["id"], "npc_name": npc["name"]}
        gen, note = None, None
        if self.engine.ready:
            try:
                messages = npc_mod.build_counter_messages(level, npc, entry, card_label, zone_label)
                gen = self.engine.generate(messages, self.settings.chat_max_new_tokens,
                                           self.settings.chat_timeout_s,
                                           stop_strings={"\nVisitor:", "\nUser:", "\nPlayer:"})
                if gen is None:
                    note = "model unavailable, busy or too slow"
                else:
                    reply = npc_mod.process_counter_reply(gen.text, npc, level, entry, pr["card"], pr["zone"])
                    self._log_chat(body, npc, reply, [], "llm", gen, None)
                    return 200, dict(base, reply=reply, source="llm"), gen, None
            except npc_mod.Rejected as e:
                note = f"rejected: {e}"
                log.info("%s/%s counter-argument rejected (%s): %r", level["id"], npc["id"], e, gen.text if gen else "")
            except Exception:
                note = "error in model path"
                log.exception("counter-argument model path failed; using the written line")
        self._log_chat(body, npc, entry["says"], [], "scripted", gen, note)
        return 200, dict(base, reply=entry["says"], source="scripted"), gen, note

    def _log_chat(self, body, npc, reply, reveals, source, gen, note):
        self.playlog.write("chat", level_id=body.get("level_id"), npc_id=npc["id"],
                           player_text=body.get("player_text"), reply=reply, reveals_clues=reveals,
                           source=source, rejected=note if note and note.startswith("rejected") else None,
                           raw_model_text=gen.text if (gen and source == "scripted") else None,
                           ttft_ms=round(gen.ttft_ms) if gen else None)

    # ---- POST /solution/evaluate ----------------------------------------------------
    def evaluate(self, body):
        level = self.levels.get(body.get("level_id"))
        if level is None:
            return 404, {"error": "unknown level_id"}, None, None
        try:
            result = rules.evaluate(level, body.get("placements"))
        except rules.BadRequest as e:
            return 400, {"error": str(e)}, None, None
        rationale = body.get("rationale") if isinstance(body.get("rationale"), str) else ""

        feedback, source, gen, note = fb.template_feedback(level, result), "template", None, None
        if result.valid and self.engine.ready:
            try:
                gen = self.engine.generate(fb.build_messages(level, result, rationale),
                                           self.settings.feedback_max_new_tokens,
                                           self.settings.feedback_timeout_s)
                if gen is None:
                    note = "model unavailable, busy or too slow"
                else:
                    feedback, source = fb.check_feedback(gen.text, level, result), "llm"
            except fb.Rejected as e:
                note = f"rejected: {e}"
                log.info("%s feedback rejected (%s): %r", level["id"], e, gen.text if gen else "")
            except Exception:
                note = "error in model path"
                log.exception("feedback model path failed; using template")

        self.playlog.write("evaluate", level_id=level["id"], placements=body.get("placements"),
                           valid=result.valid, met_count=result.met_count, points=result.points,
                           unlock_next_at=level["scoring"]["unlock_next_at"],
                           decoys_used=result.decoys_used, near_misses=result.near_misses,
                           feedback_source=source, rationale=rationale or None)
        payload = {**result.contract_fields(), "feedback": feedback, "source": source}
        return 200, payload, gen, note

    # ---- POST /meeting/reply ---------------------------------------------------------
    def meeting(self, body):
        """A ward-meeting member reacts to the player's answer. The game decided the verdict from the evidence the
        player cited; the model only phrases the reaction, and the written reply is the fallback."""
        level = self.levels.get(body.get("level_id"))
        if level is None:
            return 404, {"error": "unknown level_id"}, None, None
        member = meeting_mod.find_member(level, body.get("member_id"))
        if member is None:
            return 404, {"error": "unknown member_id"}, None, None
        verdict = body.get("verdict")
        if verdict not in meeting_mod.VERDICTS:
            return 400, {"error": "verdict must be one of " + ", ".join(meeting_mod.VERDICTS)}, None, None
        cited = body.get("cited") or []
        if not isinstance(cited, list) or not all(isinstance(c, str) for c in cited):
            return 400, {"error": "cited must be a list of strings"}, None, None
        player_text = body.get("player_text") or ""
        if not isinstance(player_text, str):
            return 400, {"error": "player_text must be a string"}, None, None
        gen, note = None, None
        if self.engine.ready:
            try:
                gen = self.engine.generate(meeting_mod.build_messages(level, member, verdict, cited, player_text),
                                           self.settings.chat_max_new_tokens, self.settings.chat_timeout_s,
                                           stop_strings={"\nVisitor:", "\nUser:", "\nPlayer:"})
                if gen is None:
                    note = "model unavailable, busy or too slow"
                else:
                    reply = meeting_mod.check_reply(gen.text, member)
                    return 200, {"reply": reply, "source": "llm"}, gen, None
            except meeting_mod.Rejected as e:
                note = f"rejected: {e}"
                log.info("%s meeting reply rejected (%s): %r", level["id"], e, gen.text if gen else "")
            except Exception:
                note = "error in model path"
                log.exception("meeting model path failed; using the written reply")
        return 200, {"reply": meeting_mod.scripted_reply(member, verdict), "source": "scripted"}, gen, note

    # ---- POST /scenario/seed --------------------------------------------------------
    def seed(self, body):
        level = self.levels.get(body.get("level_id"))
        if level is None:
            return 404, {"error": "unknown level_id"}, None, None
        seed = body.get("seed", 0)
        try:
            seed_key = int(seed)
        except (TypeError, ValueError):
            return 400, {"error": "seed must be an integer"}, None, None
        return 200, {"seed": seed, "event_seconds": scenario.event_seconds(level, seed_key)}, None, None


def create_app(service):
    from fastapi import FastAPI, Request
    from fastapi.responses import JSONResponse
    from starlette.concurrency import run_in_threadpool
    from starlette.exceptions import HTTPException as StarletteHTTPException

    @asynccontextmanager
    async def lifespan(_app):
        service.engine.start()  # background; returns at once
        yield

    app = FastAPI(title="City game AI service", version="contract-v1", lifespan=lifespan,
                  docs_url=None, redoc_url=None, openapi_url=None)

    @app.exception_handler(StarletteHTTPException)
    async def http_error(_request, exc):
        return JSONResponse({"error": str(exc.detail).lower()}, status_code=exc.status_code)

    @app.exception_handler(Exception)
    async def any_error(_request, exc):
        log.exception("unhandled error")
        return JSONResponse({"error": "internal error"}, status_code=500)

    async def read_body(request):
        raw = await request.body()
        if not raw.strip():
            return {}  # same as the mock: an empty body is treated as {}
        try:
            body = json.loads(raw)
        except (ValueError, UnicodeDecodeError):
            return None
        return body if isinstance(body, dict) else None

    async def post(request, fn, endpoint):
        body = await read_body(request)
        if body is None:
            return JSONResponse({"error": "body must be valid JSON"}, status_code=400)
        start = time.perf_counter()
        status, payload, gen, note = await run_in_threadpool(fn, body)
        latency = int((time.perf_counter() - start) * 1000)
        if status == 200:
            if endpoint != "/scenario/seed":
                payload["latency_ms"] = latency
            service.telemetry.record_request(endpoint, latency, payload.get("source", "code"), gen, note)
        return JSONResponse(payload, status_code=status)

    @app.get("/health")
    async def health():
        return service.health()

    @app.get("/telemetry")
    async def telemetry():
        return service.telemetry_view()

    @app.get("/debug/telemetry")
    async def debug_telemetry():
        return service.debug_view()

    @app.post("/npc/chat")
    async def npc_chat(request: Request):
        return await post(request, service.chat, "/npc/chat")

    @app.post("/solution/evaluate")
    async def solution_evaluate(request: Request):
        return await post(request, service.evaluate, "/solution/evaluate")

    @app.post("/meeting/reply")
    async def meeting_reply(request: Request):
        return await post(request, service.meeting, "/meeting/reply")

    @app.post("/scenario/seed")
    async def scenario_seed(request: Request):
        return await post(request, service.seed, "/scenario/seed")

    @app.post("/admin/llm")
    async def admin_llm(request: Request):
        body = await read_body(request) or {}
        service.engine.forced_off = not bool(body.get("enabled", True))
        return service.health()

    return app


# ---- running it ------------------------------------------------------------------------
def setup_logging(settings):
    handlers = [logging.StreamHandler()] if sys.stderr else []
    try:
        settings.log_dir.mkdir(parents=True, exist_ok=True)
        handlers.append(logging.handlers.RotatingFileHandler(
            settings.log_dir / "ai_service.log", maxBytes=2_000_000, backupCount=2, encoding="utf-8"))
    except OSError:
        pass
    logging.basicConfig(level=logging.INFO, handlers=handlers,
                        format="%(asctime)s %(levelname)s %(name)s: %(message)s")


def port_in_use(port, host="127.0.0.1"):
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        s.settimeout(0.3)
        return s.connect_ex((host, port)) == 0


def probe_health(port, timeout=1.0):
    """The /health JSON of whatever answers on the port, or None."""
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))  # never via a proxy
    try:
        with opener.open(f"http://127.0.0.1:{port}/health", timeout=timeout) as r:
            data = json.loads(r.read().decode("utf-8"))
        return data if isinstance(data, dict) and data.get("status") == "ok" and "mode" in data else None
    except Exception:
        return None


def watch_parent(pid):
    """Exit when the parent (launcher or game) is gone, even if nobody stops us."""
    def run():
        winproc.wait_for_exit(pid, poll_s=1.0)
        log.warning("parent process %d is gone, shutting down", pid)
        logging.shutdown()
        os._exit(0)
    threading.Thread(target=run, name="parent-watch", daemon=True).start()


def selftest(service):
    """Load levels and the model once, run one of each call, print what happened."""
    ok = True
    print(f"levels in {service.settings.level_dir}: {service.levels.ids()}")
    for level_id in service.levels.ids():
        level = service.levels.get(level_id)
        perfect = [r["rule"] for r in level["solution"]["requirements"]]
        res = rules.evaluate(level, perfect)
        good = res.valid and res.met_count == 3
        ok &= good
        print(f"  {level_id}: perfect plan -> {res.points} points, valid={res.valid} {'OK' if good else 'FAIL'}")
    engine = service.engine
    if engine.state == "idle":
        print(f"loading model {engine.model_dir} on {service.settings.device} ...")
        engine.load_blocking()
    print(f"engine state: {engine.state} {engine.error or ''}")
    if engine.model_dir and service.settings.llm and not engine.ready:
        ok = False  # a model was supposed to run; the installer build must not ship this
    if engine.ready:
        print(f"  load {engine.load_seconds:.1f} s, warm-up {engine.warmup.total_ms:.0f} ms")
    status, payload, gen, note = service.chat({
        "level_id": "krm_l1", "npc_id": "flower_seller",
        "player_text": "Why do you look worried?", "history": [], "clues_found": []})
    print(f"chat -> {status} {payload} {('note: ' + note) if note else ''}")
    if gen:
        print(f"  measured: first token {gen.ttft_ms:.0f} ms, reply {gen.total_ms:.0f} ms, "
              f"{gen.n_tokens} tokens, {gen.tokens_per_sec:.1f} tokens/s")
    ok &= status == 200
    print("SELFTEST", "PASSED" if ok else "FAILED")
    return 0 if ok else 1


def main(argv=None):
    argv = list(sys.argv[1:] if argv is None else argv)
    run_selftest = "--selftest" in argv
    if run_selftest:
        argv.remove("--selftest")
    settings = settings_mod.load(argv)
    setup_logging(settings)
    NetworkWatch.install()
    service = Service(settings)
    if run_selftest:
        return selftest(service)

    if settings.low_priority:
        winproc.lower_own_priority()
    if port_in_use(settings.port):
        who = probe_health(settings.port)
        if who:
            log.error("an AI service already answers on port %d (%s); not starting another",
                      settings.port, who)
            return EXIT_ALREADY_RUNNING
        log.error("port %d is used by another program; the game will use scripted lines. "
                  "Close that program or start with --port N for testing.", settings.port)
        return EXIT_PORT_TAKEN
    if settings.parent_pid:
        watch_parent(settings.parent_pid)

    model = service.engine.model_dir
    log.info("AI service on http://%s:%d  levels=%s  model=%s  device=%s threads=%s cores=%s",
             settings.host, settings.port, settings.level_dir, model or "none (scripted only)",
             settings.device, settings.threads or "auto", settings.core_type)
    import uvicorn
    uvicorn.run(create_app(service), host=settings.host, port=settings.port,
                log_level="warning", access_log=False, log_config=None)  # use our log handlers
    return 0


if __name__ == "__main__":
    sys.exit(main())
