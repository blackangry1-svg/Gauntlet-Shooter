extends RefCounted

const Trim = preload("res:/" + "/scripts/stonework.gd")
const Props = preload("res:/" + "/scripts/relic_fittings.gd")
const BRASS := Color("b88851")
const STONE := Color("514a4d")
const BRIGHT := Color("ffdc96")
const DARK := Color("242032")
const WOOD := Color("603725")
const TONES := [Color("628341"),Color("59dacc"),Color("ff8131"),Color("a5daf4"),Color("c095ff")]
const BANNERS := [Color("1d4838"),Color("1d475b"),Color("872a1d"),Color("2c4c85"),Color("4a305e")]
const SIDES := [Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN]

static func decorate(world: Node) -> void:
	var stage: int = world.current_floor
	var trims := {}
	var spec: Dictionary = world.active_spec
	var floor_parent: Node3D = world.current_floor_node
	for z in range(1,30):
		for x in range(1,30):
			if world.grid[z][x] != ".":
				continue
			var cell := Vector2i(x,z)
			var key := posmod(x*83+z*37+int(spec.seed),107)
			if key%5 != 0:
				continue
			if stage == 0 and x < 10 and z < 10:
				continue
			if (stage == 1 and world.LAKE_ROOM.has_point(cell)) or (stage == 2 and world.ForgeLake.ROOM.has_point(cell)) or (stage == 3 and world.WindChasm.ROOM.has_point(cell)) or (stage == 4 and world.Archive.ROOM.has_point(cell)):
				continue
			var wall := Vector2i.ZERO
			for i in range(4):
				var dir: Vector2i = SIDES[(key+i)%4]
				if world.grid[z+dir.y][x+dir.x] == "#":
					wall = dir
					break
			if wall == Vector2i.ZERO:
				continue
			var zone := Vector2i(x/11,z/11)
			if not trims.has(zone):
				trims[zone] = Trim.new()
			var center: Vector3 = world.cell_to_world(cell)
			var normal := Vector3(wall.x,0,wall.y)
			var base := center + normal*4.41
			var side := normal.cross(Vector3.UP)
			var part: RefCounted = trims[zone]
			var tone: Color = TONES[stage]
			if key%3 == 0:
				_standard(part,base,normal,side,BANNERS[stage])
			else:
				_lantern(part,base,normal,side,tone)
			if stage == 0:
				_vines(part,base,side,key)
			elif stage in [1,2]:
				_spire(part,base+normal*2.8,tone,5.6+key%10,stage==2)
			elif stage == 3:
				_column(part,base+normal*1.5,tone,4.0+key%7)
			elif key%2 == 0:
				_spire(part,base+normal*2.5,tone,6.0+key%9,false)
	for zone in trims:
		var furniture: MultiMeshInstance3D = trims[zone].bake(floor_parent,"Trim"+str(zone.x)+str(zone.y))
		furniture.visibility_range_end = 134.0
		furniture.visibility_range_end_margin = 12.0
	if stage == 0:
		_beach(world)

static func _lantern(part: RefCounted, base: Vector3, normal: Vector3, side: Vector3, tone: Color) -> void:
	var p := base+Vector3.UP*3.05-normal*0.34
	part.beam(p+normal*0.45,p-normal*0.19,0.16,BRASS)
	part.beam(p+normal*0.45-Vector3.UP*0.69,p,0.13,DARK)
	part.gem(p+Vector3.UP*0.41,0.41,tone,1.32)
	part.gem(p+Vector3.UP*0.45-normal*0.11,0.25,BRIGHT,1.43)
	for sign_value in [-1.0,1.0]:
		part.beam(p+side*0.29*sign_value,p+side*0.34*sign_value+Vector3.UP*0.72,0.05,BRASS)
	part.block(p+Vector3.UP*0.87,Vector3(0.68,0.1,0.68),BRASS)
	part.gem(p+Vector3.UP*0.99,0.31,DARK)

static func _standard(part: RefCounted, p: Vector3, n: Vector3, side: Vector3, cloth: Color) -> void:
	var rotation := Basis.looking_at(n,Vector3.UP)
	part.beam(p+Vector3.UP*5.11-side*1.2,p+Vector3.UP*5.11+side*1.2,0.12,BRASS)
	part.block(p+Vector3.UP*3.52,Vector3(1.66,3.17,0.06),cloth,rotation)
	for s in [-1.0,1.0]:
		part.block(p+side*s*0.75+Vector3.UP*3.53-n*0.04,Vector3(0.041,3.12,0.035),BRASS,rotation)
		part.gem(p+side*s*1.23+Vector3.UP*5.11,0.16,BRIGHT)
	part.block(p+Vector3.UP*2.11,Vector3(1.62,0.066,0.085),BRASS,rotation)
	part.block(p+Vector3.UP*3.78-n*0.06,Vector3(0.69,0.69,0.06),BRIGHT,rotation*Basis(Vector3.BACK,PI*0.25))
	part.block(p+Vector3.UP*3.78-n*0.11,Vector3(0.51,0.51,0.065),cloth,rotation*Basis(Vector3.BACK,PI*0.25))
	part.beam(p+Vector3.UP*2.52-n*0.09,p+Vector3.UP*4.61-n*0.09,0.075,BRASS)

static func _vines(part: RefCounted, p: Vector3, side: Vector3, key: int) -> void:
	for i in range(5):
		var height := 1.0+posmod(key+i*7,11)*0.22
		var foot := p+side*(1.3+i*0.56)+Vector3.UP*5.37
		part.beam(foot,foot-Vector3.UP*height,0.18,Color("254535"))
		part.gem(foot-Vector3.UP*height*0.81,0.28,Color("50703c"),1.81)
		part.gem(foot,0.79,Color("314927"))

static func _spire(part: RefCounted, p: Vector3, ink: Color, height: float, chimney: bool) -> void:
	part.block(p+Vector3.UP*(5.25+height*0.5),Vector3(2.2,height,2.2),DARK)
	for v in [0.16,0.85,1.0]:
		part.block(p+Vector3.UP*(5.25+height*v),Vector3(2.53,0.20,2.53),STONE)
	for a in range(4):
		var dir := Vector3(cos(a*PI*0.5),0,sin(a*PI*0.5))
		part.block(p+dir*1.1+Vector3.UP*(5.25+height*0.67),Vector3(0.29,height*0.22,0.29),ink)
		if chimney:
			part.gem(p+dir*0.45+Vector3.UP*(5.47+height+a*0.91),0.13,BRIGHT,2.0)
	var tip := p+Vector3.UP*(height+5.54)
	if chimney:
		part.block(tip,Vector3(2.4,0.46,2.4),ink)
	else:
		part.gem(tip,1.4,STONE,1.64)
		part.gem(tip+Vector3.UP*2.0,0.45,ink,2.0)

static func _column(part: RefCounted, base: Vector3, color: Color, height: float) -> void:
	part.block(base+Vector3.UP*(height*0.5+5.35),Vector3(1.33,height,1.33),Color("819092"))
	for lift in [0.33,height-0.4]:
		part.block(base+Vector3.UP*(lift+5.35),Vector3(1.77,0.48,1.77),Color("bcb8a8"))
		part.block(base+Vector3.UP*(lift+5.66),Vector3(1.77,0.13,1.77),BRASS)
	part.gem(base+Vector3.UP*(height+5.62),0.57,color)

static func _beach(world: Node) -> void:
	var props := Trim.new()
	var camp := Vector3(-126,0,-126)
	# Low tide, broken ribs of a fishing boat and the edge of the old beach road.
	for i in range(15):
		var tip := camp + Vector3(3.0+i*1.93,0,-4.04+sin(i*2.1)*0.58)
		if i%3 != 0:
			var h := 0.5+float(i%4)*0.19
			props.beam(tip-Vector3.UP*0.6,tip+Vector3.UP*h+Vector3.RIGHT*0.16,0.17,WOOD)
			props.block(tip+Vector3.UP*(h-0.14)+Vector3.RIGHT*0.15,Vector3(0.21,0.09,0.21),BRASS)
		if i%3 == 1:
			var next := camp+Vector3(3.0+(i+1)*1.93,0,-4.04+sin((i+1)*2.1)*0.58)
			props.beam(tip+Vector3.UP*0.45,next+Vector3.UP*0.42,0.072,WOOD)
	var wreck := camp + Vector3(11,-0.16,-7.15)
	for i in range(6):
		var foot := wreck+Vector3.RIGHT*(i-2.5)*0.86
		for sign_value in [-1.0,1.0]:
			props.beam(foot,foot+Vector3(0.38,0.76+i*0.09,sign_value*0.95),0.155,WOOD)
	for j in range(3):
		props.block(wreck+Vector3(0,0.32+j*0.28,0.32+j*0.23),Vector3(5.5,0.22,0.12),Color("733c24"))
	props.beam(wreck,wreck+Vector3(-1.45,4.55,-0.77),0.15,WOOD)
	props.beam(wreck+Vector3(-1.45,4.51,-0.77),wreck+Vector3(1.6,0.7,0.58),0.035,BRASS)
	for i in range(100):
		var p := camp + Vector3(float(posmod(i*37,360))*0.1 - 2.0,0,float(posmod(i*13,79))*0.1-4.0)
		var r := 0.054+float(i%9)*0.014
		props.gem(p+Vector3.UP*0.017,r,Color("b49263") if i%2 == 0 else Color("edd8ac"),0.44)
	# Leave each open southward turn conspicuously clear, including the sword road.
	for x: int in [2,4,5,6,8]:
		var start := camp + Vector3((x-1)*9,0,4.98)
		for i in range(4):
			var p := start+Vector3(-3.6+1.9*i,0,-0.68)
			props.gem(p,0.53,Color("4c5840"),0.65)
			for j in range(4):
				props.beam(p,p+Vector3(-0.32+j*0.21,0.4+(j+i)%3*0.13,-0.18),0.069,Color("809449"))
		for i in range(11):
			var size := 1.03 + 0.055*(i%3)
			props.block(start+Vector3.UP*(0.31+0.61*i),Vector3(size,0.57,1.39),Color("5f5951").darkened(0.06*(i%4)))
		for h in [0.32,5.32,6.65]:
			props.block(start+Vector3.UP*h,Vector3(1.46,0.29,1.65),Color("84745c"))
			props.block(start+Vector3.UP*(h+0.20),Vector3(1.27,0.1,1.56),BRASS)
		_vines(props,start-Vector3.BACK*0.69,Vector3.RIGHT,x*6)
		_vines(props,start-Vector3(4.54,0,0.69),Vector3.RIGHT,x*3)
	_standard(props,camp+Vector3(7,0,4.41),Vector3.BACK,Vector3.RIGHT,BANNERS[0])
	_lantern(props,camp+Vector3(11,0,4.41),Vector3.BACK,Vector3.RIGHT,BRIGHT)
	_lantern(props,camp+Vector3(24,0,4.41),Vector3.BACK,Vector3.RIGHT,BRIGHT)
	_standard(props,camp+Vector3(29,0,4.41),Vector3.BACK,Vector3.RIGHT,BANNERS[0])
	var node: MultiMeshInstance3D = props.bake(world.current_floor_node,"Shipwreck")
	node.visibility_range_end = 105.0

static func watchtower() -> ArrayMesh:
	var studio := Props.new()
	studio._surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tint := Color("222631")
	studio.drum(Vector3.DOWN*0.18,0.34,0.48,0.67,tint)
	studio.drum(Vector3.UP*0.17,0.39,0.33,0.08,STONE)
	studio.drum(Vector3.UP*0.316,0.015,0.44,0.255,Color("282138"))
	studio.block(Vector3.UP*0.45,Vector3(0.031,0.124,0.031),BRASS)
	for i in range(6):
		var a := i*PI/3.0
		studio.block(Vector3(sin(a)*0.35,0.063,cos(a)*0.35),Vector3(0.065,0.083,0.065),BRIGHT)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	studio._surface.set_material(material)
	studio._surface.index()
	return studio._surface.commit()
