"""The ward meeting (Field Days): POST /meeting/reply and the rules behind it.

The verdict comes from the game (plain code on the evidence cited). The model only words the reaction, and a reply that
mentions a number or a score, or steps out of role, is replaced by the written reply in the level file."""
import pytest
from conftest import FakeEngine, load_level
from test_server import make_client

from cityai import meeting as mt

BASE = {"level_id": "krm_l1", "member_id": "councillor", "verdict": "strong",
        "cited": ["Road floods in a drizzle"], "player_text": "I saw the road flood myself."}
GOOD = "Water on the road and then the jam. I can see why you started with the drains."


def post(engine, body):
    client, _ = make_client(engine)
    return client.post("/meeting/reply", json=body)


def test_model_wording_is_used_when_it_is_clean():
    e = FakeEngine([GOOD])
    r = post(e, BASE)
    j = r.json()
    assert r.status_code == 200 and (j["reply"], j["source"]) == (GOOD, "llm")
    sent = "\n".join(m["content"] for m in e.calls[0])
    assert "decided already" in sent and "Never give a score" in sent


@pytest.mark.parametrize("bad", ["I give that eight out of ten.", "That earns you good points.", "As an AI I cannot say.", "Hmm"])
def test_scores_numbers_and_role_breaks_fall_back_to_the_written_reply(bad):
    r = post(FakeEngine([bad]), BASE)
    j = r.json()
    assert r.status_code == 200 and j["source"] == "scripted"
    member = mt.find_member(load_level("krm_l1"), "councillor")
    assert j["reply"] == member["replies"]["strong"]


def test_model_off_uses_the_written_reply_for_every_verdict():
    member = mt.find_member(load_level("krm_l1"), "vendor_leader")
    for v in mt.VERDICTS:
        r = post(FakeEngine([], ready=False), dict(BASE, member_id="vendor_leader", verdict=v))
        j = r.json()
        assert (j["reply"], j["source"]) == (member["replies"][v], "scripted")


def test_bad_requests():
    e = FakeEngine([GOOD])
    assert post(e, dict(BASE, level_id="nope")).status_code == 404
    assert post(e, dict(BASE, member_id="nobody")).status_code == 404
    assert post(e, dict(BASE, verdict="great")).status_code == 400
    assert post(e, dict(BASE, cited="road")).status_code == 400
    assert post(e, dict(BASE, player_text=5)).status_code == 400


FIELD_DAYS_LEVELS = ["krm_l1", "krm_l2", "krm_l3", "cmr_l1", "cmr_l2"]


@pytest.mark.parametrize("level_id", FIELD_DAYS_LEVELS)
def test_every_written_reply_is_safe_to_say_word_for_word(level_id):
    level = load_level(level_id)
    assert level["ward_meeting"]["members"]
    for m in level["ward_meeting"]["members"]:
        for v in mt.VERDICTS:
            text = mt.scripted_reply(m, v)
            assert mt.check_reply(text, m) == text, (level_id, m["id"], v)
