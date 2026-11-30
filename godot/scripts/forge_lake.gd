extends RefCounted

const ROOM := Rect2i(22, 17, 7, 5)
const BASIN := Rect2i(22, 18, 7, 3)
const SOUTH := Vector2i(25, 21)
const NORTH := Vector2i(25, 17)
const CENTER := Vector2i(25, 19)
const LEVER_CELL := Vector2i(28, 19)
const LEVER := Vector3(116, 4.4, 36)
const WINCH := Vector3(92.4, 0.85, 17)
const LAVA_LEVEL := -1.45

static func shape_maze(spec: Dictionary) -> void:
	var rows: Array = spec["grid"]
	# Seal both flanks. The only southern entrance is the existing keyed door.
	for z: int in range(ROOM.position.y, ROOM.end.y):
		var row: String = rows[z]
		rows[z] = row.left(21) + "#.......#" + row.substr(30)
	var south_wall: String = rows[22]
	rows[22] = south_wall.left(22) + "###G###" + south_wall.substr(29)
	# North access and the two old dead ends displaced by the furnace walls.
	for cell: Vector2i in [Vector2i(25, 16), Vector2i(19, 16), Vector2i(24, 23)]:
		var row: String = rows[cell.y]
		rows[cell.y] = row.left(cell.x) + "." + row.substr(cell.x + 1)
	spec["markers"]["lever"] = [NORTH.x, NORTH.y]

static func basin_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for z: int in range(BASIN.position.y, BASIN.end.y):
		for x: int in range(BASIN.position.x, BASIN.end.x):
			cells.append(Vector2i(x, z))
	return cells

static func deck_cells() -> Array[Vector2i]:
	return [Vector2i(CENTER.x, 18), CENTER, Vector2i(CENTER.x, 20)]

static func _block(collection: Array[Transform3D], origin: Vector3, size: Vector3) -> void:
	collection.append(Transform3D(Basis.from_scale(size), origin))

static func build(world: Node) -> void:
	var center: Vector3 = world.cell_to_world(CENTER)
	var lava := ShaderMaterial.new()
	lava.shader = preload("res:/" + "/assets/forge_lava.gdshader")
	var lake_size := Vector3(BASIN.size.x * world.cell_size, 0.10, BASIN.size.y * world.cell_size)
	world._box_visual("MoltenLake", center + Vector3.UP * (LAVA_LEVEL - 0.05), lake_size, lava)
	var stone: Array[Transform3D] = []
	var iron: Array[Transform3D] = []
	var vents: Array[Transform3D] = []
	# Retaining walls run below the paving and end exactly at the molten surface.
	for sign_value: float in [-1.0, 1.0]:
		_block(stone, center + Vector3(0, -0.87, sign_value * 13.68), Vector3(63, 1.74, 0.36))
		_block(stone, center + Vector3(sign_value * 31.68, -0.87, 0), Vector3(0.36, 1.74, 27))
	for bank: float in [-1.0, 1.0]:
		_block(stone, center + Vector3(0, 0.0, bank * 13.79), Vector3(63.0, 0.15, 0.58))
	# Copper-bound slabs mark the two dry lips. The low surrounding corridors open up to the tall furnace.
	var extent: float = world.grid.size() * world.cell_size
	var half := extent * 0.5
	var west := center.x - 31.5
	var east := center.x + 31.5
	var north := center.z - 22.5
	var south := center.z + 22.5
	_block(stone, Vector3(0, 5.58, (north - half) * 0.5), Vector3(extent, 0.4, north + half))
	_block(stone, Vector3(0, 5.58, (south + half) * 0.5), Vector3(extent, 0.4, half - south))
	_block(stone, Vector3((west - half) * 0.5, 5.58, center.z), Vector3(west + half, 0.4, 45.0))
	_block(stone, Vector3((east + half) * 0.5, 5.58, center.z), Vector3(half - east, 0.4, 45.0))
	# The enclosed furnace rises above the two folded bridge leaves.
	_block(stone, center + Vector3.UP * 18.6, Vector3(64.0, 0.6, 46))
	for side: float in [-1.0, 1.0]:
		_block(stone, center + Vector3(31.80 * side, 11.8, 0), Vector3(0.9, 13.6, 46))
		_block(stone, center + Vector3(0, 11.8, 22.8 * side), Vector3(64, 13.6, 0.9))
		for z: float in [-18.0, 0.0, 18.0]:
			_block(iron, center + Vector3(31.5 * side, 8.9, z), Vector3(1.2, 18.4, 2.3))
		for z: float in [-7.0, 7.0]:
			_block(iron, center + Vector3(31.42 * side, 3.1, z), Vector3(0.8, 5.4, 5.0))
			for slit: float in [-1.1, 0.0, 1.1]:
				_block(vents, center + Vector3(30.98 * side, 3.1, z + slit), Vector3(0.12, 3.0, 0.35))
	for z: float in [-18.0, 0.0, 18.0]:
		_block(iron, center + Vector3(0, 17.9, z), Vector3(63.0, 1.0, 2.3))
	# A basalt pier behind the target leaves its brass face clear from the south.
	var pier := LEVER + Vector3(0.65, -2.8, -0.45)
	_block(stone, pier, Vector3(1.6, 5.6, 1.6))
	_block(iron, pier + Vector3.UP * 2.95, Vector3(2.1, 0.3, 2.1))
	for bank: float in [-1.0, 1.0]:
		for edge: float in [-1.0, 1.0]:
			_block(iron, center + Vector3(5.1 * edge, 0.06, 14.1 * bank), Vector3(1.1, 0.12, 0.8))
			_block(vents, center + Vector3(5.1 * edge, 0.14, 14.1 * bank), Vector3(0.65, 0.06, 0.3))
	world._multimesh("ForgeVaultAndBanks", stone, world._material("forge_ashlar", Color(0.19, 0.17, 0.17)))
	world._multimesh("FoundryIronwork", iron, world._material("forge_black_iron", Color(0.12, 0.105, 0.11)))
	world._multimesh("FurnaceVents", vents, world._material("forge_vents", Color(1.0, 0.39, 0.085)))
