# Performance log

## Budget (target laptop: Intel i7, Arc integrated GPU, 16 GB RAM)

- **Must stay at or above 30 FPS** (frame time at most 33 ms). **Aim for 60 FPS** (16.6 ms).
- Checked at 1920x1080 in the main street (KR Market, level 1), Medium quality, on the target laptop.
- Re-measure after every graphics change and add a row below. Never fill a number that was not measured.

## How to measure

1. Run the game, start KR Market level 1, stand at the street start (spawn point).
2. Press **F3**. The overlay shows FPS, frame time (ms), draw calls and objects drawn.
3. Wait 10 seconds, then read the values. Press **F12** to save a screenshot to `screenshots/`.
4. Repeat for Low, Medium and High (Options > Graphics).

## Baseline

| Date | Commit | Quality | FPS | Frame ms | Draw calls | Objects | Notes |
|---|---|---|---|---|---|---|---|
| not measured | | Low | | | | | Needs the target laptop. No Godot or GPU was available in the dev container. |
| not measured | | Medium | | | | | |
| not measured | | High | | | | | |

Earlier, software-rendered (no GPU, so **not a speed test**): 359 draw calls in `krm_l1`, 80-125k triangles (`game/README.md`).
