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
	# Leave sightlines into the deep furnace beyond the trusses.
	for side: float in [-1.0, 1.0]:
		_block(stone, center + Vector3(31.80 * side, 6.95, 0), Vector3(0.9, 3.4, 46))
		_block(stone, center + Vector3(0, 6.18, 22.8 * side), Vector3(64, 1.6, 0.9))
		_block(iron, center + Vector3(31.80 * side, 15.5, 0), Vector3(1.2, 0.73, 46))
		for x in range(-3,4):
			var chimney := center + Vector3(8.97*x,8.7,22.9*side)
			_block(stone,chimney,Vector3(2.03,6.52,1.36))
			_block(iron,chimney+Vector3.UP*2.88,Vector3(2.72,0.39,1.79))
			_block(vents,chimney-Vector3(0,0,0.7*side),Vector3(0.29,4.27,0.08))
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
