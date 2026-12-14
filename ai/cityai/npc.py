"""Citizen dialogue for POST /npc/chat.

The model only ever sees one citizen: their persona, what they know, and what they
must not say. Which clue (if any) a reply revealed is decided here, in code:
  1. the model is asked to end with a tag like [A] when it shares a fact, and
  2. the reply's words are compared with each eligible fact,
so a forgotten or wrong tag can't hand out a clue the reply didn't contain.

Every reply passes post-checks (length, will_not_say topics, the level's answer,
role leaks). Any failure, timeout or missing model gives a scripted reply instead.
"""
import re

from . import textcheck as tc
from .levels import correct_cause

TAGS = "ABCDEFGH"
MAX_REPLY_CHARS = 240
HISTORY_TURNS = 6  # the client sends at most 6

_ASSISTANT_TALK = re.compile(
    r"\b(as an ai|language model|i am an assistant|i'm an assistant|as a character|"
    r"in this game|the player|role-?play|system prompt)\b", re.I)
_ROLE_LEAK = re.compile(r"(<\||\|>|\b(user|assistant|visitor|player|system)\s*:)", re.I)
_TAG = re.compile(r"\[\s*([A-H])\s*\]")
_THINK = re.compile(r"<think>.*?(</think>|$)", re.S | re.I)


class Rejected(Exception):
    """A model reply failed a post-check. The message is the reason (logged)."""


# ---- which facts the citizen may share ------------------------------------------
def eligible_shards(npc, clues_found):
    """Facts that reveal a clue the player does not have yet."""
    found = set(clues_found or [])
    return [s for s in npc["knowledge_shards"] if s.get("reveals_clue") and s["reveals_clue"] not in found]


def background_shards(npc, clues_found):
    """Everything else the citizen knows and may repeat freely (no new clue)."""
    eligible = {s["id"] for s in eligible_shards(npc, clues_found)}
    return [s for s in npc["knowledge_shards"] if s["id"] not in eligible]


# ---- prompt -------------------------------------------------------------------------
def build_messages(level, npc, player_text, history, clues_found):
    """Chat messages for the model, and the tag -> shard map used to read the reply."""
    eligible = eligible_shards(npc, clues_found)
    tag_map = {TAGS[i]: s for i, s in enumerate(eligible[: len(TAGS)])}
    name = npc["name"]

    lines = [
        f"You are {name}, a real person in Bengaluru, at the place called \"{level['title']}\". "
        "A visitor has walked up and is talking to you.",
        f"About you: {npc['persona']}",
        "",
        "How to answer:",
        f"- Stay in character as {name}. Speak in the first person, like a real person talking.",
        "- Reply in 1 or 2 short sentences. No lists, no actions in brackets, no narration.",
        f"- Only talk about things {name} would know. If you don't know, say so in your own way.",
    ]
    if npc.get("will_not_say"):
        lines.append("- Never talk about these, even if asked directly; change the subject or say you "
                     "don't know: " + "; ".join(npc["will_not_say"]) + ".")
    if tag_map:
        lines += ["", "Facts you could tell the visitor. Share AT MOST ONE, and only if the visitor's "
                  "question is about it. If you share one, end your reply with its tag, for example "
                  f"[{next(iter(tag_map))}]. If none fits the question, share none and add no tag."]
        lines += [f"[{tag}] {s['text']}" for tag, s in tag_map.items()]
    background = background_shards(npc, clues_found)
    if background:
        lines += ["", "Other things you know and may mention freely (no tag needed):"]
        lines += [f"- {s['text']}" for s in background]

    messages = [{"role": "system", "content": "\n".join(lines)}]
    for turn in (history or [])[-HISTORY_TURNS:]:
        if not isinstance(turn, dict) or not isinstance(turn.get("text"), str):
            continue
        role = "assistant" if turn.get("role") == "npc" else "user"
        messages.append({"role": role, "content": turn["text"][:400]})
    messages.append({"role": "user", "content": player_text[:400]})
    return messages, tag_map


# ---- checking the model's reply -----------------------------------------------------
def clean_reply(raw, npc_name):
    text = _THINK.sub("", raw or "")
    tags = _TAG.findall(text)
    text = _TAG.sub("", text)
    text = re.sub(r"\*[^*]*\*|\([^)]*\)", "", text)              # *smiles*, (laughs)
    text = re.sub(rf"^\s*{re.escape(npc_name)}\s*:\s*", "", text, flags=re.I)
    text = text.strip().strip('"').strip("“”").strip()
    text = re.sub(r"\s+", " ", text)
    return text, tags


def limit_sentences(text, max_sentences=2, max_chars=MAX_REPLY_CHARS):
    """Keep whole sentences only. A reply cut mid-sentence (e.g. at the deadline) loses
    the unfinished part; if nothing whole is left it is rejected."""
    parts = re.findall(r"[^.!?]+[.!?]+[\"'”]?", text)
    if not parts:
        if len(text) <= max_chars and len(text.split()) >= 2 and not text.endswith(("-", ",")):
            return text  # one short sentence without a full stop is fine ("Same corner, boss")
        raise Rejected("no complete sentence")
    out = ""
    for p in parts[:max_sentences]:
        if len(out) + len(p) > max_chars:
            break
        out += p
    out = out.strip()
    if not out:
        raise Rejected("first sentence too long")
    return out


def check_reply(reply, npc, level, revealed_shard=None):
    """Raise Rejected if the reply breaks a rule."""
    if len(reply) < 2:
        raise Rejected("empty reply")
    if not tc.looks_like_plain_english(reply):
        raise Rejected("not readable English")
    if _ASSISTANT_TALK.search(reply):
        raise Rejected("stepped out of character")
    if _ROLE_LEAK.search(reply):
        raise Rejected("role marker in reply")
    allowed_text = revealed_shard["text"] if revealed_shard else ""
    for topic in npc.get("will_not_say", []):
        if tc.mentions_topic(reply, topic) and not tc.mentions_topic(allowed_text, topic):
            raise Rejected(f"will_not_say: {topic}")
    # Safety net: the level's answer itself. Words the citizen's own lines use are fine.
    cause = correct_cause(level)
    if cause:
        own = set()
        for line in [s["text"] for s in npc["knowledge_shards"]] + npc.get("scripted_lines", []):
            own |= tc.content_stems(line)
        answer_words = tc.content_stems(cause["label"]) - own
        if len(answer_words) >= 3 and len(answer_words & tc.content_stems(reply)) >= 3:
            raise Rejected("states the level's answer")


def decide_reveal(reply, tags, tag_map):
    """Which eligible shard the reply really gave away (at most one), or None."""
    for tag in tags:
        shard = tag_map.get(tag)
        if shard:
            shared, share = tc.overlap(reply, shard["text"])
            if shared >= 2 or share >= 0.2:
                return shard
    best, best_share = None, 0.0
    for shard in tag_map.values():
        shared, share = tc.overlap(reply, shard["text"])
        if shared >= 3 and share >= 0.45 and share > best_share:
            best, best_share = shard, share
    return best


def process_model_reply(raw, npc, level, tag_map, player_text):
    """(reply, [clue]) from a raw model output, or raise Rejected."""
    text, tags = clean_reply(raw, npc["name"])
    reply = limit_sentences(text)
    shard = decide_reveal(reply, tags, tag_map)
    if shard and tc.is_small_talk(player_text):
        raise Rejected("revealed a clue in reply to small talk")
    check_reply(reply, npc, level, shard)
    return reply, ([shard["reveals_clue"]] if shard else [])


# ---- scripted fallback ----------------------------------------------------------------
def scripted_reply(npc, clues_found, history, player_text=""):
    """What the citizen says when the model is off, slow or rejected.

    Same idea as the mock server, so the level stays finishable with the AI off:
    a real question gets the next fact the player hasn't heard (Hitesh's hand-written
    shard text), otherwise the citizen's scripted lines take turns.
    """
    if not tc.is_small_talk(player_text):
        for shard in eligible_shards(npc, clues_found):
            return shard["text"], [shard["reveals_clue"]]
    lines = npc["scripted_lines"]
    if tc.is_small_talk(player_text) and not history:
        return lines[0], []   # the first "hi" gets the citizen's opening line
    return lines[len(history or []) % len(lines)], []
