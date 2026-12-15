# KR Market boss level (`krm_boss`)

An **action level** on the KR Market map, right after level 1: a corrupted goonda and two lackeys harass the vendors, you put the lackeys down, then fight him one on one. It is a break from the planning levels, not a replacement. It has no clues, no score and no AI: the "AI" in it is a small melee state machine.

## How it plays
1. **Opening cutscene** (Space skips it): the goonda arrives with two men, a vendor pleads, you step in, the two lackeys lunge and you knock them out, the goonda says "I'll only fight you."
2. **VS card**, then **3, 2, 1, FIGHT!**, then controls unlock.
3. **Fight.** WASD move (forward is always toward him), Shift run, J or left click punch, K or right click kick, Esc pause. HP bars for both at the top.
4. **Win:** a police car arrives with sirens, officers walk the goonda and the two lackeys to it, it drives off, "YOU DID IT", back to the map. KR Market level 2 was already open after level 1; clearing the fight is marked on the card.
5. **Lose:** you collapse, the screen fades to black, **YOU LOST** with **Try Again** (and a "skip the opening cutscene" tick box) and **Back to the map**.

## Fairness rules (in code, `scripts/boss/combat_character.gd`)
- States: `IDLE, CHASE, ATTACK, RECOVERY_STOP, FALLEN_INVULNERABLE, GETTING_UP, DEAD`.
- After every attack a fighter stands still for a recovery window. That is the opening for the other side.
- While a fighter is on the floor, standing up, or for 0.5 to 0.7 s after standing, `take_damage()` does nothing. The goonda does not attack a player who is down or protected: he backs off and waits. A swing that was already started when the target went down is wasted.
- Knockdown comes from a heavy hit (the goonda's swing) or from running out of poise. Poise refills after a fall.

## Files
`scenes/boss_level.tscn` (one node with `scripts/boss/level_manager.gd`), `combat_character.gd` (shared base), `player_fighter.gd`, `boss_ai.gd`, `fight_camera.gd`, `boss_hud.gd` (bars, VS card, countdown, end screens), `police_car.gd`, `boss_lines.gd` (all spoken lines). Map and unlock wiring: `autoload/game_state.gd` (`ACTION_LEVELS`, `PLAY_ORDER`), `scripts/ui/map_screen.gd`.

## Performance choices (Intel integrated graphics)
No per-frame raycasts or physics queries beyond the two fighters moving; hits are one distance and facing check at the hit frame. Cutscenes are in-engine tweens on the existing models. The street is the same KR Market art as level 1 with the lane cleared (no extra shaders, no particles). Fighters and the six extra characters use the same rigged models as the rest of the game (about 11 animated people on screen).

## Not verified yet
Written without a Godot editor, so none of it has been run: numbers (HP, damage, timings), camera shots, and the get-up animation (the model has no get-up clip, so the fall is played backwards) need a play-through and tuning. Dialogue is captions only, no voice recordings.
