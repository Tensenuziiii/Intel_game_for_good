"""Step 4: citizen dialogue. The model is faked; what's tested is the code around it:
the prompt, deciding which clue was revealed, the post-checks and the fallback."""
import pytest
from conftest import LEVEL_IDS, load_level

from cityai import npc as npc_mod
from cityai.levels import find_npc


@pytest.fixture
def lakshmi(krm_l1):
    return find_npc(krm_l1, "flower_seller")


@pytest.fixture
def ravi(krm_l1):
    return find_npc(krm_l1, "auto_driver")


def test_only_unfound_clue_shards_are_offered(krm_l1, lakshmi):
    msgs, tags = npc_mod.build_messages(krm_l1, lakshmi, "Hi", [], ["clue_customers_gone"])
    assert tags == {}  # Lakshmi's only clue is already found
    system = msgs[0]["content"]
    assert "Share AT MOST ONE" not in system
    assert "threw away two baskets" in system  # still known, as background


def test_prompt_has_persona_rules_and_tagged_fact(krm_l1, lakshmi):
    msgs, tags = npc_mod.build_messages(krm_l1, lakshmi, "Why do you look worried?",
                                        [{"role": "player", "text": "Hello"},
                                         {"role": "npc", "text": "Buy some jasmine."}], [])
    system = msgs[0]["content"]
    assert "You are Lakshmi" in system and "flower seller" in system
    assert "why the road floods" in system  # will_not_say is spelled out
    assert list(tags) == ["A"] and "[A] Yesterday I threw away" in system
    assert [m["role"] for m in msgs] == ["system", "user", "assistant", "user"]
    assert msgs[-1]["content"] == "Why do you look worried?"


def test_history_is_capped_at_six_turns(krm_l1, lakshmi):
    history = [{"role": "player", "text": f"q{i}"} for i in range(10)]
    msgs, _ = npc_mod.build_messages(krm_l1, lakshmi, "now?", history, [])
    assert len(msgs) == 1 + 6 + 1


def reply(krm_l1, npc, raw, player_text="Why is business slow?", clues=()):
    _, tags = npc_mod.build_messages(krm_l1, npc, player_text, [], list(clues))
    return npc_mod.process_model_reply(raw, npc, krm_l1, tags, player_text)


def test_tagged_reveal_is_accepted(krm_l1, lakshmi):
    text, clues = reply(krm_l1, lakshmi, "I threw away two baskets of jasmine yesterday. "
                        "After the rain, customers stopped coming. [A]")
    assert clues == ["clue_customers_gone"]
    assert "[A]" not in text


def test_untagged_paraphrase_is_still_detected(krm_l1, lakshmi):
    _, clues = reply(krm_l1, lakshmi, "After the rain the customers just stopped coming, "
                     "so two baskets of jasmine went in the bin.")
    assert clues == ["clue_customers_gone"]


def test_wrong_tag_without_the_content_reveals_nothing(krm_l1, lakshmi):
    _, clues = reply(krm_l1, lakshmi, "Mallige, saar, fresh today. [A]")
    assert clues == []


def test_already_found_clue_is_not_revealed_again(krm_l1, lakshmi):
    _, clues = reply(krm_l1, lakshmi, "Customers stopped coming after the rain. [A]",
                     clues=["clue_customers_gone"])
    assert clues == []


@pytest.mark.parametrize("raw,reason", [
    ("The road floods because the drains are blocked with waste.", "will_not_say"),
    ("Ask anyone, the drains here are full.", "will_not_say"),   # Ravi: 'anything about the drains'
    ("As an AI language model, I cannot say.", "out of character"),
    ("User: what? Assistant: nothing.", "role marker"),
    ("", "no complete sentence"),
])
def test_rule_breaking_replies_are_rejected(krm_l1, ravi, raw, reason):
    with pytest.raises(npc_mod.Rejected):
        reply(krm_l1, ravi, raw)


def test_level_answer_is_rejected_even_if_not_in_will_not_say(krm_l1):
    vendor = find_npc(krm_l1, "vegetable_vendor")
    with pytest.raises(npc_mod.Rejected):
        reply(krm_l1, vendor, "Market waste has blocked the drains, that's the trouble.")


def test_clue_in_reply_to_small_talk_is_rejected(krm_l1, lakshmi):
    with pytest.raises(npc_mod.Rejected):
        reply(krm_l1, lakshmi, "After the rain, customers stopped coming and jasmine rotted. [A]",
              player_text="Hello!")


def test_reply_is_trimmed_to_two_sentences_and_cleaned(krm_l1, ravi):
    text, _ = reply(krm_l1, ravi, 'Ravi: "*sighs* Same corner. Every evening. One hour gone, just sitting."')
    assert text == "Same corner. Every evening."


def test_cut_off_reply_keeps_only_whole_sentences(krm_l1, ravi):
    text, _ = reply(krm_l1, ravi, "No time, boss. The meter is running and I have to")
    assert text == "No time, boss."


def test_thinking_block_is_removed(krm_l1, ravi):
    text, _ = reply(krm_l1, ravi, "<think>the user wants traffic info</think>Same corner, every evening, boss.")
    assert text == "Same corner, every evening, boss."


def test_scripted_fallback_reveals_next_fact_for_a_real_question(krm_l1, lakshmi):
    text, clues = npc_mod.scripted_reply(lakshmi, [], [], "What's wrong?")
    assert clues == ["clue_customers_gone"] and "two baskets" in text


def test_scripted_fallback_small_talk_gets_a_scripted_line(krm_l1, lakshmi):
    text, clues = npc_mod.scripted_reply(lakshmi, [], [], "hello")
    assert clues == [] and text in lakshmi["greetings"]


def test_without_greetings_first_hello_gets_the_opening_line_then_lines_take_turns(krm_l1, lakshmi):
    lakshmi = {k: v for k, v in lakshmi.items() if k != "greetings"}
    first, _ = npc_mod.scripted_reply(lakshmi, [], [], "hi")
    assert first == lakshmi["scripted_lines"][0]
    later, _ = npc_mod.scripted_reply(lakshmi, [], [{}, {}], "hi")
    assert later == lakshmi["scripted_lines"][2 % len(lakshmi["scripted_lines"])]


def test_hello_gets_a_greeting_back_not_the_sales_pitch(krm_l1, lakshmi):
    first, clues = npc_mod.scripted_reply(lakshmi, [], [], "hello")
    assert clues == [] and first in lakshmi["greetings"]
    assert first not in lakshmi["scripted_lines"]
    second, _ = npc_mod.scripted_reply(lakshmi, [], [{}, {}], "hi")
    assert second in lakshmi["greetings"] and second != first


def test_scripted_fallback_cycles_lines_once_clues_are_found(krm_l1, lakshmi):
    seen = {npc_mod.scripted_reply(lakshmi, ["clue_customers_gone"], [{}] * i, "and?")[0] for i in range(5)}
    assert seen == set(lakshmi["scripted_lines"])


@pytest.mark.parametrize("level_id", LEVEL_IDS)
def test_every_citizen_can_say_their_own_facts(level_id):
    """A model that repeats a fact word for word must never be rejected for it,
    or that clue could only ever come from the scripted path."""
    level = load_level(level_id)
    for npc in level["npcs"]:
        # a fact told only after an event is sayable once that event has happened (the server lifts the mark then)
        npc = npc_mod.with_events(npc, [s["after_event"] for s in npc["knowledge_shards"] if s.get("after_event")])
        for shard in npc["knowledge_shards"]:
            if not shard.get("reveals_clue"):
                continue
            _, tags = npc_mod.build_messages(level, npc, "Tell me more?", [], [])
            tag = next(t for t, s in tags.items() if s["id"] == shard["id"])
            first_two = npc_mod.limit_sentences(shard["text"])
            text, clues = npc_mod.process_model_reply(f"{first_two} [{tag}]", npc, level, tags, "Tell me more?")
            assert clues == [shard["reveals_clue"]], (level_id, npc["id"], shard["id"])
