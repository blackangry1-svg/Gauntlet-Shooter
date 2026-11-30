extends RefCounted

const Parts = preload("res:/" + "/scripts/lake_fittings.gd")
const IRON := Color("393d40")
const STEEL := Color("676566")
const BRASS := Color("dcad50")
const COPPER := Color("a95a35")
const IVORY := Color("fff1bf")
static var _cache: Dictionary = {}

static func model(kind: String) -> ArrayMesh:
	if _cache.has(kind):
		return _cache[kind]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var block := BoxMesh.new()
	var face := Basis(Vector3.RIGHT, PI * 0.5)
	if kind == "bridge_lever":
		Parts._stamp(surface, block, Vector3(0, -0.54, -0.16), Vector3(0.25, 2.6, 0.28), STEEL)
		Parts._stamp(surface, Parts._drum(0.96, 0.96, 0.28), Vector3.ZERO, Vector3.ONE, Color("101a21"), face)
		Parts._stamp(surface, Parts._ring(0.64, 0.91), Vector3(0, 0, 0.15), Vector3.ONE, IVORY, face)
		Parts._stamp(surface, Parts._drum(0.45, 0.45, 0.12), Vector3(0, 0, 0.15), Vector3.ONE, COPPER, face)
		Parts._stamp(surface, block, Vector3(0, 0, 0.24), Vector3(0.44, 0.44, 0.10), IVORY, Basis(Vector3.BACK, PI * 0.25))
	elif kind == "fire_winch":
		Parts._stamp(surface, block, Vector3(0, -0.76, 0), Vector3(1.24, 0.18, 1.14), IRON)
		for side: float in [-1.0, 1.0]:
			Parts._stamp(surface, block, Vector3(side * 0.30, -0.22, 0), Vector3(0.17, 1.04, 0.42), STEEL)
		Parts._stamp(surface, Parts._drum(0.26, 0.26, 0.90), Vector3(0, 0.21, 0), Vector3.ONE, COPPER, face)
		Parts._stamp(surface, Parts._ring(0.49, 0.63), Vector3(0, 0.21, 0.51), Vector3.ONE, BRASS, face)
		for spoke: int in range(4):
			Parts._stamp(surface, block, Vector3(0, 0.21, 0.51), Vector3(0.09, 1.07, 0.08), STEEL, Basis(Vector3.BACK, spoke * PI * 0.25))
		Parts._stamp(surface, Parts._drum(0.11, 0.11, 0.30), Vector3(0.38, 0.57, 0.65), Vector3.ONE, COPPER, face)
	else:
		Parts._stamp(surface, block, Vector3(0, -0.40, 0), Vector3(0.97, 0.64, 0.49), IRON)
		Parts._stamp(surface, block, Vector3(0, -0.13, 0), Vector3(1.02, 0.12, 0.54), COPPER)
		for i in range(3):
			var shaft := Vector3((i - 1) * 0.26, 0.22, 0)
			Parts._stamp(surface, block, shaft, Vector3(0.045, 0.92, 0.045), BRASS)
			Parts._stamp(surface, block, shaft + Vector3.UP * 0.30, Vector3(0.14, 0.21, 0.055), IVORY, Basis(Vector3.BACK, 0.25))
	return _finish(kind, surface, kind == "bridge_lever")

static func deck(width: float, length: float) -> ArrayMesh:
	var key := "deck_%s_%s" % [width, length]
	if _cache.has(key):
		return _cache[key]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var block := BoxMesh.new()
	var black_iron := Color("18232a")
	var scale_plate := Color("38444c")
	var tempered := Color("688283")
	Parts._stamp(surface, block, Vector3(0, -0.27, 0), Vector3(width, 0.49, length), black_iron)
	var rows := maxi(1, roundi(length / 1.5))
	var pitch := length / rows
	for i in range(rows):
		var z: float = (i + 0.5) * pitch - length * 0.5
		Parts._stamp(surface, block, Vector3(0, -0.025, z), Vector3(width - 0.40, 0.05, pitch - 0.09), scale_plate if i % 2 == 0 else Color("293941"))
	var bays := maxi(1, roundi(length / 4.5))
	var bay_length := length / bays
	for i in range(bays):
		var z: float = (i + 0.5) * bay_length - length * 0.5
		for side: float in [-1.0, 1.0]:
			var a := Vector3(side * (width * 0.5 - 0.47), 0.018, z - bay_length * 0.36)
			var b := Vector3(0, 0.018, z + bay_length * 0.26)
			var join := Basis(Vector3.UP, atan2(b.x - a.x, b.z - a.z))
			Parts._stamp(surface, block, (a + b) * 0.5, Vector3(0.24, 0.032, a.distance_to(b)), tempered, join)
			var post := Vector3(side * (width * 0.5 - 0.20), 0.43, z)
			Parts._stamp(surface, block, post, Vector3(0.21, 0.91, 0.24), black_iron)
			Parts._stamp(surface, block, post + Vector3.UP * 0.45, Vector3(0.31, 0.13, 0.34), BRASS)
	for side: float in [-1.0, 1.0]:
		var rail_x := side * (width * 0.5 - 0.20)
		Parts._stamp(surface, block, Vector3(rail_x, 0.012, 0), Vector3(0.26, 0.032, length), COPPER)
		Parts._stamp(surface, block, Vector3(rail_x, 0.77, 0), Vector3(0.16, 0.17, length - 0.30), tempered)
		Parts._stamp(surface, block, Vector3(side * (width * 0.5 - 0.52), -0.55, 0), Vector3(0.32, 0.55, length), COPPER)
	return _finish(key, surface, false)

static func _finish(key: String, surface: SurfaceTool, unshaded: bool) -> ArrayMesh:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.8
	if unshaded:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.set_material(material)
	surface.index()
	var mesh := surface.commit()
	_cache[key] = mesh
	return mesh
