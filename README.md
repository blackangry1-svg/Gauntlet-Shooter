# Gauntlet · Elemental Tower

You wash up at Saltwatch with a length of driftwood. Five labyrinths rise above the sea. The last contains a sky, a missing page, and a road that exists only while you can see it.

![Looking across the Hall of Witnesses with Aether Sight](docs/gallery/hall.png)

## Play on Windows

Extract the whole source package before running a launcher. The native game uses **Godot 4.7.2**. The first launch imports the artwork. Keep the preparation window open while Godot works. This can take a few minutes on a busy laptop. If the engine is elsewhere, set `GODOT_BIN` to its executable or import [godot/project.godot](godot/project.godot) in the editor. The root browser game and the original four-class notes in the Godot directory are historical.

| Start here | What opens |
|---|---|
| [PlayAdventureLowPower.cmd](PlayAdventureLowPower.cmd) | The campaign at 60% 3D resolution with a 45 FPS limit |
| [PlayAdventure.cmd](PlayAdventure.cmd) | The campaign at 75% with a 60 FPS limit |
| [PlayAetherLowPower.cmd](PlayAetherLowPower.cmd) | A separate, equipped journey outside the Hall of Witnesses |
| [PlayAether.cmd](PlayAether.cmd) | The same Aether trial on Balanced |

Choose **Book I** to continue the original adventure. An empty book starts at the beach. Books II and III are independent. Floor trials use their own files and continue where you left off. The [player guide](AETHER_PLAYTEST.md) includes every trial, item requirements, optional routes and hints under spoiler tabs.

## First steps

Walk along the beach, turn inland, and look for the knight’s chest. Aim at an object to see what you can do with it. Raise Strength at a fire to use the sword. Open **Fireside tales** for a lead, or press **G** to put the next few turns of your main quest on the map. Resting saves your checkpoint, heals you and replenishes supplies.

| Action | Keyboard and mouse | Controller |
|---|---|---|
| Move and look | WASD and mouse | Left and right sticks |
| Sprint, jump, dodge | Shift, C or J, Space | L3, R3, B |
| Light and heavy strikes | Left and right mouse | RB and Y |
| Guard or return a bolt | Hold Q or tap at impact | Hold LB or tap at impact |
| Use, heal | E, F | A, X |
| Equip or cycle | 1–5 or brackets | D-pad left and right |
| Aether Sight, guidance | R, G | D-pad up and down |
| Journal, scroll | Tab, PgUp and PgDn | Back, LB and RB |
| Pause, choose, back | Esc, Enter, Esc | Start, A, B |
| Save, frame times | F5, F9 | Pause menu |

Open **Pause → Camera & controls** for mouse and stick speeds, a stick dead zone, inverted look, field of view, weapon sway and tap-to-sprint. Press left or right on a setting, or click an arrow. Back saves the changes for all books and trials. You can restore the original controls at any time.

## Project

[Current handoff](CODEX_HANDOFF.md) · [Unwritten Crown blueprint](AETHER_CROWN_BLUEPRINT.md) · [Runtime interfaces](ADVENTURE_INTERFACES_V1.md) · [Project state](PROJECT_STATE.json)

The native entry scene is [adventure.tscn](godot/scenes/adventure.tscn). All five floors start with the [authored maze data](godot/ELEMENTAL_LABYRINTHS_V1.json). The game builds one floor at a time. Original artwork and the [atlas import manifest](godot/ADVENTURE_ATLASES_V1.json) are included. No online service is needed to play.

Run these tools from the project root with Python 3.12. Supply `--godot` followed by the engine path to each. Tests use separate saves and write reports under `.codex-local`.

| Tool | Purpose |
|---|---|
| [check_godot.py](tools/codex/check_godot.py) | Import, legacy regression tests and scene boot |
| [check_earth_trial.py](tools/codex/check_earth_trial.py) | Integrated suites across all five floors, controls, art and progression |
| [measure_adventure.py](tools/codex/measure_adventure.py) | Choose `--suite motion` for real-time movement, `stress` for crowded encounters, `journey` for a fresh fixed-clock playthrough or `all` for all three |

On Windows, `--suite motion --compare-local` runs each route twice. It alternates between test saves and logs in the project and a fresh folder in `%LOCALAPPDATA%\GauntletQA\.codex-local\aether\measure`. Both use the same engine and settings. The combined report stays under the project's `.codex-local/aether/measure`. This check never needs your campaign files.
