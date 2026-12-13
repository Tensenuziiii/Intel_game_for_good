# Prompt for Vignesh: the game (paste this into your AI coding assistant)

Copy everything below the line into Claude Code, Cursor, or whichever assistant you use. Open the assistant **inside the repo folder** so it can read the files.

---

You are my pair-programmer. I am **Vignesh**, one of three students building a game for the Intel Game Hackathon (Track 1, PS01 "Rebuild India: Intelligent Cities"). I own the **Godot game** in `game/`. Work in small steps, tell me exactly what to click or type in the Godot editor, and run or check everything you can.

## The game
An adult-education game set in real Bengaluru places (KR Market, SP Road, tech parks). The player picks a "society" on a map, enters a level, **walks around and talks to people** who each know only part of the truth, **notices events** (for example rain that floods the road), **works out the hidden cause**, then **designs a fix** by placing intervention cards on map zones within a budget. The fix is checked against 3 hidden requirements. 1 met = x points, 2 = x+y, 3 = x+y+z. Enough points unlock the next, harder level. Nobody tells the player what the problem is; finding it is the game.

Story example (level `krm_l1`): in KR Market a flower seller says customers stopped coming after the rain, an auto driver says he loses an hour at one corner every evening, a vegetable vendor admits waste is pushed near the drain. Then it drizzles and the road floods in minutes. The hidden cause: drains choked with market waste. Good fix: clear the drains, a vendor waste plan, a monsoon plan.

## Rules and my teammates
- **Anirudh** builds the AI service (HTTP on `http://127.0.0.1:8765`). **Hitesh** writes the level data in `content/levels/*.json`.
- **I only edit `game/`.** I must **not** change `contracts/`, `content/`, or `ai/` on my own; if I need a change, stop and tell me so I can ask the team.
- The repo already has `contracts/API.md` (**read it first**; the full API), `contracts/level.schema.json` and an example `content/levels/krm_l1.json` (**the data format my game must read**), and `ai/mock_server.py`, a working fake AI service (standard library only: `python ai/mock_server.py`). **Build against the mock first.** The real service will replace it with the same API.
- Level data reaches the game through `python tools/sync_content.py`, which copies `content/levels/*.json` into `game/data/levels/`. The game loads levels from `res://data/levels/<id>.json`. I never edit those copies by hand.

## Hard constraints
- **Godot 4.x** (use the latest stable 4.x and write the exact version in the README). I'm on Windows. Use **GDScript**.
- The game must run on **Intel integrated graphics / modest laptops**: use the **Mobile renderer** (fall back to Compatibility if needed), **low-poly or stylised flat-colour art**, baked or very simple lighting (no real-time global illumination, no heavy post-processing), small levels (**one block: a few streets, 4 to 6 people**), and a **quality setting** in the options. Target about **30 fps** on weak graphics.
- **The game must work when the AI service is down or slow.** Wrap every HTTP call with a timeout (8 s for chat, 3 s for others) and on failure use the NPC's `scripted_lines` from the level file for dialogue, and a **local copy of the scoring rule** for plans (same points table: 0 met = 0, 1 = x, 2 = x+y, 3 = x+y+z from the level's `scoring`, plus the budget check). Never freeze the UI while waiting (show a "thinking" indicator).
- Free assets only (Kenney, Quaternius, Poly Haven, other CC0). Record every asset's source and licence in `docs/ASSETS.md`.
- **Only Vignesh edits `.tscn` scene files** (they merge badly in git).

## What to build, in this order (finish and test one before the next)

1. **Project setup.** Create the Godot project inside `game/` (so `game/project.godot` exists). Set the Mobile renderer. Create autoloads: `ContentDB` (loads and lists level JSON from `res://data/levels/`), `AiClient` (HTTP calls to the service with timeouts and fallbacks, based on `contracts/API.md`), `GameState` (current level, clues found, points, best score per level, unlocked levels) and `SaveGame` (saves to `user://save.json`). Add a tiny test scene that calls `/health` and prints the result, run against the mock server.
2. **Map and society select.** A map of Bengaluru with four societies: General, IT, Markets (general), Markets (specialised). Only unlocked ones are clickable. KR Market (`krm_l1`) is the first. Locked ones are greyed with a tooltip.
3. **Level scene, greybox first.** A small street block built from simple boxes: a first- or third-person player controller (WASD + mouse, interact key **E**), 3 NPC placeholders (one per NPC in the level file, with the name above their head), a road, a drain, a few stalls. Make it a **reusable template** so a new level = new data + a copy of this scene. Only after the loop works, replace boxes with stylised assets.
4. **Dialogue.** Press E near an NPC to open a dialogue box: type a question or pick from a few starter questions, send to `/npc/chat`, show the reply with a "thinking" state. When `reveals_clues` is non-empty, add the clues to `GameState` and show a small "New clue" toast.
5. **Events and the monsoon clock.** Read `events` from the level file. At each timer's seconds, run the effect (for `road_floods`: water visibly rises on the road with a simple animated plane, rain particles, rain sound), and add its `reveals_clue`. Show a visible countdown/indicator of rain coming. Optionally ask `/scenario/seed` for varied timings.
6. **Clue notebook and diagnosis.** A notebook screen listing clues found. When all `diagnosis.required_clues` are found, enable a **"What is the real problem?"** screen with the `causes` as choices. Check it against `correct` in the level file (local, no AI). A wrong answer lets the player keep investigating; a right answer opens the planning board.
7. **Planning board.** A top-down map of the area with the level's `zones`, a hand of the level's `cards` (decoys look the same as real cards), drag a card onto a zone, show a **budget bar** (sum of costs vs `budget`), allow removing a card, an optional one-line "why" text box, and a Submit button. Submit to `/solution/evaluate`; fall back to the local rule if the service fails.
8. **Results screen.** Show each requirement as met or missed (with the `why` text), the points earned, the AI feedback, a short progress bar toward `unlock_next_at`, and buttons: **Try again** or **Back to map**. Keep the **best** score per level. When the best score reaches `unlock_next_at`, unlock the next level. At the end show the level's `real_world_card` text.
9. **Demo overlay.** A small panel toggled with **F3**: FPS (from Godot), the AI **device** and mode (from `/health`), last AI latency and tokens per second (from `/telemetry`), and "offline" status. Poll `/telemetry` every few seconds, not every frame.
10. **Polish.** Options menu (quality, volume), rain and crowd sounds, simple lighting and colour grading, a short tutorial, an intro text from the level's `intro_text`, and a quality preset that is tested on weak graphics.

## How I want you to work
- Start by reading `README.md`, `contracts/API.md`, `content/levels/krm_l1.json`, and `ai/mock_server.py`. Give me a **5-line plan** and start with step 1.
- After each step: tell me how to run it (including starting the mock server), what to click to test it, and **commit on a branch named `vignesh/<step>`**. Don't merge to `main` for me.
- Keep scripts small, one script per scene or UI panel, signals for communication, no giant "God" scripts. Comment the "why".
- **Test on weak graphics regularly:** in Windows Graphics settings set the Godot game to "Power saving" (Intel integrated graphics) and tell me the frame rate.
- If the contract or level format blocks you, **stop and ask me** instead of changing it.
- If unsure about a Godot 4 API, check the current Godot docs instead of guessing (Godot 3 code and Godot 4 code differ a lot).

**Definition of done:** a player can pick KR Market, walk in, talk to three people, see the rain flood the road, diagnose the cause, place cards, get a score and feedback, unlock the next level, and all of it still works with the AI service switched off.
