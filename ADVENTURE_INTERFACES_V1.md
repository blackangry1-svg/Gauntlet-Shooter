# Adventure runtime interfaces

The canonical project is [godot/project.godot](godot/project.godot). The original baseline, the authored grids and the four-class regression fixtures remain available. The main scene runs one hero. [The overhaul blueprint](OVERHAUL_BLUEPRINT_V1.md) and [the Unwritten Crown](AETHER_CROWN_BLUEPRINT.md) describe the design decisions.

## Session and travel

* `Adventure` is the [state autoload](godot/scripts/adventure_state.gd). Indices 0–4 mean Earth, Water, Fire, Wind and Aether. `current_floor` can differ from `checkpoint_floor` and `checkpoint_cell` until a player rests. A save preserves progression and a checkpoint, never a position over a gap.
* [AdventureMain](godot/scripts/adventure_main.gd) binds menu navigation before the book screen. `preview_book(index)` is read-only. `select_book(index)` opens exactly one book. A visible campaign delays world creation until this decision. Explicit automation paths and the separate trials go straight to play. `--choose-journey` enables menu tests with isolated paths.
* Use `can_travel_to` and `change_floor`. The floor after each guardian needs the preceding victory. Floor 4 also requires both seals. `floor_changed` queues a rebuild. Wait for `floor_built` before using new nodes. The main scene clears attack and environmental state, repositions the hero, updates the horizon, recreates encounters and refreshes the chart. A cross-floor death waits for that rebuild.
* The hearing, pursuit and projectile budgets live in [AdventureDirector](godot/scripts/adventure_director.gd). Resting does not reload the floor. A death rebuilds the local encounter population. A refuge shields a player within its actual protected zone.

## Saves and rewards

The live save contract is schema 2. `save_game`, `load_game`, `export_snapshot` and `restore_snapshot` validate the campaign, owned gear, XP, level, attributes, attunement, flags and map rows. `save_path` selects the primary file. `--adventure-save=<absolute path>` under `.codex-local` is the test interface. The elemental trial argument additionally requires the matching trial filename or it will select its normal player profile. Use [the isolated runner](tools/codex/measure_adventure.py) for tests.

The writer flushes the temporary file, checks its length and rereads the bytes on the same handle. It requires an exact match and a valid envelope before closing and rotating the previous primary. Future schemas and unreadable primaries have dedicated recovery behavior. If the primary is valid but its `.bak` is newer or damaged, the writer preserves that file and rotates into `.bak.v2`. Neither backup may be overwritten unless it is a recognized save. Preview and load share `_read_profile`. A newer primary always takes priority over the fallback search. Access errors on opening make the session read-only. `save_warning_changed` keeps a failed write visible until the next verified save. A failed Save and quit leaves the game open.

`rest_at_refuge` updates supplies and checkpoint together. Claim one-time chests with `claim_treasure`. `award_combat_reward` records currency, XP and drops together, including optional Keeper victory. Each boss grants its listed gear and flag once via `defeat_boss`.

| Floor | Reward IDs | Persistent mechanics in addition to the standard gate, lever and guardian |
|---|---|---|
| Earth | `bow`, `tide_charm` | `weapon_chest`, `bellcourt_open`, `sun_secret`, `keeper_fallen` |
| Water | `staff`, `ember_sigil` | `lake_shortcut_open` |
| Fire | `spear`, `gale_mantle` | `bridge_lowered`, `moon_secret`, `keeper_fallen` |
| Wind | `aether_sight` | `wind_open` |
| Aether | `tower_heart` | `arcane_open`, `archive_bound`, `lost_page`, `dawn` |

The shared flags are `key_collected`, `gate_open`, `shortcut_open`, `boss_defeated`, `merchant_free`, `supply_cache` and `hidden_guardian_awake`. Read flags with `has_flag` and `floor_flags`. Write through state methods. Currency is `souls` internally and Embers on screen. `inventory_changed` updates equipped visuals. `progression_changed` drives feature, stat and chart refreshes. `ammunition_changed` invalidates guidance immediately. Repeated ranged shots share a 1.5-second save window from the first shot. The next successful save clears the pending work and orderly shutdown flushes it. A hard stop inside this interval can roll back recent ammunition use.

## Player and combat

[AdventurePlayer](godot/scripts/adventure_player.gd) is a CharacterBody3D with health, stamina, flasks, camera, weapons and status signals. Collision bit values are 1 for solid terrain, 2 for actors, 4 for the hero and 8 for features. Closed gates block movement and targeting. The camera interaction ray invokes `interact(player)`. Attacks check line of sight before `hit_weapon(weapon_id)` or `take_damage(amount, stagger, source_position)`. The player exposes `get_interaction_prompt`, `heal_to_full`, `checkpoint_respawn`, `died`, `stats_changed` and `message`.

`can_equip`, `equip_weapon`, `cycle_weapon`, `consume_ammo`, `add_ammo`, `tool_level` and `upgrade_tool` govern the arsenal. Weapon IDs are `driftwood`, `sword`, `bow`, `staff` and `spear`. The separate `buckler` grants frontal guard and one returned bolt on a well-timed raise. The 0.22 s window costs ten stamina on success and has a 0.65 s rearm interval. Reuse the swept bolt at double damage. It cannot trigger a weapon puzzle. `weapon_at_tier` powers the forge preview using the same attributes as damage resolution.

[Camera options](godot/scripts/camera_options.gd) uses a separate `tower_controls_v1.json` file beside the active save. All settings use bounded choices. Loading defaults creates no file. Returning from the settings panel writes only changed controls. An unsupported, unreadable or concurrently changed file stays in place. InputMap binds all gamepad IDs and applies a radial dead zone before scaling stick movement. The player ignores fresh button edges on the first physics tick after resuming to prevent accidental dodge, use or attack. Sprint defaults to hold. On the tap setting, stopping or pausing clears the run.

Feature refresh is synchronous for changed floor flags or seal roads. A direct `refresh_features()` also updates transient state, including subsequent Sight changes. A stat or equipment notification by itself skips that work.

## Geometry and navigation

[AdventureWorld](godot/scripts/adventure_world.gd) owns `get_floor_spec`, `load_floor`, `get_spawn_position`, `world_to_cell`, `cell_to_world`, `is_walkable`, `next_path_step`, `get_feature` and `get_map_data`. One 31 × 31 grid is realized at a time. Runtime overlays keep nine-metre cells, 5.4-metre walls, physical gates, distinct obstacles and guardian courts with cover. Coordinate conversion uses grid centre (15, 15). Closed or moving decks stay blocked until seated. A submerged route is only available to a diver. The Gale Mantle controls a bounded ride between stone landings.

[The archive](godot/scripts/aether_archive.gd) keeps live `lit` separate from the recorded discovery `arcane_open` and permanent `archive_bound`. The hero, visible strips, collision surfaces and chart change together. `chart_changed` refreshes the map, silver eye and objective. A successful toggle clears a stale refusal and keeps other notices intact. The AI cannot use the exposed silver path. Falling returns the hero to a sound landing. The gold road and later refuge postern have independent locks.

The director and [optional guidance](godot/scripts/adventure_route.gd) use separate [distance fields](godot/scripts/maze_field.gd). Invalidate terrain on navigation revision. The guide can approach a locked objective and show only discovered turns. A fireside lead restores the previous guidance setting after completion, floor change or cancellation. The bell route stops at the foot of the first jump. `travel_by_fire` requires a local guardian victory and two kindled fires. `take_seal_road` checks the actual ward, reach, floor, corresponding seal, guardian victory and Keeper defeat.

## Performance and verification

AI decisions are limited to 10 Hz. Earth allows 8, 10 or 12 awake regulars as quality increases. The other floors allow eight. A single additional guardian and a combined 24 shots, including at most 12 hostile ones, are allowed. Inspect `active_enemy_count`, `projectile_count`, `performance_counts`, `boss_status` and `message`. F9 shows half-second frame delivery averages. The GL Compatibility renderer batches static dressing, shares materials and reuses each guardian’s warning mesh.

See [the handoff](CODEX_HANDOFF.md) for the measured limits and [the player guide](AETHER_PLAYTEST.md) for inputs. Use the native import gate, integrated suites and opt-in runner documented in [the project README](README.md). Preserve the default save path, backups, authored geometry, original source art and both shield variants.
