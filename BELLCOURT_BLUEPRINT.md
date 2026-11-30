# Warden's Bellcourt
Earth gains a 27 by 27 metre courtyard at cells (5,7) through (7,9). Follow the southern passage from the early (5,5) landmark.
The existing squad shares the plaza. Two newly opened wall cells enlarge the combat floor and leave the original keys, chest, exits, enemies and saved cells in place.
A bell stands on three weathered stone plinths. Players can see it from the entrance and circle the stones on foot. Each jump rises 0.6 metres with a maximum 1.1 metre gap. Falling returns the player to the courtyard floor.
Ring the bell from its highest plinth to receive 25 Embers once and open the northern postern at (7,6). The nearby sealed shutter identifies the bell and provides a visible reason to return.
Use the persisted Earth flag bellcourt_open. Commit its reward and flag together. The gate reuses the physical shortcut and navigation state contracts. Enemy navigation skirts the plinth cell.
The shared grid drives geometry, map and pathfinding. Derive existing loot and secret positions before adding the court to preserve earlier saves. All other floors keep their original grids.
Verify entrance reachability, boss isolation before the key gate, shortcut length, full-width gate collision, actual jump traversal, reward idempotence and save/load. Keep the existing 8/10/12 awake limits and existing test saves isolated.
GEN9 returned relative tile paths inaccessible from this checkout. Bounded semantic inspection supplemented the AST sidecars.
