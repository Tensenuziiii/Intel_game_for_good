"""Field Days: a citizen who does not trust the visitor yet. The game sends `withheld_shards` (facts not to share) and
`trust` (0 to 100). A withheld fact must never reach the model or the scripted fallback."""
from conftest import FakeEngine
from test_server import make_client

from cityai import npc as npc_mod
from cityai.levels import find_npc
from conftest import load_level

BASE = {"level_id": "krm_l1", "npc_id": "vegetable_vendor", "player_text": "Where do the leftovers go?",
        "history": [], "clues_found": []}


def _shard_ids(level_id, npc_id):
    return [s["id"] for s in find_npc(load_level(level_id), npc_id)["knowledge_shards"]]


def test_without_shards_hides_a_fact_from_the_scripted_fallback():
    level = load_level("krm_l1")
    npc = find_npc(level, "vegetable_vendor")
    ids = [s["id"] for s in npc["knowledge_shards"] if s.get("reveals_clue")]
    hidden = npc_mod.without_shards(npc, ids)
    assert all(s["id"] not in ids for s in hidden["knowledge_shards"])
    reply, reveals = npc_mod.scripted_reply(hidden, [], [], "Where do the leftovers go?")
    assert reveals == []
    assert len(npc["knowledge_shards"]) > len(hidden["knowledge_shards"])   # the original is untouched


def test_withheld_fact_is_not_in_the_prompt_and_not_revealed():
    level = load_level("krm_l1")
    npc = find_npc(level, "vegetable_vendor")
    secret = next(s for s in npc["knowledge_shards"] if s.get("reveals_clue"))
    engine = FakeEngine(["Hmm, I don't know."])
    client, _ = make_client(engine)
    r = client.post("/npc/chat", json=dict(BASE, withheld_shards=[secret["id"]], trust=10))
    assert r.status_code == 200
    j = r.json()
    assert secret["reveals_clue"] not in j["reveals_clues"]
    assert engine.calls, "the model should have been asked"
    sent = "\n".join(m["content"] for m in engine.calls[0])
    assert secret["text"] not in sent
    assert "wary" in sent   # trust 10: the citizen is guarded


def test_trust_line_only_for_clear_cases():
    assert npc_mod.trust_line(None) is None
    assert "wary" in npc_mod.trust_line(10)
    assert npc_mod.trust_line(50) is None
    assert "trust" in npc_mod.trust_line(90)


def test_bad_values_are_refused():
    client, _ = make_client(FakeEngine(["x"]))
    assert client.post("/npc/chat", json=dict(BASE, withheld_shards="s1")).status_code == 400
    assert client.post("/npc/chat", json=dict(BASE, withheld_shards=[1])).status_code == 400
    assert client.post("/npc/chat", json=dict(BASE, trust="high")).status_code == 400
    assert client.post("/npc/chat", json=dict(BASE, trust=True)).status_code == 400


# ---- facts told only after an event (Field Days second-hand tellings) -----------------------------------------------

def _after_event_shards(level_id):
    level = load_level(level_id)
    return [(n["id"], s) for n in level["npcs"] for s in n["knowledge_shards"] if s.get("after_event")]


def test_after_event_fact_is_never_said_in_the_classic_flow():
    shards = _after_event_shards("krm_l1")
    assert shards, "krm_l1 should have a second-hand telling of the drizzle"
    npc_id, shard = shards[0]
    body = {"level_id": "krm_l1", "npc_id": npc_id, "player_text": "What has been happening?", "history": [],
            "clues_found": [c for c in ["clue_customers_gone"]]}
    engine = FakeEngine(["Hmm, I don't know."])
    client, _ = make_client(engine)
    r = client.post("/npc/chat", json=body)
    assert r.status_code == 200
    assert shard["reveals_clue"] not in r.json()["reveals_clues"]
    assert shard["text"] not in "\n".join(m["content"] for m in engine.calls[0])


def test_after_event_fact_can_be_said_once_the_event_has_happened():
    npc_id, shard = _after_event_shards("krm_l1")[0]
    npc = find_npc(load_level("krm_l1"), npc_id)
    others = [s["reveals_clue"] for s in npc["knowledge_shards"] if s.get("reveals_clue") and s["id"] != shard["id"]]
    body = {"level_id": "krm_l1", "npc_id": npc_id, "player_text": "What happened yesterday evening?", "history": [],
            "clues_found": others, "fired_events": [shard["after_event"]]}
    engine = FakeEngine([], ready=False)
    client, _ = make_client(engine)
    j = client.post("/npc/chat", json=body).json()
    assert j["reveals_clues"] == [shard["reveals_clue"]]


def test_fired_events_must_be_a_list_of_strings():
    client, _ = make_client(FakeEngine(["x"]))
    assert client.post("/npc/chat", json=dict(BASE, fired_events="drizzle")).status_code == 400
    assert client.post("/npc/chat", json=dict(BASE, fired_events=[1])).status_code == 400
