"""Cross-examination: the player shows a clue to a citizen (`presented_clue_id`).

What is tested: the clue is only accepted if the player has it, a reaction's fact and its link
clue come from the level file (never from the model), the model's words are checked like any
other reply, and every reaction in every level is safe to say word for word."""
import pytest
from conftest import LEVEL_IDS, FakeEngine, load_level
from test_server import make_client

from cityai import npc as npc_mod
from cityai import textcheck as tc
from cityai.levels import correct_cause, find_npc

BASE = {"level_id": "krm_l1", "npc_id": "auto_driver", "player_text": "What do you make of this?",
        "history": [], "clues_found": ["clue_traffic_corner", "clue_waste_near_drains"],
        "presented_clue_id": "clue_waste_near_drains"}
GOOD = ("Leftovers at the drain, na? After a drizzle that same muck floats at my corner, "
        "and the water cannot go down.")


def post(engine, body):
    client, svc = make_client(engine)
    return client.post("/npc/chat", json=body), svc


def test_reaction_in_the_models_words_and_link_clue_from_the_level_file():
    engine = FakeEngine([GOOD])
    r, _ = post(engine, BASE)
    j = r.json()
    assert r.status_code == 200 and j["source"] == "llm" and j["presented_matched"] is True
    assert j["reply"] == GOOD
    assert j["reveals_clues"] == ["link_muck_at_my_corner"]
    system = engine.calls[0][0]["content"]
    assert "Suresh says there is no bin" in system          # what was shown
    assert "bin" not in system.split("Reply in")[0].split("About you:")[0]  # nothing else leaks in


def test_model_cannot_hand_out_or_withhold_the_link_clue():
    # the model says something unrelated and tags a shard: the reply is rejected, the written reaction
    # is used, and the link clue still comes from the level file
    engine = FakeEngine(["Buy some jasmine, very fresh today. [A]"])
    j = post(engine, BASE)[0].json()
    assert j["source"] == "scripted" and j["reveals_clues"] == ["link_muck_at_my_corner"]
    react = find_npc(load_level("krm_l1"), "auto_driver")["clue_reactions"][0]
    assert j["reply"] == react["says"]


def test_link_clue_is_given_once():
    body = dict(BASE, clues_found=BASE["clues_found"] + ["link_muck_at_my_corner"])
    j = post(FakeEngine([GOOD]), body)[0].json()
    assert j["reveals_clues"] == [] and j["presented_matched"] is True


def test_model_off_uses_the_written_reaction():
    j = post(FakeEngine(ready=False), BASE)[0].json()
    assert j["source"] == "scripted" and j["reveals_clues"] == ["link_muck_at_my_corner"]


def test_timeout_uses_the_written_reaction():
    j = post(FakeEngine([None]), BASE)[0].json()
    assert j["source"] == "scripted" and j["reveals_clues"] == ["link_muck_at_my_corner"]


def test_a_clue_the_player_does_not_have_is_ignored():
    body = dict(BASE, clues_found=["clue_traffic_corner"])
    engine = FakeEngine(["Same corner, every evening. One hour gone, just sitting."])
    j = post(engine, body)[0].json()
    assert "presented_matched" not in j                     # treated as a normal chat
    assert j["reveals_clues"] == []                         # and nothing was unlocked by faking it
    assert "Suresh says" not in engine.calls[0][0]["content"]


def test_a_clue_the_citizen_has_no_reaction_to_gets_a_fixed_answer_and_no_model_call():
    body = dict(BASE, presented_clue_id="clue_traffic_corner")   # Ravi's own clue
    engine = FakeEngine([GOOD])
    j = post(engine, body)[0].json()
    assert j["presented_matched"] is False and j["reveals_clues"] == [] and j["source"] == "scripted"
    assert j["reply"] in npc_mod.NO_REACTION_LINES
    assert engine.calls == []


def test_presented_clue_must_be_a_string():
    r, _ = post(FakeEngine([GOOD]), dict(BASE, presented_clue_id=7))
    assert r.status_code == 400


def test_reply_that_goes_past_the_reaction_into_a_forbidden_topic_is_rejected(krm_l1):
    n = find_npc(krm_l1, "auto_driver")
    react = n["clue_reactions"][0]
    # Ravi may now talk about the muck and the drain (the reaction says so), but "why the road floods"
    # is still off limits: the reaction does not cover it
    bad = "That is exactly why the road floods every time. Leftovers at the drain, the muck floats at my corner."
    with pytest.raises(npc_mod.Rejected):
        npc_mod.process_reaction_reply(bad, n, krm_l1, react)


def test_reply_with_role_marker_or_ai_talk_is_rejected(krm_l1):
    n = find_npc(krm_l1, "auto_driver")
    react = n["clue_reactions"][0]
    for bad in ("As an AI I can say the muck floats at my corner and the water cannot go down.",
                "Visitor: leftovers at the drain, the muck floats at my corner."):
        with pytest.raises(npc_mod.Rejected):
            npc_mod.process_reaction_reply(bad, n, krm_l1, react)


def test_scripted_no_reaction_lines_take_turns():
    n = {"name": "x"}
    assert npc_mod.scripted_no_reaction(n, []) != npc_mod.scripted_no_reaction(n, [1, 2])


# ---- every reaction in every level --------------------------------------------------------
def all_reactions():
    for level_id in LEVEL_IDS:
        level = load_level(level_id)
        for n in level["npcs"]:
            for r in n.get("clue_reactions", []):
                yield level, n, r


@pytest.mark.parametrize("level_id", LEVEL_IDS)
def test_every_npc_has_reactions_that_point_at_real_clues(level_id):
    level = load_level(level_id)
    clue_ids = {s["reveals_clue"] for n in level["npcs"] for s in n["knowledge_shards"] if s.get("reveals_clue")}
    clue_ids |= {e["reveals_clue"] for e in level["events"] if e.get("reveals_clue")}
    clue_ids |= {s["reveals_clue"] for s in level.get("stations", [])}
    clue_ids |= {v["reveals_tag"] for v in level.get("lens", [])}
    for n in level["npcs"]:
        assert 1 <= len(n["clue_reactions"]) <= 2, n["id"]
        for r in n["clue_reactions"]:
            assert r["when_presented"] in clue_ids, (n["id"], r["when_presented"])
            assert r.get("reveals_clue", "link_x").startswith("link_")


def test_reactions_are_safe_to_say_word_for_word():
    """The written reaction is also the offline reply. It must pass the same checks as a model reply,
    and it must not bring in the level's answer words that the citizen's own lines do not already use."""
    n_checked = 0
    for level, n, r in all_reactions():
        npc_mod.check_reply(r["says"], n, level, {"text": r["says"]})
        cause = correct_cause(level)
        own = set()
        for line in [s["text"] for s in n["knowledge_shards"]] + n["scripted_lines"]:
            own |= tc.content_stems(line)
        new_answer_words = (tc.content_stems(cause["label"]) - own) & tc.content_stems(r["says"])
        assert len(new_answer_words) < 3, (level["id"], n["id"], r["when_presented"], new_answer_words)
        assert len(r["says"]) <= npc_mod.MAX_REPLY_CHARS * 1, (level["id"], n["id"], len(r["says"]))
        n_checked += 1
    assert n_checked >= 30


def test_reactions_never_name_cards_or_scores():
    for level, n, r in all_reactions():
        low = r["says"].lower()
        for c in level["solution"]["cards"]:
            assert c["id"] not in low and c["label"].lower() not in low, (level["id"], n["id"])
        for word in ("points", "budget", "score"):
            assert word not in low


def test_game_and_server_use_the_same_fixed_non_answers():
    """The offline game (local_rules.gd) and the server must say the same thing to a clue that means nothing."""
    import re
    from pathlib import Path

    src = (Path(__file__).resolve().parents[2] / "game" / "scripts" / "logic" / "local_rules.gd").read_text(encoding="utf-8")
    block = re.search(r"const NO_REACTION_LINES[^=]*=\s*\[(.*?)\]", src, re.S)
    assert block, "NO_REACTION_LINES not found in local_rules.gd"
    game_lines = tuple(re.findall(r'"((?:[^"\\]|\\.)*)"', block.group(1)))
    assert game_lines == npc_mod.NO_REACTION_LINES
