"""Step 2/4/5/7 through HTTP: same shapes as the mock, fallbacks, telemetry."""
import json

import pytest
from conftest import LEVEL_DIR, FakeEngine
from fastapi.testclient import TestClient

import mock_server
import server
from cityai.settings import Settings

CHAT = {"level_id": "krm_l1", "npc_id": "flower_seller", "player_text": "Why do you look worried?",
        "history": [{"role": "player", "text": "Hello"}, {"role": "npc", "text": "Buy some jasmine."}],
        "clues_found": []}
EVAL = {"level_id": "krm_l1", "placements": [{"card": "clear_drains", "zone": "market_street"},
                                             {"card": "vendor_waste_plan", "zone": "vendor_area"}],
        "rationale": "Clear the drains first, then stop the dumping."}


def make_client(engine, tmp_path=None, **kw):
    s = Settings(level_dir=LEVEL_DIR, log_dir=tmp_path or LEVEL_DIR.parent / "_unused", **kw)
    svc = server.Service(s, engine=engine)
    return TestClient(server.create_app(svc)), svc


def mock_keys(path, body):
    status, payload = mock_server.POST_ROUTES[path](body)
    payload = dict(payload)
    if path != "/scenario/seed":
        payload["latency_ms"] = 0
    return status, set(payload)


@pytest.mark.parametrize("path,body", [("/npc/chat", CHAT), ("/solution/evaluate", EVAL),
                                       ("/scenario/seed", {"level_id": "krm_l1", "seed": 12345})])
@pytest.mark.parametrize("engine_outputs", [None, ["I threw away two baskets of jasmine. Customers stopped coming. [A]",
                                                   "You cleared the drains and gave vendors a place for waste. "
                                                   "Think about the season ahead."]])
def test_same_keys_as_the_mock_with_and_without_model(path, body, engine_outputs):
    engine = FakeEngine(engine_outputs, ready=engine_outputs is not None)
    client, _ = make_client(engine)
    r = client.post(path, json=body)
    status, keys = mock_keys(path, body)
    assert r.status_code == status == 200
    assert set(r.json()) == keys


def test_health_and_telemetry_shapes_and_honesty():
    client, svc = make_client(FakeEngine(ready=False))
    h = client.get("/health").json()
    assert h == {"status": "ok", "device": "SCRIPTED", "model": "none", "mode": "scripted"}
    t = client.get("/telemetry").json()
    assert set(t) == {"device", "model", "last_latency_ms", "tokens_per_sec", "offline"}
    assert t["tokens_per_sec"] == 0 and t["offline"] is True and t["device"] == "SCRIPTED"


def test_llm_reply_reports_real_device_and_measured_speed():
    engine = FakeEngine(["I threw away two baskets of jasmine. Customers stopped coming. [A]"])
    client, _ = make_client(engine)
    r = client.post("/npc/chat", json=CHAT).json()
    assert r["source"] == "llm" and r["reveals_clues"] == ["clue_customers_gone"]
    assert client.get("/health").json() == {"status": "ok", "device": "CPU", "model": "fake-model", "mode": "llm"}
    assert client.get("/telemetry").json()["tokens_per_sec"] == 21.1


def test_timeout_falls_back_to_scripted():
    client, _ = make_client(FakeEngine([None]))  # None = model too slow
    r = client.post("/npc/chat", json=CHAT).json()
    assert r["source"] == "scripted"
    assert r["reveals_clues"] == ["clue_customers_gone"]  # game stays finishable


def test_leaky_reply_falls_back_to_scripted():
    client, _ = make_client(FakeEngine(["The road floods because the drains are blocked."]))
    r = client.post("/npc/chat", json=CHAT).json()
    assert r["source"] == "scripted"


def test_feedback_from_model_and_template_fallback():
    good = "You cleared the drains and gave vendors a place for waste. Think about the season ahead."
    client, _ = make_client(FakeEngine([good, "Add the monsoon readiness plan, 500 points!"]))
    first = client.post("/solution/evaluate", json=EVAL).json()
    assert first["source"] == "llm" and first["feedback"] == good and first["points"] == 250
    second = client.post("/solution/evaluate", json=EVAL).json()
    assert second["source"] == "template" and second["points"] == 250


def test_invalid_plan_never_calls_the_model():
    engine = FakeEngine(["should not be used."])
    client, _ = make_client(engine)
    r = client.post("/solution/evaluate", json={"level_id": "krm_l1",
                                                "placements": [{"card": "nope", "zone": "junction"}]}).json()
    assert r["valid"] is False and r["points"] == 0 and r["source"] == "template"
    assert engine.calls == []


@pytest.mark.parametrize("path,body,code", [
    ("/npc/chat", {**CHAT, "level_id": "nope"}, 404),
    ("/npc/chat", {**CHAT, "npc_id": "nope"}, 404),
    ("/npc/chat", {**CHAT, "level_id": "../../etc/passwd"}, 404),
    ("/solution/evaluate", {"level_id": "nope"}, 404),
    ("/scenario/seed", {"level_id": "nope", "seed": 1}, 404),
    ("/scenario/seed", {"level_id": "krm_l1", "seed": "abc"}, 400),
    ("/solution/evaluate", {"level_id": "krm_l1", "placements": "x"}, 400),
])
def test_errors_use_the_contract_shape(path, body, code):
    client, _ = make_client(FakeEngine(ready=False))
    r = client.post(path, json=body)
    assert r.status_code == code and set(r.json()) == {"error"}


def test_bad_json_and_unknown_route():
    client, _ = make_client(FakeEngine(ready=False))
    r = client.post("/npc/chat", content=b"{not json", headers={"Content-Type": "application/json"})
    assert r.status_code == 400 and "error" in r.json()
    r = client.get("/nope")
    assert r.status_code == 404 and r.json() == {"error": "not found"}


def test_seed_is_deterministic_over_http():
    client, _ = make_client(FakeEngine(ready=False))
    a = client.post("/scenario/seed", json={"level_id": "krm_l2", "seed": 7}).json()
    b = client.post("/scenario/seed", json={"level_id": "krm_l2", "seed": 7}).json()
    assert a == b and a["seed"] == 7 and set(a["event_seconds"]) == {"van_unloads_in_lane", "drizzle_drains_fast"}


def test_ai_off_switch_changes_health_honestly():
    client, _ = make_client(FakeEngine(["x."]))
    assert client.get("/health").json()["mode"] == "llm"
    off = client.post("/admin/llm", json={"enabled": False}).json()
    assert off["mode"] == "scripted" and off["device"] == "SCRIPTED"
    assert client.post("/npc/chat", json=CHAT).json()["source"] == "scripted"
    assert client.post("/admin/llm", json={"enabled": True}).json()["mode"] == "llm"


def test_playtest_log_records_plays(tmp_path):
    log = tmp_path / "play.jsonl"
    client, _ = make_client(FakeEngine(ready=False), tmp_path, playtest_log=log, playtest_tag="tester1")
    client.post("/npc/chat", json=CHAT)
    client.post("/solution/evaluate", json=EVAL)
    rows = [json.loads(line) for line in log.read_text(encoding="utf-8").splitlines()]
    assert [r["type"] for r in rows] == ["chat", "evaluate"]
    assert rows[1]["points"] == 250 and rows[1]["tag"] == "tester1"


def test_offline_flag_flips_on_an_outside_connection():
    import socket

    from cityai.telemetry import NetworkWatch
    NetworkWatch.install()
    before = list(NetworkWatch.external_connections)
    s = socket.socket()
    s.settimeout(0.01)
    try:
        s.connect(("203.0.113.1", 9))  # TEST-NET-3: never routable, nothing is sent
    except OSError:
        pass
    finally:
        s.close()
    assert not NetworkWatch.offline()
    NetworkWatch.external_connections[:] = before  # leave other tests unaffected
