extends SceneTree

const Projectile = preload("res:/" + "/scripts/adventure_projectile.gd")
const Maze = preload("res:/" + "/scripts/adventure_maze.gd")
const World = preload("res:/" + "/scripts/adventure_world.gd")
const Player = preload("res:/" + "/scripts/adventure_player.gd")
const BASIN := Rect2i(22, 18, 7, 3)
const SOUTH := Vector2i(25, 21)
const NORTH := Vector2i(25, 17)
const CENTER := Vector2i(25, 19)

var world: Node3D
var hero: CharacterBody3D
var state: Node
var checks := 0
var failures := 0
var swept := 0
var crossed_metres := 0.0
var shots_seen := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("Fire lake: " + label)

func _path(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	return Maze.path(world.grid, a, b, world._blocked_cells())

func _ray(a: Vector3, b: Vector3, mask: int = 1) -> Dictionary:
	return world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, mask))

func _sweep(route: Array[Vector2i], label: String) -> void:
	_check(route.size() > 1, label + " has a route")
	for n: int in range(route.size() - 1):
		var start: Vector3 = world.cell_to_world(route[n]) + Vector3.UP * 0.08
		var movement: Vector3 = world.cell_to_world(route[n + 1]) - world.cell_to_world(route[n])
		if hero.test_move(Transform3D(Basis.IDENTITY, start), movement):
			_check(false, label + " capsule blocked from " + str(route[n]) + " to " + str(route[n + 1]))
			return
		swept += 1
	_check(true, label + " admits the complete player capsule")

func _use(id: String) -> void:
	var feature: Node3D = world.get_feature(id)
	hero.camera.look_at(feature.global_position, Vector3.UP)
	_check(hero._interaction_hit().get("collider") == feature, id + " reachable with normal interaction ray")
	hero.interact()

func _place_at(id: String, xz: Vector2) -> void:
	var p: Vector3 = world.get_feature(id).global_position
	hero.global_position = Vector3(p.x + xz.x, 0.08, p.z + xz.y)
	hero.velocity = Vector3.ZERO

func _note_projectile(node: Node) -> void:
	if node.get_script() == Projectile and node.get("weapon_id") == "bow":
		shots_seen += 1

func _shoot(target: Vector3) -> void:
	hero.camera.look_at(target, Vector3.UP)
	Input.action_press("adventure_light")
	await physics_frame
	await physics_frame
	Input.action_release("adventure_light")
	for frame in range(145):
		await physics_frame

func _check_surface(lowered: bool) -> void:
	var map: Dictionary = world.get_map_data()
	var lava: Array = map.get("lava_cells", [])
	var bridge: Array = map.get("fire_bridge_cells", [])
	_check(lava.size() == 21 and bridge.size() == (3 if lowered else 0), "chart counts lava and supported span")
	var valid := true
	for z: int in range(BASIN.position.y, BASIN.end.y):
		for x: int in range(BASIN.position.x, BASIN.end.x):
			var cell := Vector2i(x, z)
			var supported := lowered and cell.x == CENTER.x
			var center: Vector3 = world.cell_to_world(cell)
			var hit := _ray(center + Vector3.UP * 0.9, center - Vector3.UP * 0.6)
			if not (cell in lava) or (cell in bridge) != supported or world.is_walkable(cell) != supported or (not hit.is_empty()) != supported:
				valid = false
				push_error("chart / deck collision disagree at " + str(cell) + " lowered=" + str(lowered))
	_check(valid, "all 21 basin cells match real underfoot collision, chart and walkability")

func _check_width() -> void:
	var mid: Vector3 = world.cell_to_world(Vector2i(1, 2)) + Vector3.UP
	var east := _ray(mid, mid + Vector3.RIGHT * 6.0)
	var west := _ray(mid, mid + Vector3.LEFT * 6.0)
	_check(east.has("position") and west.has("position") and is_equal_approx(east["position"].distance_to(west["position"]), 9.0), "two wall rays measure nine clear metres")
	var wall: Vector3 = world.cell_to_world(Vector2i(0, 2))
	var top := _ray(wall + Vector3.UP * 8, wall + Vector3.UP * 2)
	_check(top.has("position") and is_equal_approx(top["position"].y, 5.4), "wall collision rises 5.4 metres")

func _lake_fall() -> void:
	var p: Vector3 = world.cell_to_world(SOUTH) + Vector3(8.0, 0.08, -3.0)
	hero.global_position = p
	hero.velocity = Vector3.ZERO
	hero.rotation.y = 0.0
	hero.camera.rotation = Vector3.ZERO
	var hp_at_bank: float = hero.hp
	Input.action_press("adventure_forward")
	for frame: int in range(160):
		await physics_frame
		if hero.hp < hp_at_bank:
			break
	Input.action_release("adventure_forward")
	await physics_frame
	_check(hero.hp < hp_at_bank and hero.hp > 0.0, "walking off the bank deals survivable lava damage")
	_check(world.world_to_cell(hero.global_position) == SOUTH and hero.global_position.y >= -0.05, "lava recovery returns to the firing bank")
	var health: float = hero.hp
	hero.global_position = world.cell_to_world(CENTER)+Vector3.DOWN*1.66
	hero.velocity = Vector3.DOWN*9.0
	for i in 9:
		await physics_frame
	_check(world.world_to_cell(hero.global_position) == SOUTH and hero.global_position.y >= -0.05, "a second contact returns before the next burn tick")
	_check(hero.hp == health and world._burn_cooldown > 0.0, "rescue cannot stack burn damage")
	_check(not state.has_flag(2, "bridge_lowered") and not state.has_flag(2, "shortcut_open"), "lava cannot carry the hero to the far mechanism")

func _walk_bridge(a: Vector2i, b: Vector2i) -> void:
	var start: Vector3 = world.cell_to_world(a) + Vector3.UP * 0.08
	var target: Vector3 = world.cell_to_world(b)
	hero.global_position = start
	hero.velocity = Vector3.ZERO
	var facing: Vector3 = (target - start).normalized()
	hero.rotation.y = atan2(-facing.x, -facing.z)
	hero.camera.rotation = Vector3.ZERO
	var original_hp: float = hero.hp
	var saw_middle := false
	var supported := true
	Input.action_press("adventure_forward")
	for frame: int in range(590):
		await physics_frame
		var feet: Vector3 = hero.global_position
		saw_middle = saw_middle or world.world_to_cell(feet) == CENTER
		if feet.y < -0.12:
			supported = false
		if Vector2(feet.x - target.x, feet.z - target.z).length() < 0.28:
			break
	Input.action_release("adventure_forward")
	await physics_frame
	var finish: Vector3 = hero.global_position
	var distance := Vector2(finish.x - start.x, finish.z - start.z).length()
	crossed_metres += distance
	_check(world.world_to_cell(finish) == b and distance > 35.5 and saw_middle and supported and hero.hp == original_hp, "real forward input crosses the complete deck from " + str(a) + " to " + str(b))

func _check_forge_fitting() -> void:
	var original: Dictionary = state.export_snapshot()
	var isolated_path: String = state.save_path
	state.save_path = isolated_path + ".bow-practice"
	var build: Dictionary = original.duplicate(true)
	build["equipped_weapon"] = "driftwood"
	build["legacy_attunement"] = {}
	build["arrows"] = 3
	build["hero_level"] = 29
	build["hero_attributes"] = {"strength": 33, "focus": 5, "dexterity": 5}
	build["floors"][2].erase("bridge_lowered")
	build["floors"][2].erase("shortcut_open")
	_check(state.restore_snapshot(build), "ordinary low-Dexterity build loads before fitting")
	world.load_floor(2)
	await physics_frame
	await physics_frame
	_place_at("fletcher_cache", Vector2(1.8, 0))
	_use("fletcher_cache")
	_check(not state.can_fit_forge_bow() and not state.can_equip("bow") and state.arrows == 3, "rack preserves normal bow training below level cap")
	build["hero_level"] = 30
	build["hero_attributes"]["strength"] = 34
	_check(state.restore_snapshot(build), "capped low-Dexterity build loads before fitting")
	var rack: Node = world.get_feature("fletcher_cache")
	_check(state.can_fit_forge_bow() and rack.prompt().contains("draw aid") and not state.can_equip("bow"), "cap-only fitting requires explicit prompt and use")
	_use("fletcher_cache")
	_check(state.can_equip("bow") and state.equipped_weapon == "driftwood" and state.arrows == 3, "fitting grants only bow access without spending or equipping")
	_check(state.hero_attributes == build["hero_attributes"] and state.experience == build["experience"] and not state.can_equip("staff"), "draw aid preserves all attributes, XP, and other weapon requirements")
	_check(not state.can_fit_forge_bow() and state.equip_weapon("bow") and state.save_game(), "fitted bow can be equipped and persisted")
	state.new_game()
	_check(state.load_game() and state.equipped_weapon == "bow" and state.can_equip("bow") and state.attribute_value("dexterity") == 5, "fitted low-Dexterity bow survives a real disk reload")
	hero.global_position = world.cell_to_world(SOUTH) + Vector3.UP * 0.08
	hero.velocity = Vector3.ZERO
	var prior_shots: int = shots_seen
	await _shoot(world.get_feature("bridge_lever").global_position)
	_check(shots_seen == prior_shots + 1 and state.arrows == 2 and state.has_flag(2, "bridge_lowered"), "capped hero lowers the bridge with one finite-ammo bow projectile")
	state.save_path = isolated_path
	_check(state.restore_snapshot(original), "restore the campaign fixture after the draw-aid trial")

func _run() -> void:
	state = root.get_node("Adventure")
	if not state.save_path.contains(".codex-local"):
		push_error("Fire lake fixture requires an isolated adventure save")
		quit(2)
		return
	state.auto_save_enabled = false
	state.new_game()
	state.defeat_boss(0)
	state.defeat_boss(1)
	_check(state.change_floor(2) and state.has_item("bow") and state.has_item("ember_sigil"), "campaign rewards reach Fire")
	_check(not state.can_equip("bow") and state.level_up("dexterity") and state.equip_weapon("bow"), "ordinary Dexterity training equips the earned bow")
	var stage := Node3D.new()
	root.add_child(stage)
	current_scene = stage
	world = World.new()
	world.configure(state)
	stage.add_child(world)
	hero = Player.new()
	hero.configure(state)
	stage.add_child(hero)
	world.load_floor(2)
	await physics_frame
	await physics_frame
	if world.get_feature("fletcher_cache") == null:
		push_error("Fire lake geometry missing")
		quit(1)
		return
	stage.child_entered_tree.connect(_note_projectile)
	var spec: Dictionary = world.get_floor_spec(2)
	var entry: Vector2i = Maze.point(spec.markers.entry)
	var key: Vector2i = Maze.point(spec.markers.key)
	var portal: Vector2i = Maze.point(spec.markers.shortcut)
	var boss: Vector2i = Maze.point(spec.markers.boss)
	var lever: Node3D = world.get_feature("bridge_lever")
	_check_width()
	_check_surface(false)
	_sweep(_path(entry, key), "entry to Fire key")
	_check(_path(entry, SOUTH).is_empty() and _path(entry, boss).is_empty(), "Fire key gate seals both the lake and guardian")
	_place_at("return_lever", Vector2(1.6, 0))
	_use("return_lever")
	_check(not state.has_flag(2, "shortcut_open"), "far mechanism refuses an unlowered bridge")
	_place_at("floor_key", Vector2(1.7, 0))
	_use("floor_key")
	_place_at("key_gate", Vector2(0, 2.6))
	_use("key_gate")
	await physics_frame
	_check(state.has_flag(2, "gate_open") and state.has_flag(2, "key_collected") and not state.has_flag(2, "bridge_lowered"), "Fire key opens only the separate gate")
	_sweep(_path(entry, SOUTH), "unlocked shore approach")
	_check(_path(SOUTH, NORTH).is_empty(), "no terrestrial route around the raised bridge")
	await _lake_fall()
	state.arrows = 0
	_place_at("fletcher_cache", Vector2(1.8, 0))
	_use("fletcher_cache")
	_check(state.arrows == 3, "empty quiver receives three arrows")
	_use("fletcher_cache")
	_check(state.arrows == 3, "cache cannot stack arrows")
	hero.global_position = world.cell_to_world(SOUTH) + Vector3.UP * 0.08
	hero.velocity = Vector3.ZERO
	lever.hit_weapon("staff")
	_check(not state.has_flag(2, "bridge_lowered"), "other weapons cannot trip the chain")
	var shot_origin: Vector3 = hero.camera.global_position
	var flight: float = shot_origin.distance_to(lever.global_position)
	var ray := _ray(shot_origin, lever.global_position, 9)
	_check(ray.get("collider") == lever and flight > 25 and flight < state.weapon_def("bow").reach, "bank has a clear shot within actual bow range")
	await _shoot(shot_origin + Vector3.UP * 4.0 + Vector3.LEFT * 24.0)
	_check(state.arrows == 2 and not state.has_flag(2, "bridge_lowered"), "a missed shot spends one arrow and leaves the bridge up")
	await _shoot(lever.global_position)
	_check(shots_seen == 2 and state.arrows == 1 and state.has_flag(2, "bridge_lowered"), "real bow projectiles require a direct hit and consume finite ammo")
	_check(not state.has_flag(2, "shortcut_open"), "successful bow hit leaves the far winch untouched")
	_check_surface(true)
	var long_route := _path(NORTH, entry)
	_sweep(long_route, "long return over lowered bridge")
	await _walk_bridge(SOUTH, NORTH)
	_use("return_lever")
	await physics_frame
	_check(state.has_flag(2, "shortcut_open") and state.has_flag(2, "key_collected") and not state.has_flag(2, "boss_defeated"), "far winch opens the shortcut and guardian still lives")
	var short_route := _path(NORTH, entry)
	_check(short_route.size() > 1 and short_route.has(portal) and short_route.size() + 12 < long_route.size(), "open return passes through original postern and saves more than twelve legs")
	_sweep(short_route, "walkable Far Bank shortcut")
	await _walk_bridge(NORTH, SOUTH)
	_check(state.save_game(), "Fire bridge and winch persisted to isolated disk")
	state.new_game()
	_check(state.load_game(), "saved Fire progress restores")
	world.load_floor(2)
	await physics_frame
	await physics_frame
	_check_surface(true)
	_check(world.get_feature("shortcut_gate").collision_layer == 0 and _path(NORTH, entry).size() == short_route.size(), "disk reload preserves shortened navigation and open physical gate")
	var legacy: Dictionary = state.export_snapshot()
	legacy.floors[2].erase("shortcut_open")
	_check(state.restore_snapshot(legacy), "original bridge-only save schema loads")
	world.load_floor(2)
	await physics_frame
	await physics_frame
	_check(world.is_walkable(CENTER) and not _ray(world.cell_to_world(CENTER) + Vector3.UP, world.cell_to_world(CENTER) - Vector3.UP).is_empty() and world.get_feature("shortcut_gate").collision_layer == 9, "legacy lowered bridge is immediately physical and winch remains available")
	_place_at("return_lever", Vector2(1.6, 0))
	_use("return_lever")
	_check(state.has_flag(2, "shortcut_open") and not state.has_flag(2, "boss_defeated"), "legacy Fire run can earn the new return route")
	await _check_forge_fitting()
	world.load_floor(3)
	await physics_frame
	_check(world.cell_size == 9.0 and world.get_map_data().get("lava_cells", []).is_empty() and world.get_feature("fletcher_cache") == null, "Wind uses wide passages and clears Fire-specific state")
	print("FIRE_LAKE_RESULT checks=", checks, " failures=", failures, " locked_legs=", long_route.size() - 1, " open_legs=", short_route.size() - 1, " physical_legs=", swept, " crossed_m=", snappedf(crossed_metres, 0.1), " shot_m=", snappedf(flight, 0.1))
	await state.finish_audio_for_exit()
	quit(1 if failures > 0 else 0)
