extends RefCounted

const Parts = preload("res:/" + "/scripts/lake_fittings.gd")
static var _models: Dictionary = {}

static func vane(returning: bool) -> ArrayMesh:
	if _models.has(returning):
		return _models[returning]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var block := BoxMesh.new()
	var bronze := Color("a78555")
	var iron := Color("283543")
	var enamel := Color("ffc36a") if returning else Color("66e3ed")
	var ivory := Color("e0faf8")
	# A wind harp faces the next landing. Its cut-out crest stays readable in silhouette.
	Parts._stamp(surface, Parts._drum(0.42, 0.51, 0.22), Vector3(0, -0.90, 0), Vector3.ONE, iron)
	Parts._stamp(surface, Parts._drum(0.10, 0.17, 0.97), Vector3(0, -0.34, 0), Vector3.ONE, bronze)
	var upright := Basis(Vector3.RIGHT, PI * 0.5)
	Parts._stamp(surface, Parts._ring(0.37, 0.46), Vector3(0, 0.32, 0), Vector3.ONE, enamel, upright)
	Parts._stamp(surface, block, Vector3(0, 0.30, -0.06), Vector3(0.08, 0.72, 0.09), iron)
	Parts._stamp(surface, block, Vector3(0, 0.69, -0.06), Vector3(0.085, 0.075, 0.91), ivory)
	for side: float in [-1.0, 1.0]:
		var sweep := Basis(Vector3.UP, side * 0.70)
		Parts._stamp(surface, block, Vector3(side * 0.10, 0.69, -0.34), Vector3(0.075, 0.08, 0.31), enamel, sweep)
		Parts._stamp(surface, block, Vector3(side * 0.22, 0.22, 0), Vector3(0.035, 0.52, 0.035), ivory)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.set_material(material)
	surface.index()
	var mesh := surface.commit()
	_models[returning] = mesh
	return mesh

static func walkway(width: float, module_length: float, modules: int) -> ArrayMesh:
	var key := "%s_%s_%s" % [width, module_length, modules]
	if _models.has(key):
		return _models[key]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var block := BoxMesh.new()
	var boards := [Color("846349"), Color("795841"), Color("906c4d"), Color("775740")]
	var rope := Color("c4b289")
	var bronze := Color("946d43")
	for panel: int in range(modules):
		var center_z := (panel + 0.5 - modules * 0.5) * module_length
		var spacing := module_length * 0.25
		for board: int in range(4):
			var z := center_z + (board - 1.5) * spacing
			Parts._stamp(surface, block, Vector3(0, -0.13, z), Vector3(width, 0.26, spacing - 0.028), boards[board])
		for side: float in [-1.0, 1.0]:
			var x := side * (width * 0.5 - 0.20)
			var rim := Vector3(x, -0.25, center_z)
			Parts._stamp(surface, block, rim, Vector3(0.19, 0.34, module_length), bronze)
			var post := Vector3(x, 0.46, center_z - module_length * 0.49)
			Parts._stamp(surface, block, post, Vector3(0.14, 0.92, 0.14), bronze)
			for half: float in [-1.0, 1.0]:
				var cord := Vector3(x, 0.84, center_z + half * module_length * 0.25)
				var dip := Basis(Vector3.RIGHT, -half * atan2(0.15, module_length * 0.5))
				Parts._stamp(surface, block, cord, Vector3(0.085, 0.085, module_length * 0.51), rope, dip)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.92
	surface.set_material(material)
	surface.index()
	var mesh := surface.commit()
	_models[key] = mesh
	return mesh
