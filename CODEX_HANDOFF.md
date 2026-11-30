# Codex project handoff
Updated 2026-11-30. The native game is godot/project.godot in this checkout. Codex maintains blackangry1-svg/Gauntlet-Shooter.
The active development branch is codex/earth-chamber-audit, based on codex/earth-width-trial at 658de15. The previous width trial is draft PR 3. Migration and elemental overhaul are PRs 1 and 2.

## Playing the current build
Run PlayEarthTrial.cmd for the Earth trial profile, or PlayAdventure.cmd for the regular journey. Both use the current game.
From Hollow Oak on Earth, take the south passage into Warden’s Bellcourt. Jump with C, J or right-stick click. Ring the bell from the highest landing for a permanent shortcut and 25 Embers. A red pennant and pale landing edges identify the route.
EARTH_BELLCOURT.md has directions, controls and the design references. BELLCOURT_BLUEPRINT.md records the geometry and acceptance criteria. EARTH_WIDTH_PLAYTEST.md covers the wider maze and progression controls.

## Current gameplay and persistence
The hero begins with driftwood. Five elemental labyrinths contain keys, guardians, return shortcuts, secrets and upgradeable equipment. The Tide Charm enables diving for the Water key. A bow opens the Fire bridge. Revisit Earth and Fire with Aether Sight and the staff or spear to collect the seals for Aether.
Refuge XP raises Strength, Dexterity or Focus. Embers pay for merchant upgrades. Schema 2 accepts older journeys and keeps owned weapon attunements.
The journal shows explored terrain, landmark symbols and clues for mechanisms the player has discovered. Map exploration is included in the next save. Walking never triggers a disk write.
Unreadable or newer saves are preserved. When necessary the game opens a separate recovery slot and reports it on startup. Access errors keep the session read-only. Checkpoint rest now persists supplies and position together and reports a failed write in the refuge menu.
The shared enemy path field uses topology revisions. Idle actors use cached navigation, and leaving a protected refuge reactivates reachable hunters. Earth caps active regulars at 8, 10 or 12 by quality setting, plus one boss. Other floors use 8 regulars. The shared projectile cap is 24, including at most 12 hostile shots.

## Verification and continuity
Run tools/codex/check_godot.py and tools/codex/check_earth_trial.py with --godot and the local engine executable. Both isolate their saves. The current build was checked with Godot 4.7.2.
All 768 headless assertions and 78 rendered checks passed. Both existing player profiles also booted from isolated copies without changing the copied saves.
The legacy audio fixture now waits for its live voices to release before exit. Save-and-quit also drains a playing bell after a successful save.
The integrated runner covers the five-floor campaign, real capsule jumps and gate collision, recovery saves, map persistence and grouped pursuit. OpenGL captures and frame-time reports are under .codex-local/bellcourt. The focused Bellcourt test drives the player across all three stones, rings the bell through the interact ray and checks the return route after loading the save.
With twelve scripted hostile projectiles on Intel UHD, the balanced run used ten active regulars and measured median/p95 frames of 16.6/19.0 ms. The low-power sample used eight and measured 22.3/24.4 ms. Physical controller feel and full-session balance are open playtest questions.
All four local campaign/trial save and backup files, 130 original browser files and 105 original sibling Godot files matched their recorded hashes. Reviewed art, both shield sources and the authored five-floor maze JSON remain preserved.
Earlier milestones are documented in EARTH_WIDTH_ACCEPTANCE_V1.json and OVERHAUL_ACCEPTANCE_V1.json. Use the current checkout for ongoing development. GEN9 returned relative tile names inaccessible here, so code inspection also used sidecars and bounded source queries.
