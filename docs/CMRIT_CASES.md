# CMRIT cases: three new levels about the machines behind a campus

**Game:** The City Doesn't Tell You What's Wrong
**Track:** 1, Gaming for Social Impact, PS01 "Rebuild India: Intelligent Cities"
**Where:** the CMRIT campus levels (the campus, doors and rooms already exist in the game)
**Status:** idea and design for approval. Nothing here is built yet. Numbers marked `TBD` are open on purpose.

---

## 1. The one-page summary (for approval emails and slides)

**What it is.** Three new levels set inside CMRIT's own rooms: a classroom, a seminar hall and an AI lab. In each one the player is a field researcher who is not told what is wrong. They talk to the people there, read the machines' own evidence (temperature logs, task lists, booking sheets), find the real cause, and then plan a fix on a budget.

**The idea that ties them together.** One question: *"What is this machine actually waiting on?"* A campus is a small city, and its computers are infrastructure just like its drains and roads. They fail in chains of causes, and the obvious fix ("buy new") is often wrong or wasteful.

**Why it is for good.**
- Colleges and schools have limited budgets. The game teaches the habit of measuring before buying, and of fixing the cheap things first.
- It treats old hardware as something to understand, not to throw away (e-waste).
- It teaches students to tell a vendor's claim from evidence.

**Where Intel and AI fit, honestly.**
- The citizens in every level are played by the game's local AI, running offline on the Intel CPU through OpenVINO (already built).
- In two of the three levels the best plan includes a newer processor with built-in AI and graphics acceleration, but only when the evidence in the level supports it, and only as one part of the plan.
- In the third level (the seminar hall) the best plan buys nothing.
- We make no performance claim that we have not measured.

**What we ask approval for.**
1. The three cases as designed in sections 3 to 5.
2. The order: classroom (easy), seminar hall (knowledge), AI lab (hardest).
3. Using the real names "Intel" and "Core Ultra" in the game text, with every fact sourced (section 7).

---

## 2. Design rules we keep (so these fit the game)

These come from the existing game and `docs/PRD.md`.
- **Nobody hands over a mission.** The intro never hints at the cause.
- **Each person knows only part of the truth** (`knowledge_shards`) and holds some back (`will_not_say`).
- **At least one clue comes from watching an event, not from talking.**
- **Three hidden requirements** per level: 1 met = x points, 2 = x+y, 3 = x+y+z. Defaults 100 / 150 / 250, unlock the next level at 400 (so 2 of 3 is not enough; all three unlock).
- **Decoy cards** sound sensible but do not fix the cause. The budget covers the perfect plan but not every card.
- **Scoring is plain code.** The AI never decides points. Every AI feature has a scripted fallback, so the game works with the AI off.
- **Every fact on screen is sourced** in `content/facts/` before it ships.

**Rule we add for these three levels:** an upgrade card is never the whole answer, and in one level it is not an answer at all. This keeps the game honest and stops it reading as an advert.

---

## 3. Level A (Case 3): "The screen that gets hot" (classroom, easy opener)

**Proposed id:** `cmr_l3` | **Society:** IT | **Room:** a classroom in Block A | **Time:** a hot afternoon, 2:15 pm

### 3.1 Story
Prof. Anita's lecture video freezes and stutters every afternoon. After about fifteen minutes the PC's fan is loud, the case is hot, and the projected video drops frames. Slides work fine. The department has complained three times.

### 3.2 Cast

| Person | Role | Knows (`knowledge_shards`) | Will not say yet (`will_not_say`) |
|---|---|---|---|
| **Prof. Anita** | Teacher | It only happens when a video plays, never with slides. It is worse after lunch. | Why it happens |
| **Raghu** | Lab technician | The fan is loud and the vents are full of dust. He cleaned them last term. The PC is seven years old. | What the log shows until the player finds the log |
| **Divya** | Student | When she sat at the front, the PC's side was hot to touch. The same video plays fine on her phone. | The technical cause |
| **Mr. Prakash** | Purchase officer | Budget for this year is limited. The PC is out of warranty and out of the current replacement plan. | Prices of other machines |

### 3.3 Clues the player can collect
1. **Slides fine, video bad** (Prof. Anita).
2. **Vents full of dust, fan very loud** (Raghu).
3. **The same video is fine on a phone** (Divya). This points away from the file and the projector.
4. **Performance log** (station on the teacher's desk): CPU temperature climbs to its limit, then the clock speed drops, then frames drop. Processor use stays near 100% during video.
5. **Event at 3 minutes: Raghu cleans the vents and plays the video again.** It plays well for a few minutes, then stutters again. *(seen, not told)*
6. **Age and warranty** (Mr. Prakash).

### 3.4 The hidden problem (answer key)
- The old PC decodes the video with the main processor instead of dedicated video hardware, so the processor runs flat out.
- Dust and old thermal paste mean the heat cannot leave, so the chip slows itself to cool down (thermal throttling).
- Cleaning helps for a while, but the machine still cannot decode modern video efficiently, so the problem comes back.
- So there are two layers: maintenance, and a hardware limit.

### 3.5 Diagnosis question: "What is really wrong?"
- **Correct:** An old PC decoding video in software overheats, and dust makes the throttling worse.
- Wrong: The projector or its bulb is faulty.
- Wrong: The Wi-Fi is too slow for streaming.
- Wrong: The video files are corrupted.

**Required clues before the player can answer:** clues 4 and 5 (the log, and the clean-and-retry event), plus either 1 or 3.

### 3.6 Planning board
**Zones:** Teacher's PC | Classroom | Purchase office. **Budget: 6.**

| Card | Cost | Right or decoy |
|---|---|---|
| Clean the vents and renew the thermal paste | 1 | Right |
| Update the drivers and turn on hardware video decoding | 1 | Right |
| Replace this PC with a newer one that has a modern processor with built-in graphics | 4 | Right |
| Buy a brighter projector | 3 | Decoy |
| Install a faster Wi-Fi router | 2 | Decoy |
| Add an air-conditioner to the room | 3 | Decoy (cools the room, not the chip) |

### 3.7 The three hidden requirements
1. **Clean the vents and paste** on the Teacher's PC.
2. **Update the drivers and turn on hardware decoding** on the Teacher's PC.
3. **Replace this PC** in the Purchase office zone.

The budget allows exactly the perfect plan (1 + 1 + 4 = 6). A player who buys the projector or the air-conditioner cannot afford the replacement.

### 3.8 Scoring and result
Defaults 100 / 150 / 250, unlock at 400 (all three met = 500).

**The reveal:** after the plan, the classroom replays the video. The log shows the temperature staying flat and the frame rate steady.

### 3.9 Real-world card (needs sources, see section 7)
Thermal throttling is a deliberate slowing of the processor to shed heat. Dust is a common cause on older laptops, and video decoded in software generates far more heat than video decoded by dedicated hardware.

---

## 4. Level B (Case 2): "The talk in the seminar hall" (knowledge level)

**Proposed id:** `cmr_l4` | **Society:** IT | **Room:** the seminar hall | **Time:** a guest-talk morning

### 4.1 Story
A guest speaker from a chip company is giving a talk about processors. The college is about to decide how to upgrade its labs. The player is not on the guest list and slips in at the back. Nobody is wrong here: the speaker is accurate, but a general talk cannot tell the college what *this* college needs. The problem is the **decision process**, not a machine.

### 4.2 Cast

| Person | Role | Knows | Will not say |
|---|---|---|---|
| **The speaker** (fictional "Mr. Arjun Rao") | Guest speaker | Features of his company's processors: a mix of fast and efficient cores, built-in graphics, a dedicated AI engine (NPU). Typical gains depend on the job. | Prices. Results on this college's own jobs, because he has not seen them |
| **Dr. Sheela** | Head of department | The lab upgrade is decided next month. Several staff want to "just buy the AI ones". | That the college has not measured its own workload |
| **Mr. Prakash** | Purchase officer | The cheapest bid usually wins. He has no technical criteria to compare. | Past purchases that went wrong |
| **Nikhil** | Final-year student | The labs freeze at deadline time, but nobody has recorded when. | Nothing |
| **The coordinator** | Event organiser | Guests only for this session. | (Stops the player if they walk to the front) |

The speaker is deliberately **not** a villain. This is what keeps the level fair to a real company.

### 4.3 The player's tool: the claim sorter
During the talk and the question time, the player asks the speaker free-form questions (the local AI plays him). Each statement can be filed in the notebook as:
- **Evidence** (specific, checkable, from a named source), or
- **A claim** (general, depends on the job, unchecked).

Examples the speaker gives: "a mix of performance and efficiency cores" (a feature, checkable), "up to several times faster" (a claim, depends on the job).

### 4.4 Clues
1. **Features are real, gains depend on the job** (speaker).
2. **The college has no record of its own peak use** (Nikhil, Dr. Sheela).
3. **The purchase uses lowest price only** (Mr. Prakash).
4. **Event at 2 minutes: Dr. Sheela announces "the order goes out next month".** *(seen, not told)*
5. **The speaker cannot say what he has not measured** (a good question reveals this).

### 4.5 The hidden problem
The college is about to spend a large budget based on a general talk and a lowest-price rule, without measuring its own workload. The risk is buying the wrong thing, or the right thing in the wrong place.

### 4.6 Diagnosis question
- **Correct:** The upgrade decision is not based on measured need.
- Wrong: The speaker is hiding the true price.
- Wrong: The labs simply need more computers.
- Wrong: The college should wait for the next generation of chips.

### 4.7 Planning board
**Zones:** Labs | Purchase office | Faculty room. **Budget: 6.**

| Card | Cost | Right or decoy |
|---|---|---|
| Record a month of real lab use (who runs what, when) | 1 | Right |
| Run a pilot on 3 machines and compare before and after | 2 | Right |
| Write buying criteria with faculty and students and ask for the sources of every claim | 1 | Right |
| Sign the bulk order now | 6 | Decoy |
| Pick the cheapest bid | 1 | Decoy |
| Buy the model with the most "AI" on the box | 5 | Decoy |

### 4.8 The three hidden requirements
1. **Record real lab use** in the Labs zone.
2. **Run a pilot** in the Purchase office zone.
3. **Write criteria and sources** in the Faculty room zone.

Budget 6 allows 1 + 2 + 1 = 4 for the right plan with room to spare. The decoys are tempting because they feel decisive.

### 4.9 The twist and the reward
**Nothing is bought in this level.** The reward for completing it is vocabulary: the "evidence" and "claim" tags unlock better evidence cards in the next level, so Level B teaches what Level C uses.

### 4.10 Optional: the sneaking-in part (P2)
The player must reach a seat without being stopped. If the coordinator sees them walk to the front first, they lose the first question. It is a light stealth touch and can be cut without harming the level.

---

## 5. Level C (Case 1): "The lab that froze" (the hardest level)

**Proposed id:** `cmr_l5` | **Society:** IT | **Room:** the computer lab | **Time:** a deadline week, 2 pm

### 5.1 Story
Aditi has been trying to train her machine-learning model for three days. Every time it nears the end, her PC freezes. The lab is full: someone is gaming at the back, a background update starts at 3 pm, and everyone is submitting before the deadline.

### 5.2 Cast

| Person | Role | Knows | Will not say |
|---|---|---|---|
| **Aditi** | Student, training a model | It runs fine at night or at the weekend. It freezes when the lab is busy. | The cause |
| **Karan** | Student at the back | He games "for just two minutes" during breaks. Nobody told him not to. | That his game uses a lot of the machine |
| **Mr. Sunil** | Lab in-charge | The lab has 20 older office PCs. Updates and scans start automatically at 3 pm. | That nobody planned who uses what and when |
| **Dr. Meera** | Faculty | Her project deadline is Friday, so everyone trains this week. | The lab's technical limits |

### 5.3 Clues
1. **Runs fine at night, freezes when busy** (Aditi).
2. **Gaming and training run on the same machine** (Karan, Mr. Sunil).
3. **Task list station** (on the lab PC): processor use at 100%, three heavy jobs at once: training, a game, a background scan. Memory is only about 70% used. *(points away from the "more RAM" idea)*
4. **Booking sheet** (on the wall): no booking system, everyone arrives between 2 and 4 pm.
5. **Event at 90 seconds: the 3 pm update and scan start on every PC at once.** The whole lab freezes. *(seen, not told)*
6. **Training log** (station): an epoch that takes 5 minutes at night takes more than 20 when busy.

### 5.4 The hidden problem
- Heavy jobs all run at the same hours on the same machines, with no scheduling.
- Automatic updates and scans start at the worst possible time.
- The lab PCs have no efficient way to run AI training, and nothing separates training from other use.
- Memory is not the bottleneck, so "more RAM" does not help.

### 5.5 Diagnosis question
- **Correct:** Heavy jobs compete for the same few processor cores, with no scheduling and no machine built for training.
- Wrong: The lab needs more RAM.
- Wrong: Students play too many games.
- Wrong: The internet is too slow for training.

**Required clues:** 3, 5 and either 1 or 6.

### 5.6 Planning board
**Zones:** Admin console | Booking desk | Shared training stations. **Budget: 6.**

| Card | Cost | Right or decoy |
|---|---|---|
| Move updates and scans to night time | 1 | Right |
| Start a booking system with protected training slots | 1 | Right |
| Upgrade 4 PCs to modern processors with built-in AI and graphics acceleration, used as shared training stations | 4 | Right |
| Add RAM to all 20 PCs | 3 | Decoy (RAM was not the problem) |
| Ban all games and fine students | 1 | Decoy (does not fix training) |
| Buy 20 high-end gaming graphics cards | 8 | Decoy (over budget, wrong tool) |
| Move training to a paid cloud service | 5 | Decoy (needs internet and a monthly bill) |

### 5.7 The three hidden requirements
1. **Move updates and scans to night** at the Admin console.
2. **Protected training slots** at the Booking desk.
3. **Upgrade a few PCs into shared training stations** in the Shared training stations zone.

Budget 6 allows 1 + 1 + 4 = 6 exactly. The upgrade is one part of three, not the whole answer.

### 5.8 Result
Replay with the plan: the same busy hour, the update is gone, training has its slot, and Aditi's model finishes.

### 5.9 Real-world hooks (needs sources, see section 7)
- Processors with performance cores, efficiency cores and an AI engine can place background work on the efficient cores and leave the fast ones free (Intel's own explanation of its hybrid design).
- Many older PCs were left out of the Windows 11 upgrade path, which pushed schools and colleges to decide between paying for extended updates and replacing machines.

---

## 6. How the three connect (the story the judges see)

| | A: Classroom | B: Seminar hall | C: AI lab |
|---|---|---|---|
| What the player learns | Fix the cheap things, then prove the hardware limit | Tell a claim from evidence | Schedule first, upgrade a little, measure |
| Is anything bought? | Yes (a PC), after two free fixes | **No** | Yes (4 PCs), as 1 of 3 parts |
| Where the AI shines | Citizens answer in their own words | The speaker answers any question, unscripted | Citizens argue over blame |
| Difficulty | Easy | Medium (new vocabulary) | Hard |

**Order:** A, then B, then C. Level B gives the vocabulary that Level C uses.

---

## 7. Facts we must source before shipping (status today)

Every on-screen fact needs a line in `content/facts/<level>_facts.md`.

| Fact | Where it is used | Status |
|---|---|---|
| Core Ultra 7 155H: 6 performance cores, 8 efficiency cores, 2 low-power cores; an AI engine (NPU) rated 11 TOPS (Int8); Arc graphics | A, C | Found on Intel's spec page: [Intel Core Ultra 7 155H](https://www.intel.com/content/www/us/en/products/sku/236847/specifications.html). Check the page directly before quoting. |
| Hybrid design: background work can go to efficiency cores, leaving fast cores free | C | Found: [Intel, how the hybrid design works](https://www.intel.com/content/www/us/en/gaming/resources/how-hybrid-design-works.html), [Intel, directing traffic](https://intel.com/content/www/us/en/newsroom/news/directing-traffic-maximize-use-hybrid-chips.html). Written for 12th-gen chips; confirm it holds for the 155H. |
| Thermal throttling slows the chip to shed heat | A | Vendor guide only: [ASUS ROG](https://rog.asus.com/in/articles/guides/what-is-thermal-throttling/). **Find a stronger source.** |
| Dust is a common cause of throttling; software video decoding uses more power and heat | A | Forum and web-guide level only. **Not good enough. Needs a proper source.** |
| Windows 10 end of support, about 240 million PCs at risk of becoming e-waste | C | Projection, not a fact about colleges: [Business Today](https://www.businesstoday.in/amp/technology/news/story/microsofts-decision-to-end-windows-10-support-could-lead-to-240-million-pcs-becoming-electronic-waste-report-410468-2023-12-22), [PIRG on school extended updates](https://pirg.org/newhampshire/articles/windows-10-expires-in-1-year-junking-millions-of-pcs-heres-how-we-pushed-microsoft-to-extend-support-for-schools-and-why-were-advocating-for-more/). Say "projected", not "happened". |
| AV1 hardware decode on the 155H | A | **Not confirmed.** Do not use. |
| Judging criteria for the hackathon | all | **Not found.** Only "AI and Intel = 3 of 10" is known from our own docs. |

---

## 8. How we would build it (rough order, to be refined later)

We have already built the campus, the doors, and these rooms: classrooms, labs, the seminar hall, the library and the cafeteria. See `game/scripts/world/cmr_interiors.gd`.

**Per level, in order:**
1. Write the level file (`cmr_l3`, `cmr_l4`, `cmr_l5`) against `contracts/level.schema.json`, plus its facts file.
2. Add the clue stations inside the matching room (the same way the timetable board and library terminal were moved indoors).
3. Add the props: the teacher's PC and the performance log, the speaker's podium, the lab task list and booking sheet.
4. Add the timed events (the vent-cleaning retry, the announcement, the 3 pm update).
5. Add the world effects for the "after" scene (the video playing smoothly, the lab running).
6. Tune the scoring with playtests.

**Rough size (estimates, not commitments):** Level A is the smallest. Level B is medium: most of the work is the speaker's persona and the claim sorter in the notebook. Level C is the largest: most events and the most cards.

**New things the game does not have yet:**
- A "performance log" or "task list" station that shows a small chart. First version can be plain text; a graph panel is a later upgrade.
- The "claim or evidence" tag in the notebook (Level B).

## 9. Risks and how we handle them

| Risk | What we do |
|---|---|
| It reads as an advert for Intel | The upgrade is never the whole answer, one level buys nothing, and every claim has a source. The speaker is accurate, not a villain. |
| A real person or company is portrayed | The speaker is fictional with a made-up name. No real staff are named. |
| We claim performance we did not measure | No numbers in the game that we have not measured. We say plainly that we had no NPU to test. |
| The AI speaker goes off-script | Strict `will_not_say` and `knowledge_shards`, and a scripted fallback for every line. |
| Weak sources | Section 7 lists what is still missing. Nothing ships without a source. |
| Too many new levels for the time we have | Build A first. B and C can follow, or be cut down to one level each with fewer cards. |

## 10. Open questions for the team
1. Do we call it "Intel Core Ultra" in the game text, or "a modern processor with built-in AI"? (The first is clearer; the second is safer.)
2. Should the cases be three new levels, or three extra cases inside `cmr_l1` and `cmr_l2`?
3. Is the sneaking-in stealth worth building, or do we start the player already seated?
4. Do we show the numbers on the demo overlay (device, replies per second, fps) inside these levels too?
