# Third-party assets

The game is otherwise all code: primitives, flat colours and generated audio (see `game/README.md`).

| Asset | Path | Licence | Source | Notes |
|---|---|---|---|---|
| Noto Sans Kannada, Regular | `game/assets/fonts/NotoSansKannada-Regular.ttf` | SIL Open Font License 1.1 (`game/assets/fonts/OFL.txt`) | Google Noto fonts, taken unmodified from the Ubuntu package `fonts-noto-core` 20201225-2 | Used only for Kannada shop and gate signs (`Kit.kn_font()`). **Not CC0 or MIT**: bundling was approved explicitly as an exception to the CC0/MIT-only rule. OFL requires the licence text to ship with the font and forbids selling the font by itself. |

If the font has not been imported yet (open `game/` once in the Godot editor), signs fall back to English only.
