"""Citizen counter-arguments on the planning board.

A decoy, or a right card in the wrong place, makes one citizen push back in one sentence.
The reaction follows from the level file (rules.counter_argument_kind), never from the model, never
names what the plan still needs, never reveals a clue, and never touches points.
"""
import pytest
from conftest import LEVEL_IDS, FakeEngine, load_level
from test_server import make_client

import mock_server
from cityai import npc as npc_mod
from cityai import rules
from cityai.levels import find_npc


def body(level_id, card, zone):
    return {"level_id": level_id, "plan_reaction": {"card": card, "zone": zone}}


def post(engine, b):
    client, _ = make_client(engine)
    return client.post("/npc/chat", json=b)


def test_decoy_gets_the_written_line_when_the_model_is_off():
    j = post(FakeEngine(ready=False), body("krm_l1", "widen_road", "market_street")).json()
    assert j["kind"] == "decoy" and j["source"] == "scripted" and j["npc_id"] == "auto_driver"
    assert j["reveals_clues"] == [] and j["reply"].startswith("A wider road")


def test_right_card_in_the_wrong_place_gets_a_wrong_zone_line():
    j = post(FakeEngine(ready=False), body("krm_l1", "clear_drains", "junction")).json()
    assert j["kind"] == "wrong_zone" and j["npc_id"] == "flower_seller"


def test_right_card_in_the_right_place_gets_no_reaction():
    j = post(FakeEngine(ready=False), body("krm_l1", "clear_drains", "market_street")).json()
    assert j["reply"] == "" and j["source"] == "none" and j["kind"] is None


def test_card_in_its_own_zone_never_reacts():
    lvl = load_level("krm_l1")
    assert rules.counter_argument_kind(lvl, "monsoon_plan", "market_street") is None


def test_model_reply_is_used_when_it_carries_the_line():
    engine = FakeEngine(["A wider road will not help, because I will still sit at the same corner with more vehicles around me."])
    j = post(engine, body("krm_l1", "widen_road", "junction")).json()
    assert j["source"] == "llm" and j["reply"].startswith("A wider road")
    system = engine.calls[0][0]["content"]
    # the prompt carries only what the player placed: no other card, no other place
    assert "clear_drains" not in system and "Clear and desilt" not in system
    assert "vendor_area" not in system and "vendor area" not in system


def test_model_reply_that_names_the_missing_card_or_zone_is_replaced_by_the_written_line():
    leaky = ["That is not right. You need to clear and desilt the storm drains on the market street."]
    j = post(FakeEngine(leaky), body("krm_l1", "widen_road", "junction")).json()
    assert j["source"] == "scripted" and j["reply"].startswith("A wider road")


def test_model_reply_that_names_the_correct_zone_for_a_wrong_zone_card_is_rejected():
    leaky = ["Hmm, maybe that helps, but is that where it is needed, or the market street?"]
    j = post(FakeEngine(leaky), body("krm_l1", "clear_drains", "junction")).json()
    assert j["source"] == "scripted"


def test_model_timeout_uses_the_written_line():
    j = post(FakeEngine([None]), body("krm_l1", "more_police", "junction")).json()
    assert j["source"] == "scripted" and j["reply"].startswith("Police at the corner")


def test_bad_plan_reaction_shape_is_a_400():
    r = post(FakeEngine(ready=False), {"level_id": "krm_l1", "plan_reaction": {"card": 3, "zone": "x"}})
    assert r.status_code == 400


def test_unknown_card_or_zone_is_quietly_ignored():
    j = post(FakeEngine(ready=False), body("krm_l1", "no_such_card", "market_street")).json()
    assert j["reply"] == "" and j["source"] == "none"
    j = post(FakeEngine(ready=False), body("krm_l1", "widen_road", "moon")).json()
    assert j["reply"] == "" and j["source"] == "none"


def test_reaction_never_changes_the_score_or_clues():
    client, _ = make_client(FakeEngine(ready=False))
    plan = [{"card": "clear_drains", "zone": "market_street"}]
    before = client.post("/solution/evaluate", json={"level_id": "krm_l1", "placements": plan}).json()
    client.post("/npc/chat", json=body("krm_l1", "widen_road", "junction"))
    after = client.post("/solution/evaluate", json={"level_id": "krm_l1", "placements": plan}).json()
    assert before["points"] == after["points"] and before["requirements"] == after["requirements"]


@pytest.mark.parametrize("level_id", LEVEL_IDS)
def test_mock_server_agrees_with_the_real_one_for_every_card_and_zone(level_id):
    lvl = load_level(level_id)
    sol = lvl["solution"]
    client, _ = make_client(FakeEngine(ready=False))
    for c in sol["cards"]:
        for z in sol["zones"]:
            real = client.post("/npc/chat", json=body(level_id, c["id"], z)).json()
            status, mock = mock_server.npc_chat(body(level_id, c["id"], z))
            assert status == 200
            assert (real["reply"], real["kind"]) == (mock["reply"], mock["kind"]), (level_id, c["id"], z)
            assert real["source"] == mock["source"]


@pytest.mark.parametrize("level_id", LEVEL_IDS)
def test_every_decoy_and_needed_card_has_a_written_line(level_id):
    lvl = load_level(level_id)
    sol = lvl["solution"]
    have = {(e["kind"], e["card"]) for e in sol["counter_arguments"]}
    for c in sol["cards"]:
        if c.get("decoy"):
            assert ("decoy", c["id"]) in have
    for r in sol["requirements"]:
        assert ("wrong_zone", r["rule"]["card"]) in have
    for e in sol["counter_arguments"]:
        assert find_npc(lvl, e["npc_id"]) is not None
        assert len(e["says"]) <= 200


@pytest.mark.parametrize("level_id", LEVEL_IDS)
def test_written_lines_pass_the_same_post_checks_as_model_replies(level_id):
    lvl = load_level(level_id)
    for e in lvl["solution"]["counter_arguments"]:
        npc = find_npc(lvl, e["npc_id"])
        zones = lvl["solution"]["zones"]
        own = {r["rule"]["zone"] for r in lvl["solution"]["requirements"] if r["rule"]["card"] == e["card"]}
        zone = next(z for z in zones if z not in own)
        out = npc_mod.process_counter_reply(e["says"], npc, lvl, e, e["card"], zone)
        assert out == e["says"]
