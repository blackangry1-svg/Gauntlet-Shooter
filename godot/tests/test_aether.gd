extends SceneTree

const Main = preload("res:/" + "/scripts/adventure_main.gd")
const Maze = preload("res:/" + "/scripts/adventure_maze.gd")
const Hall = preload("res:/" + "/scripts/aether_archive.gd")
const WEST := Hall.WEST
const EAST := Hall.EAST
const GATE := Vector2i(24, 7)
const ENTRY := Vector2i(1, 1)
const BOSS := Vector2i(11, 11)
const EXIT := Vector2i(19, 1)
const HINGE := Vector2i(17, 21)
const START := Vector2i(5, 23)
const FIRST := Vector2i(16, 21)
const CROSS := Vector2i(20, 21)

var game: Node3D
var world: Node3D
var hero: CharacterBody3D
var state: Node
var checks := 0
var failures := 0
var metres := 0.0
var feet := 0
var legs := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("Hall of Witnesses · " + label)

func _path(origin: Vector2i, target: Vector2i) -> Array[Vector2i]:
	return Maze.path(world.grid, origin, target, world._blocked_cells())

func _floor_at(cell: Vector2i) -> bool:
	var anchor: Vector3 = world.cell_to_world(cell)
	var query := PhysicsRayQueryParameters3D.create(anchor + Vector3.UP, anchor - Vector3.UP, 1)
	return not world.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _sweep(path: Array[Vector2i], label: String) -> void:
	_check(path.size() > 1, label + " has steps")
	for i in range(1, path.size()):
		var a: Vector3 = world.cell_to_world(path[i - 1]) + Vector3.UP * 0.08
		var b: Vector3 = world.cell_to_world(path[i]) + Vector3.UP * 0.08
		if hero.test_move(Transform3D(Basis.IDENTITY, a), b - a) or not _floor_at(path[i]):
			_check(false, label + " movement blocked at " + str(path[i]))
			return
		legs += 1
	_check(true, label + " is continuous")

func _wait(frames := 8) -> void:
	for frame in range(frames):
		await physics_frame

func _place(cell: Vector2i, offset := Vector3.ZERO) -> void:
	hero.global_position = world.cell_to_world(cell) + offset + Vector3.UP * 0.06
	hero.velocity = Vector3.ZERO
	hero.camera.rotation = Vector3.ZERO
	await _wait()

func _press(action: String) -> void:
	Input.action_press(action)
	await _wait(2)
	Input.action_release(action)
	await physics_frame

func _use(id: String) -> void:
	var target: Node3D = world.get_feature(id)
	hero.camera.look_at(target.global_position, Vector3.UP)
	_check(hero._interaction_hit().get("collider") == target, "target " + id + " through the camera")
	await _press("adventure_interact")

func _reload() -> void:
	world.load_floor(4)
	game.director.set_physics_process(false)
	for child in game.director.get_children():
		if child is CharacterBody3D:
			child.set_physics_process(false)
			child.collision_layer = 0
	await _wait()

func _walk(cell: Vector2i, offset := Vector3.ZERO, deny := false) -> void:
	var target: Vector3 = world.cell_to_world(cell) + offset
	var delta: Vector3 = target - hero.global_position
	hero.camera.rotation = Vector3.ZERO
	hero.rotation.y = atan2(-delta.x, -delta.z)
	Input.action_press("adventure_forward")
	var low := 1.0
	var prior: Vector3 = hero.global_position
	var max_stride := 0.0
	var pressed := false
	for frame in range(1800):
		await physics_frame
		var here := hero.global_position
		low = minf(low, here.y)
		var stride := Vector2(here.x-prior.x, here.z-prior.z).length()
		metres += stride
		max_stride = maxf(stride, max_stride)
		feet += 1
		prior = here
		if deny and not pressed and world.world_to_cell(here) == FIRST:
			Input.action_press("adventure_sight")
			pressed = true
		elif pressed:
			Input.action_release("adventure_sight")
		if Vector2(here.x - target.x, here.z - target.z).length() < 0.12 or low < -1.0:
			break
	Input.action_release("adventure_forward")
	Input.action_release("adventure_sight")
	await _wait(2)
	_check(hero.global_position.distance_to(target) < 0.24 and low >= -0.04 and max_stride < 0.17, "walk continuously to " + str(cell) + " from " + str(target-delta) + " actual " + str(hero.global_position))
	if deny:
		_check(pressed and world.archive.lit and _floor_at(FIRST), "R cannot remove a bridge underfoot")

func _fall() -> void:
	var before: float = hero.hp
	var low := 0.0
	var start: Vector2i = world.world_to_cell(hero.global_position)
	hero.rotation.y = -PI * 0.5
	Input.action_press("adventure_forward")
	for step in range(180):
		await physics_frame
		low = minf(low, hero.global_position.y)
		if low < -3.0 and hero.global_position.y > -0.1:
			break
	Input.action_release("adventure_forward")
	await _wait()
	_check(low < -3.0 and hero.is_on_floor() and world.world_to_cell(hero.global_position) == start, "fall returns to " + str(start))
	_check(hero.hp == before and not state.has_flag(4, "archive_bound"), "no loss or accidental shortcut on fall")

func _run() -> void:
	state = root.get_node("Adventure")
	if not state.save_path.contains(".codex-local"):
		quit(2)
		return
	state._begin_elemental_trial(4)
	_check(state.current_floor == 4 and state.has_item("aether_sight") and state.has_item("sun_seal") and state.has_item("moon_seal") and state.floor_flags(4).is_empty(), "separate legal trial starts before the puzzle")
	_check(state.hero_level == 5 and state.can_equip("staff") and state.can_equip("spear") and state.can_equip("bow"), "trial begins with all three quest weapons usable")
	game = Main.new()
	root.add_child(game)
	current_scene = game
	world = game.world
	hero = game.player
	await _reload()
	var cold: Dictionary = state.export_snapshot()
	_check(world.cell_size == 9 and world.get_floor_metrics(4).wall_height == 5.4 and world.grid.size() == 31, "wide five-level grid")
	_check(Hall.ROOM.size * 9 == Vector2i(99, 81) and world.archive.air_cells().size() == 79, "99 by 81 metres with a two-cell northern stair")
	_check(world.world_to_cell(hero.global_position) == START and not world.is_walkable(Hall.DOORS[0]), "trial faces the secret stacks")
	_check(InputMap.action_get_events("adventure_sight").any(func(e): return e is InputEventKey and e.physical_keycode == KEY_R), "R binding")
	_check(InputMap.action_get_events("adventure_sight").any(func(e): return e is InputEventJoypadButton and e.button_index == JOY_BUTTON_DPAD_UP), "D-pad binding")
	for marker in world.active_spec.enemy_spawns:
		_check(not Hall.ROOM.has_point(marker.cell) and marker.cell not in Hall.DOORS and _floor_at(marker.cell), "safe enemy placement " + str(marker.cell))
	_check(_path(ENTRY, Hall.KEY).is_empty() and _path(ENTRY, EAST).is_empty() and _path(ENTRY, BOSS).is_empty(), "no dry bypass to key, east bank or boss")
	_check(_path(WEST, EAST).is_empty() and not _floor_at(FIRST) and not _floor_at(CROSS), "the abyss has no invisible collider")
	_check(world.get_map_data().archive.revealed.is_empty() and world.get_map_data().archive.anchored.is_empty(), "map keeps hidden segments secret")
	var long_way := _path(ENTRY, WEST)
	_sweep(long_way, "original maze to the west bank")
	await _place(WEST)
	await _fall()
	var unworthy := cold.duplicate(true)
	unworthy.items.erase("aether_sight")
	unworthy.levels.erase("aether_sight")
	_check(state.restore_snapshot(unworthy), "test the absent lens")
	await _press("adventure_sight")
	_check(not world.archive.lit and not _floor_at(FIRST), "Sight cannot be conjured without the relic")
	_check(game.hud.notice.text == Hall.NEED_SIGHT and game.hud.notice_time > 0.0, "the missing relic still gets an explanation")
	_check(state.restore_snapshot(cold), "restore the earned lens")
	await _place(START)
	var revision: int = world.get_navigation_revision()
	game.hud.show_message("A page from the Archivist")
	await _press("adventure_sight")
	_check(game.hud.trim.travel == game.hud.trim.SIGHT_ON and game.hud._objective().contains("Witness Key"), "the eye and objective confirm Sight")
	_check(game.hud.notice.text == "A page from the Archivist" and game.hud.notice_time > 0.0, "Sight preserves a pending story or reward")
	_check(world.archive.lit and state.has_flag(4, "arcane_open") and world.get_navigation_revision() > revision, "Sight changes real navigation")
	_check(world.get_feature("arcane_barrier").collision_layer == 0 and world.get_feature("archive_screen").collision_layer == 0, "two false walls part")
	_check(_path(ENTRY, WEST).size() < long_way.size(), "secret approach shortens the maze")
	_check(_path(ENTRY, BOSS).is_empty() and _path(ENTRY, EXIT).is_empty(), "revealing does not unlock the gate")
	_check(_floor_at(FIRST) and world.is_walkable(FIRST) and world.get_navigation_data().blocked.has(FIRST), "only the bearer can use the silver path")
	_check(world.get_map_data().archive.revealed.size() == Hall.ACROSS.size() + Hall.ALONG.size() and world.get_map_data().archive.anchored.is_empty(), "only active paths appear on chart")
	var route := _path(WEST, EAST)
	_check(route.size() == 19 and route.has(Hall.KEY), "eighteen-cell bends go through the original key")
	_sweep(route, "revealed path")
	await _place(EAST)
	await _use("witness_lock")
	_check(not state.has_flag(4, "archive_bound"), "key is required")
	await _place(START)
	await _walk(Vector2i(15,23))
	await _walk(WEST)
	var entry_m := metres
	await _walk(HINGE, Vector3.ZERO, true)
	_check(game.hud.notice.text == Hall.NEED_STONE and game.hud.notice_time > 0.0, "denial still explains the landing requirement")
	await _press("adventure_sight")
	_check(not world.archive.lit and game.hud.trim.travel != game.hud.trim.SIGHT_ON and game.hud.notice_time <= 0.0, "closing safely on stone retires the warning and eye")
	await _press("adventure_sight")
	_check(world.archive.lit and game.hud.trim.travel == game.hud.trim.SIGHT_ON and not game.hud.notice.visible, "reopening leaves the view clear")
	await _wait()
	await _fall()
	await _walk(Vector2i(17,25))
	await _walk(Hall.KEY, Vector3.LEFT * 2.1)
	await _use("floor_key")
	_check(state.has_flag(4, "key_collected") and not state.has_flag(4, "gate_open"), "original key gained separately from gate")
	world.get_feature("witness_lock").interact(hero)
	_check(not state.has_flag(4, "archive_bound"), "key does not enable a remote lock")
	await _walk(Vector2i(21,25))
	var before_page := metres
	await _walk(Vector2i(21,27))
	await _walk(Hall.PAGE, Vector3.LEFT * 2)
	var reward: int = state.souls
	await _use("lost_page")
	world.get_feature("lost_page").interact(hero)
	_check(state.has_flag(4, "lost_page") and state.souls == reward + 120, "one-time side island reward")
	await _walk(Vector2i(21,27))
	await _walk(Vector2i(21,25))
	var detour := metres - before_page
	await _walk(Vector2i(21,23))
	await _walk(Vector2i(23,23))
	await _walk(Vector2i(23,21))
	await _walk(EAST)
	var outbound := metres - entry_m - detour
	_check(absf(outbound-162.0) < 2.0 and not _floor_at(CROSS), "continuous 162 metre approach")
	await _use("witness_lock")
	_check(state.has_flag(4, "archive_bound") and not state.has_flag(4, "shortcut_open"), "east lock independent of original postern")
	await _press("adventure_sight")
	var chart: Dictionary = world.get_map_data().archive
	_check(not world.archive.lit and chart.anchored.size() == 9 and chart.revealed.is_empty(), "permanent route survives Sight dismissal")
	_check(_floor_at(CROSS) and not world.get_navigation_data().blocked.has(CROSS) and not _floor_at(Vector2i(17,23)), "walking enemies gain continuous deck only")
	var returning := _path(EAST, WEST)
	_check(returning.size() == 11 and returning.size() < route.size(), "straight route is shorter")
	_sweep(returning, "solid golden road")
	var start_return := metres
	await _walk(WEST)
	var return_m := metres - start_return
	_check(absf(return_m-90.0) < 1.0 and outbound - return_m > 70.0, "shorter physical return")
	_check(state.save_game() and state.load_game(), "disk round trip")
	await _reload()
	_check(not world.archive.lit and _floor_at(CROSS) and _path(EAST,WEST).size() == 11, "reloaded bridge is solid without activating Sight")
	_sweep(_path(ENTRY, Vector2i(23,7)), "refuge to locked door")
	await _place(Vector2i(23,7), Vector3.RIGHT * 6.45)
	await _use("key_gate")
	_check(state.has_flag(4, "gate_open") and _path(ENTRY, BOSS).size() > 1, "key opens the guardian maze")
	_sweep(_path(GATE, BOSS), "gate to court")
	_sweep(_path(BOSS, EXIT), "court to crown")
	await _place(Vector2i(25,7), Vector3.LEFT * 2.0)
	await _use("return_lever")
	_check(state.has_flag(4,"shortcut_open") and _path(ENTRY, EXIT).has(Vector2i(4,1)), "separate postern opens from beyond gate")
	await _place(EXIT, Vector3.RIGHT * 2.3)
	await _use("crown")
	_check(not state.has_flag(4, "dawn"), "ending remains sealed before the Magister falls")
	var legacy: Dictionary = state.export_snapshot()
	legacy.floors[4].erase("archive_bound")
	legacy.floors[4].erase("lost_page")
	_check(state.restore_snapshot(legacy), "prior schema and flags load")
	await _reload()
	_check(_path(ENTRY, BOSS).size() > 0 and state.has_flag(4, "gate_open") and not state.has_flag(4,"archive_bound"), "legacy refuge route persists without inventing new progress")
	await _press("adventure_sight")
	var before_transition: Dictionary = state.map_seen_cells(4)
	world.load_floor(0)
	hero.global_position = world.cell_to_world(Vector2i(27,29)) + Vector3.UP*0.08
	game.hud._process(0.25)
	await _wait()
	_check(state.map_seen_cells(4) == before_transition, "an out-of-order floor build cannot reveal the old chart")
	_check(world.archive == null and world.get_map_data().archive.is_empty() and world.get_feature("witness_lock") == null, "floor change drops archive state")
	print("AETHER_RESULT checks=", checks, " failures=", failures, " movement_frames=", feet, " swept_legs=", legs, " outward_m=", snappedf(outbound,0.1), " secret_m=", snappedf(detour,0.1), " return_m=", snappedf(return_m,0.1))
	await state.finish_audio_for_exit()
	quit(1 if failures else 0)
