# 5-minute live demo script

**Who:** Hitesh speaks, Vignesh drives the game, Anirudh handles the AI/benchmark part and questions.
**Level used:** `krm_l1` (KR Market after the rain), because it has the clearest story and the visible rain event.
**Rule:** every number shown or spoken comes from our own measurements on the demo laptop (Anirudh's benchmark, `/telemetry`). Where this script says **[NUMBER]**, fill it in from `docs/benchmarks.md` on the day. **If we don't have a measured number, we don't say one.** Never mention an NPU result: we have no NPU.

## Before judges arrive (checklist)

- [ ] Laptop plugged in, power mode "Best performance", Windows notifications off (Focus assist), volume up.
- [ ] **Wi-Fi off and Ethernet unplugged** before we start (this is the offline proof). Airplane mode icon visible in the taskbar.
- [ ] AI service running (installer's launcher), game open at the society-select screen.
- [ ] Demo overlay ON (shows device, reply time, tokens/s, offline).
- [ ] A fresh save with only KR Market Level 1 unlocked.
- [ ] Benchmark slide/screen ready in a second window (before/after numbers from `docs/benchmarks.md`).
- [ ] Backup video on the desktop and on a USB stick.
- [ ] Phone timer ready (Anirudh keeps time and holds up fingers for minutes left).

## Timeline

| Time | What we click | What judges see | What we say (Hitesh unless noted) |
|---|---|---|---|
| **0:00-0:30** Hook | Nothing yet; title screen | Title: *The City Doesn't Tell You What's Wrong* | "When a city has a problem, nobody hands you a mission. A flower seller says business is bad. An auto driver says he's stuck. The real problem is hidden. Our game teaches adults to **find the problem first, then design the fix**, in real Bengaluru places." |
| **0:30-0:45** Offline | Point to the taskbar | Airplane mode on, overlay says offline: true | "Before we start: Wi-Fi is off. Everything you'll see, including the AI, runs on this laptop's Intel CPU." |
| **0:45-1:45** Find the problem by talking | Select Markets → KR Market Level 1. Walk to Lakshmi, type: *"Why do you look worried?"* Then Ravi: *"Is traffic always like this?"* Then Suresh: *"Where does the leftover stuff go?"* | Natural replies; notebook gains clues; overlay shows reply time | "Each person knows only part of the truth. The AI plays them in character, but it's **not allowed to give away the answer**: the level file tells it what each person knows and what they must not say." (Point at overlay) "That reply took **[NUMBER] ms** on the CPU." |
| **1:45-2:15** The rain event | Keep walking; the drizzle triggers 30 s after the level opens, so it starts while you are still talking to the citizens (if needed, Vignesh uses the debug key to fire it) | Road floods in seconds; clue "road floods" appears | "Some clues you don't hear, you **see**. Light rain, and the street floods." |
| **2:15-2:35** Diagnose | Open notebook, pick "Drains blocked by market waste" | Cause accepted | "Four clues: customers gone, the jam, the flood, the waste near the drain. Together: **choked drains**." |
| **2:35-3:20** Planning board | Drag "Widen the road" first, then remove it. Place clear_drains → market_street, vendor_waste_plan → vendor_area. Submit. | Score 250 (2 of 3). Feedback says what's covered and gently hints what's missing | "Some cards are decoys: widening the road sounds smart but doesn't touch the cause. **The score is plain code**, checked against three hidden requirements. **The AI only writes the friendly feedback.**" |
| **3:20-3:40** Score and unlock | Add monsoon_plan → market_street, submit | 500 points, "New level unlocked: The jam that stayed"; real-world card appears | "All three: 500, next level unlocked, and a harder problem in the same market. Every level ends with what really happened in Bengaluru, with sources." |
| **3:40-4:05** AI-off switch | Toggle Citizens: AI → Scripted; talk to Lakshmi again | Scripted line, overlay device: SCRIPTED | "If the AI is off or slow, the game **still works**: every citizen has scripted lines and scoring runs locally. Nothing in the game depends on the AI being up." |
| **4:05-4:45** Intel speed comparison (**Anirudh**) | Switch to benchmark window | Before/after table from `docs/benchmarks.md` | "Same laptop, same Intel CPU, same question. Unoptimised model: **[NUMBER] tokens/s, [NUMBER] s per reply**. Optimised with **OpenVINO**: **[NUMBER] tokens/s, [NUMBER] s per reply**. That's what makes a talking citizen feel instant without a GPU or the internet, and the game stays at **[NUMBER] fps** while the AI runs." |
| **4:45-5:00** Close | Back to the game map showing SP Road locked | Society map | "KR Market today, SP Road and tech parks next. Flooding, traffic, waste, water: real problems, discovered, not told. Thank you." |

## If something goes wrong

| Problem | What we do |
|---|---|
| AI reply slow (> 8 s) or service crashed | The game falls back automatically. Say: "This is exactly why we built the fallback," and flip to Scripted on purpose. Continue. |
| Game crashes | Restart from the desktop shortcut (≈ [NUMBER] s, measure it). Meanwhile Hitesh continues the story verbally. If it fails twice → backup video. |
| Rain event doesn't trigger | Vignesh uses the debug key; if none, skip and say "a drizzle after half a minute floods the road" while showing the flood screenshot. |
| Judge asks to type their own question to a citizen | Let them. That's the best demo. If the reply leaks the answer, say honestly: "That's a leak; the `will_not_say` rules usually stop it, and we log these to fix them." |
| Internet question ("is it really offline?") | Offer to open Windows network settings live. |

## Likely judge questions (short answers)

- **Why not an NPU?** None of us has one and none was provided. The device is a setting, so the same code can target an NPU or GPU through OpenVINO. We only show what we measured.
- **Which model?** Anirudh: [model name, size, INT4/INT8] (from `docs/benchmarks.md`).
- **Are the facts real?** Yes. Every on-screen fact has a source in `content/facts/`, and we say when a level is a realistic composite rather than one real event.
- **How do you stop the AI from cheating the player?** Each citizen only has their own "knowledge shards" and a `will_not_say` list; the score never comes from the model.
- **Who is this for?** Adults: citizens, ward volunteers, students of urban planning. It teaches the habit of looking for root causes.

## Backup video plan

- **What:** a 4:30 screen recording of exactly this script, voice-over by Hitesh, recorded on the demo laptop with the overlay visible (so numbers in it are real).
- **When:** record after the Day 9 benchmark run and re-record after any change to `krm_l1` or the UI.
- **How:** OBS Studio or Xbox Game Bar (Win+Alt+R), 1080p, 30 fps. One take per section, joined in any simple editor. Add captions for the key lines (offline, AI-off, before/after).
- **Where:** desktop of the demo laptop, a USB stick, and an unlisted upload as a last resort (needs internet).
- **Rule:** the video must not contain any number we didn't measure.
