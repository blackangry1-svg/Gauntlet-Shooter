extends SceneTree

const Main = preload("res:/" + "/scripts/adventure_main.gd")
const Maze = preload("res:/" + "/scripts/adventure_maze.gd")
const EAST := Vector2i(27, 7)
const WEST := Vector2i(19, 7)
const PADS := [Vector2i(25, 5), Vector2i(23, 9), Vector2i(21, 5)]
const HEIGHTS := [1.4, 2.6, 1.4]
const OUTWARD := ["wind_barrier", "gust_vane_2", "gust_vane_3", "gust_vane_4"]
const RETURN := ["gust_return_1", "gust_return_2", "gust_return_3", "gust_return_4"]

var game: Node3D
var world: Node3D
var hero: CharacterBody3D
var state: Node
var checks := 0
var failures := 0
var swept := 0
var gust_frames := 0
var lateral_metres := 0.0
var outbound_metres := 0.0
var return_metres := 0.0
var deck_metres := 0.0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("Wind chasm: " + label)

func _path(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	return Maze.path(world.grid, a, b, world._blocked_cells())

func _ray(a: Vector3, b: Vector3, mask: int = 1) -> Dictionary:
	return world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, mask))

func _sweep(route: Array[Vector2i], label: String) -> void:
	_check(route.size() > 1, label + " has a route")
	for n: int in range(route.size() - 1):
		var start: Vector3 = world.cell_to_world(route[n]) + Vector3.UP * 0.08
		var movement: Vector3 = world.cell_to_world(route[n + 1]) - world.cell_to_world(route[n])
		var contact := KinematicCollision3D.new()
		if hero.test_move(Transform3D(Basis.IDENTITY, start), movement, contact):
			_check(false, label + " capsule blocked from " + str(route[n]) + " to " + str(route[n + 1]) + " by " + str(contact.get_collider()))
			return
		swept += 1
	_check(true, label + " admits the complete player capsule")

func _horizontal(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _settle(frames: int = 8) -> void:
	for tick in range(frames):
		await physics_frame

func _place(feet: Vector3) -> void:
	hero.global_position = feet + Vector3.UP * 0.08
	hero.velocity = Vector3.ZERO
	hero.camera.rotation = Vector3.ZERO
	await _settle()

func _use(id: String) -> void:
	var feature: Node3D = world.get_feature(id)
	hero.camera.look_at(feature.global_position, Vector3.UP)
	_check(hero._interaction_hit().get("collider") == feature, id + " can be targeted from these feet")
	Input.action_press("adventure_interact")
	await physics_frame
	await physics_frame
	Input.action_release("adventure_interact")

func _reload_world() -> void:
	world.load_floor(3)
	game.director.set_physics_process(false)
	for actor: Node in game.director.get_children():
		if actor is CharacterBody3D:
			actor.set_physics_process(false)
			actor.collision_layer = 0
	await _settle()

func _check_chart(opened: bool) -> void:
	var chart: Dictionary = world.get_map_data()
	var chasm: Array = chart.get("chasm_cells", [])
	var islands: Array = chart.get("wind_platform_cells", [])
	var deck: Array = chart.get("wind_bridge_cells", [])
	_check(chasm.size() == 49 and islands.size() == 3 and deck.size() == (7 if opened else 0), "chart reports exact chasm, platform and seated bridge counts")
	var accurate := true
	for z in range(4, 11):
		for x in range(20, 27):
			var cell := Vector2i(x, z)
			var center: Vector3 = world.cell_to_world(cell)
			var pad: int = PADS.find(cell)
			var walkable: bool = opened and z == 7
			var hit := _ray(center + Vector3.UP * 4.1, center - Vector3.UP * 0.15)
			if not cell in chasm or (cell in islands) != (pad >= 0) or (cell in deck) != walkable or world.is_walkable(cell) != walkable:
				accurate = false
			if pad >= 0:
				if not hit.has("position") or absf(hit.position.y - HEIGHTS[pad]) > 0.06:
					accurate = false
			elif (not hit.is_empty()) != walkable:
				accurate = false
	_check(accurate, "individual physical supports and terrestrial navigation agree with discovered chart geometry")
	for chart_view in [game.hud.mini, game.hud.full_map]:
		_check(chart_view.map_data.get("wind_bridge_cells", []).size() == deck.size(), "live HUD chart tracks bridge support while stationary")

func _jump_gap() -> void:
	var takeoff: Vector3 = world.cell_to_world(Vector2i(27, 5)) + Vector3.LEFT * 4.15
	await _place(takeoff)
	_check(hero.is_on_floor(), "unaided trial starts at the near rim")
	hero.rotation.y = PI * 0.5
	var health: float = hero.hp
	Input.action_press("adventure_sprint")
	Input.action_press("adventure_forward")
	Input.action_press("adventure_jump")
	var deepest: float = hero.global_position.y
	var highest: float = deepest
	var recovered := false
	for frame in range(190):
		await physics_frame
		Input.action_release("adventure_jump")
		var pos: Vector3 = hero.global_position
		deepest = minf(deepest, pos.y)
		highest = maxf(highest, pos.y)
		if deepest < -3.0 and world.world_to_cell(pos) == EAST and pos.y >= -0.02:
			recovered = true
			break
	Input.action_release("adventure_forward")
	Input.action_release("adventure_sprint")
	await _settle()
	_check(highest > 0.4 and deepest < -3.0 and recovered, "real unassisted sprint-jump fails the aligned gap and recovers on east bank")
	_check(hero.hp == health and not state.has_flag(3, "wind_open") and not hero.is_riding_gust, "missed jump preserves health and route flags")

func _gust(id: String, landing: Vector2i, elevation: float, steer_right: bool = false) -> float:
	var origin: Vector3 = hero.global_position
	var target: Vector3 = world.cell_to_world(landing) + Vector3.UP * elevation
	var distance_before: float = _horizontal(origin, target)
	await _use(id)
	_check(hero.is_riding_gust, id + " starts a mantle flight")
	if not hero.is_riding_gust:
		return 0
	var peak := origin.y
	var largest_step := 0.0
	var in_air := 0
	var distance := 0.0
	var previous := origin
	var chord := Vector3(target.x - origin.x, 0, target.z - origin.z).normalized()
	var right := chord.cross(Vector3.UP)
	if steer_right:
		Input.action_press("adventure_right")
	for frame in range(220):
		await physics_frame
		var pos: Vector3 = hero.global_position
		if steer_right:
			lateral_metres = maxf(lateral_metres, (pos - origin).dot(right))
		peak = maxf(peak, pos.y)
		largest_step = maxf(largest_step, previous.distance_to(pos))
		distance += _horizontal(previous, pos)
		previous = pos
		if _ray(pos + Vector3.UP * 0.12, pos - Vector3.UP * 0.28).is_empty():
			in_air += 1
		if not hero.is_riding_gust:
			break
	if steer_right:
		Input.action_release("adventure_right")
		_check(lateral_metres > 0.9 and lateral_metres <= 1.71, "right input curves the hero away from the straight gust chord within the trim limit")
	for frame in range(18):
		await physics_frame
		if hero.is_on_floor():
			break
	gust_frames += in_air
	_check(not hero.is_riding_gust and hero.is_on_floor() and _horizontal(hero.global_position, target) < 0.8 and absf(hero.global_position.y - elevation) < 0.16, id + " lands on solid support at " + str(target) + " (feet " + str(hero.global_position) + ", grounded " + str(hero.is_on_floor()) + ")")
	_check(in_air >= 15 and peak > maxf(origin.y, elevation) + 1.0 and largest_step < 2.2 and distance >= distance_before - 0.9, id + " follows a continuous airborne arc")
	return distance

func _fly(outward: bool) -> float:
	var ids: Array = OUTWARD if outward else RETURN
	var cells := [PADS[0], PADS[1], PADS[2], WEST] if outward else [PADS[2], PADS[1], PADS[0], EAST]
	var heights := [HEIGHTS[0], HEIGHTS[1], HEIGHTS[2], 0.0] if outward else [HEIGHTS[2], HEIGHTS[1], HEIGHTS[0], 0.0]
	var distance := 0.0
	for leg in range(4):
		var segment: float = await _gust(ids[leg], cells[leg], heights[leg])
		distance += segment
		if segment == 0:
			break
		if outward:
			_check(state.has_flag(3, "wind_open") == (leg == 3), "only the final outbound landing completes the crossing")
	return distance

func _slip_from_island() -> void:
	await _gust("gust_return_1", PADS[2], HEIGHTS[2], true)
	var health: float = hero.hp
	hero.rotation.y = 0
	hero.camera.rotation = Vector3.ZERO
	var low: float = hero.global_position.y
	var caught := false
	Input.action_press("adventure_forward")
	for frame in range(200):
		await physics_frame
		var feet: Vector3 = hero.global_position
		low = minf(low, feet.y)
		if low < -3.0 and world.world_to_cell(feet) == WEST:
			caught = true
			break
	Input.action_release("adventure_forward")
	await _settle()
	_check(caught and hero.hp == health and hero.is_on_floor(), "stepping off a real island returns the hero to the last visited west bank")
	_check(state.has_flag(3, "wind_open") and not state.has_flag(3, "shortcut_open"), "missed landing preserves the earned crossing and leaves windlass active")

func _walk_bridge() -> void:
	var origin: Vector3 = hero.global_position
	var target: Vector3 = world.cell_to_world(EAST)
	var direction: Vector3 = (target - origin).normalized()
	hero.rotation.y = atan2(-direction.x, -direction.z)
	hero.camera.rotation = Vector3.ZERO
	var supported := true
	var visited := {}
	Input.action_press("adventure_forward")
	for frame in range(980):
		await physics_frame
		var pos: Vector3 = hero.global_position
		var cell: Vector2i = world.world_to_cell(pos)
		if cell.x >= 20 and cell.x <= 26:
			visited[cell] = true
			if not hero.is_on_floor() or pos.y < -0.12:
				supported = false
		if _horizontal(pos, target) <= 0.22:
			break
	Input.action_release("adventure_forward")
	await _settle(3)
	deck_metres = _horizontal(origin, hero.global_position)
	_check(world.world_to_cell(hero.global_position) == EAST and supported and visited.size() == 7 and deck_metres > 71.0 and deck_metres < 72.6, "normal forward movement returns across all seven supported bridge cells")
	_check(outbound_metres > deck_metres + 55.0, "physical bridge return is at least 55 metres shorter than gust route")

func _run() -> void:
	state = root.get_node("Adventure")
	if not state.save_path.contains(".codex-local"):
		push_error("Wind fixture requires an isolated adventure save")
		quit(2)
		return
	state.auto_save_enabled = false
	state.new_game()
	for floor_index in range(3):
		state.defeat_boss(floor_index)
	_check(state.change_floor(3) and state.has_item("gale_mantle"), "Fire boss reward unlocks Wind and supplies the mantle")
	game = Main.new()
	root.add_child(game)
	current_scene = game
	world = game.world
	hero = game.player
	await _reload_world()
	if world.get_feature("gust_vane_4") == null:
		push_error("Wind chasm missing")
		quit(1)
		return
	var spec: Dictionary = world.get_floor_spec(3)
	var entry: Vector2i = Maze.point(spec.markers.entry)
	var key: Vector2i = Maze.point(spec.markers.key)
	var boss: Vector2i = Maze.point(spec.markers.boss)
	_check(world.cell_size == 9.0 and world.get_floor_metrics(3).wall_height == 5.4, "Wind has the intended wide passage and wall metrics")
	_check_chart(false)
	_sweep(_path(entry, key), "entry to Storm Key")
	_check(_path(entry, EAST).is_empty() and _path(entry, boss).is_empty(), "key gate prevents early bank and boss access")
	await _place(world.cell_to_world(EAST))
	await _use("wind_barrier")
	_check(not hero.is_riding_gust and not state.has_flag(3, "wind_open"), "vanes refuse the locked key gate")
	await _place(world.get_feature("floor_key").global_position * Vector3(1, 0, 1) + Vector3.RIGHT * 1.6)
	await _use("floor_key")
	await _place(world.get_feature("key_gate").global_position * Vector3(1, 0, 1) + Vector3.RIGHT * 2.4)
	await _use("key_gate")
	_check(state.has_flag(3, "gate_open") and not state.has_flag(3, "wind_open") and not state.has_flag(3, "shortcut_open"), "Storm Key grants only access to the approach")
	var original_approach := _path(entry, EAST)
	_sweep(original_approach, "unlocked approach")
	_check(_path(EAST, WEST).is_empty(), "chasm cannot be bypassed on foot before the shortcut")
	await _place(world.cell_to_world(WEST))
	await _use("return_lever")
	_check(not state.has_flag(3, "shortcut_open"), "far winch rejects an uncompleted ride")
	await _place(world.cell_to_world(EAST))
	var without: Dictionary = state.export_snapshot()
	without.items.erase("gale_mantle")
	without.levels.erase("gale_mantle")
	_check(state.restore_snapshot(without), "inventory without mantle can load")
	await _use("wind_barrier")
	_check(not hero.is_riding_gust and not state.has_flag(3, "wind_open"), "mantle is required before first flight")
	state.acquire_item("gale_mantle")
	await _jump_gap()
	outbound_metres = await _fly(true)
	_check(state.has_flag(3, "wind_open") and not state.has_flag(3, "shortcut_open") and _path(EAST, WEST).is_empty(), "last flight commits Wind crossing independently of the bridge")
	_sweep(_path(WEST, boss), "far bank to guardian")
	await _slip_from_island()
	await _use("return_lever")
	_check(state.has_flag(3, "shortcut_open") and not state.has_flag(3, "boss_defeated"), "local far-side winch lowers the shortcut with the boss alive")
	await _settle(82)
	_check_chart(true)
	var direct := _path(WEST, EAST)
	_check(direct.size() == 9, "eight nine-metre dry legs directly connect the two banks")
	_sweep(direct, "lowered direct shortcut")
	var refuge_return := _path(WEST, entry)
	_check(refuge_return.has(Maze.point(spec.markers.shortcut)) and refuge_return.size() < original_approach.size(), "windlass postern shortens the full return to the refuge")
	_sweep(refuge_return, "west bank to refuge through the postern")
	await _walk_bridge()
	_check(state.save_game() and state.load_game(), "Wind progress survives disk round-trip")
	await _reload_world()
	_check_chart(true)
	_check(_path(WEST, EAST).size() == 9 and state.has_flag(3, "wind_open"), "reloaded save starts with a seated deck")
	var old: Dictionary = state.export_snapshot()
	old.floors[3].erase("shortcut_open")
	_check(state.restore_snapshot(old), "legacy wind-gate-only flags load")
	await _reload_world()
	_check_chart(false)
	await _place(world.cell_to_world(WEST))
	return_metres = await _fly(false)
	_check(world.world_to_cell(hero.global_position) == EAST and return_metres > deck_metres + 55.0, "all four reverse gusts remain usable before the shortcut")
	await _place(world.cell_to_world(WEST))
	await _use("return_lever")
	_check(state.has_flag(3, "shortcut_open"), "existing Wind gate completion permits the new winch")
	var only_shortcut: Dictionary = state.export_snapshot()
	only_shortcut.floors[3].erase("wind_open")
	_check(state.restore_snapshot(only_shortcut), "legacy shortcut-only progress restores")
	await _reload_world()
	_check_chart(true)
	_check(not state.has_flag(3, "wind_open") and _path(WEST, EAST).size() == 9, "previously earned shortcut stays usable after migration")
	await _place(world.cell_to_world(EAST))
	await _use("wind_barrier")
	_check(hero.is_riding_gust, "earned shortcut still permits optional gusts")
	world.load_floor(4)
	await _settle()
	_check(not hero.is_riding_gust and not state.has_flag(3, "wind_open"), "changing floor during a ride clears movement and cannot award arrival")
	_check(world.cell_size == 3 and world.get_feature("wind_bridge") == null and world.get_map_data().get("chasm_cells", []).is_empty(), "Aether clears the Wind encounter and retains its original passage width")
	print("WIND_CHASM_RESULT checks=", checks, " failures=", failures, " gust_frames=", gust_frames, " lateral_m=", snappedf(lateral_metres, 0.01), " outward_m=", snappedf(outbound_metres, 0.1), " return_gust_m=", snappedf(return_metres, 0.1), " deck_m=", snappedf(deck_metres, 0.1), " physical_legs=", swept, " approach_legs=", original_approach.size() - 1, " refuge_return_legs=", refuge_return.size() - 1)
	await state.finish_audio_for_exit()
	quit(1 if failures > 0 else 0)
