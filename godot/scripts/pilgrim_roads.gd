extends RefCounted

# Hand-placed on the original corridors. Resting remains a deliberate interaction.
const FIRES := [
	[[Vector2i(9, 7), "The Knight’s Cairn"], [Vector2i(18, 7), "Warden's Gate"], [Vector2i(19, 13), "The Willow Well"], [Vector2i(29, 28), "The Stag Road"], [Vector2i(7, 29), "Regent's Watch"]],
	[[Vector2i(17, 13), "The Weeping Arch"], [Vector2i(29, 13), "Upper Cistern"], [Vector2i(11, 1), "Singer's Rest"], [Vector2i(10, 21), "The Drowned Chapel"], [Vector2i(21, 25), "Abbess Walk"]],
	[[Vector2i(1, 29), "Coal Tender's Rest"], [Vector2i(25, 27), "Kiln & Crow"], [Vector2i(28, 23), "The Last Anvil"], [Vector2i(25, 3), "Wyrmfall"]],
	[[Vector2i(1, 25), "Northbound Cairn"], [Vector2i(25, 27), "Kitekeeper's Camp"], [Vector2i(25, 19), "The Storm Door"], [Vector2i(16, 11), "Roc's Eyrie"]],
	[[Vector2i(23, 16), "The North Stair"], [Vector2i(19, 7), "Throne Vigil"]]
]
const PATROLS := [
	[],
	[Vector2i(3, 5), Vector2i(11, 6), Vector2i(22, 15), Vector2i(19, 3), Vector2i(1, 10), Vector2i(7, 29), Vector2i(17, 28)],
	[Vector2i(1, 7), Vector2i(4, 21), Vector2i(14, 25), Vector2i(21, 27), Vector2i(16, 21), Vector2i(29, 26), Vector2i(27, 11)],
	[Vector2i(1, 6), Vector2i(4, 19), Vector2i(12, 27), Vector2i(27, 24), Vector2i(19, 17), Vector2i(28, 21), Vector2i(29, 13)],
	[Vector2i(1, 5), Vector2i(3, 17), Vector2i(13, 23), Vector2i(23, 13), Vector2i(26, 5), Vector2i(21, 3)]
]
const LANES := [Vector3(-1.32,0.05,-0.72), Vector3(1.32,0.05,-0.72), Vector3(0,0.05,1.28)]
const ROSTERS := [[], ["frost_wraith", "mire_hag"], ["ash_zealot", "ember_imp"], ["storm_gargoyle", "tempest_harpy"], ["rune_sentinel", "mirror_duelist", "barrow_knight"]]

static func add_journeys(world: Node, spec: Dictionary, index: int) -> void:
	for i in range(FIRES[index].size()):
		var cell: Vector2i = FIRES[index][i][0]
		var name: String = FIRES[index][i][1]
		var side := Vector3(0,0.33,2.53) if spec.grid[cell.y + 1][cell.x] == "#" else Vector3(2.53,0.33,0)
		var point: Vector3 = world.cell_to_world_for_floor(cell, index) + side
		spec.features.append(world._definition(index, "fire_" + str(i), "checkpoint", cell, name, Color("fbbe60"), {"position": point}))
	var reserves: Array[Dictionary] = []
	for i in range(PATROLS[index].size()):
		var cell: Vector2i = PATROLS[index][i]
		var center: Vector3 = world.cell_to_world_for_floor(cell, index)
		var roster: Array = ROSTERS[index]
		for j in range(3 if i in [2, 5] else 2):
			reserves.append({
				"id": roster[(i+j) % roster.size()],
				"position": center + LANES[j], "cell": cell,
				"group_id": 20+i, "combat_level": index+2+floori(i/3.0),
				"lane_offset": LANES[j], "lane_index": [-1,1,0][j]
			})
	spec["patrols"] = reserves
