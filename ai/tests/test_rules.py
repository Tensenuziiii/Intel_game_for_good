"""Step 3: the rules engine. Pure code, no model anywhere near it."""
import pytest
from conftest import LEVEL_IDS, load_level

from cityai import rules

PERFECT = [
    {"card": "clear_drains", "zone": "market_street"},
    {"card": "vendor_waste_plan", "zone": "vendor_area"},
    {"card": "monsoon_plan", "zone": "market_street"},
]


@pytest.mark.parametrize("n_met,points", [(0, 0), (1, 100), (2, 250), (3, 500)])
def test_points_for_each_number_of_requirements(krm_l1, n_met, points):
    plan = PERFECT[:n_met] if n_met else [{"card": "more_police", "zone": "junction"}]
    res = rules.evaluate(krm_l1, plan)
    assert res.valid
    assert res.met_count == n_met
    assert res.points == points
    assert [r["met"] for r in res.requirements] == [i < n_met for i in range(3)]


def test_empty_plan_is_valid_and_scores_zero(krm_l1):
    res = rules.evaluate(krm_l1, [])
    assert res.valid and res.met_count == 0 and res.points == 0


def test_over_budget_is_invalid_and_scores_zero(krm_l1):
    res = rules.evaluate(krm_l1, PERFECT + [{"card": "widen_road", "zone": "junction"}])
    assert not res.valid
    assert res.points == 0
    assert res.met_count == 3  # requirements are still reported, like the mock
    assert any("Over budget: 9 spent, 6 available" in p for p in res.problems)


def test_unknown_card(krm_l1):
    res = rules.evaluate(krm_l1, [{"card": "teleporter", "zone": "junction"}])
    assert not res.valid and res.points == 0
    assert res.problems == ["Unknown card: teleporter"]


def test_unknown_zone(krm_l1):
    res = rules.evaluate(krm_l1, [{"card": "clear_drains", "zone": "the_moon"}])
    assert not res.valid and res.points == 0
    assert res.problems == ["Unknown zone: the_moon"]


def test_right_card_wrong_zone_is_a_near_miss_not_a_point(krm_l1):
    res = rules.evaluate(krm_l1, [{"card": "clear_drains", "zone": "junction"}])
    assert res.met_count == 0 and res.points == 0
    assert res.near_misses == ["r1"]
    assert "not in the place" in res.requirements[0]["why"]


def test_decoys_are_reported(krm_l1):
    res = rules.evaluate(krm_l1, [{"card": "more_police", "zone": "junction"},
                                  {"card": "clear_drains", "zone": "market_street"}])
    assert res.decoys_used == ["more_police"]
    assert res.points == 100


def test_same_card_twice_costs_twice(krm_l1):
    res = rules.evaluate(krm_l1, [{"card": "clear_drains", "zone": "market_street"}] * 4)
    assert not res.valid  # 4 x 2 = 8 > 6


@pytest.mark.parametrize("bad", ["not a list", [1, 2], [{"card": 5, "zone": "x"}], [{"zone": "x"}]])
def test_malformed_placements_are_a_bad_request(krm_l1, bad):
    with pytest.raises(rules.BadRequest):
        rules.evaluate(krm_l1, bad)


@pytest.mark.parametrize("level_id", LEVEL_IDS)
def test_every_level_perfect_plan_scores_the_maximum_and_unlocks(level_id):
    level = load_level(level_id)
    sc = level["scoring"]
    plan = [r["rule"] for r in level["solution"]["requirements"]]
    res = rules.evaluate(level, plan)
    assert res.valid and res.met_count == 3
    assert res.points == sc["x"] + sc["y"] + sc["z"]
    assert rules.unlocks_next(level, [res.points])


def test_unlock_uses_best_single_attempt_not_the_sum(krm_l1):
    # The rule itself, checked with a high threshold so a sum would make a difference.
    level = {**krm_l1, "scoring": {**krm_l1["scoring"], "unlock_next_at": 400}}
    two_of_three = rules.points_for(2, level["scoring"])  # 250
    # Two 2-of-3 attempts add up to 500, but no single attempt reached 400.
    assert not rules.unlocks_next(level, [two_of_three, two_of_three])
    assert rules.unlocks_next(level, [100, 250, 500])
    assert rules.best_attempt([]) == 0


@pytest.mark.parametrize("level_id", LEVEL_IDS)
def test_requirements_needed_to_unlock(level_id):
    level = load_level(level_id)
    need = rules.requirements_needed_to_unlock(level)
    assert 1 <= need <= 3
    assert rules.unlocks_next(level, [rules.points_for(need, level["scoring"])])
    assert not rules.unlocks_next(level, [rules.points_for(need - 1, level["scoring"])])


def test_team_rule_100_points_unlocks_the_next_map():
    # Dec 2026 team decision: scoring at least 100 (one need met) opens the next level.
    for level_id in ("krm_l1", "krm_l2", "krm_l3", "cmr_l1", "cmr_l2"):
        level = load_level(level_id)
        assert level["scoring"]["unlock_next_at"] == 100
        assert rules.requirements_needed_to_unlock(level) == 1


def test_cmr_l3_asks_for_all_three_needs():
    # Case A (cmr_l3) deliberately unlocks the next case only with all three needs (docs/CMRIT_CASE_A_DESIGN.md, decision 3).
    # This differs from the team rule above. Nothing comes after cmr_l3 yet; settle it before Case B is added.
    level = load_level("cmr_l3")
    assert level["scoring"]["unlock_next_at"] == 400
    assert rules.requirements_needed_to_unlock(level) == 3
