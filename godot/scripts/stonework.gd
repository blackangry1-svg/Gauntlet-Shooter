extends RefCounted

# Bake ornamental pieces into one coloured batch per parent. Basis scale is local.
var pieces: Array[Transform3D] = []
var tints: Array[Color] = []
var jewels: Array[Transform3D] = []
var colours: Array[Color] = []
static var _crystal: ArrayMesh
static var _mat: StandardMaterial3D
static var _cube: BoxMesh

func block(center: Vector3, size: Vector3, color: Color, rotation := Basis.IDENTITY) -> void:
	pieces.append(Transform3D(rotation * Basis.from_scale(size), center))
	tints.append(color)

func beam(a: Vector3, b: Vector3, width: float, color: Color, depth := 0.0) -> void:
	var d := b - a
	var axis := Vector3.RIGHT if absf(d.normalized().y) > 0.99 else Vector3.UP
	var frame := Basis.looking_at(d, axis)
	block((a + b) * 0.5, Vector3(width, width if depth <= 0.0 else depth, d.length()), color, frame)

func gem(center: Vector3, radius: float, color: Color, height := 1.0) -> void:
	jewels.append(Transform3D(Basis.from_scale(Vector3(radius, radius*height, radius)), center))
	colours.append(color)

static func _jewel() -> ArrayMesh:
	if _crystal == null:
		var geo := SurfaceTool.new()
		geo.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(6):
			var a := Vector3.RIGHT.rotated(Vector3.UP, i*TAU/6.0)*0.67
			var b := Vector3.RIGHT.rotated(Vector3.UP, (i+1)*TAU/6.0)*0.67
			for side: float in [-1.0, 1.0]:
				var point := Vector3.UP*0.83*side
				var face := (a-point).cross(b-point).normalized()*side
				geo.set_normal(face)
				geo.add_vertex(point)
				geo.add_vertex(b if side > 0 else a)
				geo.add_vertex(a if side > 0 else b)
		_crystal = geo.commit()
	return _crystal

func bake(parent: Node, title: String, reach := 0.0) -> MultiMeshInstance3D:
	if pieces.is_empty() and jewels.is_empty():
		return null
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		_mat.roughness = 0.92
		_cube = BoxMesh.new()
	var main := _batch(parent,title,jewels,colours,_jewel()) if pieces.is_empty() else _batch(parent,title,pieces,tints,_cube)
	main.visibility_range_end = reach
	if not pieces.is_empty() and not jewels.is_empty():
		var stones := _batch(main,"CutGems",jewels,colours,_jewel())
		stones.visibility_range_end = reach
	return main

static func _batch(parent: Node, title: String, shapes: Array[Transform3D], palette: Array[Color], source: Mesh) -> MultiMeshInstance3D:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = source
	batch.instance_count = shapes.size()
	for i in range(shapes.size()):
		batch.set_instance_transform(i, shapes[i])
		batch.set_instance_color(i, palette[i])
	var holder := MultiMeshInstance3D.new()
	holder.name = title
	holder.multimesh = batch
	holder.material_override = _mat
	holder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(holder)
	return holder
