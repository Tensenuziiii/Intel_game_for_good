# One-page pitch outline

**Title:** The City Doesn't Tell You What's Wrong
**Track:** 1, PS01 Rebuild India: Intelligent Cities
**Team:** Hitesh (content and pitch), Vignesh (game), Anirudh (AI and build)

## 1. The problem (30 s)
Bengaluru's recurring floods, jams and garbage heaps are rarely one broken thing. Official audits and news reports point to chains of causes: waste in drains, missing roadside drains, roads lost to parking and unloading, mixed waste that can't be processed. (Sources in `content/facts/`; for example the CAG's 2021 audit of stormwater management and a 2011 IISc study that found solid waste choking drains at almost 9 in 10 flood spots surveyed.) People see symptoms. Most of us were never taught to look for the root cause.

## 2. The idea (45 s)
A game for adults set in real Bengaluru places. You walk into KR Market or SP Road. **Nobody gives you a mission.** You talk to the people who live and work there, notice what happens (a drizzle floods the road in minutes), work out the real cause, then design a fix on a planning board with a budget and some tempting decoy cards. Your plan is checked against three hidden requirements; a complete fix unlocks a harder problem. Every level ends with what really happened in Bengaluru, with sources.

The loop: **choose a part of the city → talk and observe → find the real problem → design the fix → score → unlock a harder level.**

## 3. How the AI helps (45 s)
1. **Citizens who talk naturally**, in character, each knowing only part of the truth and forbidden from giving away the answer.
2. **Friendly feedback** on the player's plan: what it covered, what it missed.
3. **Variation** each playthrough (seeded event timing), so replays differ.

And what the AI does **not** do: it never decides the score. Scoring is plain, transparent code. Every AI feature has a scripted fallback, so the game works with the AI switched off.

## 4. Why it runs offline on Intel hardware (45 s)
- The AI runs **on the player's own PC**, on the **Intel CPU**, using **Intel OpenVINO** (OpenVINO GenAI), with no internet and no cloud costs. That matters for schools, libraries and community centres with weak connectivity, and for privacy.
- We optimised for a modest laptop: a small instruction-tuned model compressed to INT4/INT8, limited AI threads so the game never stutters, low-poly art for integrated graphics.
- **Measured on our own laptop, same Intel CPU:** unoptimised **[NUMBER] tokens/s** → OpenVINO-optimised **[NUMBER] tokens/s**; citizen reply **[NUMBER] s**; game **[NUMBER] fps** while the AI runs. (Fill from `docs/benchmarks.md`. No numbers until measured.)
- Device is a setting: the same code can target an Intel NPU or GPU later. We don't claim any NPU result because we had no NPU to measure.

## 5. Real-world impact (30 s)
- Teaches a transferable habit: **diagnose before you fix**, and check whether a fix has costs (SP Road's level rewards doing the works at night so shops survive).
- Builds empathy for the people inside the system: a vegetable vendor with no bin, a sanitation worker blamed for heaps she doesn't control, a tempo driver with nowhere to unload.
- Covers all PS01 themes across levels: flooding, drainage, waste, traffic, water scarcity.
- Content is data: a new neighbourhood is a new JSON file, so ward volunteers or teachers could add local levels without code. (Future work.)

## 6. What exists today (fill in honestly on the day)
- [ ] KR Market Levels 1-3 and SP Road Level 1 playable end to end
- [ ] AI citizens running offline on CPU via OpenVINO
- [ ] Installer tested on a clean Windows PC with no internet
- [ ] Playtested with [N] people who hadn't seen it (key finding: …)

## 7. Ask / next steps
IT tech-park and residential water-scarcity societies (designed, see `docs/level_design.md`), a city-mood meter, and fixes in one society affecting another.
