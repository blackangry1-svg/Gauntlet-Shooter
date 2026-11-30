# Drowned Bellways lake trial

## Design and route

Floor two keeps the original Water labyrinth and uses nine-metre cells. At its east edge the tunnels open into a 45 by 63 metre underground hall. A recessed 27 by 45 metre lake separates two walkable banks. Stone architecture, contrasting shore markers and a visible return gate help the player recognize the room on the way back.

The Tide Charm earned on Earth enables diving. The hero enters from a marked shore, swims down to the existing Water key, and resurfaces on the west bank. The key operates a winch that opens a permanent dry return passage. The winch preserves the key for the original guardian seal. The original far-side shortcut, boss and exit remain available. Returning players keep collected keys and opened gates. A dedicated trial profile lets players test the Water entrance directly.

## Contracts and acceptance

- Test a continuous, collision-valid route from the floor entrance to the lake. Shores, key depth, transitions and winch must be usable through normal controls.
- Closed gate blocks travel, open gate shortens the walk to the entrance, and the change survives a reload. Surface interaction cannot collect the submerged key.
- Terrestrial enemies follow dry routes. Use static meshes and simple collisions for the lake, with the existing actor and projectile budgets.
- Chart only discovered portions of the lake. Keep the four other floors and personal save data intact.
- Run the isolated Godot regression suites, capture the rendered room, and sample frame times on the local Intel graphics under both presets.
