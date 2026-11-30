extends RefCounted

const Gorge = preload("res:/" + "/scripts/wind_gorge.gd")
const ROOM := Rect2i(19, 4, 9, 7)
const GAP := Rect2i(20, 4, 7, 7)
const EAST := Vector2i(27, 7)
const WEST := Vector2i(19, 7)
const CENTER := Vector2i(23, 7)
const ROUTE: Array[Vector2i] = [EAST, Vector2i(25, 5), Vector2i(23, 9), Vector2i(21, 5), WEST]
const HEIGHTS: Array[float] = [0.0, 1.4, 2.6, 1.4, 0.0]
const WINCH := Vector3(33.4, 0.85, -72.0)
const PAD_WIDTH := 7.2

static func shape_maze(spec: Dictionary) -> void:
	var rows: Array = spec["grid"]
	for z: int in range(ROOM.position.y, ROOM.end.y):
		var row: String = rows[z]
		var east_wall := "G" if z == EAST.y else "#"
		rows[z] = row.left(ROOM.position.x) + ".".repeat(ROOM.size.x) + east_wall + row.substr(29)
	# Only the keyed eastern throat may lead to the first vane.
	for z: int in [ROOM.position.y - 1, ROOM.end.y]:
		var row: String = rows[z]
		rows[z] = row.left(EAST.x) + "#" + row.substr(EAST.x + 1)
	spec["markers"]["lever"] = [WEST.x, WEST.y]

static func gap_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for z: int in range(GAP.position.y, GAP.end.y):
		for x: int in range(GAP.position.x, GAP.end.x):
			cells.append(Vector2i(x, z))
	return cells

static func bridge_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x: int in range(GAP.position.x, GAP.end.x):
		cells.append(Vector2i(x, CENTER.y))
	return cells

static func pad_cells() -> Array[Vector2i]:
	return [ROUTE[1], ROUTE[2], ROUTE[3]]

static func top(world: Node, i: int) -> Vector3:
	return world.cell_to_world_for_floor(ROUTE[i], 3) + Vector3.UP * HEIGHTS[i]

static func add_features(world: Node, features: Array[Dictionary]) -> void:
	for i: int in range(ROUTE.size() - 1):
		var id := "wind_barrier" if i == 0 else "gust_vane_" + str(i + 1)
		_add_vane(world, features, id, i, i + 1)
		_add_vane(world, features, "gust_return_" + str(i + 1), 4 - i, 3 - i)
	features.append(world._definition(3, "wind_bridge", "wind_bridge", CENTER, "Suspension bridge", Color(0.37, 0.48, 0.55), {"position": world.cell_to_world_for_floor(CENTER, 3), "rotation_y": PI * 0.5, "span": 63.0, "width": 8.8, "flag": "shortcut_open"}))

static func _add_vane(world: Node, features: Array[Dictionary], id: String, start: int, finish: int) -> void:
	var a := top(world, start)
	var b := top(world, finish)
	var direction := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	var position_value := a + direction * 1.55 + Vector3.UP * 1.04
	var label := "Westward gale vane" if finish > start else "Eastward return vane"
	var data := {"position": position_value, "landing": b + Vector3.UP * 0.08, "opens_wind": finish == 4, "rotation_y": atan2(-direction.x, -direction.z)}
	features.append(world._definition(3, id, "gust_vane", ROUTE[start], label, Color(0.65, 0.88, 0.93), data))

static func _block(batch: Array[Transform3D], at: Vector3, size: Vector3) -> void:
	batch.append(Transform3D(Basis.from_scale(size), at))

static func build(world: Node) -> void:
	var center: Vector3 = world.cell_to_world(CENTER)
	var stone: Array[Transform3D] = []
	var limestone: Array[Transform3D] = []
	var copper: Array[Transform3D] = []
	var body := StaticBody3D.new()
	body.name = "WindIslandPhysics"
	body.collision_layer = 1
	body.collision_mask = 0
	world.current_floor_node.add_child(body)
	var platform_centers: Array[Vector3] = []
	for i: int in range(1, ROUTE.size() - 1):
		var pad := top(world, i)
		platform_centers.append(pad)
		var slab := Vector3(PAD_WIDTH, 0.50, PAD_WIDTH)
		world._lake_collider(body, pad - Vector3.UP * 0.25, slab)
		_block(limestone, pad - Vector3.UP * 0.25, slab)
		_block(copper, pad - Vector3.UP * 0.55, Vector3(7.25, 0.14, 7.25))
		for sign_value: float in [-1.0, 1.0]:
			_block(copper, pad + Vector3(3.16 * sign_value, 0.013, 0), Vector3(0.085, 0.028, 6.30))
			_block(copper, pad + Vector3(0, 0.013, 3.16 * sign_value), Vector3(6.30, 0.028, 0.085))
	Gorge.build(world, center, platform_centers)
	# Pairs of broken lookout towers stand beyond the pit's north and south edges.
	for side: float in [-1.0, 1.0]:
		for x_offset: float in [-19.0, 17.0]:
			var at := center + Vector3(x_offset, 0, side * 32.3)
			_block(stone, at + Vector3.UP * 7.0, Vector3(2.0, 14.0, 1.5))
			world._lake_collider(body, at + Vector3.UP * 7.0, Vector3(2.0, 14.0, 1.5))
			_block(limestone, at + Vector3.UP * 12.8, Vector3(3.1, 0.65, 2.4))
			_block(copper, at + Vector3.UP * 14.9, Vector3(0.26, 2.0, 0.26))
	world._multimesh("ChasmBasalt", stone, world._material("chasm_basalt", Color(0.20, 0.28, 0.36)))
	world._multimesh("WindwornPiers", limestone, world._material("wind_limestone", Color(0.55, 0.64, 0.69)))
	world._multimesh("VaneBronzework", copper, world._material("vane_bronze", Color(0.65, 0.43, 0.21)))
	_build_currents(world)
	_build_horizon(world, center)

static func _build_currents(world: Node) -> void:
	var ribbons := SurfaceTool.new()
	ribbons.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(ROUTE.size() - 1):
		var start := top(world, i)
		var end := top(world, i + 1)
		var side := (end - start).cross(Vector3.UP).normalized()
		for j: int in range(16):
			var t0 := float(j) / 16.0
			var t1 := float(j + 1) / 16.0
			var a := start.lerp(end, t0) + Vector3.UP * (0.8 + 4.5 * sin(PI * t0))
			var b := start.lerp(end, t1) + Vector3.UP * (0.8 + 4.5 * sin(PI * t1))
			for transverse: Vector3 in [side * 0.19, Vector3.UP * 0.15]:
				for corner: int in [0, 1, 2, 2, 1, 3]:
					var far_edge := corner >= 2
					var width_side := -1.0 if corner % 2 == 0 else 1.0
					ribbons.set_uv(Vector2(t1 if far_edge else t0, width_side))
					ribbons.add_vertex((b if far_edge else a) + transverse * width_side)
	var stream := MeshInstance3D.new()
	stream.name = "GaleCurrents"
	stream.mesh = ribbons.commit()
	var frost := ShaderMaterial.new()
	frost.shader = preload("res:/" + "/assets/gale_current.gdshader")
	stream.material_override = frost
	stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.current_floor_node.add_child(stream)

static func _build_horizon(world: Node, center: Vector3) -> void:
	var ridge := SurfaceTool.new()
	ridge.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 86
	for band: int in range(2):
		var r := 241.0 + 45.0 * band
		var previous := Vector3.ZERO
		for i: int in range(count + 1):
			var a := TAU * float(i) / count
			var h := 17.0 + 13.0 * band + 12.0 * sin(a * 3.0 + band * 0.5) + 8.0 * sin(a * 8.0 - band) + 4.0 * sin(a * 17.0 + 0.8)
			var peak := center + Vector3(cos(a) * r, h, sin(a) * r)
			if i > 0:
				var foot := Vector3(peak.x, -20.0, peak.z)
				var last_foot := Vector3(previous.x, -20.0, previous.z)
				for vertex: Vector3 in [last_foot, previous, peak, last_foot, peak, foot]:
					ridge.set_color(Color("#65778d") if band == 0 else Color("#93a3b4"))
					ridge.add_vertex(vertex)
			previous = peak
	var mountain := MeshInstance3D.new()
	mountain.name = "DistantWindPeaks"
	mountain.mesh = ridge.commit()
	var haze := StandardMaterial3D.new()
	haze.vertex_color_use_as_albedo = true
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.cull_mode = BaseMaterial3D.CULL_DISABLED
	mountain.material_override = haze
	mountain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.current_floor_node.add_child(mountain)
