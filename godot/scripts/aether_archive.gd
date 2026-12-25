extends RefCounted

# The source maze stays immutable. This overlay reserves the air before placing any actors.
const Maze = preload("res:/" + "/scripts/adventure_maze.gd")
const Gallery = preload("res:/" + "/scripts/witness_gallery.gd")
const ROOM := Rect2i(15, 19, 11, 9)
const WEST := Vector2i(15, 21)
const EAST := Vector2i(25, 21)
const KEY := Vector2i(19, 25)
const PAGE := Vector2i(23, 27)
const DOORS := [Vector2i(6, 23), Vector2i(8, 23)]
const ISLANDS := [Vector2i(17, 21), Vector2i(17, 25), KEY, Vector2i(21, 25), Vector2i(21, 23), Vector2i(23, 23), Vector2i(23, 21), Vector2i(21, 27), PAGE]
const ACROSS := [Vector2i(16, 21), Vector2i(18, 25), Vector2i(20, 25), Vector2i(22, 23), Vector2i(24, 21), Vector2i(22, 27)]
const ALONG := [Vector2i(17, 22), Vector2i(17, 23), Vector2i(17, 24), Vector2i(21, 24), Vector2i(23, 22), Vector2i(21, 26)]
const WIDTH := 4.8
const BRIDGE_Y := 21
const TRIAL_SPAWN := Vector2i(5, 23)
const NEED_STONE := "Stand on solid stone to close your Sight."
const NEED_SIGHT := "Defeat the Roc to awaken Aether Sight."

var lit := false
var bound := false
var recovery := WEST
var _revealed: StaticBody3D
var _permanent: StaticBody3D
var _signal: Node3D
var _cached_air: Array[Vector2i] = []

static func shape_maze(spec: Dictionary) -> void:
	var rows: Array = spec.grid
	for y in range(ROOM.position.y, ROOM.end.y):
		rows[y] = rows[y].left(ROOM.position.x) + ".".repeat(ROOM.size.x) + rows[y].substr(ROOM.end.x)
	# Seal old perimeter joins. The only way to the north stair is the eastern shore.
	for cell: Vector2i in [Vector2i(19, 18), Vector2i(26, 19), Vector2i(25, 28)]:
		_set_cell(rows, cell, "#")
	for cell: Vector2i in DOORS:
		_set_cell(rows, cell, ".")
	# Four piers split the throne room into lanes for cover. Link its east aisle to the archives.
	for z in range(9, 14):
		for x in range(11, 16):
			_set_cell(rows, Vector2i(x, z), "#" if x % 2 == 0 and z % 2 == 0 else ".")
	for cell: Vector2i in [Vector2i(16, 11), Vector2i(18, 5)]:
		_set_cell(rows, cell, ".")
	spec.markers.landmarks = [[3, 19], [15, 21], [13, 11]]

static func _set_cell(rows: Array, cell: Vector2i, value: String) -> void:
	rows[cell.y] = rows[cell.y].left(cell.x) + value + rows[cell.y].substr(cell.x + 1)

static func add_features(world: Node, result: Array[Dictionary]) -> void:
	for i in range(DOORS.size()):
		var cell: Vector2i = DOORS[i]
		var origin: Vector3 = world.cell_to_world_for_floor(cell, 4)
		result.append(world._definition(4, "arcane_barrier" if i == 0 else "archive_screen", "arcane_gate", cell, "Veiled stacks", Color("67518d"), {"flag": "arcane_open", "position": origin + Vector3.UP * 2.7, "size": Vector3(8.96, 5.4, 0.62), "rotation_y": PI * 0.5}))
	var dais: Vector3 = world.cell_to_world_for_floor(EAST, 4)
	result.append(world._definition(4, "witness_lock", "witness_lock", EAST, "Bind the star road", Color("fac86b"), {"flag": "archive_bound", "position": dais + Vector3(1.55, 0.96, -0.65), "size": Vector3(1.45, 2.1, 1.45)}))
	result.append(world._definition(4, "lost_page", "lost_page", PAGE, "The last page", Color("fff5c7"), {"flag": "lost_page", "position": world.cell_to_world_for_floor(PAGE, 4) + Vector3.UP * 1.05}))
	var exit_cell := Vector2i(19, 1)
	result.append(world._definition(4, "crown", "crown", exit_cell, "The first light", Color("fff5c7"), {"flag": "dawn", "position": world.cell_to_world_for_floor(exit_cell, 4) + Vector3.UP * 1.1, "size": Vector3(1.6, 2.2, 1.6)}))

static func is_air(cell: Vector2i) -> bool:
	return ROOM.has_point(cell) and cell.x > WEST.x and cell.x < EAST.x and not (cell.y == 19 and cell.x >= 23)

func air_cells() -> Array[Vector2i]:
	if _cached_air.is_empty():
		for z in range(ROOM.position.y, ROOM.end.y):
			for x in range(WEST.x + 1, EAST.x):
				var cell := Vector2i(x, z)
				if is_air(cell):
					_cached_air.append(cell)
	return _cached_air

func dry(cell: Vector2i) -> bool:
	return not is_air(cell) or cell in ISLANDS or (bound and cell.y == BRIDGE_Y)

func traversable(cell: Vector2i) -> bool:
	return dry(cell) or (lit and (cell in ACROSS or cell in ALONG))

func mark_blocked(blocked: Dictionary) -> void:
	for cell in air_cells():
		if not traversable(cell):
			blocked[Maze.cell_key(cell)] = true
	if not lit and not bound:
		for cell: Vector2i in DOORS:
			blocked[Maze.cell_key(cell)] = true

func chart() -> Dictionary:
	var crossings: Array = []
	if lit:
		crossings.append_array(ACROSS)
		crossings.append_array(ALONG)
	var anchored: Array[Vector2i] = []
	if bound:
		for x in range(WEST.x + 1, EAST.x):
			anchored.append(Vector2i(x, BRIDGE_Y))
	return {"void": air_cells().duplicate(), "islands": ISLANDS.duplicate(), "revealed": crossings, "anchored": anchored, "veils": [] if lit or bound else DOORS.duplicate()}

func build(world: Node) -> void:
	_revealed = _body(world, "SilverScript")
	_permanent = _body(world, "TheKingsRoad")
	var islands := _body(world, "ArchiveIslands")
	var narrow: Array[Transform3D] = []
	var broad: Array[Transform3D] = []
	var stone: Array[Transform3D] = []
	for cell: Vector2i in ISLANDS:
		_slab(islands, stone, world.cell_to_world(cell), 9.0, 9.0)
	for cell: Vector2i in ACROSS:
		_slab(_revealed, narrow, world.cell_to_world(cell), 9.0, WIDTH)
	for cell: Vector2i in ALONG:
		_slab(_revealed, narrow, world.cell_to_world(cell), WIDTH, 9.0)
	# One uninterrupted collider. The gold facing sits just above the silver inlay.
	var center: Vector3 = world.cell_to_world(Vector2i(20, BRIDGE_Y))
	_slab(_permanent, broad, center + Vector3.UP * 0.04, 81.0, 8.96)
	# These small inlays teach the pattern on solid ground and warm the same material.
	var sills: Array[Transform3D] = []
	for door: Vector2i in DOORS:
		var centerline: Vector3 = world.cell_to_world(door) + Vector3.UP * 0.004
		sills.append(Transform3D(Basis.from_scale(Vector3(4.52, 0.02, 2.26)), centerline))
	Gallery.road(islands, sills, false)
	Gallery.road(_revealed, narrow, false)
	Gallery.road(_permanent, broad, true)
	_signal = Gallery.build(world, stone)
	refresh(world)

static func _body(world: Node, title: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = title
	body.collision_layer = 1
	body.collision_mask = 0
	world.current_floor_node.add_child(body)
	return body

static func _slab(body: StaticBody3D, batch: Array[Transform3D], top: Vector3, width: float, depth: float) -> void:
	var size := Vector3(width, 0.32, depth)
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = top + Vector3.DOWN * 0.16
	body.add_child(collision)
	batch.append(Transform3D(Basis.IDENTITY.scaled(size), collision.position))

func refresh(world: Node) -> void:
	bound = world.state != null and world.state.has_flag(4, "archive_bound")
	if not is_instance_valid(_revealed):
		return
	_revealed.visible = lit
	_revealed.collision_layer = 1 if lit else 0
	_permanent.visible = bound
	_permanent.collision_layer = 1 if bound else 0
	_signal.visible = not lit and not bound

func toggle(world: Node, player: Node) -> void:
	if world.state == null or not world.state.has_item("aether_sight"):
		world.notify(NEED_SIGHT)
		return
	var cell: Vector2i = world.world_to_cell(player.global_position)
	if lit and (not dry(cell) or (not bound and cell in DOORS)):
		world.notify(NEED_STONE)
		return
	lit = not lit
	if lit and not world.state.has_flag(4, "arcane_open"):
		# The first use refreshes the floor synchronously through progression_changed.
		world.state.set_flag(4, "arcane_open")
	else:
		world.refresh_features()
	# The chart, status eye and objective confirm the change without covering the crossing.
	world.chart_changed.emit()

func watch(world: Node, player: CharacterBody3D, cell: Vector2i) -> void:
	if player.global_position.y < -4.0:
		player.global_position = world.cell_to_world(recovery) + Vector3.UP * 0.08
		player.velocity = Vector3.ZERO
		world.notify("The stars return you to your last landing.")
	elif player.is_on_floor() and player.global_position.y >= -0.1 and dry(cell):
		recovery = cell
