extends RefCounted

# One cached mesh per fitting, shared by revisits. All dimensions are in metres.
const Parts = preload("res:/" + "/scripts/lake_fittings.gd")
const WOOD := Color("804327")
const OAK := Color("492922")
const GOLD := Color("dea852")
const EDGE := Color("ffe19a")
const STEEL := Color("626378")
const IRON := Color("292436")
const NIGHT := Color("161221")
const TEAL := Color("48cbb8")
const MIST := Color("aaeefa")
const VIOLET := Color("a488ea")
const FIRE := Color("ff6132")
const TYPES := ["key","gate","shortcut","arcane_gate","checkpoint","lift_up","lift_down","exit","chest","loot","witness_lock","lost_page","crown","lever","merchant","secret_spear","secret_staff","warden_bell"]
static var _cache: Dictionary = {}
var _surface := SurfaceTool.new()
var _cube := BoxMesh.new()

static func model(kind: String) -> ArrayMesh:
	if not _cache.has(kind):
		var studio = new()
		_cache[kind] = studio._bake(kind)
	return _cache[kind]

func _bake(kind: String) -> ArrayMesh:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		"key": _key()
		"gate","shortcut": _portcullis(kind == "gate")
		"arcane_gate": _library()
		"chest","loot": _chest(kind == "chest")
		"checkpoint": _fire()
		"exit","lift_up","lift_down": _lift(kind)
		"witness_lock","crown": _orrery(kind == "crown")
		"lever": _lever()
		"merchant": _smith()
		"secret_staff","secret_spear": _ward(kind == "secret_staff")
		"lost_page": _book()
		"warden_bell": _bell()
	var metal := StandardMaterial3D.new()
	metal.vertex_color_use_as_albedo = true
	metal.vertex_color_is_srgb = true
	metal.roughness = 0.74
	if kind in ["key","lost_page","witness_lock","crown","checkpoint"]:
		metal.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_surface.set_material(metal)
	_surface.index()
	return _surface.commit()

func block(p: Vector3, size: Vector3, tint: Color, rotation := Basis.IDENTITY) -> void:
	Parts._stamp(_surface,_cube,p,size,tint,rotation)

func drum(p: Vector3, top: float, base: float, height: float, tint: Color, rotation := Basis.IDENTITY) -> void:
	Parts._stamp(_surface,Parts._drum(top,base,height),p,Vector3.ONE,tint,rotation)

func ring(p: Vector3, radius: float, width: float, tint: Color, tilt := 0.0) -> void:
	Parts._stamp(_surface,Parts._ring(radius-width,radius),p,Vector3.ONE,tint,Basis(Vector3.RIGHT,PI*0.5)*Basis(Vector3.FORWARD,tilt))

func rod(a: Vector3, b: Vector3, width: float, tint: Color, depth := 0.0) -> void:
	var dir := a.direction_to(b)
	var basis := Basis.looking_at(dir,Vector3.RIGHT if absf(dir.y)>0.99 else Vector3.UP)
	block((a+b)*0.5,Vector3(width,depth if depth>0.0 else width,a.distance_to(b)),tint,basis)

func jewel(p: Vector3, radius: float, height: float, tint: Color) -> void:
	drum(p+Vector3.UP*height*0.25,0.01,radius,height*0.5,tint.lightened(0.22))
	drum(p-Vector3.UP*height*0.25,radius,0.01,height*0.5,tint)

func _key() -> void:
	# A three-lobed bow, washed edge, teeth and a suspended star.
	var center := Vector3(0,0.29,0)
	ring(center,0.195,0.054,GOLD)
	for i in range(3):
		var a := PI*2*i/3
		ring(center + Vector3(sin(a),cos(a),0)*0.165,0.112,0.039,EDGE)
	jewel(center,0.053,0.19,MIST)
	drum(Vector3(0,-0.13,0),0.046,0.046,0.59,GOLD)
	for y in [0.09,0.015,-0.21,-0.43]:
		drum(Vector3.UP*y,0.084,0.084,0.041,EDGE)
	for x in [0.07,0.18]:
		block(Vector3(x,-0.349,0),Vector3(0.113,0.074,0.068),GOLD)
		block(Vector3(x,-0.304,0),Vector3(0.048,0.12,0.076),EDGE)

func _portcullis(locked: bool) -> void:
	var trim := GOLD if locked else TEAL
	for i in range(-6,7):
		var x := i*0.68
		block(Vector3(x,0.24,0),Vector3(0.19,4.93,0.25),IRON)
		drum(Vector3(x,-2.40,0),0.16,0.01,0.62,STEEL)
		for y in [-1.77,-0.05,1.70]:
			block(Vector3(x,y,0),Vector3(0.23,0.22,0.49),trim)
	for y in [-1.77,-0.05,1.70,2.46]:
		block(Vector3(0,y,0),Vector3(8.9,0.2,0.34),IRON)
		block(Vector3(0,y+0.11,0),Vector3(8.9,0.038,0.38),STEEL)
	for side in [-1.0,1.0]:
		var p := Vector3(0,-0.73,side*0.27)
		block(p,Vector3(1.32,1.32,0.15),trim,Basis(Vector3.FORWARD,PI/4))
		block(p,Vector3(1.12,1.12,0.17),NIGHT,Basis(Vector3.FORWARD,PI/4))
		ring(p+Vector3.BACK*side*0.10,0.55,0.04,trim)
		if locked:
			drum(p+Vector3(0,0.14,side*0.11),0.17,0.17,0.10,EDGE,Basis(Vector3.RIGHT,PI*0.5))
			drum(p+Vector3(0,-0.18,side*0.11),0.075,0.15,0.29,GOLD)
		else:
			for i in [-1.0,1.0]:
				rod(p+Vector3(-0.23,i*0.23,side*0.12),p+Vector3(0.23,-i*0.23,side*0.12),0.076,TEAL)

func _library() -> void:
	block(Vector3.ZERO,Vector3(8.96,5.4,0.26),NIGHT)
	var books := [Color("683648"),Color("385261"),Color("413456"),Color("665170"),Color("865441"),Color("262640")]
	for side in [-1.0,1.0]:
		for y in range(7):
			var lift := -2.6+y*0.74
			block(Vector3(0,lift,0),Vector3(8.96,0.10,0.74),OAK)
			block(Vector3(0,lift+0.06,side*0.36),Vector3(8.91,0.025,0.035),GOLD)
			for j in range(36):
				var x := -4.095+j*0.234
				var tall := 0.39+posmod(j*13+y*17,7)*0.037
				var p := Vector3(x,lift+0.055+tall*0.5,side*0.235)
				block(p,Vector3(0.204,tall,0.19),books[posmod(j*13+y*7,6)])
				block(p+Vector3(0,tall*0.25,side*0.095),Vector3(0.18,0.025,0.018),GOLD if j%3==0 else STEEL)
		for x in [-4.36,-2.15,0.0,2.15,4.36]:
			block(Vector3(x,0,side*0.26),Vector3(0.22,5.38,0.28),OAK)
			block(Vector3(x,0,side*0.41),Vector3(0.035,5.32,0.03),GOLD)
		var eye := Vector3(0,-0.96,side*0.46)
		ring(eye,1.17,0.086,GOLD)
		drum(eye,1.10,1.10,0.082,NIGHT,Basis(Vector3.RIGHT,PI*0.5))
		var front: Vector3 = eye+Vector3.BACK*side*0.10
		for i in [-1.0,1.0]:
			for j in [-1.0,1.0]:
				rod(front + Vector3(i*0.92,0,0),front + Vector3(0,j*0.46,0),0.048,MIST)
		ring(front,0.37,0.068,VIOLET)
		jewel(front,0.12,0.54,MIST)

func _chest(rare: bool) -> void:
	var trim := GOLD if rare else STEEL
	block(Vector3(0,-0.23,0),Vector3(1.14,0.6,0.74),OAK)
	for i in range(3):
		block(Vector3(0,-0.37+0.19*i,0),Vector3(1.18,0.17,0.76),WOOD)
	var axis := Basis(Vector3.FORWARD,PI*0.5)
	drum(Vector3(0,0.06,0),0.38,0.38,1.12,WOOD,axis)
	for side in [-1.0,1.0]:
		for z in [-0.397,0.397]:
			block(Vector3(0,side*0.25-0.20,z),Vector3(1.24,0.07,0.042),trim)
		drum(Vector3(side*0.45,0.06,0),0.395,0.395,0.115,trim,axis)
		block(Vector3(side*0.45,-0.20,0),Vector3(0.125,0.61,0.814),trim)
		block(Vector3(0,0,side*0.42),Vector3(0.25,0.25,0.07),trim,Basis(Vector3.BACK,PI*0.25))
		jewel(Vector3(0,0,side*0.47),0.062,0.18,TEAL if rare else IRON)

func _fire() -> void:
	drum(Vector3.UP*-0.24,0.46,0.50,0.14,IRON)
	drum(Vector3.UP*-0.12,0.31,0.27,0.25,STEEL)
	drum(Vector3.UP*0.05,0.49,0.25,0.19,IRON)
	drum(Vector3.UP*0.15,0.5,0.5,0.046,GOLD)
	drum(Vector3.UP*0.19,0.409,0.42,0.035,FIRE)
	for i in range(7):
		var side := Vector3(sin(i*TAU/7.0),0,cos(i*TAU/7.0))
		var h := 0.26 + (i%3)*0.107
		drum(side*0.207 + Vector3.UP*(0.19+h*0.5),0.014,0.143,h,Color("ff9335"))
		drum(side*0.222 + Vector3.UP*0.31,0.032,0.092,0.22,EDGE)
		jewel(side*0.244 + Vector3.UP*(h+0.37+i*0.053),0.019,0.067,GOLD)
	drum(Vector3.UP*0.52,0.007,0.21,0.72,Color("ffd278"))
	drum(Vector3.UP*0.39,0.032,0.23,0.42,Color("fff5a4"))

func _lift(kind: String) -> void:
	var ink := TEAL if kind == "lift_down" else VIOLET
	var direction := -1.0 if kind == "lift_down" else 1.0
	drum(Vector3.UP*-0.44,0.43,0.52,0.22,IRON)
	drum(Vector3.UP*-0.34,0.44,0.46,0.06,GOLD)
	drum(Vector3.UP*-0.24,0.26,0.33,0.15,STEEL)
	jewel(Vector3.UP*0.18,0.24,0.64,ink)
	ring(Vector3.UP*0.19,0.45,0.041,GOLD)
	for side in [-1.0,1.0]:
		rod(Vector3(0,0.18+direction*0.14,0.246),Vector3(side*0.12,0.18,0.246),0.042,Color.WHITE)
		rod(Vector3(0,0.18+direction*0.14,-0.246),Vector3(side*0.12,0.18,-0.246),0.042,Color.WHITE)
	if kind == "exit":
		ring(Vector3.UP*0.19,0.58,0.047,EDGE)
		jewel(Vector3.UP*0.91,0.07,0.22,TEAL)

func _orrery(crown: bool) -> void:
	var base := -1.10 if crown else -0.96
	drum(Vector3.UP*(base+0.13),0.66,0.80,0.26,IRON)
	drum(Vector3.UP*(base+0.3),0.52,0.66,0.10,GOLD)
	drum(Vector3.UP*(base+0.50),0.36,0.5,0.34,STEEL)
	drum(Vector3.UP*(base+0.71),0.5,0.52,0.08,EDGE)
	var heart := Vector3.UP*0.4
	ring(heart,0.65,0.066,GOLD,1.20)
	ring(heart,0.51,0.044,EDGE,-0.55)
	ring(heart,0.60,0.036,GOLD,0.13)
	jewel(heart,0.23,0.73,Color("ffb64d") if crown else Color("54cad9"))
	for i in range(8):
		var angle := TAU*i/8
		var p := heart+Vector3(sin(angle),cos(angle),0)*0.65
		jewel(p,0.059,0.14,MIST)
		if crown:
			drum(Vector3(sin(angle)*0.49,1.19,cos(angle)*0.49),0.015,0.2,0.43,GOLD)
	if crown:
		drum(Vector3.UP*1.01,0.6,0.5,0.20,EDGE)

func _lever() -> void:
	drum(Vector3.UP*-0.45,0.39,0.46,0.2,IRON)
	drum(Vector3.UP*-0.18,0.25,0.39,0.39,STEEL)
	drum(Vector3.ZERO,0.27,0.27,0.12,GOLD)
	rod(Vector3.ZERO,Vector3(0.29,0.73,0),0.11,OAK)
	drum(Vector3(0.29,0.73,0),0.117,0.117,0.5,TEAL,Basis(Vector3.RIGHT,PI*0.5))
	for z in [-0.25,0.25]:
		jewel(Vector3(0.29,0.73,z),0.14,0.26,GOLD)

func _smith() -> void:
	drum(Vector3.UP*-0.26,0.36,0.44,0.56,WOOD)
	for h in [-0.46,-0.068]:
		drum(Vector3.UP*h,0.43,0.44,0.06,IRON)
	block(Vector3.UP*0.065,Vector3(0.58,0.12,0.52),STEEL)
	block(Vector3.UP*0.22,Vector3(0.37,0.24,0.31),IRON)
	block(Vector3.UP*0.358,Vector3(0.89,0.15,0.41),STEEL)
	drum(Vector3(0.59,0.35,0),0.01,0.16,0.45,STEEL,Basis(Vector3.FORWARD,PI*0.5))
	rod(Vector3(0.27,0.47,0),Vector3(-0.53,1.13,0),0.08,WOOD)
	block(Vector3(-0.32,0.98,0),Vector3(0.29,0.58,0.29),GOLD,Basis(Vector3.BACK,-0.68))

func _ward(roots: bool) -> void:
	for i in range(5):
		var offset := float(i-2)*0.235
		if roots:
			rod(Vector3(offset*1.5,-0.55,0),Vector3(-offset*0.5,0.92,0.07),0.13,OAK)
			rod(Vector3(-offset*0.5,0.92,0.07),Vector3(offset*1.4,1.48,0),0.087,WOOD)
		else:
			block(Vector3(offset,0.44,0),Vector3(0.11,1.95,0.12),IRON)
		var p := Vector3(0,0.42,0)
		if i == 0:
			ring(p,0.48,0.081,GOLD if roots else STEEL)
			jewel(p,0.19,0.61,EDGE if roots else MIST)

func _book() -> void:
	var roll := Basis(Vector3.RIGHT,-0.37)
	block(Vector3.ZERO, Vector3(0.68,0.83,0.065),EDGE,roll)
	for i in range(6):
		block(roll*Vector3(0,-0.21+i*0.09,0),Vector3(0.39+(i%2)*0.1,0.022,0.08),IRON,roll)
	for y in [-0.39,0.39]:
		drum(roll*Vector3.UP*y,0.08,0.08,0.85,GOLD,Basis(Vector3.FORWARD,PI*0.5))

func _bell() -> void:
	drum(Vector3.UP*0.03,0.21,0.43,0.66,GOLD)
	drum(Vector3.DOWN*0.28,0.43,0.51,0.15,EDGE)
	drum(Vector3.UP*0.23,0.32,0.33,0.09,WOOD)
	ring(Vector3.UP*0.47,0.18,0.076,GOLD)
	jewel(Vector3.DOWN*0.43,0.14,0.34,STEEL)
