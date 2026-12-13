# Facts behind `krm_l1` (KR Market after the rain)

Rules: every on-screen fact has a source link, the exact figure, and a date. "Sure" means two independent sources agree or it is a primary/official document. "Unsure" means one source only, or sources disagree.

Checked by: Hitesh (with AI research help), 2026-12-13. Re-check links before the final demo.

## Used on screen (`real_world_card`)

| # | Claim on screen | Exact figure in the source | Source | Date | Confidence |
|---|---|---|---|---|---|
| F1 | IISc researchers found solid waste, mostly plastic and cloth, choking drains at almost 9 in 10 flood spots they visited in Bengaluru | Abstract: waste present at "almost 90%" of visited flood locations. Results section gives about 95%. Plastics and cloth were the main constituents | Shwetmala, H.N. Chanakya, T.V. Ramachandra (Indian Institute of Science), *Assessment of solid wastes choking open sewers and vulnerability to urban flooding*, ICONSWM 2011, Kolkata. https://wgbis.ces.iisc.ac.in/energy/paper/iconswm_urban_flooding/ufsw.pdf | Survey in the 2011 rainy season; paper Nov 2011 | **Sure** about the finding (peer conference paper). The paper itself gives two figures (90% vs 95%), so we say "almost 9 in 10", the lower one. It is a 2011 survey of 97 points, not a city-wide census: don't present it as today's figure. |
| F2 | KR Market produces about 70 tonnes of waste a day | "about 70 tonnes of waste daily, which is cleared in three shifts" | Deccan Herald, *Install CCTV cameras at KR Market: BBMP zone commissioner*, https://www.deccanherald.com/india/karnataka/bengaluru/install-cctv-cameras-at-kr-market-bbmp-zone-commissioner-2-3597059 | 22 Jun 2025 | **Sure.** Same figure in DH 16 Feb 2013 (https://www.deccanherald.com/india/karnataka/bengaluru/kr-market-close-last-tuesdays-2242874) and in a DH report on the GBA chief's inspection (https://www.deccanherald.com/india/karnataka/bengaluru/gba-chief-maheshwar-rao-directs-officials-to-prepare-masterplan-to-clean-up-k-r-market-3737580, date not shown on the page). Note: an older DH piece (https://www.deccanherald.com/content/379187/kr-market-redesign-jan-end.html) said 30 tonnes, so the figure is an official estimate, not a measurement. |

## Background (not on screen, but supports the level design)

| # | Fact | Source | Date | Confidence |
|---|---|---|---|---|
| B1 | The CAG audit of stormwater management in Bengaluru found blocked surface drains showed periodic inspection and maintenance were absent, and that BBMP did not enforce penalties for dumping debris in stormwater drains | Comptroller and Auditor General of India, *Performance audit of Management of storm water in Bengaluru Urban area*, Report No. 2 of 2021, Govt of Karnataka. Executive summary: https://cag.gov.in/uploads/download_audit_report/2021/2.%20Executive%20Summary-061430463965e68.70381499.pdf | 2021 (covers 2013-18) | Sure (official audit). Paraphrased; read the full chapter before quoting it on screen. |
| B2 | Same CAG audit: flooding has become more frequent and causes traffic congestion lasting several hours | Same as B1 | 2021 | Sure (official audit) |
| B3 | Volunteers working with BBMP said plastic and garbage had clogged a drainage point near the ORR, and water drained quickly once it was removed | Deccan Herald, *Bengaluru streets flood again after torrential rains*, https://www.deccanherald.com/city/top-bengaluru-stories/bengaluru-streets-flood-again-after-torrential-rains-1223410.html | May 2023 | Sure (single report, but a direct observation). Not KR Market. |
| B4 | A 2024-25 report on KR Market: some vendors dispose of waste "indiscriminately"; officials ordered an individual bin per vendor and designated disposal areas | Deccan Herald, 22 Jun 2025 (same link as F2) | 22 Jun 2025 | Sure. This is why our `vendor_waste_plan` card means *bins and a pickup*, not fines. |
| B5 | The GBA chief, inspecting KR Market, ordered that every shop must keep bins and that marshals fine improper disposal | DH (link in F2, date not shown); also Country and Politics, https://www.countryandpolitics.in/?p=121276 | likely 2026 (date not confirmed) | Unsure about the date only |
| B6 | Bengaluru's major stormwater drain network is roughly 840 to 860 km | OneIndia, https://www.oneindia.com/bengaluru/bengaluru-rains-roads-flooded-traffic-hit-but-who-will-answer-8206067.html ; The News Minute ("approximately 860 km") | 2025-26 | Unsure (news reports quoting BBMP data; we did not find the BBMP document itself). Do not show on screen yet. |

## Things we deliberately did NOT claim

- That KR Market's own drains were measured as blocked by a specific study. We found reports of waste piling up at KR Market and city-wide studies of waste in drains, but **no study of KR Market's drains specifically**. The level is a realistic composite, not a report of one real event. Say so if a judge asks.
- Any rainfall figure ("X mm floods the road"). A Bengaluru Traffic Police official told DH that "just 10mm of rain" can jam the city's roads (https://www.deccanherald.com/india/karnataka/bengaluru/a-mere-10-mm-of-rain-can-unleash-maximum-chaos-for-commuters-3462672) but that was about other roads, so we keep it out of this level.
- Names of real officials or traders. All citizens in the game are fictional.

## TODO

- [ ] Find the publication date of the DH "GBA chief ... masterplan to clean up K R Market" article (B5).
- [ ] If possible, find a primary BBMP/GBA document for the 70 tonnes/day figure.
