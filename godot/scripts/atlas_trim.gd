extends Control

const BRASS := Color("94653a")
const GOLD := Color("e7bd72")
const PEARL := Color("fff1c5")
const SLATE := Color("231f2def")
const INK := Color("0d0d18ec")
const PARCHMENT := Color("efe6d3")
static var _book: SystemFont
var accent := GOLD
var level := 1
var ratio := 0.0
var flask_count := 3
var embers := 0
const SIGHT_ON := "SIGHT  •  ON"
var travel := ""
var wield := ""
var ammo := ""
var use_prompt := false
var guardian := false
var danger := ""
var target := ""
var remaining := 0.0
var _blade: Texture2D
var _impact := 0.0
var _counter := 0.0
var _warning_time := 0.0
var _incoming := Vector3.ZERO
var _bearing := Vector2.ZERO
var _xp_ready := false
var _signature := ""
var _pad := false

static func book() -> SystemFont:
	if not _book:
		_book = SystemFont.new()
		_book.font_names = PackedStringArray(["Georgia", "Cambria", "Noto Serif", "Liberation Serif", "serif"])
		_book.font_weight = 600
	return _book

static func box(tint: Color, edge: Color, pad := 0, thick := 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = tint
	style.border_color = edge
	style.set_border_width_all(thick)
	style.set_content_margin_all(pad)
	style.set_corner_radius_all(2)
	return style

static func button(control: Button) -> void:
	control.add_theme_font_size_override("font_size", 16)
	control.add_theme_color_override("font_color",PARCHMENT)
	control.add_theme_color_override("font_hover_color",PEARL)
	control.add_theme_color_override("font_disabled_color",Color("aaa3a0"))
	control.add_theme_stylebox_override("normal",box(Color("241f2d"),Color("594337"),4))
	control.add_theme_stylebox_override("disabled",box(Color("171521"),Color("302a34"),4))
	control.add_theme_stylebox_override("hover",box(Color("493132"),GOLD,4))
	control.add_theme_stylebox_override("pressed",box(Color("352433"),BRASS,4))
	control.add_theme_stylebox_override("focus",box(Color("e7bd7212"),GOLD,4,2))

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _diamond(c: Vector2, dx: float, dy: float, fill: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c-Vector2(dx,0),c-Vector2(0,dy),c+Vector2(dx,0),c+Vector2(0,dy)]),fill)

func _lozenge(left: float, top: float, w: float, h: float, cut: float, color: Color) -> void:
	var d := Vector2(left,top)
	draw_colored_polygon(PackedVector2Array([d+Vector2(cut,0),d+Vector2(w-cut,0),d+Vector2(w,h*0.5),d+Vector2(w-cut,h),d+Vector2(cut,h),d+Vector2(0,h*0.5)]),color)

func _script(x: float, y: float, line: String, font_size: int, ink: Color, width := -1.0, serif := false) -> void:
	var style := HORIZONTAL_ALIGNMENT_CENTER if width > 0 else HORIZONTAL_ALIGNMENT_LEFT
	var font: Font = book() if serif else ThemeDB.fallback_font
	draw_string(font,Vector2(x+1,y+1),line,style,width,font_size,Color.BLACK)
	draw_string(font,Vector2(x,y),line,style,width,font_size,ink)

func hit() -> void:
	_impact = 0.14
	queue_redraw()

func hurt(offset: Vector3) -> void:
	_incoming = Vector3(offset.x,0,offset.z)
	_warning_time = 0.64 if _incoming.length_squared() > 0.25 else 0.0
	_bearing = Vector2.ZERO
	queue_redraw()

func returned() -> void:
	_counter = 0.58
	queue_redraw()

func _process(delta: float) -> void:
	if _warning_time > 0.0:
		_warning_time -= delta
		if _warning_time <= 0:
			_bearing = Vector2.ZERO
			queue_redraw()
	if _counter > 0.0:
		_counter -= delta
		if _counter <= 0.0:
			queue_redraw()
	if _impact > 0.0:
		_impact -= delta
		if _impact <= 0:
			queue_redraw()

func sync(hud: CanvasLayer) -> void:
	var state: Node = hud.state
	var player: Node = hud.player
	if _warning_time > 0.0:
		var relative: Vector3 = player.global_basis.inverse()*_incoming
		_bearing = Vector2(relative.x,relative.z).normalized()
	var cost: int = state.level_up_cost()
	level = state.hero_level
	_xp_ready = state.can_level_up()
	ratio = minf(1.0,float(state.experience)/float(cost)) if cost > 0 else 1.0
	flask_count = player.flasks
	embers = state.souls
	var id: String = state.equipped_weapon
	_blade = player.hands.weapon.texture
	wield = {"driftwood":"Driftwood", "sword":"Knight's Sword", "bow":"Tidewood Bow", "staff":"Ember Staff", "spear":"Valkyrie Spear"}.get(id,id.capitalize())
	wield += "   " + ["","I","II","III"][clampi(state.tool_level(id),1,3)]
	ammo = "%d arrows" % state.arrows if id == "bow" else ("%d charges" % state.staff_charges if id == "staff" else "")
	guardian = hud.boss_health.visible
	use_prompt = not hud.prompt.text.is_empty()
	accent = hud.world.active_spec.get("color",GOLD)
	_pad = hud.controller
	travel = ""
	if hud.world.archive != null:
		travel = SIGHT_ON if hud.world.archive.lit else ("D-pad up   Sight" if _pad else "R   Aether Sight")
	elif player.is_diving:
		travel = "TIDE CHARM"
	elif player.is_riding_gust:
		travel = "GALE MANTLE"
	var sign_key := str([size,level,ratio,_pad,flask_count,embers,wield,ammo,travel,guardian,_bearing,use_prompt,target,remaining,danger,accent])
	if sign_key != _signature:
		_signature = sign_key
		queue_redraw()

func _sight_eye() -> void:
	# The silver inlay matches the path. Both words and shape change for legibility.
	var silver := Color("9deaff")
	var eye := Vector2(size.x-123,151.5)
	_lozenge(size.x-145,141,130,21,8,silver)
	_lozenge(size.x-143,142,126,19,7,Color("122337"))
	_diamond(eye,10,6,silver)
	_diamond(eye,7,4,INK)
	_diamond(eye,2,4,PEARL)
	_script(size.x-112,156,SIGHT_ON,12,silver,87)

func _draw() -> void:
	var cx := size.x*0.5
	var cy := size.y*0.5
	# Upper-left rank seal and three inlaid tracks.
	_lozenge(17,16,235,43,13,BRASS)
	_lozenge(19,17,231,41,12,INK)
	for line in [21.0,35.0,47.0]:
		draw_line(Vector2(51,line),Vector2(235,line),Color("78603d"),1)
	draw_rect(Rect2(54,50,176*ratio,3), GOLD if _xp_ready else Color("b99050"))
	_diamond(Vector2(35,37),25,28,BRASS)
	_diamond(Vector2(35,37),23,26,INK)
	_diamond(Vector2(35,37),19,22,GOLD)
	_diamond(Vector2(35,37),18,21,SLATE)
	_diamond(Vector2(35,18),3,4,PEARL)
	_script(15,43,str(level),17,PEARL,40,true)
	_diamond(Vector2(238,28),4,5,Color("d74c48"))
	_diamond(Vector2(237,41),3,3,Color("6bcdc2"))
	if _xp_ready:
		_lozenge(31,62,154,20,8,INK)
		_script(34,76,"Level up at a refuge",12,GOLD,148)
	# Gilt cartouche and north-facing compass.
	_lozenge(cx-160,7,320,32,23,BRASS)
	_lozenge(cx-157,8,314,30,22,INK)
	for side in [-1.0,1.0]:
		var x: float = cx + side*139
		_diamond(Vector2(x,23),9,7,GOLD)
		_diamond(Vector2(x,23),7,5,accent)
		_diamond(Vector2(x,23),2,2,PEARL)
	# Equipped item and compact replenishment counters.
	var y := size.y-70
	_lozenge(7,y,259,57,13,BRASS)
	_lozenge(9,y+1,255,55,13,INK)
	_diamond(Vector2(39,y+28),26,30,BRASS)
	_diamond(Vector2(39,y+28),24,27,SLATE)
	if _blade:
		draw_texture_rect_region(_blade,Rect2(18,y+7,42,42),Rect2(0,0,256,256))
	_script(69,y+23,wield,15,PEARL,-1,true)
	draw_line(Vector2(67,y+28),Vector2(245,y+28),Color("80603d"),1)
	draw_rect(Rect2(72,y+34,4,6),GOLD)
	draw_circle(Vector2(74,y+42),5,Color("c24348"))
	draw_circle(Vector2(73,y+40),1.5,Color("ffaba3"))
	_script(84,y+47,str(flask_count),13,PARCHMENT)
	_diamond(Vector2(110,y+41),4.5,6.5,Color("f2944d"))
	_diamond(Vector2(110,y+40),2.5,3.5,PEARL)
	_script(120,y+47,str(embers),13,GOLD)
	_script(162,y+47,ammo,12,Color("aedbdf"))
	if travel == SIGHT_ON:
		_sight_eye()
	elif not travel.is_empty():
		_lozenge(size.x-145,141,130,21,8,INK)
		_script(size.x-142,156,travel,12,Color("d4ccff"),124)
	if guardian:
		_lozenge(cx-212,size.y-83,424,47,20,BRASS)
		_lozenge(cx-210,size.y-82,420,45,19,INK)
		_diamond(Vector2(cx-181,size.y-53),7,7,GOLD)
		_diamond(Vector2(cx+181,size.y-53),7,7,GOLD)
	elif not target.is_empty():
		_lozenge(cx-101,cy+38,202,30,12,INK)
		_script(cx-95,cy+53,target,13,PARCHMENT,190)
		draw_rect(Rect2(cx-78,cy+58,156,4),Color("462630"))
		draw_rect(Rect2(cx-78,cy+58,156*remaining,4),Color("df6962"))
	if not danger.is_empty():
		_lozenge(cx-134,cy+73,268,23,10,INK)
		_script(cx-127,cy+89,danger,13,Color("ffd493"),254)
	if not use_prompt:
		_lozenge(cx-104,size.y-28,208,21,10,Color("0a0a13be"))
		_script(cx-96,size.y-13,"Back   Journal    ↓   Guidance" if _pad else "Tab   Journal      G   Guidance",12,PARCHMENT,192)
	if _counter > 0.0:
		_lozenge(cx-75,cy-56,150,23,10,INK)
		_script(cx-70,cy-40,"Bolt returned",14,Color("9af9ff"),140,true)
	var center := Vector2(cx,cy)
	if _bearing != Vector2.ZERO:
		var axis := _bearing*113.0
		var span := _bearing.orthogonal()*19.0
		var head := center+axis+_bearing*11.0
		var a := center+axis-span
		var b := center+axis+span
		draw_colored_polygon(PackedVector2Array([a,head,b,center+axis+_bearing*2.0]),Color("fb4436"))
		var edge := PackedVector2Array([a,head,b])
		draw_polyline(edge,INK,4.0)
		draw_polyline(edge,Color("ffd991"),1.6)
	_diamond(center,2.6,2.6,INK)
	_diamond(center,1.4,1.4,PEARL)
	for i in range(4):
		var ray := Vector2.RIGHT.rotated(i*PI/2.0 + (PI/4 if _impact > 0 else 0.0))
		var r := 7.5 if _impact > 0 else 4.0
		draw_line(center+ray*r, center+ray*(r+5),INK,3.0)
		draw_line(center+ray*r, center+ray*(r+5),Color("ffab74") if _impact > 0 else PEARL,1.5)
