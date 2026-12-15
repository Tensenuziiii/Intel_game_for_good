# Facts behind `cmr_l3` (CMR IT College: the classroom PC that gets hot)

Checked 2026-12-15. This level is a **composite set inside a campus**. It is **not** a report about CMRIT's real classrooms, computers, staff or purchasing. The people, the office PC ("7 years old"), the temperatures, clock speeds and frame rates in the performance log, and every price and budget number are **made up for the game** and are labelled "game data" on screen.

What is real in this level: the description of the **Intel Core Ultra 7 155H** on the spec sheet, what Intel says its graphics can decode, what Intel says its hybrid design does, and what Intel says about thermal limits. Each is listed below with where it was read and how sure we are.

## Used on screen

| # | Claim on screen | Source | Opened by us? | Confidence |
|---|---|---|---|---|
| F1 | "Xe implements a high-performance and low-power HW acceleration for video decoding", and "Xe supports full HW accelerated video decoding for MPEG2/AVC/HEVC/VP9/JPEG/AV1". The table lists AVC/H.264 to 4K at 60, HEVC and VP9 to 8K, AV1 Main (4:2:0, 8 or 10 bit) to 8K. "Hardware decode for H264 SVC is not supported." "Actual performance depends on the processor SKU, content bit rate, and memory frequency." | Intel, *Intel Core Ultra Processor Datasheet, Volume 1 of 2* (doc 792044, rev 008), section "Hardware Accelerated Video Decode", https://edc.intel.com/content/www/us/en/design/products/platforms/details/meteor-lake-u-p/core-ultra-processor-datasheet-volume-1-of-2/hardware-accelerated-video-decode/ | **Yes, page text read 2026-12-15** | Sure, for the processor family the datasheet covers ("U/H Processors" package support). We do not claim a speed or a percentage. |
| F2 | "Intel Thread Director helps monitor and analyze performance data in real time to seamlessly place the right application thread on the right core and optimize performance per watt." "...helps to ensure that Performance-cores and Efficient-cores work in concert, background tasks do not slow you down..." | Same datasheet, section "Intel Thread Director", https://edc.intel.com/content/www/us/en/design/products/platforms/details/meteor-lake-u-p/core-ultra-processor-datasheet-volume-1-of-2/intel-thread-director/ | **Yes, page text read 2026-12-15** | Sure it is Intel's own wording for this family. It is Intel's description, not our measurement. |
| F3 | Core Ultra 7 155H: 6 performance cores, 8 efficient cores, 2 low-power efficient cores; 24 MB cache; 28 W base power; Intel Arc graphics with 8 Xe-cores; NPU (Intel AI Boost) 11 TOPS (Int8) | Intel product page, https://www.intel.com/content/www/us/en/products/sku/236847/specifications.html | **No. The page blocks automated reading (HTTP 403).** The figures come from a search result that quotes Intel's page. | **Unconfirmed until a person opens the page.** Do not ship the spec sheet numbers before this is ticked. |
| F4 | Thermal throttling: the processor has a maximum junction temperature; at that point its own thermal controls reduce power and clock speed; if throttling cannot hold a safe temperature, it shuts down. | Intel support article "Information about Temperature for Intel Processors", https://www.intel.com/content/www/us/en/support/articles/000005597.html | **No (HTTP 403).** Wording quoted in a search result. | **Unconfirmed until a person opens the page.** |

## Background (not on screen)

| # | Fact | Source |
|---|---|---|
| B1 | The datasheet's Thread Director section is shared by Meteor Lake U/H parts, including the low-power efficient cores. | Same datasheet |
| B2 | OpenVINO's AUTO device starts on the CPU and can move work to a better device; the NPU must be requested explicitly (older docs), so the game does not rely on the NPU. | https://docs.openvino.ai/2024/openvino_docs_OV_UG_supported_plugins_AUTO.html (search result only, not opened) |

## Things we deliberately did NOT claim

- Anything about CMRIT's real PCs, timetable, budget, buying process or staff.
- A speed-up, a percentage, "N times faster", a power figure, or a temperature for any real chip. The chart numbers are game data.
- That the NPU helps in this level. It is shown on the spec sheet and explained as "on the chip, not the fix here".
- Any NPU reading. No NPU measurement has been made on this project.
- That any other maker's product is worse. The decoy machines are fictional and described only by what kind of machine they are (a big hot tower, a cheap office PC).
- That every old PC lacks hardware video decode. The fictional office PC has the setting switched off and graphics that do not decode the newer video format; it stands for one machine, not for old PCs in general.

## TODO

- [ ] **A person opens the Intel product page (F3) and the Intel temperature article (F4)** in a browser and ticks the figures. Until then the spec sheet panel and the real-world card must not ship.
- [x] Network: www.intel.com and edc.intel.com were opened for this session; edc.intel.com worked, www.intel.com answered 403 to automated reading (not worked around).
- [ ] Decide whether "Intel Core Ultra" may appear on the board and the Purchase desk (design doc decision 6: yes). Check Intel's trademark guidance for how the name must be written.
- [ ] Someone with a Core Ultra 7 155H laptop: measure the game's AI device and speed for the live panel. No NPU line unless measured.
- [ ] CMRIT: nothing in this level is about their real systems. Confirm they are comfortable with the campus name being used.
