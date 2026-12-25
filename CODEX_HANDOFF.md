# Codex project handoff

Updated 2026-12-25 UTC. Codex maintains [Gauntlet-Shooter](https://github.com/blackangry1-svg/Gauntlet-Shooter). [Draft PR #8](https://github.com/blackangry1-svg/Gauntlet-Shooter/pull/8) tracks `codex/aether-unwritten-crown` on the Wind branch at `a9eec39` ([PR #7](https://github.com/blackangry1-svg/Gauntlet-Shooter/pull/7)). Continue from the tip of #8. Preserve the order of the stacked floors. The current project is [godot/project.godot](godot/project.godot) and its entry point is [adventure.tscn](godot/scenes/adventure.tscn). Keep the root browser game for reference.

## Pick up the controller

[PlayAetherLowPower.cmd](PlayAetherLowPower.cmd) opens a separate, resumable level-five trial at the Archivist’s fire. Start with **R** or **D-pad up** at the shelves. Stand on stone to dismiss Sight. Use **E** or **A** at the eastern mechanism. [PlayAdventureLowPower.cmd](PlayAdventureLowPower.cmd) opens three campaign books. Book I retains the existing adventure. Use an empty book for a fresh start. Choose the matching launcher without LowPower for Balanced. **G** or **D-pad down** borrows a short route. **Tab** or **Back** opens the journal.

See the [illustrated guide](AETHER_PLAYTEST.md) for the five floors, trial entries, combat, upgrades and optional solutions. The [project README](README.md) lists every control and verification tool. [The Unwritten Crown blueprint](AETHER_CROWN_BLUEPRINT.md) records the design decisions. [Runtime interfaces](ADVENTURE_INTERFACES_V1.md) and [project state](PROJECT_STATE.json) are the implementation references.

## What changed in the playable build

* **Hall of Witnesses.** The last maze now has nine-metre passages and 5.4-metre walls. Two false shelves introduce the pattern on the silver walk. The shelves part when Sight opens. In the 99 by 81 metre archive, nine islands frame a brass orrery beneath the night sky. Twelve hidden segments lead to the key, a missing page and the far bank. Sight changes the mesh, physical support, navigation, both maps and a small silver eye below the chart together. The eye takes the place of a duplicate message. A successful toggle preserves the last reward and clears stale refusals. Enemies stay on solid ground. The revealed paths are for the hero. Falling recalls the hero to the last solid landing.
* **Two returns.** Bind the 81 metre solid span on the eastern bank with the Witness Key. The gold road survives closing Sight, leaving and reloading. North of the hall, use the key again at the Witness Gate. Pull the lever beyond the gate to open the independent refuge postern. A previous visit with the old gate open remains playable. The former overlapping doors are gone. The Magister of Glass guards the Tower Heart. The last page pays once and changes the memory at dawn. The player can stay or return to Saltwatch with earned gear.
* **The long walk.** Twenty-six named fires break up long corridors. Rest to save, refill and train. Travel between discovered fires on a floor after its guardian falls. Fireside tales lead to Inga, supplies, the bell or the lost page. Two and five different supply caches increase flask capacity at rest. Rescuing Inga opens the local forge at kindled fires. The two earned Warden arches cut the return from the Sun and Moon wards. Returning for both seals still requires the weapons, Sight and the original guardian victories. A maximum-level build can attune an owned seal weapon if further training is impossible.
* **Pressure and counterplay.** The old short-range pursuit could stop in the hero’s tile or wake enemies through solid rock. The expanded patrols share a cached walkable field and obey locked doors, safe fires and blocked crossings. Sprint freely out of combat. Guardian courts retain alternate lanes and cover. Ground markings show committed attacks. Sight also reveals the Magister’s next landing. A fresh buckler raise can send a frontal bolt back for double damage. The 0.22 second window costs ten stamina on success and rearms after 0.65 seconds. A new bearing mark shows where a hit came from. Two quick lava contacts now rescue twice even during damage immunity.
* **Work per frame.** Batch architectural details and glass strips, share the visible cast’s atlases and reuse warnings. AI decisions run at 10 Hz. Earth permits 8, 10 or 12 regular enemies by quality and the other floors permit eight, plus a guardian. The joint shot pool allows 24 projectiles with up to 12 hostile. Combat rewards or gear changes without changed floor flags skip a full feature refresh. The first use of Sight and changes to gates still update immediately.
* **Precision.** Stick controls accept any controller ID. The previous raw 18% threshold jumped straight from zero to a small step. Movement and look now begin smoothly outside a configurable radial dead zone. Tapping B to unpause also used to cause a dodge costing 20 stamina. The first tick on resume now ignores menu button presses. Open **Pause → Camera & controls** for independent mouse and stick speeds, inverted look, stick dead zone, field of view, sway and tap-to-sprint. Default hold-to-run, full speeds, jump timing and combat costs are unchanged. These options use a separate `tower_controls_v1.json` in the profile directory.

## Saves and original art

Schema 2 still reads legacy journeys and preserves weapon attunements. The campaign books, each floor trial and their backups are distinct. The preview is read-only. If the primary cannot be used, the game checks compatible backups or opens an independent recovery book. A newer primary stays in place. Unknown backups are protected. An access failure at startup can open a read-only session. Rest records supplies and checkpoint in the same write. The next save includes newly explored cells. Ammunition-only writes share a 1.5 second window and flush on the next successful save or normal exit. An abrupt process stop in that window can roll back recent shots.

Explicit saves, rewards and milestones retain primary validation, temporary readback and backup rotation. **UNSAVED** stays visible below the health bar after a failed write. Check Pause, restore access and retry. **READ ONLY** requires restoring access and relaunching.

Preserve both shields, all original imports, the source PNGs, [portable catalog](godot/ASSET_CATALOG_V1.json) and [five authored grids](godot/ELEMENTAL_LABYRINTHS_V1.json). Runtime overlays supply the new spaces. The [atlas manifest](godot/ADVENTURE_ATLASES_V1.json) records each source and output, masks, anchors and held poses. The 23 RGBA sheets contain 635 cells. They cover 17 live foes, five weapons and shield v2. Four Wyrm frames and two Duelist frames use neighbouring clean poses to avoid showing bad seams. Keep those documented holds visible in future art reviews.

## Verification

The gameplay revision is bfd66f3. Godot 4.7.2 stable (ed1daf0bf) passed import, 95 baseline checks and a bounded native scene boot via [check_godot.py](tools/codex/check_godot.py). [check_earth_trial.py](tools/codex/check_earth_trial.py) passed **6,117 assertions in 19 suites** on new isolated profiles with zero warnings or engine errors. That total includes the 95. The runner reports engine errors independently of a script’s own assertion counter. This caught an obsolete world fixture which lacked the new seal-road method. It now tests the visible reward on both sides of keeper victory.

* The 92 checks for Aether passed both at normal speed and on a fixed clock. The test drove the hero for 5,335 physics frames. It covered 223 swept route legs, the 161.5 m outward walk, 67.6 m side trip and 89.8 m return. It checked absent collision while veiled, unsafe dismissal, fall recovery, locked and remote use, the optional reward, independent postern, disk reload, the indicator, preserving notices, old gate state and departing the floor.
* The route tests recorded 32 objective legs and 1,447 steps. The optional tales covered 11 leads, both arches and 631 swept legs. All five guardians fell in separate scripted duels. The tests exercised real hit checks, three bolt returns, damage bearings, menu focus, journal input, both endings, saved travel and failed-save behavior. Separate rendered sessions passed 38 book checks, 127 fireside checks and 36 camera and controls checks. These include coverage repeated in headless mode. Key and pad events were injected. A physical gamepad and blind human play remain untested.
* The first automated journey required 134,688 steps. The latest [pilgrimage](godot/tests/test_pilgrimage.gd) started empty on the shore, entered the floors in order 1–2–3–4–3–2–1–2–3–4–5 and reached dawn in 120,294 steps at fixed 60 Hz. The route with both earned arches took about four minutes less in simulated time. The final pilot finished at level 9 with 65 damage events, nine flask uses and no deaths. It knew the route, aimed perfectly and selected training at fires. The 33 minutes 25 seconds describe this simulated run. A first-time player will set their own pace.
* The initial source candidate at `a08169c` contained 575 Git files. Every archived and extracted file matched its Git blob. From an empty import cache the first Windows launcher imported once. All eight launchers started Godot through an isolated headless wrapper. Neither campaign selector created a save. All six trial launchers selected the expected floor, weapon, level and filename. The initial import can take a few minutes on a busy laptop. For the final revision, match its seven-character ID in the ZIP name to the Git commit in the archive comment. The release tree has 581 tracked files. PR #8 records the verification after extracting that package and starting all eight launchers again. The local verification receipt is under `.codex-local/aether/package-<revision>/boots.json`. Copies of both pre-existing profiles and their backups matched after booting the copies on reachable ground. Local logs, test saves and imports remain outside version control.
* The GEN-9 service returned a sidecar and a relative tile path which was unavailable in this workspace. Inspection used those sidecars and bounded source queries. Patch ratification is a separate tool record. Runtime and appearance evidence came from the engine, the tests and the [captured views](AETHER_PLAYTEST.md).

## Performance on the laptop

The [measurement runner](tools/codex/measure_adventure.py) used Godot GL Compatibility on an Intel Core i5-1035G1 with eight logical CPUs and Intel UHD graphics. The game window was 1280 × 720. Balanced caps at 60 FPS with 75% 3D resolution and Low Power caps at 45 FPS with 60%. **Low Power** is the recommended laptop starting point. F9 reports recent frame delivery in the game.

The first table measures real-time scripted movement, combat and saves in milliseconds. Saltwatch runs for 40 seconds through the first fire and level-up. The hall run opens Sight immediately, traverses the shelves, collects the key and binds the eastern lock. Each session uses a fresh save. CPU is Windows process CPU time divided by wall time for the full game process, expressed in logical cores. It includes startup and excludes other applications.

| Journey | Preset | Frames | Median | 95th | 99th | Worst | Over 33.34 ms | Mean CPU cores |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| Saltwatch | Balanced | 2322 | 16.804 | 20.887 | 32.163 | 84.304 | 20 | 0.661 |
| Saltwatch | Low Power | 1796 | 22.21 | 24.43 | 27.644 | 107.457 | 12 | 0.459 |
| Hall to eastern lock | Balanced | 2925 | 16.695 | 20.046 | 23.867 | 106.924 | 11 | 0.544 |
| Hall to eastern lock | Low Power | 2213 | 22.11 | 23.898 | 24.769 | 80.531 | 5 | 0.4 |

The second table covers scenes with active attackers and twelve hostile projectiles. Each view has 120 warm-up frames followed by 240 measured frames. These controlled tests maintain player health and use extra harmless projectiles. They are independent of the movement tests. The two Aether views and five-floor tour supplied 198 rendered checks in total.

| Crowded encounter | Balanced median | 95th | Worst | Low Power median | 95th | Worst |
|---|---:|---:|---:|---:|---:|---:|
| Illuminated crossing | 16.815 | 19.484 | 46.777 | 21.795 | 26.305 | 33.404 |
| Magister | 17.155 | 21.134 | 31.136 | 22.308 | 24.129 | 31.013 |
| Earth | 16.678 | 20.855 | 37.18 | 22.188 | 24.011 | 27.86 |
| Water | 16.649 | 17.543 | 18.224 | 22.268 | 28.47 | 48.511 |
| Fire | 16.643 | 17.881 | 18.693 | 22.326 | 27.908 | 42.612 |
| Wind | 16.666 | 18.143 | 22.442 | 22.235 | 26.577 | 36.266 |
| Aether | 16.629 | 18.439 | 19.167 | 22.574 | 25.317 | 49.797 |

The first two seconds of the hall, including the initial use of Sight, peaked at 106.9 ms on Balanced and 80.5 ms on Low Power. The first rest and immediate training in the opening peaked at 84.3 and 107.5 ms. Short pauses remain possible. In the separate crowded tests, 2 Balanced and 14 Low Power frames exceeded 33.34 ms out of 1,680 measured frames per preset. The highest Aether 95th percentile on Low Power was 26.3 ms. These are samples from a shared laptop. Concurrent work, imports, disk activity and temperature can change the results. The same first action took different amounts of time on repeated runs.

A prior run at `9184ce5` completed the Balanced five-floor checks while Windows invalidated the audio output device. The run was rejected for the WASAPI error. A repeat of all four combat sessions with normal audio was clean. The tables above use the later full run on the build with the silver eye. All nine sessions passed with no engine errors or warnings. Local report directory `20261224-202645-280876`.

### Where the first frames went

In the previous pass (`d40e1e8`) the first two seconds of the crossing peaked at 61.6 ms on Balanced and 60.8 ms on Low Power. Opening Sight also replaced a reward or story with a second instruction. Timings with just the collision, silver mesh, map and hint changed separately implicated the hint. Keeping the normal quest, map and save while omitting that notification freed the centre of the view. The silver eye now confirms the change under the map.

Four isolated Low Power activations per version measured from the return of the toggle to the next process signal. The median for that part went from 14.3 to 1.3 ms. The median save interval increased from 11.0 to 21.2 ms in those same runs. Drawing also varied. Across these probes the median of the longer of the two surrounding frames was 42.7 ms before and 48.0 ms after. The reduction was specific to the notification work. The probes cannot establish a speedup for the entire frame. In the new real-time journeys the first two seconds peaked at 106.9 and 80.5 ms. The movement table covers the whole walk.

A separate diagnostic raised just the collision layer while the path was invisible. Once, the engine process returned Windows status `0xC0000005` after logging all five toggles. Its log had no error text. Two new runs of the same diagnostic completed cleanly. I could not reproduce this exit in the game. In a rendered menu check on each preset, the hero toggled Sight five times, spent one staff charge and used Save and quit while the write was pending. Both exited successfully. Each reopened with five charges and the discovery recorded. The previous backup kept six. Sight was off on safe stone. The diagnostic exit remains unexplained.

### A repeat with two test locations

The Windows comparison (`--suite motion --compare-local`) ran eight new sessions, one at a time. The project here was in a synced folder. The second tree used `%LOCALAPPDATA%\GauntletQA\.codex-local`. Each run used a fresh test profile. Each pair used the same engine, actions and preset. The location switched for both logs and synthetic saves. The order reversed for alternating pairs. All eight passed. Timings are in milliseconds. The report folder is `20261224-203606-529780`.

| Route and preset | Project median | 95th | Worst | Local median | 95th | Worst |
|---|---:|---:|---:|---:|---:|---:|
| Shore · Balanced | 16.658 | 17.638 | 48.348 | 16.677 | 17.787 | 43.67 |
| Shore · Low Power | 22.248 | 23.133 | 43.558 | 22.175 | 23.246 | 50.588 |
| Hall · Balanced | 16.67 | 19.511 | 51.526 | 16.636 | 19.493 | 48.381 |
| Hall · Low Power | 22.182 | 23.673 | 76.198 | 22.208 | 23.61 | 62.035 |

These are separate passes. One pair per preset and route cannot separate the effects of storage, background work, driver behavior or machine temperature. Normal player saves remain in the Godot application data folder.

### Saving and recovery

A component check alternated three ways of writing the same seeded hero. The first closed and reopened the temporary file. The second reread the bytes on the same handle. The game now does that and checks the rotation target as well. These elapsed times in milliseconds cover 44 samples per method at each location after the first two writes of each run. Disk activity varied between runs. Use the frame samples above to judge play.

| Directory | Original median | Same handle | With backup checks | Final 95th | Final worst |
|---|---:|---:|---:|---:|---:|
| Local app data | 11.764 | 8.031 | 9.079 | 12.336 | 16.062 |
| Synced project | 12.031 | 8.381 | 8.437 | 12.139 | 13.212 |

The writer requires matching length, exact bytes, a valid checksum and a valid snapshot before closing and rotating. The ordinary pair is the primary and its `.bak`. With a readable primary, the old writer would silently remove a newer or damaged backup. Twelve new checks failed before the fix. Now that backup stays at its original path and the previous primary goes to `.bak.v2`. If neither backup can safely rotate, the write fails and the existing copies stay intact. The title preview and the game both select a compatible fallback after a broken or interrupted primary. A newer primary always goes through separate recovery.

While a save is failing, an alert under the health bar survives subsequent rewards. Pause explains the problem. A blocked backup in a rendered session kept Save and quit from exiting. The warning cleared on a successful retry. A session opened read-only identifies itself separately. Test faults used temporary profiles only.

## Repeat a check

Use the commands described in the project README with an explicit Godot executable. Run the native gate before the integrated suite so a fresh checkout has the required imports. Use `--suite all` on the measurement runner, outside any simultaneous build, to refresh the complete sample. Inspect the per-run reports in `.codex-local/aether/measure` and the shorter suite report in `.codex-local/aether/integrated`. The optional run from the beach to dawn is a scripted route check. Keep isolated logs and all save fixtures out of Git.

The highest-value human test is a fresh Aether crossing without guidance. Does the eye on the shelf invite using Sight, can the player stop comfortably on the first landing, and do they recognize the brass mechanism from the key island? Try a full campaign in a new book to judge the difficulty of the first grouped fights and the seal revisits. Keep the original campaign, story choices and separate trials available.

## Earlier Wind verification

Godot 4.7.2 passed 1,010 checks across eleven suites and 75 scripted rendered checks across the two Wind presets and five-floor tour. The 109 Wind checks exercise all four outbound and return gusts through player input, the three distinct landing heights, 1.70 metres of actual sideways steering, failed jumps, an island fall, a mid-flight floor change, saved and legacy bridges, both live chart widgets and a real walk back. The crossing measured 131.3 metres outward and 131.4 metres in reverse. The direct bridge return measured 71.8 metres, saving 59.6 metres across the room. Physics sweeps checked 388 dry corridor legs, including the 32-leg west-bank route back to the refuge once the windlass opens the original postern.

At the east rim, with eight active regular enemies and twelve hostile projectiles, 240 frames after warm-up measured 16.7 ms median and 17.8 ms p95 on Balanced, and 22.4 ms median and 23.3 ms p95 on Low Power. During the four actual flights the Balanced sample measured 16.7 ms median and 17.7 ms p95 over 517 frames. Low Power measured 22.2 ms median and 22.5 ms p95 over 391 frames. Both ran in a 1280 by 720 window on an Intel Core i5-1035G1 with Intel UHD graphics. The short scripted samples cover this view and traversal. Physical controller feel and extended play remain open playtest questions.

Wind alone uses a storm sky, layered cliff faces, static cloud shelves and batched animated current ribbons. The timber panels animate when the windlass lowers them. The existing Water, Fire and campaign saves remain readable. The Wind trial starts with its own checkpoint and unlocked Gale Mantle. Isolated copies of the two personal journey profiles booted with matching hashes.

WIND_CHASM_BLUEPRINT.md describes the route and contracts. Run tools/codex/check_godot.py and tools/codex/check_earth_trial.py with --godot and the local engine executable. Recent evidence is under .codex-local/wind-chasm.

## Earlier Fire verification

Godot 4.7.2 passed 900 checks across ten suites and 61 scripted rendered checks across both Fire presets and the five-floor tour. The 62 focused Fire assertions include an arrow hit from 31.7 metres, 71.5 metres of player movement across the deck in both directions, 430 dry capsule legs, falling into lava, recovery on the south shore, finite ammunition, old saves and permanent unlocks. Opening the postern shortens the dry return by 36 nine-metre legs (324 metres). The campaign checks both map widgets as the animated bridge seats.

The large molten surface uses one opaque shader. Instanced stone, iron and vents complete the vault. A scripted south-bank sample at 1280 by 720 on the local Intel Core i5-1035G1 with Intel UHD graphics peaked at eight active regular enemies, twelve hostile shots and fourteen total projectiles. After a 120-frame warm-up, 240 sampled frames measured 16.5 ms median and 21.7 ms p95 on Balanced (60 FPS cap), and 22.3 ms median and 23.8 ms p95 on Low Power (45 FPS cap). These measurements cover the lake view. Long-session pacing and physical controller feel remain playtest questions.

Run tools/codex/check_godot.py and tools/codex/check_earth_trial.py with --godot and the engine executable. The integrated report, PNGs and both timing reports are under .codex-local/fire-lake. FIRE_LAKE_BLUEPRINT.md describes the room, progression and save contracts.

## Earlier Water verification

Godot 4.7.2 passed all 836 checks across nine suites and 61 scripted rendered checks across the two lake presets and the five-floor tour. The focused Water fixture verifies the 15-cell basin against the chart, lakebed at 6 metres, 36.6 metres of input-driven swimming, 236 collision-swept legs, and a west-bank route of 86 legs before the winch and 70 after it. It reloads both the new shortcut and an older Water save. The campaign fixture also exercises dry respawn from a flooded checkpoint.

A fresh extracted project initially failed to load its classes without a Godot import. The Windows launcher now imports game assets on the first launch. A clean extraction passed startup through PlayWaterLake.cmd, and a second launch reused the cache.

The Water trial launched twice against an isolated path. It started at the Water entrance with the Tide Charm and resumed with a byte-identical save. All four pre-existing local campaign and Earth save/backup hashes matched after validation.

At the east landing, the Intel Core i5-1035G1 and Intel UHD ran a 1280 by 720 window with eight active regular enemies and twelve scripted hostile shots. Balanced (75% render scale, 60 FPS cap) recorded 16.7 ms median and 19.2 ms at the 95th percentile. Low Power (60%, 45 FPS cap) recorded 22.2 ms and 25.0 ms. Each measurement covers 240 frames after 120 warm-up frames. The lake uses a single opaque water surface, static cave geometry and the existing enemy budget. The original aqueduct JPEGs are intact. Their Godot import settings now generate mipmaps for distant stone. Controller feel and sustained performance remain playtest questions.

Run tools/codex/check_godot.py and tools/codex/check_earth_trial.py with --godot and the engine executable. The local report and captures are under .codex-local/water-lake. WATER_LAKE_BLUEPRINT.md records the room and progression contracts.

## Earlier Earth verification and continuity
Run tools/codex/check_godot.py and tools/codex/check_earth_trial.py with --godot and the local engine executable. Both isolate their saves. The current build was checked with Godot 4.7.2.
All 768 headless assertions and 78 rendered checks passed. Both existing player profiles also booted from isolated copies without changing the copied saves.
The legacy audio fixture now waits for its live voices to release before exit. Save-and-quit also drains a playing bell after a successful save.
The integrated runner covers the five-floor campaign, real capsule jumps and gate collision, recovery saves, map persistence and grouped pursuit. OpenGL captures and frame-time reports are under .codex-local/bellcourt. The focused Bellcourt test drives the player across all three stones, rings the bell through the interact ray and checks the return route after loading the save.
With twelve scripted hostile projectiles on Intel UHD, the balanced run used ten active regulars and measured median/p95 frames of 16.6/19.0 ms. The low-power sample used eight and measured 22.3/24.4 ms. Physical controller feel and full-session balance are open playtest questions.
All four local campaign/trial save and backup files, 130 original browser files and 105 original sibling Godot files matched their recorded hashes. Reviewed art, both shield sources and the authored five-floor maze JSON remain preserved.
Earlier milestones are documented in EARTH_WIDTH_ACCEPTANCE_V1.json and OVERHAUL_ACCEPTANCE_V1.json. Use the current checkout for ongoing development. GEN9 returned relative tile names inaccessible here, so code inspection also used sidecars and bounded source queries.
