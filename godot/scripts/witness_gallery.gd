extends RefCounted

const Shop = preload("res:/" + "/scripts/stonework.gd")
const NIGHT := Color("151229")
const SLATE := Color("322949")
const BRASS := Color("9d6640")
const GILT := Color("edbf70")
const PEARL := Color("fcf3d1")
const SILVER := Color("8ddcf4")
const AMETHYST := Color("9955e3")
const STARS := Color("b99cff")

static func road(body: StaticBody3D, pieces: Array[Transform3D], anchored: bool) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res:/" + "/assets/silver_script.gdshader")
	mat.set_shader_parameter("anchored", anchored)
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.mesh = BoxMesh.new()
	mesh.instance_count = pieces.size()
	for i in range(pieces.size()):
		mesh.set_instance_transform(i, pieces[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(node)

static func build(world: Node, islands: Array[Transform3D]) -> Node3D:
	var room := Shop.new()
	var beacon := Shop.new()
	var parent: Node3D = world.current_floor_node
	var focus := Vector3(45, 16.5, 72)
	for tr in islands:
		var center := tr.origin + Vector3.UP * 0.16
		_island(room, center)
		beacon.gem(center + Vector3.UP * 2.65, 0.34, STARS, 1.55)
	_orrery(world, room, focus)
	for x in range(0, 11):
		for side in [-1, 1]:
			var base := Vector3(float(x * 9), 0, 72.0 + float(side * 45))
			_tower(room, base, 7.0 + absf(float(x - 5)) * 1.6 + float(x % 2) * 4.0, float(-side))
			if x < 10:
				_arch(room, base + Vector3(4.5, 5.8, 0))
	# Closed stacks extend down into the void. The north stair joins the east bank.
	for x in range(0, 11):
		var cx := float(x * 9)
		room.block(Vector3(cx, -14, 31.9), Vector3(9, 27.94, 2), NIGHT)
		room.block(Vector3(cx, -14, 112.25), Vector3(9, 27.94, 1), SLATE)
	for side in [-1, 1]:
		var dx := 45.0 + 45.0 * float(side)
		room.block(Vector3(dx, -11.7, 72), Vector3(9, 23.1, 81), NIGHT)
		room.block(Vector3(dx, -0.42, 72), Vector3(9, 0.44, 81), BRASS)
		for i in range(5):
			var toe := Vector3(dx, 0, 36 + 18 * i)
			_pier(room, toe + Vector3(float(-side * 4), -0.08, 3.85), i)
			_pier(room, toe + Vector3(float(-side * 4), -0.08, -3.85), i + 1)
		var gate := Vector3(dx, 0, 54)
		for s in [-1, 1]:
			var foot := gate + Vector3(float(-side) * 3.4, 0.0, float(s) * 3.6)
			_lamp(room, foot, SILVER if side < 0 else GILT)
	for x in [72.0, 81.0]:
		room.block(Vector3(x, -9.06, 36), Vector3(9, 17.9, 9), SLATE)
	# The nearest two mouths are readable even when the floor is invisible.
	for x in [4.42, 85.58]:
		beacon.gem(Vector3(x, 0.54, 54), 0.27, PEARL, 1.35)
		for s in [-1, 1]:
			room.beam(Vector3(x, 0.04, 54), Vector3(x + signf(45.0-x) * -2.4, 0.04, 54.0 + s * 1.5), 0.11, SILVER)
	var court := Shop.new()
	_throne(court, world.cell_to_world(Vector2i(13, 11)))
	court.bake(parent, "GlassThrone", 94.0)
	room.bake(parent, "RoyalArchive", 102.0)
	return beacon.bake(parent, "DormantStars", 102.0)

static func _pier(room: RefCounted, foot: Vector3, index: int) -> void:
	var color := SLATE if index % 2 == 0 else NIGHT
	room.block(foot + Vector3.DOWN * 10.5, Vector3(0.92, 21, 1.15), color)
	room.block(foot + Vector3.DOWN * 1.4, Vector3(1.15, 0.3, 1.6), GILT)
	room.gem(foot + Vector3.DOWN * 3.2, 0.56, STARS, 2.0)

static func _island(room: RefCounted, center: Vector3) -> void:
	room.block(center + Vector3.DOWN * 0.54, Vector3(9.0, 0.96, 9.0), SLATE)
	room.block(center + Vector3.DOWN * 0.32, Vector3(9.04, 0.16, 9.04), BRASS)
	room.block(center + Vector3.DOWN * 1.75, Vector3(7.7, 1.53, 7.7), NIGHT)
	room.block(center + Vector3.DOWN * 2.65, Vector3(5.5, 0.3, 5.5), GILT)
	room.gem(center + Vector3.DOWN * 4.4, 3.0, SLATE, 1.5)
	room.gem(center + Vector3.DOWN * 7.2, 0.88, STARS, 2.25)
	room.block(center + Vector3.DOWN * 0.055, Vector3(9.0, 0.11, 9.0), Color("252140"))
	for i in range(4):
		var rot := Basis(Vector3.UP, i * PI * 0.5)
		room.block(center + rot * Vector3(0, 0.008, 4.22), Vector3(8.56, 0.016, 0.09), GILT, rot)
		room.block(center + rot * Vector3(0, 0.009, 4.02), Vector3(8.12, 0.018, 0.055), BRASS, rot)
		room.block(center + rot * Vector3(0, 0.004, 2.53), Vector3(5.1, 0.008, 0.06), BRASS, rot)
		var pivot := center + rot * Vector3(3.55, 0.013, 3.55)
		room.block(pivot, Vector3(0.54, 0.02, 0.54), GILT, Basis(Vector3.UP, PI*0.25))
		room.block(pivot + Vector3.UP * 0.022, Vector3(0.25, 0.025, 0.25), AMETHYST)
		room.beam(center + rot * Vector3(2.3, 0.016, 0), center + rot * Vector3(0, 0.016, 2.3), 0.04, SILVER)

static func _lamp(room: RefCounted, foot: Vector3, flame: Color) -> void:
	room.block(foot + Vector3.UP * 0.63, Vector3(0.65, 1.26, 0.65), SLATE)
	for height in [0.18, 1.25]:
		room.block(foot + Vector3.UP * height, Vector3(0.82, 0.13, 0.82), BRASS)
	room.gem(foot + Vector3.UP * 2.03, 0.37, flame, 1.73)
	room.gem(foot + Vector3.UP * 2.79, 0.109, PEARL)
	for corner in range(4):
		var side := Vector3.RIGHT.rotated(Vector3.UP, PI*0.25 + corner*PI*0.5)
		var base := foot + Vector3.UP * 1.28 + side*0.39
		var tip := foot + Vector3.UP * 2.44 + side*0.32
		room.beam(base,tip,0.043,GILT)
		room.beam(tip,foot + Vector3.UP*2.68,0.038,BRASS)
		room.gem(tip,0.072,PEARL)
		room.beam(foot+side*0.45,base,0.07,BRASS)


static func _tower(room: RefCounted, foot: Vector3, h: float, face: float) -> void:
	var center := foot + Vector3.UP * 5.4
	room.block(center + Vector3.UP * h * 0.5, Vector3(3.4, h, 4.8), NIGHT)
	room.block(center + Vector3(0, h*0.5, face*2.4), Vector3(2.55, h, 0.25), SLATE)
	for side in [-1.0, 1.0]:
		room.block(center + Vector3(side*1.54, h*0.5, face*2.6), Vector3(0.36, h, 0.65), Color("534369"))
		room.block(center + Vector3(side*0.72, h*0.53, face*2.56), Vector3(0.17, h*0.68, 0.16), AMETHYST)
		room.block(center + Vector3(side*0.72, h*0.53, face*2.65), Vector3(0.06, h*0.62, 0.1), PEARL)
	for t in [0.03, 0.92, 1.0]:
		room.block(center + Vector3.UP * h * t, Vector3(4.2, 0.23, 5.6), BRASS)
	room.gem(center + Vector3(0, h*0.64, face*2.74), 0.75, GILT, 1.4)
	room.gem(center + Vector3(0, h*0.64, face*2.98), 0.45, STARS, 1.4)
	room.gem(center + Vector3.UP * (h+0.9), 2.1, NIGHT, 2.1)
	room.gem(center + Vector3.UP * (h+5.1), 0.57, GILT, 2.3)

static func _arch(room: RefCounted, origin: Vector3) -> void:
	for side in [-1.0, 1.0]:
		var start := origin + Vector3(2.9*side, 0, 0)
		var corner := origin + Vector3(2.32*side, 3.65, 0)
		var peak := origin + Vector3(0, 6.15, 0)
		for offset in [Vector3.ZERO, Vector3.DOWN * 0.48]:
			var width := 0.87 if offset == Vector3.ZERO else 0.14
			var ink := SLATE if offset == Vector3.ZERO else BRASS
			room.beam(start+offset, corner+offset, width, ink)
			room.beam(corner+offset, peak+offset, width, ink)
	room.beam(origin + Vector3.UP * 5.85, origin + Vector3.UP * 4.38, 0.065, GILT)
	room.gem(origin + Vector3.UP * 3.97, 0.42, STARS, 1.7)

static func _orrery(world: Node, room: RefCounted, center: Vector3) -> void:
	var globe := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 4.45
	sphere.height = 8.9
	sphere.radial_segments = 32
	sphere.rings = 16
	globe.name = "CelestialGlobe"
	globe.position = center
	globe.mesh = sphere
	globe.visibility_range_end = 102.0
	var sky := ShaderMaterial.new()
	sky.shader = preload("res:/" + "/assets/astral_orb.gdshader")
	globe.material_override = sky
	world.current_floor_node.add_child(globe)
	for i in range(5):
		var ring := MeshInstance3D.new()
		var loop := TorusMesh.new()
		loop.outer_radius = 5.65 + i * 0.94
		loop.inner_radius = loop.outer_radius - (0.14 if i % 2 else 0.36)
		loop.rings = 64
		loop.ring_segments = 6
		ring.mesh = loop
		ring.visibility_range_end = 102.0
		ring.material_override = world._material("orrery" + str(i%2), GILT if i % 2 == 0 else PEARL)
		ring.rotation = Vector3(i*0.42, i*0.53, 0.26 + i*0.54)
		globe.add_child(ring)
		for j in range(16):
			var angle := j * PI / 8
			var spoke: Vector3 = ring.basis * Vector3(cos(angle), 0, sin(angle))
			var point: Vector3 = center + spoke * loop.outer_radius
			room.beam(point, point + spoke * (0.65 if j%4 == 0 else 0.31), 0.1, BRASS)
			if j%4 == 0:
				room.gem(point + spoke * 0.73, 0.43, PEARL)
	room.beam(center + Vector3.UP * 12, center + Vector3.DOWN * 11, 0.21, GILT)
	for offset in [-11.3, 11.3]:
		room.gem(center + Vector3.UP * offset, 0.74, STARS, 1.6)

static func _throne(room: RefCounted, center: Vector3) -> void:
	# Behind the north piers. The ground between them stays clear for combat.
	var crown := center + Vector3(0, 5.6, -22.55)
	for i in range(-3, 4):
		var h := 12.0 - absf(i) * 2.0
		if i == 1 or i == -2:
			h *= 0.47
		var bottom := crown + Vector3(float(i)*1.87, 0, 0)
		room.block(bottom + Vector3.UP * h * 0.5, Vector3(1.7,h,2.45), SLATE)
		room.block(bottom + Vector3(0,h*0.5,1.27), Vector3(0.21,h,0.23), GILT)
		room.gem(bottom + Vector3.UP * h, 1.2, STARS, 1.6)
