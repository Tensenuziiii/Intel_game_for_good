"""Scoring rules: plain code, never the language model.

Same results as ai/mock_server.py for every plan (tests/test_contract_parity.py
checks this), so the game sees identical points whichever server it talks to.

Unlock rule (decision from the scoring side, see ai/README.md):
    a level unlocks when the BEST SINGLE ATTEMPT reaches scoring.unlock_next_at.
    Points are never summed across attempts.
"""
from dataclasses import dataclass, field


class BadRequest(ValueError):
    """The request itself is malformed (HTTP 400), as opposed to a plan that is invalid."""


def points_for(met_count, scoring):
    """0 met = 0, 1 = x, 2 = x + y, 3 = x + y + z."""
    x, y, z = scoring["x"], scoring["y"], scoring["z"]
    return [0, x, x + y, x + y + z][max(0, min(3, met_count))]


@dataclass
class PlanResult:
    valid: bool
    problems: list
    requirements: list  # [{"id", "text", "met", "why"}], the contract's shape
    met_count: int
    points: int
    cost: int = 0
    decoys_used: list = field(default_factory=list)   # card ids
    near_misses: list = field(default_factory=list)   # requirement ids: right card, wrong zone

    def contract_fields(self):
        return {
            "valid": self.valid,
            "problems": self.problems,
            "requirements": self.requirements,
            "met_count": self.met_count,
            "points": self.points,
        }


def normalise_placements(placements):
    """Check the request shape: a list of {"card": str, "zone": str}."""
    if placements is None:
        return []
    if not isinstance(placements, list):
        raise BadRequest("placements must be a list of {card, zone}")
    out = []
    for i, p in enumerate(placements):
        if not isinstance(p, dict):
            raise BadRequest(f"placements[{i}] must be an object with card and zone")
        card, zone = p.get("card"), p.get("zone")
        if not isinstance(card, str) or not isinstance(zone, str):
            raise BadRequest(f"placements[{i}] needs string card and zone")
        out.append({"card": card, "zone": zone})
    return out


def evaluate(level, placements):
    """Score a plan against the level's three requirements."""
    placements = normalise_placements(placements)
    sol = level["solution"]
    cards = {c["id"]: c for c in sol["cards"]}
    zones = set(sol["zones"])

    problems = []
    cost = 0
    for p in placements:
        card, zone = p["card"], p["zone"]
        if card not in cards:
            problems.append(f"Unknown card: {card}")
        else:
            cost += cards[card]["cost"]
        if zone not in zones:
            problems.append(f"Unknown zone: {zone}")
    if cost > sol["budget"]:
        problems.append(f"Over budget: {cost} spent, {sol['budget']} available")

    placed = {(p["card"], p["zone"]) for p in placements}
    placed_cards = {p["card"] for p in placements}
    reqs, near = [], []
    for r in sol["requirements"]:
        rule = r["rule"]
        met = (rule["card"], rule["zone"]) in placed
        if met:
            why = "Your plan covers this."
        elif rule["card"] in placed_cards:
            # Matches tutorial line T8: where a card goes matters as much as which card.
            why = "Part of your plan points at this, but not in the place that needs it."
            near.append(r["id"])
        else:
            why = "Nothing in your plan covers this yet."
        reqs.append({"id": r["id"], "text": r["text"], "met": met, "why": why})

    valid = not problems
    met_count = sum(1 for r in reqs if r["met"])
    decoys = sorted({p["card"] for p in placements if cards.get(p["card"], {}).get("decoy")})
    return PlanResult(
        valid=valid,
        problems=problems,
        requirements=reqs,
        met_count=met_count,
        points=points_for(met_count, level["scoring"]) if valid else 0,
        cost=cost,
        decoys_used=decoys,
        near_misses=near,
    )


def best_attempt(points_per_attempt):
    """The unlock rule compares this, never a sum."""
    return max(points_per_attempt, default=0)


def unlocks_next(level, points_per_attempt):
    """True once any single attempt reaches the level's unlock threshold."""
    return best_attempt(points_per_attempt) >= level["scoring"]["unlock_next_at"]


def requirements_needed_to_unlock(level):
    """How many of the 3 requirements one attempt must meet to unlock (4 = impossible)."""
    sc = level["scoring"]
    return next((m for m in range(4) if points_for(m, sc) >= sc["unlock_next_at"]), 4)


def counter_argument_kind(level, card, zone):
    """What a citizen should push back on when this card is put in this zone.

    "decoy"      the card is a decoy.
    "wrong_zone" the card is one a requirement needs, but this zone is not where it counts.
    None         the card is in the place that counts, or the card/zone is unknown.
    Pure code. The reaction only ever follows from this; the model never decides it, and it
    never changes points. Mirrors LocalRules.counter_argument_kind in game/scripts/logic.
    """
    sol = level["solution"]
    cards = {c["id"]: c for c in sol["cards"]}
    if card not in cards or zone not in set(sol["zones"]):
        return None
    if cards[card].get("decoy"):
        return "decoy"
    rules = [r["rule"] for r in sol["requirements"] if r["rule"]["card"] == card]
    if not rules:
        return None
    if any(r["zone"] == zone for r in rules):
        return None
    return "wrong_zone"
