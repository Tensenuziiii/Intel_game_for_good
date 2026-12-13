# Tutorial and on-screen text

All player-facing text outside the level JSON. Level intros live in each level's `intro_text` (copied below for review). Vignesh: please pull strings from here; tell Hitesh if you need a different format (e.g. a JSON strings file in `content/`).

Style: short sentences, plain English, adult tone, never patronising. No hints about the cause anywhere before the results screen.

## 1. Level intros (from the JSON, for review)

| Level | Intro |
|---|---|
| krm_l1 | Evening at KR Market. Jasmine, diesel and shouting, all at once. Nobody here is going to tell you what is wrong, so talk to people and keep your eyes open. |
| krm_l2 | A few weeks later, back at KR Market. The street looks cleaner and people nod at you. But at six in the evening the horns start again, right on time. |
| krm_l3 | Early morning at KR Market, before the city wakes up. Lorries, sacks, flowers by the tonne. By the time the sun is up, the market has already made a mountain of something. |
| spr_l1 | SP Road, a few minutes' walk from KR Market. Shop after shop of laptops, cables, CCTV cameras and spare parts, all stacked to the ceiling. The shopkeepers are friendly, busy and slightly nervous about the sky. |

## 2. First-play tutorial (shown once, on krm_l1)

Each line is one small pop-up, triggered by the situation in brackets. The player can skip all with one button.

| # | Trigger | Text |
|---|---|---|
| T1 | Level loads | Cities rarely announce their problems. In this game nobody gives you a mission. Your job is to **find out what's really wrong**, then fix it. |
| T2 | Player is near a citizen for the first time | Walk up to people and talk. Ask anything, in your own words. Each person only knows a small part of the story. |
| T3 | First clue is added | That went into your **notebook**. Clues are things you've heard or seen. You'll need several before the picture makes sense. |
| T4 | A timed event starts (the drizzle) | Something is happening. Watch closely: some clues aren't told, they're seen. |
| T5 | All required clues found | You've heard enough to make a call. Open your notebook and choose **what's really wrong**. |
| T6 | Wrong cause chosen | Not quite. Look at your clues again: which one explains the others? |
| T7 | Correct cause chosen, planning board opens | Now design the fix. Drag cards onto the map. Each costs money and your budget is limited. Not every card helps. |
| T8 | First card placed | Where you place a card matters as much as which card it is. |
| T9 | Optional "why" box first shown | Optional: write one line about why your plan works. The city's advisor will comment on it. |
| T10 | First results screen | Your plan was checked against three things this place needs. Meet all three to unlock the next level. You can try again as often as you like. |
| T11 | AI is off / unavailable (shown once if it happens) | The city's people are speaking from their notes right now. Everything still works, they're just a little less chatty. |

## 3. Results-screen messages

Shown above the per-requirement breakdown. `{met}` and `{points}` come from the evaluate response.

| Situation | Text |
|---|---|
| 0 met | None of that reached the real problem. Go back to your notebook: what do your clues have in common? |
| 1 met | {points} points. You found a real fix. Something is still missing. |
| 2 met | {points} points. Close. Two of the three things this place needs are covered. |
| 3 met, first try | {points} points. All three, first time. The people here will notice. |
| 3 met | {points} points. Every need covered. |
| Plan invalid (over budget / unknown card) | That plan costs more than you have. Take something out. |
| Next level unlocked | **New level unlocked:** {next_title} |
| Decoy used (append if any decoy card was placed) | Some of what you spent didn't help here. |

## 4. End-of-level reveals (after 3 of 3, before the real-world card)

One line that names the chain the player uncovered, shown with the chain animation.

| Level | Reveal |
|---|---|
| krm_l1 | There was nowhere for the leftovers to go, so they went into the drains. The drains choked, a drizzle became a flood, the flood became a jam, and the jam kept the customers away. |
| krm_l2 | The drains were fixed, but the road kept shrinking. Vans unloading in the lane at rush hour and scooters with nowhere else to park turned two lanes into one. |
| krm_l3 | Seventy tonnes a day is mostly vegetables and flowers. Mixed with plastic it's garbage; kept apart it's compost or biogas. The heap was a sorting problem and a timing problem. |
| spr_l1 | SP Road had nowhere for rainwater to go except the sewer. The sewer overflowed into shops full of electronics. And fixing it means digging up the street those shops live on. |

## 5. "What really happened in Bengaluru" cards

The text and sources are in each level's `real_world_card` and fully referenced in `content/facts/<level>_facts.md`. Heading for the card: **What really happened in Bengaluru**. Footer: **Sources** (tap to see).

## 6. Main menu and misc

| Where | Text |
|---|---|
| Title | The City Doesn't Tell You What's Wrong |
| Subtitle | Find the problem. Then fix it. |
| Society select | Choose a part of the city |
| Locked level | Score {unlock_next_at} in the previous level to unlock |
| Demo overlay label | AI running on: {device} · reply {latency_ms} ms · {tokens_per_sec} tokens/s · offline: {offline} |
| AI toggle | Citizens: AI / Scripted |

Note: the demo overlay must only show values returned by `/telemetry` and `/health`. If a value is missing it shows "–", never a placeholder number.
