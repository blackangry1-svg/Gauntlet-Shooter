extends SceneTree

const World = preload("res:/" + "/scripts/adventure_world.gd")
const Player = preload("res:/" + "/scripts/adventure_player.gd")
const Maze = preload("res:/" + "/scripts/adventure_maze.gd")
const BASIN := Rect2i(26, 6, 3, 5)
const FAR_BANK := Vector2i(25, 7)
var world: Node3D
var hero: CharacterBody3D
var state: Node
var checks := 0
var failures := 0
var swept_legs := 0
var swim_metres := 0.0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("Water lake: " + label)

func _use(id: String) -> void:
	var target: Node3D = world.get_feature(id)
	hero.camera.look_at(target.global_position, Vector3.UP)
	var hit: Dictionary = hero._interaction_hit()
	_check(hit.get("collider") == target, id + " within interaction ray at " + str(hero.global_position))
	hero.interact()

func _steer_to(target: Vector3) -> void:
	var origin: Vector3 = hero.global_position
	var budget: int = ceili(origin.distance_to(target) * 45.0) + 120
	var reached := false
	Input.action_press("adventure_forward")
	for frame in range(budget):
		var delta: Vector3 = target - hero.global_position
		if delta.length() < 0.35:
			reached = true
			break
		hero.rotation.y = atan2(-delta.x, -delta.z)
		hero.camera.rotation = Vector3(clampf(atan2(delta.y, Vector2(delta.x, delta.z).length()), -1.3, 1.3), 0, 0)
		await physics_frame
	Input.action_release("adventure_forward")
	await physics_frame
	if hero.is_diving:
		swim_metres += origin.distance_to(hero.global_position)
	_check(reached, "forward input reached " + str(target) + " from " + str(origin) + " ended " + str(hero.global_position))

func _sweep(route: Array[Vector2i], label: String) -> void:
	var clear := not route.is_empty()
	for n in range(route.size() - 1):
		var origin: Vector3 = world.cell_to_world(route[n]) + Vector3.UP * 0.08
		var motion: Vector3 = world.cell_to_world(route[n + 1]) - world.cell_to_world(route[n])
		if hero.test_move(Transform3D(Basis.IDENTITY, origin), motion):
			clear = false
			push_error(label + " blocked at " + str(route[n]) + " to " + str(route[n + 1]))
			break
		swept_legs += 1
	_check(clear, label + " traversable by the player capsule")

func _gate_tracks(closed: bool) -> void:
	var gate: Node3D = world.get_feature("lake_shortcut_gate")
	var center: Vector3 = world.cell_to_world(gate.data["cell"]) + Vector3.UP * 0.08
	var normal: Vector3 = gate.global_basis.z.normalized()
	for offset: float in [-4.1, 0.0, 4.1]:
		var start: Vector3 = center - normal * 3.0 + gate.global_basis.x.normalized() * offset
		_check(hero.test_move(Transform3D(Basis.IDENTITY, start), normal * 6.0) == closed, "gate capsule track " + str(offset) + " closed=" + str(closed))

func _check_passage() -> void:
	var center: Vector3 = world.cell_to_world(Vector2i(2, 1)) + Vector3.UP * 1.0
	var space := world.get_world_3d().direct_space_state
	var north: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(center, center + Vector3.FORWARD * 6.0, 1))
	var south: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(center, center + Vector3.BACK * 6.0, 1))
	_check(north.has("position") and south.has("position") and is_equal_approx(north["position"].distance_to(south["position"]), 9.0), "ray-measured passage is nine metres across")
	var wall: Vector3 = world.cell_to_world(Vector2i(2, 0))
	var top: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(wall + Vector3.UP * 8.0, wall + Vector3.UP, 1))
	_check(top.has("position") and is_equal_approx(top["position"].y, 5.4), "Water walls physically stand 5.4 metres tall")

func _walk_off_bank(charmed: bool) -> void:
	hero.global_position = Vector3(123.0, 0.08, -50.0)
	hero.rotation.y = PI * 0.5
	hero.camera.rotation = Vector3.ZERO
	Input.action_press("adventure_forward")
	var fell := false
	var recovered := false
	for frame in range(130):
		await physics_frame
		fell = fell or hero.global_position.y < -0.1
		if fell and (hero.is_diving if charmed else hero.global_position.y >= 0.0):
			recovered = true
			break
	Input.action_release("adventure_forward")
	await physics_frame
	_check(recovered and hero.is_diving == charmed, "walking off the real bank resolves correctly with charm=" + str(charmed))

func _check_basin() -> void:
	var blocked: Dictionary = world.get_navigation_data()["blocked"]
	var mapped_water: Array = world.get_map_data().get("water_cells", [])
	var mapped_bed := 0
	var submerged := 0
	var shore := 0
	for row in range(5, 12):
		for column in range(25, 30):
			var cell := Vector2i(column, row)
			var point: Vector3 = world.cell_to_world(cell)
			var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.2, point + Vector3.DOWN * 7.0, 1)
			var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(ray)
			if hit.is_empty():
				continue
			if BASIN.has_point(cell):
				if absf(hit["position"].y + 6.0) < 0.05 and blocked.has(cell):
					submerged += 1
					if mapped_water.has(cell):
						mapped_bed += 1
			elif absf(hit["position"].y) < 0.05 and not blocked.has(cell):
				shore += 1
	_check(submerged == 15, "27 by 45 metre lakebed across all 15 ground-navigation exclusions")
	_check(mapped_water.size() == 15 and mapped_bed == 15, "map water cells exactly match the fifteen distinct physical lakebed cells")
	_check(shore == 20, "continuous walkable bank around the 45 by 63 metre chamber")
	for direction in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var start: Vector3 = world.cell_to_world(Vector2i(27, 8)) + Vector3.DOWN * 4.5
		var distance := 25.0 if direction.z != 0 else 16.0
		_check(hero.test_move(Transform3D(Basis.IDENTITY, start), direction * distance), "submerged bank collision " + str(direction))

func _run() -> void:
	state = root.get_node("Adventure")
	if not state.save_path.contains(".codex-local"):
		push_error("Water lake fixture requires an isolated adventure save")
		quit(2)
		return
	state.auto_save_enabled = false
	state.new_game()
	world = World.new()
	world.configure(state)
	root.add_child(world)
	hero = Player.new()
	hero.configure(state)
	root.add_child(hero)
	world.load_floor(1)
	await physics_frame
	await physics_frame
	if world.get_feature("lake_winch") == null:
		push_error("Water lake winch missing")
		quit(1)
		return
	var markers: Dictionary = world.get_floor_spec(1)["markers"]
	var entry: Vector2i = Maze.point(markers["entry"])
	var boss: Vector2i = Maze.point(markers["boss"])
	var near_bank := Vector2i(29, 9)
	_check(world.cell_size == 9.0, "Water uses nine-metre corridors")
	_check_passage()
	_check_basin()
	var stats: Dictionary = world.get_debug_stats()
	_check(stats["lake_physics_shapes"] <= 12 and stats["lake_basin_cells"] == 15, "bounded static collision shapes for the entire lake")
	_gate_tracks(true)
	var long_route: Array[Vector2i] = Maze.path(world.grid, FAR_BANK, entry, world._blocked_cells())
	_sweep(long_route, "locked return")
	_sweep(Maze.path(world.grid, entry, near_bank, world._blocked_cells()), "initial dry dock approach")
	_check(Maze.path(world.grid, entry, boss, world._blocked_cells()).is_empty(), "boss door separates the maze")
	hero.global_position = world.cell_to_world(FAR_BANK) + Vector3.UP * 0.08
	_use("lake_winch")
	_check(not state.has_flag(1, "lake_shortcut_open"), "far winch rejects missing key")
	await _walk_off_bank(false)
	_check(world.world_to_cell(hero.global_position) == near_bank and not state.has_flag(1, "lake_shortcut_open"), "uncharmed fall returns to the near shore without advancing progress")
	hero.global_position = world.cell_to_world(near_bank) + Vector3.UP * 0.08
	var station: Node3D = world.get_feature("dive_station")
	var station_aim := Vector3(station.position.x + 1.75, 0.08, station.position.z)
	await _steer_to(station_aim)
	var dock: Vector3 = hero.global_position
	_use("dive_station")
	_check(not hero.is_diving and dock.is_equal_approx(hero.global_position), "uncharmed hero remains on the dock")
	state.defeat_boss(0)
	_check(state.change_floor(1) and state.has_item("tide_charm"), "Earth victory unlocks Water and the Tide Charm")
	var key: Node3D = world.get_feature("floor_key")
	key.interact(hero)
	_check(not state.has_flag(1, "key_collected"), "dry hero with charm cannot claim submerged key")
	_use("dive_station")
	_check(hero.is_diving and hero.camera.global_position.y < 0.0 and hero.camera.environment != null, "charm enters underwater camera and movement")
	key.interact(hero)
	_check(not state.has_flag(1, "key_collected"), "diving at the dock cannot collect the distant key")
	_use("return_bubble")
	_check(not hero.is_diving and hero.camera.environment == null and world.world_to_cell(hero.global_position) == near_bank, "near bubble works before taking the key")
	await _steer_to(station_aim)
	_use("dive_station")
	var start_depth: float = hero.global_position.y
	await _steer_to(Vector3(key.position.x, -2.9, key.position.z))
	key.interact(hero)
	_check(not state.has_flag(1, "key_collected"), "swimming directly above the key still requires diving to its depth")
	await _steer_to(key.global_position + Vector3(1.4, -0.7, 0.0))
	_check(hero.global_position.y < start_depth - 2.0 and hero.is_diving, "camera-pitched swim descends to the lakebed")
	_use("floor_key")
	_check(state.has_flag(1, "key_collected") and key.collision_layer == 0, "one physical key pickup clears the submerged collider")
	_check(not state.has_flag(1, "gate_open") and not state.has_flag(1, "lake_shortcut_open"), "pickup leaves both gates closed")
	var bubble: Node3D = world.get_feature("far_return_bubble")
	await _steer_to(bubble.global_position + Vector3(1.4, -1.0, 0.0))
	_use("far_return_bubble")
	_check(not hero.is_diving and hero.camera.environment == null and world.world_to_cell(hero.global_position) == FAR_BANK, "far bubble returns swimmer to the west bank")
	_gate_tracks(true)
	_use("lake_winch")
	await physics_frame
	_check(state.has_flag(1, "key_collected") and state.has_flag(1, "lake_shortcut_open") and not state.has_flag(1, "gate_open"), "far winch opens only the return gate and preserves the key")
	_gate_tracks(false)
	var short_route: Array[Vector2i] = Maze.path(world.grid, FAR_BANK, entry, world._blocked_cells())
	_check(short_route.size() > 1 and short_route.size() + 12 < long_route.size() and short_route.has(Vector2i(24, 7)), "opened return saves at least thirteen corridor legs")
	_sweep(short_route, "open return")
	_check(Maze.path(world.grid, entry, boss, world._blocked_cells()).is_empty(), "shortcut cannot bypass the campaign boss door")
	await _walk_off_bank(true)
	var near_bubble: Node3D = world.get_feature("return_bubble")
	await _steer_to(near_bubble.position + Vector3(-0.8, -1.1, 0))
	_use("return_bubble")
	_check(not hero.is_diving and hero.camera.environment == null, "bank fall and second east-bank recovery work after the key is taken")
	_check(state.save_game(), "Water key and winch write to isolated save")
	state.new_game()
	_check(state.load_game(), "Water progress loads from disk")
	world.load_floor(2)
	await physics_frame
	_check(world.cell_size == 9.0 and world.get_feature("lake_winch") == null and world.get_map_data().get("water_cells", []).is_empty(), "Fire uses its own widened floor without Water features")
	world.load_floor(1)
	await physics_frame
	await physics_frame
	_check(state.current_floor == 1 and not world.get_feature("floor_key").visual.visible and world.get_feature("lake_shortcut_gate").collision_layer == 0, "rebuilding Water restores key and shortcut")
	var old_save: Dictionary = state.export_snapshot()
	old_save["floors"][1].erase("lake_shortcut_open")
	_check(state.restore_snapshot(old_save), "existing Water save loads without new shortcut flag")
	world.load_floor(1)
	await physics_frame
	await physics_frame
	_check(not world.get_feature("floor_key").visual.visible and world.get_feature("lake_shortcut_gate").collision_layer == 9, "previously collected key stays collected and new shortcut starts closed")
	hero.global_position = world.cell_to_world(FAR_BANK) + Vector3.UP * 0.08
	_use("lake_winch")
	_check(state.has_flag(1, "lake_shortcut_open"), "existing Water key opens the winch after migration")
	world.get_feature("key_gate").interact(hero)
	_check(state.has_flag(1, "gate_open") and not Maze.path(world.grid, entry, boss, world._blocked_cells()).is_empty(), "same key still unlocks the boss route")
	print("WATER_LAKE_RESULT checks=", checks, " failures=", failures, " locked_legs=", long_route.size() - 1, " open_legs=", short_route.size() - 1, " physical_legs=", swept_legs, " swim_m=", snappedf(swim_metres, 0.1))
	await state.finish_audio_for_exit()
	quit(1 if failures > 0 else 0)
