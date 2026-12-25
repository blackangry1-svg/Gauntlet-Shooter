class_name AdventureWorld
extends Node3D

signal floor_built(index: int)
signal travel_requested(index: int)
signal message(text: String)
signal chart_changed
signal ending_requested
signal merchant_requested
signal refuge_requested

var Maze = load("res:/" + "/scripts/adventure_maze.gd")
var Feature = load("res:/" + "/scripts/adventure_feature.gd")
const BELLCOURT_DAIS := Vector2i(6, 8)
const BELLCOURT_POSTERN := Vector2i(7, 6)
const BELLCOURT_STONE_SPACING := 3.0
const BELLCOURT_STEP_HEIGHT := 0.6

const Courts = preload("res:/" + "/scripts/guardian_courts.gd")
const Roads = preload("res:/" + "/scripts/pilgrim_roads.gd")
const Dress = preload("res:/" + "/scripts/dungeon_dress.gd")
const Archive = preload("res:/" + "/scripts/aether_archive.gd")
const WindChasm = preload("res:/" + "/scripts/wind_chasm.gd")
const ForgeLake = preload("res:/" + "/scripts/forge_lake.gd")
const LAKE_ROOM := Rect2i(25, 5, 5, 7)
const LAKE_BASIN := Rect2i(26, 6, 3, 5)
const LAKE_NEAR_DOCK := Vector2i(29, 9)
const LAKE_FAR_DOCK := Vector2i(25, 7)
const LAKE_POSTERN := Vector2i(24, 7)
const LAKE_BED_Y := -6.0
const LAKE_WATERLINE := -0.25

var archive: Archive
var state: Node
var current_floor: int = 0
var current_floor_node: Node3D
var cell_size: float = 3.0
var grid: Array[String] = []
var features: Dictionary = {}
var floor_specs: Array[Dictionary] = []
var active_spec: Dictionary = {}
var bridge_deck: StaticBody3D
var bridge_visual: MeshInstance3D
var _hazard_cells: Dictionary = {}
var _hazard_clock: float = 0.0
var _burn_cooldown: float = 0.0
var _wind_recovery_bank := WindChasm.EAST
var _underwater_environment: Environment
var _prior_camera_environment: Environment
var _materials: Dictionary = {}
var _stats: Dictionary = {}
var _blocked_cache: Dictionary = {}
var _navigation_blocked: Dictionary = {}
var _navigation_revision: int = 0
var _feature_flags: Dictionary = {}
var _seal_road := false

func configure(adventure_state: Node) -> void:
	state = adventure_state
	_ensure_specs()
	if state != null and not state.progression_changed.is_connected(_progress_changed):
		state.progression_changed.connect(_progress_changed)

func _progress_changed() -> void:
	refresh_features(false)

func _ensure_specs() -> void:
	if not floor_specs.is_empty():
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res:/" + "/ELEMENTAL_LABYRINTHS_V1.json"))
	if not parsed is Dictionary or not parsed.has("floors"):
		push_error("Elemental maze specification is missing or invalid.")
		return
	for index in range(parsed["floors"].size()):
		var source: Dictionary = parsed["floors"][index]
		var spec: Dictionary = source.duplicate(true)
		spec["metrics"] = get_floor_metrics(index)
		spec["color"] = Color(str(source.get("color", "#806f4b")))
		spec["boss_spawn"] = cell_to_world_for_floor(Maze.point(source["markers"]["boss"]), index) + Vector3(0, 0.05, 0)
		spec["entry_spawn"] = cell_to_world_for_floor(Maze.point(source["markers"]["entry"]), index) + Vector3(0, 0.08, 0)
		floor_specs.append(spec)

func get_floor_spec(index: int) -> Dictionary:
	_ensure_specs()
	if index < 0 or index >= floor_specs.size():
		return {}
	var spec: Dictionary = floor_specs[index].duplicate(true)
	spec["features"] = _feature_definitions(spec, index)
	if index == 2:
		ForgeLake.shape_maze(spec)
	elif index == 3:
		WindChasm.shape_maze(spec)
	elif index == 4:
		Archive.shape_maze(spec)
	spec["enemy_spawns"] = _enemy_spawns(spec, index)
	if index == 0:
		# Resolve legacy items and squads against their original maze before carving the court.
		for cell: Vector2i in [Vector2i(6, 7), BELLCOURT_DAIS, BELLCOURT_POSTERN]:
			var row: String = spec["grid"][cell.y]
			spec["grid"][cell.y] = row.left(cell.x) + "." + row.substr(cell.x + 1)
	elif index == 1:
		for z in range(LAKE_ROOM.position.y, LAKE_ROOM.end.y):
			var row: String = spec["grid"][z]
			spec["grid"][z] = row.left(LAKE_ROOM.position.x) + ".".repeat(LAKE_ROOM.size.x) + row.substr(LAKE_ROOM.end.x)
		var sluice_row: String = spec["grid"][LAKE_POSTERN.y]
		spec["grid"][LAKE_POSTERN.y] = sluice_row.left(LAKE_POSTERN.x) + "." + sluice_row.substr(LAKE_POSTERN.x + 1)
	Courts.open_lanes(spec, index)
	Roads.add_journeys(self, spec, index)
	spec["refuge_zones"] = _refuge_zones(spec, index)
	spec["hidden_spawn"] = spec["enemy_spawns"][-1]["position"] if not spec["enemy_spawns"].is_empty() else spec["boss_spawn"]
	return spec

func load_floor(index: int) -> void:
	if floor_specs.is_empty():
		_ensure_specs()
	if index < 0 or index >= floor_specs.size():
		return
	if is_instance_valid(current_floor_node):
		remove_child(current_floor_node)
		current_floor_node.queue_free()
	features.clear()
	bridge_deck = null
	bridge_visual = null
	current_floor = index
	archive = Archive.new() if index == 4 else null
	if archive != null:
		archive.refresh(self)
	_wind_recovery_bank = WindChasm.EAST
	cell_size = float(get_floor_metrics(index)["cell_size"])
	active_spec = get_floor_spec(index)
	grid.clear()
	for row in active_spec["grid"]:
		grid.append(str(row))
	_rebuild_navigation_cache(true)
	current_floor_node = Node3D.new()
	current_floor_node.name = "ElementalFloor" + str(index)
	add_child(current_floor_node)
	_hazard_cells.clear()
	_hazard_clock = 0.0
	_burn_cooldown = 0.0
	for raw in active_spec["markers"].get("hazards", []):
		var cell: Vector2i = Maze.point(raw)
		var entry: Vector2i = Maze.point(active_spec["markers"]["entry"])
		if (current_floor == 1 and LAKE_ROOM.has_point(cell)) or (current_floor == 2 and ForgeLake.ROOM.has_point(cell)):
			continue
		if absi(cell.x - entry.x) + absi(cell.y - entry.y) > 4:
			_hazard_cells[Maze.cell_key(cell)] = true
	_build_geometry()
	_build_landmarks()
	Dress.decorate(self)
	Courts.dress(self)
	for definition in active_spec["features"]:
		var feature: Node = Feature.new()
		feature.configure(self, definition)
		current_floor_node.add_child(feature)
		features[str(definition["id"])] = feature
	if index in [2, 3]:
		var bridge_id := "wind_bridge" if index == 3 else "lava_bridge"
		bridge_deck = features[bridge_id].fire_bridge.deck
		bridge_visual = features[bridge_id].fire_bridge.flat
	refresh_features()
	floor_built.emit(index)

func get_floor_metrics(_index: int) -> Dictionary:
	return {"cell_size": 9.0, "wall_height": 5.4, "gate_size": Vector3(8.9, 5.4, 0.5)}

func cell_to_world_for_floor(cell: Vector2i, index: int) -> Vector3:
	var width: float = float(get_floor_metrics(index)["cell_size"])
	return Vector3(float(cell.x - 15) * width, 0.0, float(cell.y - 15) * width)

func _refuge_zones(spec: Dictionary, index: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var entry: Vector2i = Maze.point(spec["markers"]["entry"])
	var nearby := {}
	spec["refuge_lookup"] = nearby
	for feature in spec["features"]:
		if feature["kind"] in ["checkpoint", "lift_up", "lift_down"]:
			var center: Vector3 = cell_to_world_for_floor(feature["cell"], index) if feature["kind"] == "checkpoint" else feature["position"]
			center.y = 0.0
			# Both lifts already sit inside the central shrine's circle.
			if feature.kind != "checkpoint" and feature.cell == entry:
				continue
			var zone := {"id": feature["id"], "position": center, "radius": 7.0 if feature["kind"] == "checkpoint" else 3.0}
			result.append(zone)
			for z in range(-1, 2):
				for x in range(-1, 2):
					var nearby_cell: Vector2i = feature.cell + Vector2i(x,z)
					if not nearby.has(nearby_cell):
						nearby[nearby_cell] = []
					nearby[nearby_cell].append(zone)
	return result

func is_safe_refuge(position_value: Vector3) -> bool:
	if active_spec.is_empty():
		return false
	var key := world_to_cell(position_value)
	var nearby: Dictionary = active_spec.refuge_lookup
	if not nearby.has(key):
		return false
	for zone in nearby[key]:
		var center: Vector3 = zone["position"]
		if absf(position_value.y - center.y) > 2.5:
			continue
		var offset: Vector2 = Vector2(position_value.x - center.x, position_value.z - center.z)
		if offset.length_squared() <= float(zone["radius"]) * float(zone["radius"]):
			return true
	return false

func cell_to_world(cell: Vector2i) -> Vector3:
	return Vector3(float(cell.x - 15) * cell_size, 0.0, float(cell.y - 15) * cell_size)

func world_to_cell(position_value: Vector3) -> Vector2i:
	return Vector2i(roundi(position_value.x / cell_size) + 15, roundi(position_value.z / cell_size) + 15)

func get_spawn_position() -> Vector3:
	if state != null and int(state.checkpoint_floor) == current_floor:
		var checkpoint: Vector2i = state.checkpoint_cell
		if is_walkable(checkpoint) and (archive == null or not Archive.is_air(checkpoint)):
			return cell_to_world(checkpoint) + Vector3(0, 0.08, 0)
	return active_spec.get("entry_spawn", Vector3.ZERO)

func get_spawn_yaw() -> float:
	var entry: Vector2i = world_to_cell(get_spawn_position())
	var available: Array[Vector2i] = Maze.neighbors(grid, entry, _blocked_cells())
	if available.is_empty():
		return PI
	var direction: Vector3 = cell_to_world(available[0]) - cell_to_world(entry)
	return atan2(-direction.x, -direction.z)

func _lake_basin_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for z in range(LAKE_BASIN.position.y, LAKE_BASIN.end.y):
		for x in range(LAKE_BASIN.position.x, LAKE_BASIN.end.x):
			cells.append(Vector2i(x, z))
	return cells

func _fire_deck_seated() -> bool:
	return is_instance_valid(bridge_deck) and bridge_deck.collision_layer != 0 and state != null and state.has_flag(2, "bridge_lowered")

func _wind_deck_seated() -> bool:
	return is_instance_valid(bridge_deck) and bridge_deck.collision_layer != 0 and state != null and state.has_flag(3, "shortcut_open")

func _compute_blocked_cells() -> Dictionary:
	var blocked: Dictionary = {}
	if active_spec.is_empty():
		return blocked
	var markers: Dictionary = active_spec["markers"]
	if state == null or not state.has_flag(current_floor, "gate_open"):
		blocked[Maze.cell_key(Maze.point(markers["gate"]))] = true
	if state == null or not state.has_flag(current_floor, "shortcut_open"):
		blocked[Maze.cell_key(Maze.point(markers["shortcut"]))] = true
	if current_floor == 0:
		blocked[Maze.cell_key(BELLCOURT_DAIS)] = true
		if state == null or not state.has_flag(0, "bellcourt_open"):
			blocked[Maze.cell_key(BELLCOURT_POSTERN)] = true
	if current_floor == 1:
		for cell in _lake_basin_cells():
			blocked[Maze.cell_key(cell)] = true
		if state == null or not state.has_flag(1, "lake_shortcut_open"):
			blocked[Maze.cell_key(LAKE_POSTERN)] = true
	if current_floor == 2:
		var seated: bool = _fire_deck_seated()
		for cell: Vector2i in ForgeLake.basin_cells():
			if not seated or cell.x != ForgeLake.CENTER.x:
				blocked[Maze.cell_key(cell)] = true
	if current_floor == 3:
		var seated: bool = _wind_deck_seated()
		for cell: Vector2i in WindChasm.gap_cells():
			if not seated or cell.y != WindChasm.CENTER.y:
				blocked[Maze.cell_key(cell)] = true
	if archive != null:
		archive.mark_blocked(blocked)
	return blocked

func _rebuild_navigation_cache(force: bool = false) -> void:
	var updated: Dictionary = _compute_blocked_cells()
	if not force and updated == _blocked_cache:
		return
	_blocked_cache = updated
	_navigation_blocked.clear()
	for key in _blocked_cache:
		var parts: PackedStringArray = str(key).split(":")
		_navigation_blocked[Vector2i(int(parts[0]), int(parts[1]))] = true
	# Silver paths exist only for the bearer. Grounded enemies need the broad deck.
	if archive != null:
		if not archive.bound:
			for veil in Archive.DOORS:
				_navigation_blocked[veil] = true
		for cell in archive.air_cells():
			if not archive.bound or cell.y != Archive.BRIDGE_Y:
				_navigation_blocked[cell] = true
	_navigation_revision += 1

func _blocked_cells() -> Dictionary:
	return _blocked_cache

func can_enemy_enter(point: Vector3) -> bool:
	# Physics handles stone. This check includes level gaps even during a charge.
	return not _navigation_blocked.has(world_to_cell(point))

func get_navigation_revision() -> int:
	return _navigation_revision

func get_navigation_data() -> Dictionary:
	return {"grid": grid.duplicate(), "blocked": _navigation_blocked.duplicate(), "size": grid.size(), "revision": _navigation_revision, "floor": current_floor}

func is_walkable(cell: Vector2i) -> bool:
	return Maze.is_open(grid, cell, _blocked_cells())

func next_path_step(start: Vector2i, goal: Vector2i) -> Vector2i:
	var route: Array[Vector2i] = Maze.path(grid, start, goal, _blocked_cells())
	return route[1] if route.size() > 1 else start

func get_map_data() -> Dictionary:
	var markers: Array[Dictionary] = []
	for definition in active_spec.get("features", []):
		var done: bool = state != null and state.has_flag(current_floor, str(definition.get("flag", definition["id"])))
		markers.append({"id": definition["id"], "kind": definition["kind"], "cell": definition["cell"], "position": definition["position"], "name": definition.get("label", ""), "done": done})
	if active_spec.has("markers"):
		markers.append({"id": "guardian", "kind": "boss", "cell": Maze.point(active_spec["markers"]["boss"]), "position": active_spec["boss_spawn"], "name": active_spec["boss"], "done": state != null and state.has_flag(current_floor, "boss_defeated")})
	return {"archive": archive.chart() if archive != null else {}, "chasm_cells": WindChasm.gap_cells() if current_floor == 3 else [], "wind_platform_cells": WindChasm.pad_cells() if current_floor == 3 else [], "wind_bridge_cells": WindChasm.bridge_cells() if current_floor == 3 and _wind_deck_seated() else [], "water_cells": _lake_basin_cells() if current_floor == 1 else [], "lava_cells": ForgeLake.basin_cells() if current_floor == 2 else [], "fire_bridge_cells": ForgeLake.deck_cells() if current_floor == 2 and _fire_deck_seated() else [], "grid": grid.duplicate(), "markers": markers, "size": grid.size(), "floor": current_floor, "cell_size": cell_size}

func local_fires() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for feature in active_spec.get("features", []):
		if feature.kind == "checkpoint":
			found.append(feature)
	return found

func take_seal_road(hero: CharacterBody3D, ward: Node3D) -> bool:
	if not is_instance_valid(hero) or not is_instance_valid(ward) or state.current_floor != current_floor or not state.seal_road_open(current_floor):
		return false
	if ward != get_feature("sun_roots" if current_floor == 0 else "moon_grate") or not ward._within_reach(hero) or hero.hp <= 0.0:
		return false
	var entry: Node = get_feature("checkpoint")
	if not is_instance_valid(entry) or not is_walkable(entry.data.cell):
		return false
	var saved: bool = state.rest_at_refuge(current_floor,entry.data.cell)
	hero.checkpoint_respawn(get_spawn_position())
	hero.rotation.y = get_spawn_yaw()
	hero.camera.rotation.x = 0.0
	hero.camera.environment = null
	notify("Back at the entrance fire. The lifts are behind you." if saved else "Back at the entrance. Save failed, retry with F5.")
	return true

func travel_by_fire(hero: CharacterBody3D, destination: String) -> bool:
	if not state.has_flag(current_floor, "boss_defeated") or state.checkpoint_floor != current_floor:
		return false
	var fire: Node = get_feature(destination)
	if not is_instance_valid(fire) or fire.data.kind != "checkpoint":
		return false
	var cell: Vector2i = fire.data.cell
	if cell == state.checkpoint_cell or not state.fire_lit(current_floor, cell) or not is_walkable(cell):
		return false
	var resting := false
	for source in local_fires():
		if source.cell == state.checkpoint_cell and hero.global_position.distance_squared_to(source.position) < 4.0*4.0:
			resting = true
	if not resting:
		return false
	var saved: bool = state.rest_at_refuge(current_floor, cell)
	hero.checkpoint_respawn(get_spawn_position())
	hero.rotation.y = get_spawn_yaw()
	hero.camera.rotation.x = 0
	hero.camera.environment = null
	notify(str(fire.data.label) + ("    •    Journey saved" if saved else "    •    Save failed, retry with F5"))
	return true

func get_feature(id: String) -> Node:
	return features.get(id)

func get_debug_stats() -> Dictionary:
	var result: Dictionary = _stats.duplicate()
	result["active_floor"] = current_floor
	result["floor_children"] = get_child_count()
	result["features"] = features.size()
	result["cell_size"] = cell_size
	result["wall_height"] = get_floor_metrics(current_floor)["wall_height"]
	return result

func toggle_sight(player: Node) -> void:
	if archive != null:
		archive.toggle(self, player)
	elif state != null and state.has_item("aether_sight"):
		notify("Sight marks the ancient wards in your journal. Its paths lie on the fifth floor.")

func refresh_features(force := true) -> void:
	# A weapon change or XP reward does not move gates. A chest can signal once per item.
	if state != null and state.has_method("floor_flags"):
		var flags: Dictionary = state.floor_flags(current_floor)
		var road: bool = state.seal_road_open(current_floor)
		if not force and flags == _feature_flags and road == _seal_road:
			return
		_feature_flags = flags
		_seal_road = road
	if archive != null:
		archive.refresh(self)
	_rebuild_navigation_cache()
	for feature in features.values():
		if is_instance_valid(feature):
			feature.refresh()


func notify(text: String) -> void:
	message.emit(text)

func _definition(index: int, id: String, kind: String, cell: Vector2i, label_text: String, color_value: Color, extra: Dictionary = {}) -> Dictionary:
	var definition: Dictionary = {"id": id, "kind": kind, "cell": cell, "position": cell_to_world_for_floor(cell, index) + Vector3(0, 0.55, 0), "label": label_text, "color": color_value, "flag": id}
	definition.merge(extra, true)
	return definition

func _feature_definitions(spec: Dictionary, index: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var source_grid: Array = spec["grid"]
	var markers: Dictionary = spec["markers"]
	var entry: Vector2i = Maze.point(markers["entry"])
	var gate: Vector2i = Maze.point(markers["gate"])
	var shortcut: Vector2i = Maze.point(markers["shortcut"])
	var key_cell: Vector2i = Maze.point(markers["key"])
	var blocked: Dictionary = {Maze.cell_key(gate): true, Maze.cell_key(shortcut): true}
	var reserved: Dictionary = {}
	for value in markers.values():
		if value is Array and value.size() == 2 and value[0] is float:
			reserved[Maze.cell_key(Maze.point(value))] = true
		elif value is Array and value.size() == 2 and value[0] is int:
			reserved[Maze.cell_key(Maze.point(value))] = true
	var secret_cell: Vector2i = Maze.choose_branch(source_grid, entry, blocked, reserved)
	reserved[Maze.cell_key(secret_cell)] = true
	var merchant_cell: Vector2i = Maze.choose_branch(source_grid, entry, blocked, reserved, 1)
	reserved[Maze.cell_key(merchant_cell)] = true
	var loot_cell: Vector2i = Maze.choose_branch(source_grid, entry, blocked, reserved, 2)
	var door_rotation: float = PI * 0.5 if gate.x % 2 == 0 else 0.0
	result.append(_definition(index, "checkpoint", "checkpoint", entry, "Shore fire" if index == 0 else "Rest shrine", Color(0.2, 0.8, 0.7), {"position": cell_to_world_for_floor(entry, index) + Vector3(2.45, 0.32, 1.95)}))
	if index < 4:
		result.append(_definition(index, "lift_up", "lift_up", entry, "Lift to floor " + str(index + 2), Color(0.65, 0.52, 0.95), {"target_floor": index + 1, "position": cell_to_world_for_floor(entry, index) + Vector3(-2.6, 0.55, 1.45)}))
	if index > 0:
		result.append(_definition(index, "lift_down", "lift_down", entry, "Return to floor " + str(index), Color(0.4, 0.65, 0.9), {"target_floor": index - 1, "position": cell_to_world_for_floor(entry, index) + Vector3(-2.4, 0.55, -1.65)}))
	var key_kind: String = "water_key" if index == 1 else "key"
	var key_position: Vector3 = cell_to_world_for_floor(key_cell, index) + (Vector3(0, LAKE_BED_Y + 1.0, 0) if index == 1 else Vector3(0, 0.55, 0))
	result.append(_definition(index, "floor_key", key_kind, key_cell, str(spec["key"]), Color(1.0, 0.84, 0.15), {"flag": "key_collected", "position": key_position}))
	result.append(_definition(index, "key_gate", "gate", gate, "Key gate", Color(0.6, 0.4, 0.15), {"flag": "gate_open", "position": cell_to_world_for_floor(gate, index) + Vector3(0, 2.7, 0), "rotation_y": door_rotation}))
	result.append(_definition(index, "shortcut_gate", "shortcut", shortcut, "Return gate", Color(0.32, 0.6, 0.46), {"flag": "shortcut_open", "position": cell_to_world_for_floor(shortcut, index) + Vector3(0, 2.7, 0), "rotation_y": PI * 0.5 if shortcut.x % 2 == 0 else 0.0}))
	if index == 2:
		result.append(_definition(index, "return_lever", "fire_winch", ForgeLake.NORTH, "North return winch", Color(0.6, 0.77, 0.64), {"position": ForgeLake.WINCH, "flag": "shortcut_open"}))
	elif index == 3:
		result.append(_definition(3, "return_lever", "wind_winch", WindChasm.WEST, "West bridge windlass", Color(0.77, 0.65, 0.37), {"position": WindChasm.WINCH, "flag": "shortcut_open"}))
	else:
		result.append(_definition(index, "return_lever", "lever", Maze.point(markers["lever"]), "Return lever", Color(0.5, 0.9, 0.55), {"flag": "shortcut_open"}))
	result.append(_definition(index, "merchant", "merchant", merchant_cell, "Captive tower smith", Color(0.85, 0.6, 0.32), {"flag": "merchant_free"}))
	result.append(_definition(index, "supply_cache", "loot", loot_cell, "Hidden supplies", Color(0.9, 0.7, 0.3), {"flag": "supply_cache"}))
	if index == 0:
		var route: Array[Vector2i] = Maze.path(source_grid, entry, key_cell, blocked)
		var chest_cell: Vector2i = route[mini(5, route.size() - 1)] if not route.is_empty() else entry
		result.append(_definition(index, "weapon_chest", "chest", chest_cell, "Sword and buckler", Color(0.7, 0.45, 0.18), {"flag": "weapon_chest", "items": ["sword", "buckler"]}))
		var bell_position := cell_to_world_for_floor(BELLCOURT_DAIS, 0) + Vector3(BELLCOURT_STONE_SPACING, 2.95, 0)
		result.append(_definition(index, "warden_bell", "warden_bell", BELLCOURT_DAIS, "Warden's Bellcourt", Color(0.84, 0.61, 0.24), {"position": bell_position, "size": Vector3(0.85, 0.8, 0.85), "flag": "bellcourt_open"}))
		result.append(_definition(index, "bellcourt_postern", "shortcut", BELLCOURT_POSTERN, "Bellcourt postern", Color(0.43, 0.54, 0.38), {"position": cell_to_world_for_floor(BELLCOURT_POSTERN, 0) + Vector3.UP * 2.7, "flag": "bellcourt_open", "hint": "Ring the brass bell above the three court stones"}))
		result.append(_definition(index, "sun_roots", "secret_staff", secret_cell, "Sun-sealed roots", Color(0.5, 0.6, 0.22), {"flag": "sun_secret"}))
	elif index == 1:
		for dock: Vector2i in [LAKE_NEAR_DOCK, LAKE_FAR_DOCK]:
			var near_bank := dock == LAKE_NEAR_DOCK
			var inward := Vector3.LEFT if near_bank else Vector3.RIGHT
			var landing := cell_to_world_for_floor(dock, index)
			var dive := landing + inward * 6.5 + Vector3.DOWN * 2.7
			var descent_id := "dive_station" if near_bank else "far_bank_dive"
			var bubble_id := "return_bubble" if near_bank else "far_return_bubble"
			var bank_name := "East landing" if near_bank else "West sluice"
			result.append(_definition(index, descent_id, "dive_station", dock, bank_name + " · Dive", Color(0.2, 0.75, 0.85), {"position": landing + inward * 3.25 + Vector3.UP * 0.6, "dive_position": dive, "dive_yaw": PI * 0.5 if near_bank else -PI * 0.5}))
			result.append(_definition(index, bubble_id, "return_bubble", dock + Vector2i(-1 if near_bank else 1, 0), bank_name + " · Surface", Color(0.4, 0.95, 0.92), {"position": dive + Vector3(0, 0.7, 1.2), "landing_position": landing + Vector3.UP * 0.08}))
		result.append(_definition(index, "lake_winch", "lake_winch", LAKE_FAR_DOCK, "West sluice winch", Color(0.95, 0.66, 0.23), {"position": cell_to_world_for_floor(LAKE_FAR_DOCK, index) + Vector3(-2.6, 0.8, 0), "flag": "lake_shortcut_open"}))
		result.append(_definition(index, "lake_shortcut_gate", "shortcut", LAKE_POSTERN, "West sluice", Color(0.26, 0.54, 0.57), {"position": cell_to_world_for_floor(LAKE_POSTERN, index) + Vector3.UP * 2.7, "rotation_y": PI * 0.5, "flag": "lake_shortcut_open", "hint": "The winch stands on the lake side of this sluice."}))
	elif index == 2:
		result.append(_definition(index, "lava_bridge", "bridge", ForgeLake.CENTER, "Foundry drawbridge", Color(0.43, 0.31, 0.22), {"flag": "bridge_lowered", "position": cell_to_world_for_floor(ForgeLake.CENTER, index), "span": 27.0, "width": 8.8, "rotation_y": 0.0}))
		result.append(_definition(index, "bridge_lever", "bridge_lever", ForgeLake.LEVER_CELL, "Forge release lever", Color(1.0, 0.69, 0.34), {"flag": "bridge_lowered", "position": ForgeLake.LEVER, "rotation_y": atan2(-26.0, 18.0)}))
		result.append(_definition(index, "fletcher_cache", "fire_quiver", Vector2i(26, 21), "Foundry arrows", Color(0.69, 0.51, 0.30), {"position": Vector3(96.5, 0.72, 54.0)}))
		result.append(_definition(index, "moon_grate", "secret_spear", secret_cell, "Moon-sealed grate", Color(0.6, 0.65, 0.8), {"flag": "moon_secret"}))
	elif index == 3:
		WindChasm.add_features(self, result)
	elif index == 4:
		Archive.add_features(self, result)
		result.append(_definition(4, "archive_refuge", "checkpoint", Archive.TRIAL_SPAWN, "Archivist's fire", Color("84dbc4"), {"position": cell_to_world_for_floor(Archive.TRIAL_SPAWN, 4) + Vector3(0, 0.36, -2.75)}))
	if index < 4:
		result.append(_definition(index, "guardian_exit", "exit", Maze.point(markers["exit"]), "Guardian lift", Color(0.8, 0.7, 1.0), {"target_floor": index + 1}))
	for definition in result:
		if definition["kind"] in ["gate", "shortcut"]:
			definition["size"] = get_floor_metrics(index)["gate_size"]
	return result

func _enemy_spawns(spec: Dictionary, index: int) -> Array[Dictionary]:
	var rosters: Array = [["thornbound_revenant", "cave_spider", "moss_troll", "barrow_knight"], ["mire_hag", "frost_wraith"], ["ember_imp", "ash_zealot"], ["storm_gargoyle", "tempest_harpy"], ["rune_sentinel", "mirror_duelist", "barrow_knight"]]
	var hidden_ids: Array[String] = ["barrow_knight", "frost_wraith", "barrow_knight", "storm_gargoyle", "mirror_duelist"]
	var reserved: Dictionary = {}
	var hidden_cell: Vector2i = Maze.point(spec["markers"]["key"])
	for definition in spec["features"]:
		reserved[Maze.cell_key(definition["cell"])] = true
		if definition["kind"] in ["secret_staff", "secret_spear"] or (index not in [0, 2] and definition["kind"] == "loot"):
			hidden_cell = definition["cell"]
	if index == 0:
		return _earth_enemy_spawns(spec, reserved, hidden_cell)
	var entry: Vector2i = Maze.point(spec["markers"]["entry"])
	var boss_cell: Vector2i = Maze.point(spec["markers"]["boss"])
	var candidates: Array[Dictionary] = []
	for z in range(spec["grid"].size()):
		for x in range(str(spec["grid"][z]).length()):
			var cell: Vector2i = Vector2i(x, z)
			if (index == 1 and LAKE_BASIN.has_point(cell)) or (index == 2 and ForgeLake.BASIN.has_point(cell)) or (index == 3 and WindChasm.GAP.has_point(cell)) or (index == 4 and (Archive.ROOM.has_point(cell) or cell in Archive.DOORS)):
				continue
			if not Maze.is_open(spec["grid"], cell) or reserved.has(Maze.cell_key(cell)):
				continue
			if absi(x - entry.x) + absi(z - entry.y) < 8 or absi(x - boss_cell.x) + absi(z - boss_cell.y) < 5:
				continue
			candidates.append({"cell": cell, "score": posmod(x * 37 + z * 17 + int(spec["seed"]), 101)})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["score"] < b["score"])
	var result: Array[Dictionary] = []
	for candidate in candidates:
		var cell: Vector2i = candidate["cell"]
		var separated: bool = true
		for existing in result:
			var other: Vector2i = existing["cell"]
			if absi(cell.x - other.x) + absi(cell.y - other.y) < 4:
				separated = false
		if separated:
			result.append({"id": rosters[index][result.size() % rosters[index].size()], "position": cell_to_world_for_floor(cell, index) + Vector3(0, 0.05, 0), "cell": cell})
		if result.size() == 7:
			break
	result.append({"id": hidden_ids[index], "position": cell_to_world_for_floor(hidden_cell, index) + Vector3(0, 0.05, 0), "cell": hidden_cell, "hidden": true, "keeper": index == 2, "unlock_flag": "moon_secret" if index == 2 else "hidden_guardian_awake"})
	return result

func _earth_enemy_spawns(spec: Dictionary, reserved: Dictionary, hidden_cell: Vector2i) -> Array[Dictionary]:
	var cells: Array[Vector2i] = [Vector2i(3, 3), Vector2i(5, 7), Vector2i(11, 11), Vector2i(21, 7), Vector2i(25, 3), Vector2i(25, 15), Vector2i(21, 21), Vector2i(9, 27)]
	var squads: Array = [["thornbound_revenant", "cave_spider", "cave_spider"], ["thornbound_revenant", "moss_troll", "cave_spider"], ["barrow_knight", "thornbound_revenant", "cave_spider"], ["moss_troll", "thornbound_revenant", "cave_spider"], ["barrow_knight", "moss_troll", "cave_spider"], ["moss_troll", "barrow_knight", "thornbound_revenant"], ["barrow_knight", "thornbound_revenant", "cave_spider"], ["moss_troll", "barrow_knight", "cave_spider"]]
	var tiers: Array[int] = [1, 1, 2, 2, 2, 3, 3, 3]
	var lanes: Array[Vector3] = [Vector3(-1.25, 0, -0.75), Vector3(1.25, 0, -0.75), Vector3(0, 0, 1.25)]
	var result: Array[Dictionary] = []
	for group in range(cells.size()):
		var cell: Vector2i = cells[group]
		if not Maze.is_open(spec["grid"], cell) or reserved.has(Maze.cell_key(cell)):
			push_error("Earth squad cell conflicts with authored maze features.")
		for member in range(3):
			result.append({"id": squads[group][member], "position": cell_to_world_for_floor(cell, 0) + lanes[member] + Vector3(0, 0.05, 0), "cell": cell, "group_id": group, "combat_level": tiers[group], "lane_offset": lanes[member]})
	result.append({"id": "barrow_knight", "position": cell_to_world_for_floor(hidden_cell, 0) + Vector3(0, 0.05, 0), "cell": hidden_cell, "hidden": true, "keeper": true, "unlock_flag": "sun_secret", "combat_level": 3})
	return result

func _material(key: String, color_value: Color, texture_name: String = "") -> StandardMaterial3D:
	if _materials.has(key):
		return _materials[key]
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color_value
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.roughness = 1.0
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if key in ["wall0", "wall1", "wall2", "wall3", "wall4"]:
		material.uv1_scale = Vector3(3.0, 1.6875, 1.0)
	elif key in ["floor0", "floor1", "floor2", "floor3", "floor4"]:
		material.uv1_scale = Vector3(3.0, 3.0, 1.0)
	if texture_name in ["aqueduct_floor.jpg", "aqueduct_wall.jpg"] or key in ["wall2", "floor2", "wall3", "floor3", "wall4", "floor4"]:
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if not texture_name.is_empty():
		var path: String = "res:/" + "/assets/textures/" + texture_name
		if ResourceLoader.exists(path):
			material.albedo_texture = load(path)
	_materials[key] = material
	return material

func _multimesh(name_value: String, transforms: Array[Transform3D], material: Material) -> void:
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.name = name_value
	var batch: MultiMesh = MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	var cube: BoxMesh = BoxMesh.new()
	cube.size = Vector3.ONE
	batch.mesh = cube
	batch.instance_count = transforms.size()
	for i in range(transforms.size()):
		batch.set_instance_transform(i, transforms[i])
	instance.multimesh = batch
	instance.material_override = material
	current_floor_node.add_child(instance)

func _collider_runs(rectangles: Array[Dictionary], height: float, y: float, name_value: String) -> int:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = name_value
	body.collision_layer = 1
	body.collision_mask = 0
	for rect in rectangles:
		var cell: Vector2i = rect["cell"]
		var extent: Vector2i = rect["size"]
		var collider: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(extent.x * cell_size, height, extent.y * cell_size)
		collider.shape = box
		collider.position = cell_to_world(cell) + Vector3((extent.x - 1) * cell_size * 0.5, y, (extent.y - 1) * cell_size * 0.5)
		body.add_child(collider)
	current_floor_node.add_child(body)
	return rectangles.size()

func _box_visual(name_value: String, position_value: Vector3, size_value: Vector3, material: Material) -> MeshInstance3D:
	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	mesh_instance.name = name_value
	var box: BoxMesh = BoxMesh.new()
	box.size = size_value
	mesh_instance.mesh = box
	mesh_instance.position = position_value
	mesh_instance.material_override = material
	current_floor_node.add_child(mesh_instance)
	return mesh_instance

func _build_geometry() -> void:
	var wall_names: Array[String] = ["wall.jpg", "aqueduct_wall.jpg", "wall.jpg", "gale_wall.jpg", "throne_wall.jpg"]
	var floor_names: Array[String] = ["floor.jpg", "aqueduct_floor.jpg", "floor.jpg", "gale_floor.jpg", "throne_floor.jpg"]
	var stage_wall_height: float = float(get_floor_metrics(current_floor)["wall_height"])
	var stone_tint := Color(0.82, 0.75, 0.69) if current_floor == 2 else Color.WHITE
	var wall_material: Material
	var floor_material: Material
	if current_floor == 3:
		var paving := ShaderMaterial.new()
		paving.shader = preload("res:/" + "/assets/wind_ruin.gdshader")
		paving.set_shader_parameter("rock", load("res:/" + "/assets/textures/floor.jpg"))
		floor_material = paving
		var masonry := paving.duplicate() as ShaderMaterial
		masonry.set_shader_parameter("wall", true)
		wall_material = masonry
	else:
		wall_material = _material("wall" + str(current_floor), stone_tint, wall_names[current_floor])
		floor_material = _material("floor" + str(current_floor), stone_tint, floor_names[current_floor])
	var wall_transforms: Array[Transform3D] = []
	var floor_transforms: Array[Transform3D] = []
	var sand_transforms: Array[Transform3D] = []
	var omitted: Dictionary = {}
	if current_floor == 1:
		for cell in _lake_basin_cells():
			omitted[Maze.cell_key(cell)] = true
	elif current_floor == 2:
		for cell: Vector2i in ForgeLake.basin_cells():
			omitted[Maze.cell_key(cell)] = true
	elif current_floor == 3:
		for cell: Vector2i in WindChasm.gap_cells():
			omitted[Maze.cell_key(cell)] = true
	elif archive != null:
		for cell in archive.air_cells():
			omitted[Maze.cell_key(cell)] = true
	for z in range(grid.size()):
		for x in range(grid[z].length()):
			var cell: Vector2i = Vector2i(x, z)
			var origin: Vector3 = cell_to_world(cell)
			if grid[z].substr(x, 1) == "#":
				# A continuous collision rim still keeps the hero on the strand.
				if current_floor == 0 and x < 5 and z < 5 and (x == 0 or z == 0):
					continue
				var wall_height: float = stage_wall_height
				wall_transforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(cell_size, wall_height, cell_size)), origin + Vector3(0, wall_height * 0.5, 0)))
			elif not omitted.has(Maze.cell_key(cell)):
				var transform: Transform3D = Transform3D(Basis.IDENTITY.scaled(Vector3(cell_size, 0.12, cell_size)), origin + Vector3(0, -0.06, 0))
				if current_floor == 0 and x < 6 and z < 6:
					sand_transforms.append(transform)
				else:
					floor_transforms.append(transform)
	_multimesh("MazeWalls", wall_transforms, wall_material)
	_multimesh("MazeFloor", floor_transforms, floor_material)
	if not sand_transforms.is_empty():
		var tidal := ShaderMaterial.new()
		tidal.shader = preload("res:/" + "/assets/tidal_sand.gdshader")
		_multimesh("ShoreSand", sand_transforms, tidal)
	var wall_runs: int = _collider_runs(Maze.merged_runs(grid, true), stage_wall_height, stage_wall_height * 0.5, "MergedWallPhysics")
	var floor_runs: int = _collider_runs(Maze.merged_runs(grid, false, omitted), 0.12, -0.06, "MergedFloorPhysics")
	_stats = {"wall_instances": wall_transforms.size(), "floor_instances": floor_transforms.size() + sand_transforms.size(), "wall_collision_runs": wall_runs, "floor_collision_runs": floor_runs, "wall_batches": 1}
	if current_floor == 0:
		_build_bellcourt()
		_build_earth_skyline()
		var surf := ShaderMaterial.new()
		surf.shader = preload("res:/" + "/assets/tidal_sand.gdshader")
		surf.set_shader_parameter("surf", true)
		_box_visual("ShoreSea", Vector3(-395, -0.08, -395), Vector3(610, 0.1, 610), surf)
	if current_floor == 1:
		_build_lake()
		for key in _hazard_cells:
			var parts: PackedStringArray = str(key).split(":")
			_box_visual("ShallowWater", cell_to_world(Vector2i(int(parts[0]), int(parts[1]))) + Vector3(0, 0.03, 0), Vector3(cell_size - 0.1, 0.04, cell_size - 0.1), _material("shallow_water", Color(0.16, 0.42, 0.58)))
	if current_floor == 2:
		ForgeLake.build(self)
		for key in _hazard_cells:
			var parts: PackedStringArray = str(key).split(":")
			_box_visual("HotLava", cell_to_world(Vector2i(int(parts[0]), int(parts[1]))) + Vector3(0, 0.03, 0), Vector3(cell_size - 0.10, 0.04, cell_size - 0.10), _material("lava", Color(1.0, 0.94, 0.80), "forge_floor.jpg"))
	if current_floor == 3:
		WindChasm.build(self)
	if archive != null:
		archive.build(self)

func _build_bellcourt() -> void:
	var origin := cell_to_world(BELLCOURT_DAIS)
	var plinths := StaticBody3D.new()
	plinths.name = "BellcourtPlinths"
	current_floor_node.add_child(plinths)
	var stones: Array[Transform3D] = []
	var landing_edges: Array[Transform3D] = []
	for i: int in range(3):
		var height := BELLCOURT_STEP_HEIGHT * (i + 1)
		var shape := BoxShape3D.new()
		shape.size = Vector3(2.0, height, 2.8)
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = origin + Vector3((i - 1) * BELLCOURT_STONE_SPACING, height * 0.5, 0)
		plinths.add_child(collider)
		stones.append(Transform3D(Basis.IDENTITY.scaled(shape.size), collider.position))
		var edge := Vector3(2.03, 0.08, 2.83)
		landing_edges.append(Transform3D(Basis.IDENTITY.scaled(edge), collider.position + Vector3.UP * (0.5 * height - 0.035)))
	_multimesh("BellcourtLandingEdges", landing_edges, _material("worn_limestone", Color(0.83, 0.76, 0.54)))
	_multimesh("BellcourtStones", stones, _material("court_stone", Color(0.74, 0.83, 0.66), "wall.jpg"))
	var bell_base := origin + Vector3.RIGHT * BELLCOURT_STONE_SPACING
	var timbers: Array[Transform3D] = []
	for z: float in [-0.9, 0.9]:
		timbers.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.24, 2.65, 0.24)), bell_base + Vector3(0, 3.125, z)))
	timbers.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.38, 0.32, 2.25)), bell_base + Vector3.UP * 4.36))
	timbers.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.1, 0.95, 0.1)), bell_base + Vector3.UP * 3.77))
	_multimesh("BellcourtYoke", timbers, _material("court_timber", Color(0.36, 0.25, 0.15)))
	var cloth := _material("court_banner", Color(0.65, 0.14, 0.09))
	_box_visual("WardenStandard", bell_base + Vector3(0, 3.58, 1.09), Vector3(0.77, 1.48, 0.055), cloth)

func _build_earth_skyline() -> void:
	var transforms: Array[Transform3D] = []
	for i in range(24):
		var angle: float = TAU * float(i) / 24.0
		var radius: float = 250.0 + float(i % 4) * 16.0
		var height: float = 12.0 + float((i * 7) % 31)
		var size_value: Vector3 = Vector3(7.0 + float(i % 3) * 4.0, height, 9.0)
		var center: Vector3 = Vector3(cos(angle) * radius, height * 0.5 - 1.0, sin(angle) * radius)
		transforms.append(Transform3D(Basis.IDENTITY.scaled(size_value), center))
	_multimesh("EarthDistantSkyline", transforms, _material("earth_skyline", Color(0.1, 0.18, 0.16)))
	var skyline := current_floor_node.get_node("EarthDistantSkyline") as MultiMeshInstance3D
	skyline.multimesh.mesh = Dress.watchtower()
	skyline.material_override = null
	_stats["skyline_instances"] = transforms.size()

func _build_lake() -> void:
	var center := (cell_to_world(LAKE_BASIN.position) + cell_to_world(LAKE_BASIN.end - Vector2i.ONE)) * 0.5
	var span := Vector2(LAKE_BASIN.size) * cell_size
	var half := span * 0.5
	var body := StaticBody3D.new()
	body.name = "LakeBasinPhysics"
	body.collision_layer = 1
	body.collision_mask = 0
	current_floor_node.add_child(body)
	var bed_pos := center + Vector3.UP * (LAKE_BED_Y - 0.125)
	var bed_size := Vector3(span.x, 0.25, span.y)
	_lake_collider(body, bed_pos, bed_size)
	var bed := _material("lakebed", Color(0.38, 0.58, 0.57), "aqueduct_floor.jpg")
	bed.uv1_scale = Vector3(span.x / 3.0, span.y / 3.0, 1.0)
	_box_visual("LakeBed", bed_pos, bed_size, bed)
	var stone := _material("lake_arch_stone", Color(0.48, 0.60, 0.63), "aqueduct_wall.jpg")
	var stones: Array[Transform3D] = []
	for sign_value: float in [-1.0, 1.0]:
		var long_side := center + Vector3(sign_value * (half.x + 0.12), LAKE_BED_Y * 0.5, 0)
		var long_size := Vector3(0.24, -LAKE_BED_Y, span.y + 0.48)
		var end_side := center + Vector3(0, LAKE_BED_Y * 0.5, sign_value * (half.y + 0.12))
		var end_size := Vector3(span.x, -LAKE_BED_Y, 0.24)
		_lake_collider(body, long_side, long_size)
		_lake_collider(body, end_side, end_size)
		stones.append(Transform3D(Basis.IDENTITY.scaled(long_size), long_side))
		stones.append(Transform3D(Basis.IDENTITY.scaled(end_size), end_side))
	# Three stone spans frame the key and docks. Only their ground-level piers need physics.
	for z: float in [-18.0, 0.0, 18.0]:
		var span_origin := center + Vector3.BACK * z
		for side: float in [-1.0, 1.0]:
			var pier_pos := span_origin + Vector3(side * (half.x + 1.3), 2.5, 0)
			var pier_size := Vector3(1.2, 5.0, 1.5)
			_lake_collider(body, pier_pos, pier_size)
			stones.append(Transform3D(Basis.IDENTITY.scaled(pier_size), pier_pos))
			var spring := pier_pos + Vector3.UP * 2.35
			var knee := span_origin + Vector3(side * 9.0, 7.65, 0)
			var crown := span_origin + Vector3.UP * 8.8
			for segment: Array in [[spring, knee], [knee, crown]]:
				var a: Vector3 = segment[0]
				var b: Vector3 = segment[1]
				var beam := Basis(Vector3.BACK, atan2(b.y - a.y, b.x - a.x)) * Basis.from_scale(Vector3(a.distance_to(b) + 0.12, 0.85, 1.5))
				stones.append(Transform3D(beam, (a + b) * 0.5))
	_multimesh("LakeAqueductStone", stones, stone)
	# The distant aqueduct vault is painted into the sky above the suspended bells.
	var extent := grid.size() * cell_size
	var boundary: Array[Transform3D] = []
	var outer_edge := extent * 0.5 - 0.25
	for side: float in [-1.0, 1.0]:
		boundary.append(Transform3D(Basis.from_scale(Vector3(0.5, 4.1, extent)), Vector3(side * outer_edge, 7.4, 0)))
		boundary.append(Transform3D(Basis.from_scale(Vector3(extent, 4.1, 0.5)), Vector3(0, 7.4, side * outer_edge)))
	_multimesh("CavernUpperWalls", boundary, _material("aqueduct_dark_stone", Color(0.20, 0.28, 0.30)))
	var surface := ShaderMaterial.new()
	surface.shader = load("res:/" + "/assets/lake_surface.gdshader")
	surface.set_shader_parameter("half_span", half)
	_box_visual("LakeWaterSurface", center + Vector3.UP * LAKE_WATERLINE, Vector3(span.x, 0.04, span.y), surface)
	# A static amber dais identifies the key on the lakebed. Turquoise stripes mark surfacing bells.
	var gold := _material("tide_key_brass", Color(0.91, 0.65, 0.24))
	var key_center := cell_to_world(Maze.point(active_spec["markers"]["key"]))
	_box_visual("DrownedKeyDais", key_center + Vector3.UP * (LAKE_BED_Y + 0.018), Vector3(2.8, 0.036, 2.8), stone)
	var inlay: Array[Transform3D] = []
	for direction: Vector3 in [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT]:
		var inlay_size := Vector3(0.28, 0.04, 1.45) if direction.z != 0 else Vector3(1.45, 0.04, 0.28)
		inlay.append(Transform3D(Basis.IDENTITY.scaled(inlay_size), key_center + direction * 2.2 + Vector3.UP * (LAKE_BED_Y + 0.03)))
	_multimesh("KeyCompassInlay", inlay, gold)
	var turquoise := _material("surfacing_stones", Color(0.28, 0.77, 0.74))
	var guides: Array[Transform3D] = []
	for dock: Vector2i in [LAKE_NEAR_DOCK, LAKE_FAR_DOCK]:
		var inward := Vector3.LEFT if dock == LAKE_NEAR_DOCK else Vector3.RIGHT
		var rim := cell_to_world(dock) + inward * (cell_size * 0.5)
		for offset: float in [-1.9, 1.9]:
			guides.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1.7, 0.055, 0.19)), rim - inward * 0.85 + Vector3(0, 0.03, offset)))
			guides.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.10, 5.8, 0.19)), rim + inward * 0.06 + Vector3(0, -3.0, offset)))
	_multimesh("SurfacingBellTiles", guides, turquoise)
	_stats["lake_basin_cells"] = LAKE_BASIN.get_area()
	_stats["lake_physics_shapes"] = body.get_child_count()

func _lake_collider(body: StaticBody3D, position_value: Vector3, size_value: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size_value
	var collider := CollisionShape3D.new()
	collider.shape = box
	collider.position = position_value
	body.add_child(collider)

func _build_landmarks() -> void:
	var landmark_cells: Array = active_spec["markers"].get("landmarks", [])
	var landmark_names: Array = active_spec.get("landmarks", [])
	for i in range(landmark_cells.size()):
		var cell: Vector2i = Maze.point(landmark_cells[i])
		if active_spec.court.has_point(cell) or (current_floor == 4 and Archive.ROOM.has_point(cell)):
			continue
		var origin: Vector3 = cell_to_world(cell)
		_box_visual("Landmark" + str(i), origin + Vector3(0.95, 1.0, 0.85), Vector3(0.65, 2.0, 0.65), _material("landmark" + str(current_floor), active_spec["color"].lightened(0.2)))
		var label: Label3D = Label3D.new()
		label.position = origin + Vector3(0, 2.5, 0)
		label.text = str(landmark_names[i]) if i < landmark_names.size() else "Landmark"
		label.font_size = 28
		label.pixel_size = 0.0015
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.visibility_range_begin = 2.5
		label.visibility_range_end = 10.0
		current_floor_node.add_child(label)

func begin_dive(player: Node, station: Dictionary = {}) -> void:
	if current_floor != 1:
		return
	if state == null or not state.has_item("tide_charm"):
		notify("The Tide Charm is needed to breathe below the water.")
		return
	if station.is_empty():
		station = features["dive_station"].data
	_enter_lake(player, station["dive_position"], float(station["dive_yaw"]))

func _enter_lake(player: Node, position_value: Vector3, yaw: float) -> void:
	player.global_position = position_value
	player.rotation.y = yaw
	player.velocity = Vector3.ZERO
	if player.has_method("set_diving"):
		player.set_diving(true)
	if player.has_method("set_swim_limits"):
		player.set_swim_limits(LAKE_BED_Y + 0.05, -2.1)
	if "camera" in player and is_instance_valid(player.camera):
		player.camera.rotation.x = -0.22
		if player.camera.environment != _underwater_environment or _underwater_environment == null:
			_prior_camera_environment = player.camera.environment
		if _underwater_environment == null:
			_underwater_environment = Environment.new()
			_underwater_environment.background_mode = Environment.BG_COLOR
			_underwater_environment.background_color = Color(0.04, 0.16, 0.23)
			_underwater_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			_underwater_environment.ambient_light_color = Color(0.3, 0.55, 0.7)
			_underwater_environment.ambient_light_energy = 0.65
			_underwater_environment.fog_enabled = true
			_underwater_environment.fog_light_color = Color(0.10, 0.32, 0.38)
			_underwater_environment.fog_density = 0.032
		player.camera.environment = _underwater_environment
	notify("Swim forward where you look. Dive to the amber key, then follow the turquoise tiles to a surfacing bell.")

func end_dive(player: Node, bubble: Dictionary = {}) -> void:
	if current_floor != 1:
		return
	if bubble.is_empty():
		bubble = features["return_bubble"].data
	player.global_position = bubble["landing_position"]
	player.velocity = Vector3.ZERO
	if player.has_method("set_diving"):
		player.set_diving(false)
	if "camera" in player and is_instance_valid(player.camera):
		player.camera.environment = _prior_camera_environment
		player.camera.rotation.x = 0.0
	notify("Returned to the dry landing.")

func fire_hazard_damage(chasm: bool = false) -> float:
	if state == null or not state.has_item("ember_sigil"):
		return 35.0 if chasm else 12.0
	var tier: int = clampi(state.tool_level("ember_sigil"), 1, 3)
	return 35.0 - 7.0 * float(tier - 1) if chasm else 4.0 - float(tier)

func _physics_process(delta: float) -> void:
	_hazard_clock += delta
	_burn_cooldown = maxf(0.0, _burn_cooldown - delta)
	if _hazard_clock < 0.1 or current_floor_node == null:
		return
	_hazard_clock = 0.0
	for player in get_tree().get_nodes_in_group("adventure_player"):
		if not player is CharacterBody3D:
			continue
		var cell: Vector2i = world_to_cell(player.global_position)
		if archive != null and Archive.ROOM.has_point(cell):
			archive.watch(self, player, cell)
		if current_floor == 1 and LAKE_BASIN.has_point(cell) and player.global_position.y < -0.65 and not player.is_diving:
			if state != null and state.has_item("tide_charm"):
				var entry: Vector3 = player.global_position
				entry.y = -2.7
				_enter_lake(player, entry, player.rotation.y)
			else:
				var near: Vector3 = cell_to_world(LAKE_NEAR_DOCK)
				var far: Vector3 = cell_to_world(LAKE_FAR_DOCK)
				var shore: Vector3 = near if player.global_position.distance_squared_to(near) < player.global_position.distance_squared_to(far) else far
				player.global_position = shore + Vector3.UP * 0.08
				player.velocity = Vector3.ZERO
				notify("The current carries you to shore. Find the Tide Charm to dive.")
		if current_floor == 3 and WindChasm.ROOM.has_point(cell):
			if player.is_on_floor() and player.global_position.y >= -0.1:
				if cell.x == WindChasm.EAST.x:
					_wind_recovery_bank = WindChasm.EAST
				elif cell.x == WindChasm.WEST.x:
					_wind_recovery_bank = WindChasm.WEST
			if WindChasm.GAP.has_point(cell) and player.global_position.y < -6.0:
				player.cancel_gust_ride()
				var bank: Vector3 = cell_to_world(_wind_recovery_bank) + Vector3.UP * 0.08
				player.global_position = bank if state != null and state.has_flag(3, "gate_open") else get_spawn_position()
				player.velocity = Vector3.ZERO
				notify("A rising current carries you back to shelter.")
		if current_floor == 2:
			var chasm: bool = ForgeLake.BASIN.has_point(cell) and player.global_position.y <= ForgeLake.LAVA_LEVEL + 0.05
			if _burn_cooldown <= 0.0 and (chasm or _hazard_cells.has(Maze.cell_key(cell))):
				player.take_damage(fire_hazard_damage(chasm),player.global_position)
				_burn_cooldown = 0.8
			# A cooldown limits damage only. Never allow a second fall to miss rescue.
			if chasm:
				player.global_position = cell_to_world(ForgeLake.SOUTH) + Vector3.UP * 0.08
				player.velocity = Vector3.ZERO
				notify("The Ember Sigil casts you back to the south bank." if state != null and state.has_item("ember_sigil") else "The furnace current throws you back onto the south bank.")
		if player.global_position.y < -8.0 and current_floor != 1:
			player.take_damage(200.0, player.global_position)
