# Scoring balance

Rule from the brief: 1 requirement met = x, 2 = x + y, 3 = x + y + z. Points come from plain code. These are **starting values, to be tuned after playtests**.

> **Update:** the team lowered the unlock rule to **one requirement met (100 points)** on every level shown on the map (see `unlock_next_at` in each level file; commit "unlock at 100"). The 400 to 500 thresholds in the table and in rule 3 below are the *original* design and are kept for the playtest discussion. SP Road (`spr_l1`) is hidden from the map and still has 450.

## Original values (design intent)

| Level | x | y | z | Max | Unlock next at | Needs | Budget / perfect plan | Cards (decoys) | Zones |
|---|---|---|---|---|---|---|---|---|---|
| krm_l1 | 100 | 150 | 250 | 500 | 400 | 3 of 3 | 6 / 6 | 5 (2) | 3 |
| krm_l2 | 100 | 175 | 275 | 550 | 450 | 3 of 3 | 8 / 7 | 7 (4) | 4 |
| krm_l3 | 100 | 200 | 300 | 600 | 500 | 3 of 3 | 9 / 8 | 7 (4) | 4 |
| spr_l1 | 100 | 175 | 275 | 550 | 450 | 3 of 3 | 8 / 7 | 7 (4) | 4 |

Run `python docs/tools/scoring_stats.py` to regenerate the numbers below after any change.

## Why these numbers

1. **x stays at 100 everywhere.** Finding one real fix always feels the same. Players learn "100 = you're on the right track".
2. **y and z grow per level.** Harder levels reward completeness more. The jump from 2 to 3 requirements (z) is always the biggest, because the third requirement is usually the "systems" one (monsoon plan, parking, collection timing, phased works) that people skip.
3. **Unlock always needs 3 of 3, and 2 of 3 is always short.** The threshold sits between x+y and the max (e.g. L1: 250 < 400 ≤ 500). This is what pushes a thoughtful player to a second or third try: most people find the obvious fix and one more on try 1, read the feedback, and complete it on try 2 or 3.
4. **Budget = perfect plan + 1 (Level 1: + 0).** Level 1 is exactly tight, so any decoy makes the full score impossible and the lesson is clear. Later levels allow one point of slack, so a player can't solve it just by "spending exactly the budget", but can't afford a decoy that costs 2 or more alongside the perfect plan either.

## Difficulty numbers (from `scoring_stats.py`)

Every plan a player could afford (each card at most once, any zone). This describes the board, not real players: no one plays randomly, the clues and AI feedback guide them.

| Level | Affordable plans | Meet 0 / 1 / 2 / 3 | Share with 3 of 3 |
|---|---|---|---|
| krm_l1 | 213 | 113 / 81 / 18 / 1 | 0.47% |
| krm_l2 | 5,164 | 3,395 / 1,564 / 200 / 5 | 0.10% |
| krm_l3 | 9,004 | 5,979 / 2,700 / 320 / 5 | 0.06% |
| spr_l1 | 5,356 | 3,575 / 1,588 / 188 / 5 | 0.09% |

Reading it: the board gets about 25-40x bigger from Level 1 to Levels 2-3, which matches the intended difficulty curve. (In L2, L3 and SPR there are 5 full-score plans rather than 1 because the spare budget point lets a player add the 1-cost decoy, or in L2 the 1-cost "ban goods vehicles", without losing anything. That's fine: it costs nothing to be slightly wasteful, but the decoy earns nothing either. If playtesters notice, we can make the AI feedback mention it.)

## Target to check in playtests

| Measure | Target | How to measure |
|---|---|---|
| Tries to unlock | median 2, max 4 | count planning-board submissions per level |
| First-try score | usually 100 or 250 (1-2 met) | log the first submission |
| Players who pick a decoy at least once | 50-80% (decoys should tempt, not trap forever) | playtest sheet Q6 |
| Players who give up | 0 | observation |

## Tuning knobs, in order of preference

1. **Too hard (median > 3 tries):** make the zone for the third requirement more obvious in the map art or card text first; then lower `unlock_next_at` to x + y (2 of 3 unlocks).
2. **Too easy (most unlock on try 1):** add one more plausible decoy, or tighten the budget to exactly the perfect plan.
3. **Decoy never picked:** it's not believable; give a citizen a line that makes it sound reasonable.
4. **Decoy always picked and players don't learn:** make the AI feedback template name *why* it didn't help.

## Open questions for the team (don't change without agreement)

- **Best attempt or cumulative?** Does `unlock_next_at` compare against the **best single attempt** (assumed here) or points **summed over attempts**? If summed, every threshold above is far too easy and needs redoing. Please confirm with Vignesh (progression code) and Anirudh (scoring).
- **Retry penalty?** The contract has none. We don't recommend one for the demo: judges should be able to retry freely.
