"""The real service must give the game the same scores as the mock, for any plan.

Every affordable-or-not plan up to 3 cards on every level is scored by both, and
everything except the free-text fields ("why", "feedback") must match.
"""
import itertools
import sys

import pytest
from conftest import AI_DIR, LEVEL_IDS, load_level

sys.path.insert(0, str(AI_DIR))
import mock_server  # noqa: E402

from cityai import rules  # noqa: E402


def plans(level, max_cards=3):
    cards = [c["id"] for c in level["solution"]["cards"]] + ["unknown_card"]
    zones = level["solution"]["zones"] + ["unknown_zone"]
    pairs = [(c, z) for c in cards for z in zones]
    yield []
    for k in range(1, max_cards + 1):
        for combo in itertools.combinations(pairs, k):
            yield [{"card": c, "zone": z} for c, z in combo]


@pytest.mark.parametrize("level_id", LEVEL_IDS)
def test_scores_match_the_mock(level_id):
    level = load_level(level_id)
    checked = 0
    for plan in plans(level):
        status, mock = mock_server.solution_evaluate({"level_id": level_id, "placements": plan})
        assert status == 200
        real = rules.evaluate(level, plan).contract_fields()
        for key in ("valid", "problems", "met_count", "points"):
            assert real[key] == mock[key], (plan, key)
        assert [(r["id"], r["text"], r["met"]) for r in real["requirements"]] == \
               [(r["id"], r["text"], r["met"]) for r in mock["requirements"]]
        checked += 1
    assert checked > 1000
