extends RefCounted

static var _planes := {}

static func _surface(id: String) -> QuadMesh:
	if _planes.has(id):
		return _planes[id]
	var mesh := QuadMesh.new()
	var paint := ShaderMaterial.new()
	if id == "hearth":
		mesh.size = Vector2(1.53,1.35)
		paint.shader = preload("res:/" + "/assets/pilgrim_fire.gdshader")
	else:
		mesh.size = Vector2(1.86,2.5)
		paint.shader = preload("res:/" + "/assets/way_arch.gdshader")
		paint.set_shader_parameter("lunar",id == "secret_spear")
	mesh.material = paint
	_planes[id] = mesh
	return mesh

static func kindle(brazier: MeshInstance3D) -> void:
	var fire := MeshInstance3D.new()
	fire.mesh = _surface("hearth")
	fire.position.y = 0.825
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.visibility_range_end = 47
	brazier.add_child(fire)

static func road(arch: MeshInstance3D, kind: String, active: bool) -> void:
	arch.mesh = _surface(kind) if active else preload("res:/" + "/scripts/relic_fittings.gd").model(kind)
	arch.position.y = 0.635 if active else 0.0
	arch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
