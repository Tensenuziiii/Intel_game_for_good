"""The ward meeting (Field Days): a panel member reacts to the player's answer.

The game decides how good the answer was (the verdict) from the evidence the player cited, in plain code. The model
only phrases the member's reaction in the member's voice. It is never told a number, never asked to score, and the
reply is rejected if it mentions a number, a score, or steps out of role. On any problem the written reply for that
verdict in the level file is used, so the meeting works with the model off.
"""
import re

from . import textcheck as tc

VERDICTS = ("strong", "weak", "hearsay", "none")
MAX_CHARS = 300
_DIGIT = re.compile(r"\d")
_SCORE_TALK = re.compile(r"\b(score|scored|points?|marks?|grade|rating|percent|out of|(two|three|four|five|six|seven|eight|nine|ten|twenty|hundred) (out|per))\b", re.I)
_ASSISTANT_TALK = re.compile(r"\b(as an ai|language model|i am an assistant|the prompt)\b", re.I)
_ROLE_LEAK = re.compile(r"(<\||\|>|\b(user|assistant|system)\s*:)", re.I)

VERDICT_TEXT = {
    "strong": "The speaker backed their answer with solid evidence that fits your question. You are largely convinced, but you may still say what worries you.",
    "weak": "The speaker pointed to something relevant, but it is thin: only heard once, not confirmed. You are not convinced yet.",
    "hearsay": "The speaker leaned on hearsay, something people say but nobody has checked. You are unimpressed and say so politely.",
    "none": "The speaker did not answer your question with anything that bears on it. You say you still have not heard why.",
}

DEFAULT_REPLIES = {
    "strong": "That is a fair answer. I can see where it comes from.",
    "weak": "Perhaps. But I would want to be surer of that before I agree.",
    "hearsay": "That is what people say. I need more than that.",
    "none": "I still have not heard an answer to what I asked.",
}


class Rejected(Exception):
    pass


def find_member(level, member_id):
    for m in level.get("ward_meeting", {}).get("members", []):
        if m.get("id") == member_id:
            return m
    return None


def scripted_reply(member, verdict):
    return (member.get("replies") or {}).get(verdict) or DEFAULT_REPLIES[verdict]


def build_messages(level, member, verdict, cited_labels, player_text):
    lines = [
        f"You are {member['name']}, {member['role']}, at a ward meeting in Bengaluru about \"{level['title']}\".",
        f"About you: {member.get('persona', '')}",
        f"You asked the speaker: \"{member['question']}\"",
        "",
        "How good the speaker's answer was (decided already, do not change it): " + VERDICT_TEXT[verdict],
    ]
    if cited_labels:
        lines.append("They pointed to: " + "; ".join(cited_labels[:3]) + ".")
    lines += [
        "",
        f"Reply as {member['name']} in 1 or 2 short sentences, first person, like a real person speaking.",
        "React only to the answer. Never give a score, a number or a grade. Never say what the right answer is "
        "and never suggest what the plan should contain.",
    ]
    return [{"role": "system", "content": "\n".join(lines)},
            {"role": "user", "content": (player_text or "(They pointed to the evidence without saying more.)")[:300]}]


def check_reply(raw, member):
    text = re.sub(r"<think>.*?(</think>|$)", "", raw or "", flags=re.S | re.I)
    text = re.sub(r"\s+", " ", text).strip().strip('"').strip()
    parts = re.findall(r"[^.!?]+[.!?]+", text)
    if not parts:
        raise Rejected("no complete sentence")
    out = ""
    for p in parts[:2]:
        if len(out) + len(p) > MAX_CHARS:
            break
        out += p
    out = out.strip()
    if len(out) < 8:
        raise Rejected("too short")
    if not tc.looks_like_plain_english(out):
        raise Rejected("not readable English")
    if _DIGIT.search(out) or _SCORE_TALK.search(out):
        raise Rejected("mentions a number or a score")
    if _ASSISTANT_TALK.search(out) or _ROLE_LEAK.search(out):
        raise Rejected("out of role")
    return out
