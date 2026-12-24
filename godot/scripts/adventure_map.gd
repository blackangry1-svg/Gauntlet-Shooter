extends Control

const BRONZE := Color("99724c")
const GOLD := Color("f7d994")
const INK := Color("101120e8")
const TILES := {"water_cells":"256883", "lava_cells":"ad4124", "chasm_cells":"202039", "wind_platform_cells":"75bfc5", "fire_bridge_cells":"cfb279", "wind_bridge_cells":"cfb279"}
const VEIL := {"void":"16132e", "islands":"826cac", "revealed":"7adcfc", "anchored":"dcac59", "veils":"372a50"}
var map_data: Dictionary = {}
var seen: Dictionary = {}
var trail: Array[Vector2i] = []
var hero := Polygon2D.new()
var hero_cell := Vector2i.ZERO
var compact := false
var _origin := Vector2.ZERO
var _step := 1.0
var _window := Rect2i()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.polygon = PackedVector2Array([Vector2(0, -0.69), Vector2(0.45, 0.49), Vector2(0, 0.27), Vector2(-0.45, 0.49)])
	hero.color = Color("fff3c5")
	add_child(hero)
	resized.connect(_size_pointer)

func place_hero(cell: Vector2i, angle: float, fraction := Vector2.ZERO) -> void:
	if hero_cell != cell or hero.position == Vector2.ZERO:
		hero_cell = cell
		_size_pointer()
	hero.position = _center(cell) + fraction * _step
	hero.rotation = -angle

func _size_pointer() -> void:
	var extent: int = map_data.get("size", 31)
	var count := 9 if compact else extent
	_step = (minf(size.x,size.y)-14.0)/float(count)
	var corner := (hero_cell - Vector2i.ONE*4).clampi(0,extent-count) if compact else Vector2i.ZERO
	_window = Rect2i(corner, Vector2i.ONE*count)
	_origin = (size - Vector2.ONE*count*_step)*0.5 - Vector2(corner)*_step
	hero.position = _center(hero_cell)
	hero.scale = Vector2.ONE * maxf(7, _step)
	queue_redraw()

func _center(cell: Vector2i) -> Vector2:
	return _origin + (Vector2(cell)+Vector2.ONE*0.5) * _step

func _tile(cell: Vector2i, ink: Color) -> void:
	if not _window.has_point(cell):
		return
	var position_here := _origin + Vector2(cell)*_step
	draw_rect(Rect2(position_here, Vector2.ONE*(_step+0.1)), ink)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	draw_rect(Rect2(Vector2.ONE*2, size-Vector2.ONE*4), BRONZE,false,1.0)
	var grid: Array = map_data.get("grid", [])
	if grid.is_empty():
		return
	var floor_color := Color("535463")
	for cell: Vector2i in seen:
		if _window.has_point(cell) and cell.y < grid.size() and cell.x < grid.size():
			var wall: bool = grid[cell.y][cell.x] == "#"
			_tile(cell, Color("252535") if wall else floor_color)
			if not wall:
				for edge: Vector2i in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
					var next := cell + edge
					if not seen.has(next) or grid[next.y][next.x] != "#":
						continue
					var at := _center(cell) + Vector2(edge)*_step*0.5
					var tangent := Vector2(edge).orthogonal()*_step*0.5
					draw_line(at-tangent,at+tangent,Color("96856e"),1.0)
	for layer in TILES:
		for cell: Vector2i in map_data.get(layer,[]):
			if seen.has(cell):
				_tile(cell, Color(TILES[layer]))
	var archive: Dictionary = map_data.get("archive", {})
	for layer in VEIL:
		for cell: Vector2i in archive.get(layer, []):
			if seen.has(cell):
				_tile(cell, Color(VEIL[layer]))
	for marker: Dictionary in map_data.get("markers", []):
		if marker.kind == "lost_page" and archive.get("revealed", []).is_empty():
			continue
		var cell: Vector2i = marker.cell
		if seen.has(cell) and _window.has_point(cell):
			_draw_marker(marker, _center(cell), maxf(2.0, _step * 0.34))
	for i in range(1,trail.size()):
		var at := trail[i]
		if not _window.has_point(at) or not seen.has(at):
			break
		draw_line(_center(trail[i-1]),_center(at),GOLD,1.5)
		draw_circle(_center(at),1.8,GOLD)
	for dx in [0.0,size.x]:
		for dy in [0.0,size.y]:
			var pos := Vector2(dx,dy).lerp(size*0.5,0.04)
			draw_circle(pos,2.5,GOLD)
	if compact:
		draw_colored_polygon(PackedVector2Array([Vector2(size.x*0.5,-2),Vector2(size.x*0.5-4,5),Vector2(size.x*0.5+4,5)]),GOLD)

func _draw_marker(marker: Dictionary, center: Vector2, r: float) -> void:
	var kind: String = marker.kind
	if marker.done:
		draw_arc(center,r*0.65,0,TAU,10,Color("999495"))
	elif kind in ["checkpoint","lift_up","lift_down","exit","crown"]:
		draw_colored_polygon(PackedVector2Array([center+Vector2.UP*r, center+Vector2(1,1)*r,center+Vector2(-1,1)*r]), Color("78f6da"))
	elif "gate" in kind or kind in ["boss","shortcut","bridge"]:
		draw_rect(Rect2(center-Vector2.ONE*r,Vector2.ONE*r*2),Color("ff8066"))
	elif "lever" in kind or "secret" in kind or "winch" in kind or kind in ["warden_bell","witness_lock","gust_vane"]:
		draw_colored_polygon(PackedVector2Array([center+Vector2.UP*r,center+Vector2.RIGHT*r,center+Vector2.DOWN*r,center+Vector2.LEFT*r]), Color("ecc0ff"))
	else:
		draw_circle(center,r,GOLD)
