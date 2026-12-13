"""Keyword helpers used to decide, in code, what a model reply gave away.

Standard library only, because tools/validate_content.py imports it too.

The approach is deliberately simple: lower-case words, drop filler words, and cut
common endings so "floods", "flooding" and "flooded" all become "flood". It will
not catch every paraphrase, so the checks that use it err on the side of
rejecting a reply and falling back to a scripted line.
"""
import re

# Filler words that carry no topic. Kept short and boring on purpose.
STOPWORDS = set("""
a an the and or but if so of to in on at by for with from into onto near about as than then
is are was were be been being am do does did done have has had having can could will would
should shall may might must not no yes it its it's this that these those there their them they
i me my mine you your yours he him his she her we us our ours who what why how where when which
any anything something nothing everything all some every each just only also very too much many
more most here now today yesterday tomorrow again ever even still really quite
saar sir amma madam boss ji anna akka please okay ok oh ah hmm
say says said tell tells told give gives gave get gets got go goes going come comes came
one two thing things lot lots way
""".split())

_WORD = re.compile(r"[a-z]+(?:'[a-z]+)?")


_IRREGULAR = {"built": "build", "ran": "run", "threw": "throw", "thrown": "throw", "went": "go",
              "spent": "spend", "kept": "keep", "brought": "bring", "bought": "buy"}


def stem(word):
    """Cut common English endings so word forms match. Not a real stemmer."""
    w = word.lower().strip("'")
    if w.endswith("'s"):
        w = w[:-2]
    w = _IRREGULAR.get(w, w)
    for suffix in ("ingly", "edly", "ing", "ied", "ies", "ed", "es", "ly", "s"):
        if len(w) > len(suffix) + 2 and w.endswith(suffix):
            w = w[: -len(suffix)]
            if suffix in ("ied", "ies"):
                w += "y"
            break
    # stopped -> stopp -> stop, running -> runn -> run
    if len(w) > 3 and w[-1] == w[-2] and w[-1] not in "aeiouls":
        w = w[:-1]
    # cause / causes / caused all end up as "caus"; time / timing as "tim"
    if len(w) > 3 and w.endswith("e"):
        w = w[:-1]
    return w[:7]


def words(text):
    return _WORD.findall(text.lower())


def content_stems(text):
    """The set of meaningful word stems in a text."""
    return {stem(w) for w in words(text) if w not in STOPWORDS and len(w) > 2}


def topic_keywords(topic):
    """Keywords of a will_not_say topic such as 'anything about the drains being blocked'."""
    return content_stems(topic)


# Topics like "what the fix should be" reduce to one generic word. Those only count
# as broken when the reply is also suggesting something ("they should fix it"),
# so an innocent "fixed price" or "built long ago" is not rejected.
_GENERIC = {stem(w) for w in "fix build real problem change cause solve answer reason".split()}
_SUGGESTING = set("should must need needs have has ought better would could".split())


def topic_alternatives(topic):
    """'anything about parking or loading bays' -> ['anything about parking', 'loading bays']."""
    return [part.strip() for part in re.split(r"\bor\b", topic.lower()) if part.strip()]


def mentions_topic(text, topic):
    """True if the text touches a will_not_say topic.

    A topic matches when every keyword of one of its "or" alternatives appears.
    """
    stems = content_stems(text)
    for alt in topic_alternatives(topic):
        kws = topic_keywords(alt)
        if not kws or not kws <= stems:
            continue
        if kws <= _GENERIC and len(kws) == 1 and not (_SUGGESTING & set(words(text))):
            continue
        return True
    return False


def overlap(text, reference):
    """(shared stems, share of the reference's stems that appear in text)."""
    ref = content_stems(reference)
    if not ref:
        return 0, 0.0
    shared = ref & content_stems(text)
    return len(shared), len(shared) / len(ref)


def humanize_id(identifier):
    """'market_street' -> 'market street'."""
    return identifier.replace("_", " ").strip().lower()


def label_core(label):
    """'Monsoon readiness plan (check drains before the rains)' -> 'monsoon readiness plan'."""
    return re.sub(r"\s*\(.*?\)\s*", " ", label).strip().lower()


def contains_phrase(text, phrase):
    """Whole-phrase, case-insensitive match that ignores punctuation and extra spaces."""
    norm = " ".join(words(text))
    target = " ".join(words(phrase))
    return bool(target) and re.search(rf"\b{re.escape(target)}\b", norm) is not None


_ALLOWED_NON_ASCII = set("‘’“”–—…₹é")


def looks_like_plain_english(text):
    """Cheap sanity check on model output: readable English-script text.

    Rejects broken bytes (U+FFFD), control characters, other scripts (small models
    sometimes drift into Chinese), and output that doesn't start like a sentence.
    Romanised Kannada words (saar, amma, swalpa) are fine.
    """
    if not text or "�" in text:
        return False
    if any(ord(c) < 32 and c not in "\n\t" for c in text):
        return False
    odd = sum(1 for c in text if ord(c) > 127 and c not in _ALLOWED_NON_ASCII)
    if odd > max(2, len(text) * 0.03):
        return False
    first_letter = next((c for c in text if c.isalpha()), "")
    if not first_letter.isupper():
        return False
    ws = words(text)
    if len(ws) < 3:  # even "Same corner, boss." has three
        return False
    # Gibberish tends to be long vowel-less or run-together tokens.
    weird = sum(1 for w in ws if len(w) > 16 or not re.search(r"[aeiouy]", w))
    return weird <= max(1, len(ws) // 5)


GREETINGS = set("""
hi hello hey hii hiii namaste namaskara namaskar vanakkam good morning afternoon evening
thanks thank you bye goodbye see later ok okay cool nice fine yes no hmm sure alright
how are what's up whats sup
""".split())


def is_small_talk(text):
    """A greeting or a thank-you with no real question in it ("Tell me more" is not)."""
    ws = words(text)
    return (0 < len(ws) <= 4 and any(w in GREETINGS for w in ws)
            and all(w in GREETINGS or w in STOPWORDS for w in ws))
