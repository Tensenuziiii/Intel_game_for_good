# Indian market reference pack

1. Unzip at your repo root.
2. Run:  python tools/get_market_refs.py
   -> downloads 11 free-licensed photos into docs/refs/markets/
   -> writes docs/refs/markets/CREDITS.md (author + license for each)
3. docs/refs/look/ already holds the colour-grade references (g1, g2, g3).

Markets covered: Bengaluru (KR Market), Kolkata (flower market), Delhi (Chandni Chowk),
Mumbai (Crawford Market, Byculla).
Only CC0 / Public Domain / CC BY / CC BY-SA images are kept; anything else is skipped and listed.
Reference only: don't ship these photos inside the game build.
