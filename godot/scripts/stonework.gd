extends RefCounted

# Bake ornamental pieces into one coloured batch per parent. Basis scale is local.
var pieces: Array[Transform3D] = []
var tints: Array[Color] = []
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
	var frame := Basis(Vector3.FORWARD, PI * 0.25) * Basis(Vector3.RIGHT, 0.61)
	block(center, Vector3.ONE * radius, color, Basis.from_scale(Vector3(1, height, 1)) * frame)

func bake(parent: Node, title: String) -> MultiMeshInstance3D:
	if pieces.is_empty():
		return null
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		_mat.roughness = 0.92
		_cube = BoxMesh.new()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = _cube
	batch.instance_count = pieces.size()
	for i in range(pieces.size()):
		batch.set_instance_transform(i, pieces[i])
		batch.set_instance_color(i, tints[i])
	var holder := MultiMeshInstance3D.new()
	holder.name = title
	holder.multimesh = batch
	holder.material_override = _mat
	holder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(holder)
	return holder
