# Level design

Owner: Hitesh. The JSON in `content/levels/` is the source of truth; this document explains the thinking. Every on-screen fact is sourced in `content/facts/<level>_facts.md`.

**Design rules we follow in every level**
- Nobody gives away the cause. Each citizen holds one or two shards; the cause only appears when the player combines them.
- At least one clue comes from an **event** the player watches, not from talking.
- Systems, not villains. When a person is part of the chain (a vendor pushing waste near a drain, a driver unloading in the lane), they explain *why the system leaves them no choice*. No decoy rewards punishing poor people.
- Decoys are things real people really propose. A good decoy is cheap, sounds sensible, and treats a symptom.
- The budget covers the perfect plan with 1 to spare, never every card.

## The KR Market arc (society: Markets-general)

The three levels deliberately reuse the same place and some of the same people, so the player sees one neighbourhood's problems connect: **water → traffic → waste at scale**. Each level's "obvious" fix is the previous level's answer, which is what makes it harder.

| | Level 1 `krm_l1` | Level 2 `krm_l2` | Level 3 `krm_l3` |
|---|---|---|---|
| Title | KR Market after the rain | The jam that stayed | Seventy tonnes a day |
| PS01 themes | drainage, flooding, waste | traffic | waste at scale |
| Citizens | 3 | 4 | 4 |
| Clues needed | 4 (1 from an event) | 5 (1 from an event, plus a second "ruling-out" event) | 5 (1 from an event, plus a second event) |
| Zones | 3 | 4 | 4 |
| Cards (decoys) | 5 (2) | 7 (4) | 7 (4) |
| Perfect plan / budget | 6 / 6 | 7 / 8 | 8 / 9 |

### Level 1: KR Market after the rain (drains and waste)

**Cause chain:** no bins or pickup near the back of the market → leftovers pushed near the drain → drains choke → light rain floods the street → evening jam → customers stay away, flowers rot.

**Clues and where they appear**
| Clue | Source |
|---|---|
| `clue_customers_gone` | Lakshmi (flower seller) |
| `clue_traffic_corner` | Ravi (auto driver) |
| `clue_waste_near_drains` | Suresh (vegetable vendor), once trusted |
| `clue_road_floods` | **Event:** drizzle at 120 s floods the street |

**Requirements:** `clear_drains` @ market_street, `vendor_waste_plan` @ vendor_area, `monsoon_plan` @ market_street.
**Decoys:** widen the road (3), more traffic police (2). Both treat the jam, not the water.
**Perfect plan cost:** 6 of 6. Tight on purpose for the first level: there is exactly one right plan, and buying any decoy makes the full score impossible.
**Why it's the starter:** short chain, three people, one event, and the event *shows* the problem.

### Level 2: The jam that stayed (traffic)

**Cause chain:** market parking closed for renovation → two-wheelers park on the road → goods vehicles have no loading bay and unload in the lane → they all arrive in the evening peak → the road shrinks to one lane → junction locks. Rain makes it worse but isn't the cause.

**Clues and where they appear**
| Clue | Source |
|---|---|
| `clue_jam_when_dry` | Ravi: drains are fine now, but it still jams on dry days |
| `clue_no_loading_bay` | Manjunath (tempo driver): nowhere to stop |
| `clue_unload_at_peak` | Manjunath: farm loads arrive in the evening |
| `clue_parking_closed` | Kavya (student shopper) |
| `clue_lane_blocked` | **Event:** at 75 s a van stops in the lane and traffic stops behind it |
| `clue_drains_working` (optional) | **Event:** a drizzle at 160 s drains away fast, ruling out Level 1's cause |

Lakshmi returns with colour only (no clue): a nice "your last fix worked" moment, and she mentions the 4 am flower lorry never causes trouble, a hint toward *timing*.

**Requirements:** `loading_bay` @ service_lane, `unloading_window` @ main_road, `reopen_parking` @ basement_parking.
**Decoys:** clear the drains (2: last level's answer), ban all goods vehicles (1: cheap and tempting, but the market depends on those vehicles; when Bengaluru tried a long daytime ban in 2015, traders said vegetable supply was badly hit), widen the road (4), more police (2).
**Perfect plan cost:** 7 of 8.
**Why it's harder:** the symptom looks exactly like Level 1, so players' first instinct is wrong; the cause has two parts (unloading *and* parking); there are four zones; and one decoy is very cheap. The "ruling-out" event rewards players who watch.

### Level 3: Seventy tonnes a day (waste at scale)

**Cause chain:** stalls have one bin, so wet and dry waste are mixed → mixed waste can't go to compost or biogas → the biggest heap forms right after the early-morning wholesale rush, hours before a pickup → the heap spills toward the road and drains → mixed waste is trucked far out of the city again and again.

**Clues and where they appear**
| Clue | Source |
|---|---|
| `clue_heap_after_rush` | Shanthamma (pourakarmika / sanitation worker) |
| `clue_mixed_rejected` | Shanthamma: a load came back from the processing site because it was mixed |
| `clue_one_bin` | Suresh: proud of his one bin, everything goes in it |
| `clue_wet_waste_useful` | Fathima (flower trader): leftover flowers used to go for compost |
| `clue_heap_spills` | **Event:** at 90 s the heap spills onto the road |
| `clue_long_haul` (optional) | Prakash (truck driver) |
| `clue_heap_near_drain` (optional) | **Event:** drizzle at 200 s pools at the heap, a callback to Level 1 |

**Requirements:** `two_bin_system` @ stalls, `onsite_wet_processing` @ back_yard, `pickup_after_rush` @ collection_point.
**Decoys:** more trucks (3: moves the problem further away), CCTV and fines (1: cheap, punishes without giving vendors a way to comply), burn the waste (2: open burning is harmful), more sweepers (2: sweeping isn't the bottleneck, as Shanthamma says).
**Perfect plan cost:** 8 of 9.
**Why it's the hardest:** the player has to think about a *flow* (stall → bin → heap → truck → landfill) rather than one broken thing; the right fix is invisible (separation) rather than physical; the most expensive card (on-site processing, 4) is a real one, which goes against the "expensive = decoy" instinct; and the cheapest decoy (fines) is something real officials do order, so the player must reason about why it isn't enough on its own.

## SP Road (society: Markets-specialised)

### Level 1 `spr_l1`: Black water on SP Road (drainage + sewage)

SP Road, next to KR Market, is one of India's largest electronics markets. The problem: in rain, dirty water bubbles out of the manholes and into shops full of electronics.

**Cause chain:** the road has no working shoulder (roadside) drains → rainwater runs into the sewer manholes → the sewer line was built for sewage only, and cloth and plastic choke it → manholes overflow with sewage-mixed water → it enters shops and ruins electronics → customers stay away.

**Clues**
| Clue | Source |
|---|---|
| `clue_water_from_manhole` | Farida (repair-counter owner): laptops ruined by black water from the manhole |
| `clue_no_side_drain` | Manju (handcart puller): no gutter on this side, water runs to the round lids |
| `clue_sewer_choked` | Gowramma (tea stall): smell even on dry days; workers pulled out cloth and plastic |
| `clue_overflow_in_rain` | **Event:** at 100 s a drizzle makes a manhole overflow |
| `clue_works_hurt_trade` | Arjun (electronics wholesaler): the last road dig emptied his shop for months |

**Requirements:** `shoulder_drains` @ main_road, `separate_sewer` @ manholes, `night_phased_works` @ shop_fronts.
**Decoys:** pump trucks when it floods (2), raise shop steps (2), e-waste collection drive (1: sounds right for an electronics market but is unrelated), widen the road (4).
**Perfect plan cost:** 7 of 8.
**What's new here:** the third requirement is about *how* the fix is carried out. Fixing drains means digging up a busy market street, and a fix that empties the shops for months is only a partial success. This teaches that a solution has costs for the people it's meant to help. Also, Level 1's answer ("drains blocked by market waste") is on the cause list as a tempting wrong answer: there are no proper storm drains here at all.

## IT society (design note, JSON later)

### `it_l1`: The 2 mm flood (tech park commute)

**Idea:** a tech park on the Outer Ring Road. Employees are stuck for hours whenever it rains, even lightly. Companies send people home.

**Possible cause chain (to validate with sources):** a lake next to the road overflows → its outflow channel is blocked or built over → the water spills into the sewer and onto the road → the only road into the park floods → thousands of cars and cabs jam the single service road.

**Real-world anchor (sources found, to verify before use):** in October 2019(?) the ORR near a Bellandur tech park was flooded after about 2 mm of rain because a nearby lake overflowed into a sewage drain, according to the DCP (East) Traffic quoted by The News Minute and The Quint. On 30 Aug 2022 an industry association (ORRCA) said IT companies lost about ₹225 crore in one day of jams (reported by Analytics India Magazine; this is the association's own claim, not an audited figure). **Year of the 2 mm event not yet confirmed: TODO.**

**Citizens (draft):** a cab driver who waits at the park gate; a facilities manager who tracks how often the gate floods; a security guard who has watched the lake level; a software tester who now leaves at 3 pm "just in case".
**Requirements (draft):** clear and reopen the lake outflow channel; separate the sewer from the lake inflow; staggered shift timings / shuttle from the metro.
**Decoys (draft):** build a flyover, work from home forever, more cab parking, raise the road.
**Why it fits IT:** it shows that a tech corridor depends on old lakes and drains, not just roads.

## General residential society (design note, JSON later)

### `gen_l1`: The tanker queue (water scarcity)

**Idea:** a residential layout on the city's edge. In summer the taps run dry, tanker prices jump, and people queue with buckets.

**Possible cause chain:** no piped Cauvery water yet → the layout depends on borewells → rainwater runs off concrete into drains instead of soaking in → groundwater falls and borewells dry → tankers bring water from further away, and prices rise.

**Real-world anchor (sources found):** in Feb 2024 BWSSB's chairman said 1,214 of the city's 10,955 public borewells had run dry and water levels in about 3,700 more had fallen significantly (Deccan Herald, 25 Feb 2024; The News Minute). In 2024 BWSSB identified 257 water-stressed pockets, mostly on the periphery (Mongabay India, Mar 2024, quoting a BWSSB technical committee member). Tanker prices for a 12,000-litre tanker rose from about ₹1,200 to at least ₹1,800 in one area within a month (The News Minute, 2024). **Confirm exact dates before putting any of this on screen.**

**Citizens (draft):** a homemaker who manages the building's water schedule; a tanker driver who now drives much further to fill up; a retired plumber who remembers when the borewell was shallow; a child who has to carry buckets before school (careful, dignified).
**Requirements (draft):** rainwater harvesting / recharge pits on rooftops and open plots; fix leaking supply and meter usage; community sharing schedule with BWSSB tanker points.
**Decoys (draft):** drill a deeper borewell (makes it worse for neighbours), buy a bigger sump, private tankers on contract.
**Why it fits General:** it's the most relatable problem for adult players and covers PS01's water-scarcity theme.

## Coverage of PS01 themes

| Theme | Level(s) |
|---|---|
| Flooding | krm_l1, spr_l1, it_l1 |
| Drainage | krm_l1, spr_l1, it_l1 |
| Waste | krm_l1, krm_l3 |
| Traffic | krm_l2, it_l1 |
| Water scarcity | gen_l1 |
