extends RefCounted

const Fittings = preload("res:/" + "/scripts/relic_fittings.gd")
const Stonework = preload("res:/" + "/scripts/stonework.gd")
const COURTS := [Rect2i(1, 23, 5, 5), Rect2i(25, 23, 5, 5), Rect2i(17, 1, 5, 5), Rect2i(7, 5, 5, 5), Rect2i(11, 9, 5, 5)]
const TITLES := ["The Hartwood Ring", "Choir of the Drowned", "The Cinder Altar", "Court of Seven Winds", "The Broken Throne"]
const GROUND := [Color("204331"), Color("153844"), Color("432126"), Color("34445f"), Color("271b3b")]
const CRESTS := [Color("94d75d"), Color("56d7ec"), Color("ff7f31"), Color("bcefff"), Color("c690ff")]
const OPENINGS := [
	[Vector2i(4, 23), Vector2i(2, 25), Vector2i(4, 25), Vector2i(2, 27)],
	[Vector2i(26, 23), Vector2i(25, 24), Vector2i(28, 25), Vector2i(26, 27), Vector2i(28, 27)],
	[Vector2i(18, 3), Vector2i(20, 3), Vector2i(17, 4), Vector2i(18, 5)],
	[Vector2i(9, 6), Vector2i(8, 7), Vector2i(9, 8), Vector2i(11, 8)],
	[] # The archive already includes the four northern piers.
]
const BRONZE := Color("87623f")
const GOLD := Color("e8b969")
const DARK := Color("252233")
const LIGHT := Color("fff3b1")

static func open_lanes(spec: Dictionary, index: int) -> void:
	# Keep item placements on their historic branches. Only remove stone in the guardian sector.
	for cell: Vector2i in OPENINGS[index]:
		var row: String = spec.grid[cell.y]
		assert(row[cell.x] == "#")
		spec.grid[cell.y] = row.left(cell.x) + "." + row.substr(cell.x+1)
	spec["court"] = COURTS[index]
	spec["court_name"] = TITLES[index]

static func dress(world: Node) -> void:
	var index: int = world.current_floor
	var parent: Node3D = world.current_floor_node
	var chamber: Rect2i = COURTS[index]
	var center: Vector3 = world.cell_to_world(chamber.position + Vector2i(2,2))
	var columns := Stonework.new()
	var bells: Array[Transform3D] = []
	for x in [-1, 1]:
		for y in [-1, 1]:
			var base := center + Vector3(x*9, 0, y*9)
			_pier(columns,base,index,Vector3(x,0,y))
			if index == 1:
				bells.append(Transform3D(Basis.from_scale(Vector3.ONE*5.75),base+Vector3.UP*9.86))
	if not bells.is_empty():
		world._multimesh("SuspendedBells",bells,null)
		var tower := parent.get_node("SuspendedBells") as MultiMeshInstance3D
		tower.multimesh.mesh = Fittings.model("warden_bell")
		tower.visibility_range_end = 92.0
	columns.bake(parent,"GuardianPiers",92.0)
	var mosaic := MeshInstance3D.new()
	mosaic.name = "CourtPaving"
	var paving := PlaneMesh.new()
	paving.size = Vector2(44.94,44.94)
	var stone := ShaderMaterial.new()
	stone.shader = preload("res:/" + "/assets/court_stone.gdshader")
	stone.set_shader_parameter("stone_tiles",load("res:/" + "/assets/textures/floor.jpg"))
	stone.set_shader_parameter("ink",GROUND[index])
	stone.set_shader_parameter("accent",CRESTS[index])
	stone.set_shader_parameter("court",index)
	mosaic.mesh = paving
	mosaic.material_override = stone
	mosaic.position = center + Vector3.UP*0.012
	mosaic.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mosaic.visibility_range_end = 82
	parent.add_child(mosaic)

static func _pier(s: RefCounted, p: Vector3, stage: int, corner: Vector3) -> void:
	var light: Color = CRESTS[stage]
	var ink: Color = GROUND[stage]
	# Match the solid 9 m piers. Trim is flush with the edges of the playable aisles.
	for level: float in [0.25,4.78,5.4]:
		s.block(p+Vector3.UP*level,Vector3(9.07,0.25,9.07),BRONZE)
		s.block(p+Vector3.UP*(level+0.18),Vector3(9.095,0.09,9.095),GOLD)
	for k in range(4):
		var n := Vector3.FORWARD.rotated(Vector3.UP, k*PI*0.5)
		var side := Vector3.RIGHT.rotated(Vector3.UP,k*PI*0.5)
		var rot := Basis(Vector3.UP,k*PI*0.5)
		var front := p + n*4.518
		for dx in [-4.09,4.09]:
			s.block(front + side*dx + Vector3.UP*2.66,Vector3(0.23,4.53,0.11),BRONZE,rot)
			s.block(front + side*dx + Vector3.UP*2.66+n*0.06,Vector3(0.08,4.12,0.025),GOLD,rot)
		var seal := front + Vector3.UP*3.02
		s.block(seal,Vector3(2.01,3.19,0.075),ink,rot)
		for sign_value: int in [-1,1]:
			var tip := seal + n*0.058 + side*sign_value*0.87
			s.beam(tip+Vector3.UP*1.59,tip-Vector3.UP*1.48,0.065,BRONZE)
			s.beam(tip-Vector3.UP*1.48,seal-Vector3.UP*0.93+n*0.058,0.07,GOLD)
			s.beam(seal+Vector3.UP*1.04+n*0.06,seal+side*sign_value*0.65+n*0.06,0.061,GOLD)
			s.beam(seal+side*sign_value*0.65+n*0.06,seal-Vector3.UP*0.81+n*0.06,0.061,GOLD)
		s.gem(seal+n*0.135,0.41,light,1.75)
		for x in range(-2,3):
			s.gem(front+side*(x*1.73)+Vector3.UP*5.15,0.13,light)
	var root := p + Vector3.UP*5.59
	s.block(root,Vector3(8.9,0.42,8.9),DARK)
	match stage:
		0: _oak(s,root,corner)
		1: _belfry(s,root,light)
		2: _kiln(s,root,light)
		3: _sails(s,root,light,corner)
		4: _glass(s,root,light)

static func _oak(s: RefCounted, base: Vector3, corner: Vector3) -> void:
	var trunk := base + corner*0.73
	s.beam(base,trunk + Vector3.UP*9.2,2.46,Color("583829"))
	for i in range(9):
		var d := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/9.0)
		var fork := trunk + Vector3.UP*(5.8+i%4)
		var branch := fork + d*(4.29+i%3*0.85) + Vector3.UP*(1.73+i%2*1.92)
		s.beam(fork-Vector3.UP*2.42,branch,0.54,Color("593221"))
		s.gem(branch,4.81,Color("496d37") if i%2 else Color("344f31"),0.67)
		s.gem(branch+Vector3.UP*1.31,3.67,Color("6a8639"),0.76)
		for side: int in [-1,1]:
			var tip := branch + d*2.04 + Vector3.RIGHT*side
			s.beam(tip,tip-Vector3.UP*(3.0+i%4),0.133,Color("426331"))
			s.gem(tip-Vector3.UP*(2.7+i%4),0.31,Color("bacc56"),1.58)
	s.gem(trunk+Vector3.UP*11.1,7.7,Color("527038"),0.7)

static func _belfry(s: RefCounted, p: Vector3, tone: Color) -> void:
	for n in [Vector3(-1,0,-1),Vector3(1,0,-1),Vector3(-1,0,1),Vector3(1,0,1)]:
		s.block(p + n*3.41 + Vector3.UP*4.09,Vector3(0.57,8,0.57),BRONZE)
		s.beam(p+n*3.41+Vector3.UP*8.0,p+Vector3.UP*13.0,0.36,GOLD)
		s.gem(p+n*3.41+Vector3.UP*8.5,0.52,tone,2.17)
	s.block(p + Vector3.UP*8.0,Vector3(8.17,0.48,8.17),BRONZE)
	s.block(p+Vector3.UP*6.6,Vector3(0.41,3.2,0.41),GOLD)
	s.gem(p + Vector3.UP*1.87,0.73,tone,1.12)

static func _kiln(s: RefCounted, p: Vector3, tone: Color) -> void:
	for i in range(3):
		var foot := p + Vector3.RIGHT.rotated(Vector3.UP,TAU*i/3.0)*2.1
		var h := 4.88 + i*2.19
		s.block(foot+Vector3.UP*h*0.5, Vector3(2.32,h,2.32), DARK)
		for t in [0.37,0.88,1.0]:
			s.block(foot + Vector3.UP*h*t,Vector3(2.58,0.37,2.58),BRONZE)
			s.block(foot + Vector3.UP*(h*t-0.29),Vector3(2.43,0.14,2.43),tone)
		for j in range(4):
			var plume := Vector3.RIGHT.rotated(Vector3.UP,j*PI*0.5)*0.55
			s.gem(foot+Vector3.UP*(h+0.88+j*0.22)+plume,1.13,tone,2.49)
			s.gem(foot+Vector3.UP*(h+1.45+j*0.32)+plume*1.51,0.48,LIGHT,2.0)

static func _sails(s: RefCounted, p: Vector3, tone: Color, corner: Vector3) -> void:
	s.block(p+Vector3.UP*6.29, Vector3(0.28,12.6,0.28),BRONZE)
	s.gem(p+Vector3.UP*13.21,0.65,GOLD,2.54)
	for i in range(3):
		var top := p + Vector3.UP*(11.7-i*2.75)
		for j in range(5):
			var tail := top + corner*0.74 + Vector3.UP*sin(i+j*1.37)*0.47
			s.beam(top,tail,0.12,tone if i%2 == 0 else GOLD,1.85-j*0.33)
			top = tail

static func _glass(s: RefCounted, p: Vector3, tone: Color) -> void:
	var center := p+Vector3.UP*5.39
	s.gem(center,2.26,tone,2.25)
	for i in range(12):
		var d := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/12.0)
		s.gem(center+d*3.01,0.17,LIGHT,2.93)
		var top := center+d*3.6+Vector3.UP*(2.73+2.43*(i%2))
		s.beam(p+d*3.83,top,0.29,BRONZE)
		s.gem(top,0.49,GOLD,1.85)
