extends RefCounted

const ROCK := [Color("#6b7c87"), Color("#526874"), Color("#738588"), Color("#445c69"), Color("#3c525e"), Color("#596f75"), Color("#354b5b")]
const SHELF_DEPTHS := [0.0, 0.8, 1.35, 0.25, 2.0, 2.6, 1.1, 3.3, 3.9]
const LEVELS := [0.0, -1.4, -3.4, -5.2, -9.8, -15.0, -21.0, -34.0, -46.0]

static func _noise(seed_value: int) -> float:
	return fposmod(sin(float(seed_value) * 17.13 + 1.7) * 4173.13, 1.0)

static func _triangle(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	var normal := (b - a).cross(c - a).normalized()
	var strength := 0.78 + 0.22 * absf(normal.dot(Vector3(0.61, 0.68, -0.40)))
	var face_color := tint * strength
	face_color.a = 1.0
	mesh.set_color(face_color)
	mesh.add_vertex(a)
	mesh.add_vertex(b)
	mesh.add_vertex(c)

static func _mesh(world: Node, name_value: String, builder: SurfaceTool) -> void:
	var shape := MeshInstance3D.new()
	shape.name = name_value
	shape.mesh = builder.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if name_value == "LowerCloudbanks":
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	shape.material_override = mat
	shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.current_floor_node.add_child(shape)

static func _cliff(mesh: SurfaceTool, edge: Vector3, tangent: Vector3, inward: Vector3, seed_value: int) -> void:
	const COLUMNS := 14
	var above := PackedVector3Array()
	for band: int in range(LEVELS.size()):
		var row := PackedVector3Array()
		for k: int in range(COLUMNS + 1):
			var seed_step := seed_value + k * 37
			var depth := float(LEVELS[band])
			var chip := _noise(seed_step + band * 19)
			var jag := sin(0.65 * k + seed_value * 0.3) * 0.7 + _noise(seed_step) * 0.5
			var reach := float(SHELF_DEPTHS[band]) + 1.45 * chip
			var along := (float(k) / COLUMNS - 0.5) * 63.0
			if band == 0:
				depth = -0.11
				reach = -0.025
			else:
				depth += jag + (chip - 0.5) * minf(absf(depth) * 0.13, 1.75)
				along += sin(float(band) + k) * 0.85
			if k == 0 or k == COLUMNS:
				along = (float(k) / COLUMNS - 0.5) * 63.0
				reach = 0.0
				depth = float(LEVELS[band]) - 0.11
			row.append(edge + tangent * along + Vector3.UP * depth + inward * reach)
		if band > 0:
			for k: int in range(COLUMNS):
				var base: Color = ROCK[(band - 1) % ROCK.size()]
				var tint := base.lerp(Color("#9a9786"), 0.20 * _noise(seed_value + k * 13))
				var shade := 0.84 + 0.27 * _noise(seed_value + k * 37 + band * 3)
				_triangle(mesh, above[k], row[k], above[k + 1], tint * shade)
				_triangle(mesh, row[k], row[k + 1], above[k + 1], tint * (shade * (0.9 + 0.08 * _noise(k + band))))
		above = row

static func _island(mesh: SurfaceTool, center: Vector3, id: int) -> void:
	var rings := [Vector2(3.45, -0.45), Vector2(4.0, -1.15), Vector2(3.6, -2.0), Vector2(4.1, -3.5), Vector2(3.0, -5.4), Vector2(3.15, -7.2), Vector2(2.45, -9.8), Vector2(1.8, -13.5), Vector2(0.35, -17.5)]
	var above := PackedVector3Array()
	for band: int in range(rings.size()):
		var row := PackedVector3Array()
		var size_height: Vector2 = rings[band]
		for k: int in range(9):
			var a := TAU * k / 9.0 + 0.22 * id
			var chip := _noise(id * 23 + k * 17 + band)
			var r := size_height.x * (0.87 + 0.19 * chip)
			var drift := Vector3(0.06 * band * id, 0, -0.08 * band)
			row.append(center + drift + Vector3(cos(a) * r, size_height.y + chip * -0.38, sin(a) * r))
		if band > 0:
			for k: int in range(9):
				var next := (k + 1) % 9
				var tint: Color = ROCK[(band - 1) % ROCK.size()]
				_triangle(mesh, above[k], row[k], above[next], tint * (0.85 + 0.27 * _noise(k * 13 + id)))
				_triangle(mesh, row[k], row[next], above[next], tint * (0.83 + 0.19 * _noise(id * 13 + k)))
		above = row

static func _mist(mesh: SurfaceTool, center: Vector3) -> void:
	var rows: Array[PackedVector3Array] = []
	for z: int in range(11):
		var row := PackedVector3Array()
		for x: int in range(11):
			var wave := sin(x * 1.05 + z * 0.34) + 0.52 * cos(z * 1.17 + x * 0.27)
			row.append(center + Vector3((x - 5) * 8.5, -37.0 + wave * 2.3, (z - 5) * 8.5))
		rows.append(row)
	for z: int in range(10):
		for x: int in range(10):
			var a := rows[z][x]
			var b := rows[z][x + 1]
			var c := rows[z + 1][x]
			var d := rows[z + 1][x + 1]
			var tint := Color("#596e88").lerp(Color("#a5b8c4"), clampf((a.y - center.y + 40.0) / 7.0, 0.0, 1.0))
			_triangle(mesh, a, c, b, tint)
			_triangle(mesh, b, c, d, tint)
	# Feather the high streamers into the lower sea. They share one ordered draw with the sea.
	for k: int in range(16):
		var p := center + Vector3(-28.0 + 53.0 * _noise(k * 13 + 59), -23.0 + 6.0 * _noise(k + 37), -26.0 + 51.0 * _noise(k * 29 + 7))
		var rx := 7.0 + 5.8 * _noise(k + 13)
		var rz := 2.4 + 2.5 * _noise(k + 21)
		var crest := p + Vector3(-1.2, 1.35, 0.45)
		for j: int in range(12):
			var a := TAU * j / 12.0
			var b := TAU * (j + 1) / 12.0
			var l := p + Vector3(cos(a) * rx, 0.4 * sin(a * 2.0), sin(a) * rz)
			var r := p + Vector3(cos(b) * rx, 0.4 * sin(b * 2.0), sin(b) * rz)
			var l_mid := l.lerp(crest, 0.55) + Vector3.UP * 0.28
			var r_mid := r.lerp(crest, 0.55) + Vector3.UP * 0.28
			for vertex: Vector3 in [l, l_mid, r, r, l_mid, r_mid, l_mid, crest, r_mid]:
				var alpha := 0.0 if vertex == l or vertex == r else (0.62 if vertex == crest else 0.33)
				mesh.set_color(Color(0.73, 0.82, 0.86, alpha))
				mesh.add_vertex(vertex)

static func build(world: Node, center: Vector3, platforms: Array[Vector3]) -> void:
	var rock := SurfaceTool.new()
	rock.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: int in range(4):
		var inward := Vector3.RIGHT.rotated(Vector3.UP, side * PI * 0.5)
		var tangent := inward.cross(Vector3.UP)
		_cliff(rock, center - inward * 31.5, tangent, inward, side * 791)
	for i: int in range(platforms.size()):
		_island(rock, platforms[i], i + 1)
	_mesh(world, "BrokenStrata", rock)
	var mist := SurfaceTool.new()
	mist.begin(Mesh.PRIMITIVE_TRIANGLES)
	_mist(mist, center)
	_mesh(world, "LowerCloudbanks", mist)
