# KR Market boss level (`krm_boss`)

An **action level** on the KR Market map, listed right after level 1 and **open from the start** (you do not have to finish level 1 first): a corrupted gunda and two lackeys harass the vendors, you put the lackeys down, then fight him one on one. It is a break from the planning levels, not a replacement. It has no clues, no score and no AI: the "AI" in it is a small melee state machine.

## How it plays
1. **Opening cutscene** (Space skips it): the gunda arrives with two lackeys and talks with you. He was sent by a corrupt official who wants the vendors to pay for stalls that are not his. A vendor pleads, you refuse to leave, and the lackeys lose their tempers. Close-up shots show you putting both down. The angry gunda then says "I'll only fight you." Whoever speaks is always shown from the front.
2. **VS card**, then **3, 2, 1, FIGHT!**, then controls unlock.
3. **Fight.** WASD move (forward is always toward him), Shift run, J or left click punch, K or right click kick, **L / Space / middle mouse (hold) block**, Esc pause. HP bars for both at the top.
4. **Win:** the gunda warns you to be careful of his boss, you answer, a police car arrives with sirens and officers (a man and a woman, both with police caps) walk the gunda and the two lackeys to its door. The car drives off and the vendors come over to thank you. Then "YOU DID IT" and back to the map. Clearing the fight is marked on the map card.
5. **Lose:** you collapse, the screen fades to black, **YOU LOST** with **Try Again** (and a "skip the opening cutscene" tick box) and **Back to the map**.

## Blocking
Hold L, Space or middle mouse: you walk slowly with your arms up. A hit from the front costs 15 percent of its damage (at least 1 HP), does half its poise damage and can never knock you down. If your poise runs out the guard breaks and you fall. Hits from behind ignore the block. The gunda does not block.

## Fairness rules (in code, `scripts/boss/combat_character.gd`)
- States: `IDLE, CHASE, ATTACK, RECOVERY_STOP, FALLEN_INVULNERABLE, GETTING_UP, DEAD`.
- After every attack a fighter stands still for a recovery window. That is the opening for the other side.
- While a fighter is on the floor, standing up, or for 0.5 to 0.7 s after standing, `take_damage()` does nothing. The gunda does not attack a player who is down or protected: he backs off and waits. A swing that was already started when the target went down is wasted.
- Knockdown comes from a heavy hit (the gunda's swing) or from running out of poise. Poise refills after a fall.

## Files
`scenes/boss_level.tscn` (one node with `scripts/boss/level_manager.gd`), `combat_character.gd` (shared base), `player_fighter.gd`, `boss_ai.gd`, `fight_camera.gd`, `boss_hud.gd` (bars, VS card, countdown, end screens), `police_car.gd`, `boss_lines.gd` (all spoken lines). Map and unlock wiring: `autoload/game_state.gd` (`ACTION_LEVELS`, `PLAY_ORDER`), `scripts/ui/map_screen.gd`.

## Performance choices (Intel integrated graphics)
No per-frame raycasts or physics queries beyond the two fighters moving; hits are one distance and facing check at the hit frame. Cutscenes are in-engine tweens on the existing models. The street is the same KR Market art as level 1 with the lane cleared (no extra shaders, no particles). Fighters and the six extra characters use the same rigged models as the rest of the game (about 11 animated people on screen).

## Not verified yet
Written without a Godot editor, so none of it has been run: numbers (HP, damage, timings), camera shots, and the get-up animation (the model has no get-up clip, so the fall is played backwards) need a play-through and tuning. Dialogue is captions only, no voice recordings.
