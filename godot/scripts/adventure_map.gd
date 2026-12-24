extends Control

var map_data: Dictionary = {}
var seen: Dictionary = {}
var hero := Polygon2D.new()
var hero_cell := Vector2i.ZERO

func _ready() -> void:
	hero.polygon = PackedVector2Array([Vector2(0, -0.85), Vector2(0.48, 0.45), Vector2(0, 0.24), Vector2(-0.48, 0.45)])
	hero.color = Color.WHITE
	add_child(hero)
	resized.connect(_size_pointer)

func place_hero(cell: Vector2i, angle: float) -> void:
	if hero_cell != cell or hero.position == Vector2.ZERO:
		hero_cell = cell
		_size_pointer()
	hero.rotation = -angle

func _size_pointer() -> void:
	var step := minf(size.x, size.y) / maxf(1, map_data.get("size", 31))
	hero.position = (Vector2(hero_cell) + Vector2.ONE * 0.5) * step
	hero.scale = Vector2.ONE * maxf(4, step)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.035, 0.045, 0.065, 0.94))
	var grid: Array = map_data.get("grid", [])
	if grid.is_empty():
		return
	var step := minf(size.x, size.y) / grid.size()
	for cell: Vector2i in seen:
		var wall: bool = grid[cell.y][cell.x] == "#"
		var color := Color(0.13, 0.17, 0.21) if wall else Color(0.39, 0.46, 0.48)
		draw_rect(Rect2(Vector2(cell) * step, Vector2.ONE * step), color)
	_draw_terrain("water_cells", step, Color(0.12, 0.46, 0.62))
	_draw_terrain("lava_cells", step, Color(0.80, 0.29, 0.095))
	_draw_terrain("chasm_cells", step, Color(0.16, 0.16, 0.30))
	_draw_terrain("wind_platform_cells", step, Color(0.46, 0.75, 0.76))
	_draw_terrain("fire_bridge_cells", step, Color(0.78, 0.70, 0.53))
	_draw_terrain("wind_bridge_cells", step, Color(0.78, 0.70, 0.53))
	var archive: Dictionary = map_data.get("archive", {})
	var palette := {"void": "16132e", "islands": "826cac", "revealed": "8deaff", "anchored": "f9c669", "veils": "372a50"}
	for layer in palette:
		for cell: Vector2i in archive.get(layer, []):
			if seen.has(cell):
				draw_rect(Rect2(Vector2(cell) * step, Vector2.ONE * step), Color(palette[layer]))
	for marker: Dictionary in map_data.get("markers", []):
		if marker.kind == "lost_page" and archive.get("revealed", []).is_empty():
			continue
		var cell: Vector2i = marker["cell"]
		if seen.has(cell) and not str(marker.get("name", "")).is_empty():
			_draw_marker(marker, (Vector2(cell) + Vector2.ONE * 0.5) * step, maxf(2.0, step * 0.41))

func _draw_terrain(terrain: String, step: float, color: Color) -> void:
	for cell: Vector2i in map_data.get(terrain, []):
		if seen.has(cell):
			draw_rect(Rect2(Vector2(cell) * step, Vector2.ONE * step), color)

func _draw_marker(marker: Dictionary, center: Vector2, radius: float) -> void:
	var kind := str(marker["kind"])
	if marker.get("done"):
		draw_arc(center, radius, 0, TAU, 10, Color.SILVER)
	elif kind in ["checkpoint", "lift_up", "lift_down", "exit"]:
		draw_colored_polygon(PackedVector2Array([center + Vector2.UP * radius, center + Vector2(1, 1) * radius, center + Vector2(-1, 1) * radius]), Color.TURQUOISE)
	elif "gate" in kind or kind in ["boss", "shortcut", "bridge"]:
		draw_rect(Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2), Color.SALMON)
	elif "lever" in kind or "secret" in kind or kind == "warden_bell":
		draw_colored_polygon(PackedVector2Array([center + Vector2.UP * radius, center + Vector2.RIGHT * radius, center + Vector2.DOWN * radius, center + Vector2.LEFT * radius]), Color.PLUM)
	else:
		draw_circle(center, radius, Color.GOLD)
