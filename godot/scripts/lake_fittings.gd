extends RefCounted

# Each static fitting shares a single vertex-colored mesh across both shores and revisits.
static var _models: Dictionary = {}

static func model(kind: String) -> ArrayMesh:
	if _models.has(kind):
		return _models[kind]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var block := BoxMesh.new()
	var patina := Color("3b8d83")
	var bronze := Color("b38650")
	var iron := Color("474c4b")
	var brass := Color("eed18a")
	var stone := Color("64685f")
	var wheel_face := Basis(Vector3.BACK, PI * 0.5)
	if kind == "dive_station":
		_stamp(surface, _drum(0.44, 0.53, 0.14), Vector3(0, -0.53, 0), Vector3.ONE, stone)
		for side: float in [-1.0, 1.0]:
			_stamp(surface, block, Vector3(0, 0.0, side * 0.36), Vector3(0.11, 0.92, 0.10), patina)
			_stamp(surface, block, Vector3(0, -0.41, side * 0.36), Vector3(0.17, 0.10, 0.16), bronze)
		_stamp(surface, block, Vector3(0, 0.45, 0), Vector3(0.15, 0.11, 0.86), patina)
		_stamp(surface, _drum(0.05, 0.07, 0.17), Vector3(0, 0.32, 0), Vector3.ONE, iron)
		_stamp(surface, _drum(0.10, 0.17, 0.18), Vector3(0, 0.17, 0), Vector3.ONE, bronze)
		_stamp(surface, _drum(0.17, 0.26, 0.21), Vector3(0, -0.025, 0), Vector3.ONE, bronze)
		_stamp(surface, _drum(0.26, 0.285, 0.045), Vector3(0, -0.152, 0), Vector3.ONE, brass)
		_stamp(surface, _drum(0.05, 0.065, 0.13), Vector3(0, -0.22, 0), Vector3.ONE, iron)
	elif kind == "lake_winch":
		_stamp(surface, block, Vector3(-0.13, -0.72, 0), Vector3(0.68, 0.16, 0.98), stone)
		for side: float in [-1.0, 1.0]:
			_stamp(surface, block, Vector3(-0.18, -0.28, side * 0.17), Vector3(0.21, 0.84, 0.14), patina, Basis(Vector3.RIGHT, -side * 0.31))
		_stamp(surface, _drum(0.17, 0.17, 0.50), Vector3(-0.02, 0.12, 0), Vector3.ONE, iron, wheel_face)
		_stamp(surface, _ring(0.405, 0.505), Vector3(0.23, 0.12, 0), Vector3.ONE, bronze, wheel_face)
		for i in range(3):
			_stamp(surface, block, Vector3(0.23, 0.12, 0), Vector3(0.075, 0.90, 0.055), patina, Basis(Vector3.RIGHT, float(i) * PI / 3.0))
		_stamp(surface, _drum(0.105, 0.105, 0.13), Vector3(0.25, 0.12, 0), Vector3.ONE, brass, wheel_face)
		_stamp(surface, _drum(0.058, 0.070, 0.20), Vector3(0.33, 0.35, 0.395), Vector3.ONE, brass, wheel_face)
	else:
		_stamp(surface, _ring(0.14, 0.24), Vector3.UP * 0.2, Vector3.ONE, brass, wheel_face)
		_stamp(surface, block, Vector3(0, -0.11, 0), Vector3(0.11, 0.61, 0.11), brass)
		_stamp(surface, block, Vector3(0, -0.34, 0.10), Vector3(0.11, 0.12, 0.25), bronze)
	var metal := StandardMaterial3D.new()
	metal.vertex_color_use_as_albedo = true
	metal.vertex_color_is_srgb = true
	metal.roughness = 0.76
	if kind == "water_key":
		metal.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.set_material(metal)
	surface.index()
	var result := surface.commit()
	_models[kind] = result
	return result

static func _ring(inner: float, outer: float) -> TorusMesh:
	var ring := TorusMesh.new()
	ring.inner_radius = inner
	ring.outer_radius = outer
	ring.rings = 20
	ring.ring_segments = 6
	return ring

static func _drum(top: float, bottom: float, height_value: float) -> CylinderMesh:
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = height_value
	shape.radial_segments = 12
	shape.rings = 0
	return shape

static func _stamp(surface: SurfaceTool, shape: PrimitiveMesh, center: Vector3, size: Vector3, color: Color, rotation: Basis = Basis.IDENTITY) -> void:
	var arrays := shape.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i: int in arrays[Mesh.ARRAY_INDEX]:
		surface.set_color(color)
		surface.set_normal((rotation * (normals[i] / size)).normalized())
		surface.add_vertex(center + rotation * (vertices[i] * size))
