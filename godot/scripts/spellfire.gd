extends RefCounted

# A pair of triangles per bolt. The finite actor palette, counter and staff all
# reuse their materials across encounters. No light, emitters or update nodes.
static var _orbs := {}

static func orb(color: Color) -> QuadMesh:
	if _orbs.has(color):
		return _orbs[color]
	var glow := ShaderMaterial.new()
	glow.shader = preload("res:/" + "/assets/spellfire.gdshader")
	glow.set_shader_parameter("tint",color)
	var surface := QuadMesh.new()
	surface.size = Vector2(0.54,0.54)
	surface.material = glow
	_orbs[color] = surface
	return surface
