extends SceneTree

const StateScript = preload("res:/" + "/scripts/adventure_state.gd")
const Main = preload("res:/" + "/scripts/adventure_main.gd")
const Maze = preload("res:/" + "/scripts/adventure_maze.gd")
const Hall = preload("res:/" + "/scripts/aether_archive.gd")
var game: Node
var state: Node
var hero: CharacterBody3D
var world: Node
var director: Node
var checks := 0
var failures := 0
var fires := 0
var patrols := 0
var suite_path: String

class RefreshProbe extends Node:
	var refreshes := 0
	func refresh() -> void:
		refreshes += 1

class Counted extends StateScript:
	var writes := 0
	func _ready() -> void:
		pass
	func save_game() -> bool:
		writes += 1
		return super.save_game()

func _initialize() -> void:
	call_deferred("_run")

func check(passed: bool, label: String) -> void:
	checks += 1
	if not passed:
		failures += 1
		push_error("Pilgrim roads · " + label)

func step(ticks := 3) -> void:
	for i in range(ticks):
		await physics_frame

func _storage() -> void:
	var counted := Counted.new()
	counted.save_path = suite_path
	counted.auto_save_enabled = false
	root.add_child(counted)
	counted.new_game()
	counted.acquire_item("bow")
	counted.acquire_item("staff")
	counted.auto_save_enabled = true
	check(counted.save_game(), "establish isolated journal")
	counted.writes = 0
	var left := counted.arrows
	for n in range(3):
		check(counted.consume_ammo("bow"), "arrow spent immediately")
		await step(24)
	check(counted.writes == 0 and counted.arrows == left-3, "three shots incur no synchronous writes")
	await step(25)
	var reader := StateScript.new()
	reader.auto_save_enabled = false
	reader.save_path = suite_path
	check(counted.writes == 1 and reader.load_game() and reader.arrows == left-3, "fixed save window stores the latest total")
	counted.consume_ammo("staff")
	counted.set_flag(0,"weapon_chest")
	await step(96)
	check(counted.writes == 2 and reader.load_game() and reader.staff_charges == counted.staff_charges, "milestone clears queued write")
	counted.consume_ammo("staff")
	check(counted.save_game() and counted.writes == 3, "manual save includes unflushed charge")
	await step(96)
	check(counted.writes == 3, "no second write after manual save")
	counted.consume_ammo("bow")
	root.remove_child(counted)
	check(counted.writes == 4 and reader.load_game() and reader.arrows == left-4, "orderly exit flushes pending arrow")
	counted.writes = 0
	check(counted.claim_treasure("reward", ["sword","buckler"], 16, 20, true, true), "treasure accepted")
	check(not counted.claim_treasure("reward", ["sword","buckler"], 16, 20, true, true), "duplicate treasure rejected")
	check(counted.writes == 1 and reader.load_game() and reader.has_item("sword") and reader.has_item("buckler") and reader.has_flag(0,"hidden_guardian_awake") and reader.experience == 16 and reader.souls == 20, "one validated save includes all rewards")
	counted.free()
	reader.free()

func _feature_updates() -> void:
	var probe := RefreshProbe.new()
	world.features["refresh_counter"] = probe
	var chest: Node = world.get_feature("weapon_chest")
	chest.interact(hero)
	check(probe.refreshes == 1 and not chest.visual.visible and state.has_item("buckler"), "one feature update covers both chest items")
	state.award_combat_reward(3, 12)
	state.set_flag(1,"hearth_1_1")
	check(probe.refreshes == 1, "XP and a flag on a different floor leave this floor alone")
	state.set_flag(0,"bellcourt_open")
	state.set_flag(0,"bellcourt_open")
	check(probe.refreshes == 2 and world.get_feature("bellcourt_postern").collision_layer == 0, "local gate opens immediately and only once")
	world.refresh_features()
	check(probe.refreshes == 3, "a direct rebuild bypasses the cache")
	world.features.erase("refresh_counter")
	probe.free()

func _late_hero() -> void:
	state.auto_save_enabled = false
	state.new_game()
	for i in range(4):
		state.defeat_boss(i)
	state.experience = 400000
	for i in range(28):
		state.level_up("dexterity")
	check(state.hero_level == 29 and not state.attune_seal_weapons(), "no earlier stat bypass")
	state.level_up("dexterity")
	check(state.missing_seal_training().size() == 2 and not state.can_equip("spear") and not state.can_equip("staff"), "sealed maximum build detected")
	var before: Dictionary = state.hero_attributes.duplicate()
	game.hud.show_refuge()
	check(game.hud.hearth.study.is_visible_in_tree(), "late binding offered at rest")
	game.hud.hearth.study.pressed.emit()
	game.hud._close_refuge()
	check(state.hero_attributes == before and state.can_equip("spear") and state.can_equip("staff") and not state.has_item("moon_seal") and not state.has_item("sun_seal"), "attunement preserves attributes and puzzles")
	check(not state.attune_seal_weapons() and state.equip_weapon("staff") and state.save_game() and state.load_game() and state.can_equip("spear"), "attunement idempotent and reloadable")

func _freeze() -> void:
	director.set_physics_process(false)
	for enemy in director.get_children():
		if enemy is CharacterBody3D:
			enemy.set_physics_process(false)

func _contact(id: String) -> void:
	var point = world.get_feature(id)
	hero.checkpoint_respawn(world.cell_to_world(point.data.cell) + Vector3.UP*0.06)
	await step()
	hero.camera.look_at(point.global_position,Vector3.UP)
	check(hero._interaction_hit().get("collider") == point, "camera can rest at " + point.data.label)
	if hero._interaction_hit().get("collider") != point:
		return
	hero.interact()
	check(paused and game.hud.refuge.visible and state.checkpoint_cell == point.data.cell and state.last_checkpoint_saved, "rest sets fire and opens book")
	check(state.fire_lit(world.current_floor,point.data.cell), "lit fire registered")

func _road(index: int) -> void:
	var active: Dictionary = world.active_spec
	var lamps: Array = world.local_fires()
	var placed: Array = []
	for fire in lamps:
		var cell: Vector2i = fire.cell
		check(world.is_walkable(cell) and world.is_safe_refuge(fire.position), "real refuge in safe cell " + str(cell))
		check(not placed.has(cell), "unique refuge coordinate")
		placed.append(cell)
		hero.checkpoint_respawn(world.cell_to_world(cell) + Vector3.UP*0.06)
		await step()
		var fitting: Node3D = world.get_feature(fire.id)
		hero.camera.look_at(fitting.global_position,Vector3.UP)
		check(hero._interaction_hit().get("collider") == fitting, "ray reaches " + str(fire.label))
		check(not world._hazard_cells.has(Maze.cell_key(cell)), "no fire on damage tile")
		check(cell.distance_squared_to(Maze.point(active.markers.boss)) > 4,"guardian arena remains dangerous")
		fires += 1
	check(not world.is_safe_refuge(active.boss_spawn), "boss outside sanctuary")
	for row in active.patrols:
		check(world.is_walkable(row.cell) and world.can_enemy_enter(row.position) and not world.is_safe_refuge(row.position), "safe patrol footprint")
		check(world.world_to_cell(row.position) == row.cell, "lane occupies authored corridor")
		patrols += 1
	check(active.patrols == world.get_floor_spec(index).patrols, "reproducible patrol slots")
	check(director.enemies.size() <= 25 and director.enemies.size() >= 21, "bounded floor census")
	await _contact("checkpoint")
	check(game.hud.hearth.travel.disabled and not world.travel_by_fire(hero,"fire_0"), "no travel before victory")
	game.hud._close_refuge()
	await _contact("fire_0")
	check(not world.travel_by_fire(hero,"checkpoint"), "lit destinations still require victory")
	game.hud._close_refuge()
	state.set_flag(index,"gate_open")
	state.set_flag(index,"shortcut_open")
	var boss: Vector2i = Maze.point(active.markers.boss)
	var last: Vector2i = lamps[-1].cell
	var path: Array = Maze.path(world.grid, last, boss, world._blocked_cells())
	check(path.size() >= 5 and path.size() <= 23, "short safe restart before boss " + str(index) + " steps=" + str(path.size()))
	state.defeat_boss(index)
	await _contact("fire_0")
	check(game.hud.hearth.destination_count == 1 and not game.hud.hearth.travel.disabled, "only visited fires offered")
	check(not world.travel_by_fire(hero,"fire_1") and not world.travel_by_fire(hero,"key_gate"), "cannot reach undiscovered fires or arbitrary features")
	game.hud.hearth.travel.pressed.emit()
	check(game.hud.hearth.journey.visible, "travel page opened")
	if game.hud.hearth.fire_list.get_child_count() > 0:
		game.hud.hearth.fire_list.get_child(0).pressed.emit()
	check(not paused and world.world_to_cell(hero.global_position) == Vector2i(1,1), "actual return to entry")
	if paused:
		game.hud._close_refuge()
	check(state.load_game() and state.fire_lit(index,world.get_feature("fire_0").data.cell) and state.checkpoint_cell == Vector2i(1,1), "camp visits and last rest reload")
	hero.global_position = active.boss_spawn
	check(not world.travel_by_fire(hero,"fire_0"), "no travel from the field")

func _patrols(index: int) -> void:
	director.stress_awake = true
	state.set_flag(index,"hidden_guardian_awake",true)
	var spawns: Array = world.active_spec.patrols
	var sample: Vector2i = spawns[0].cell if index else Vector2i(3,3)
	var feet: Vector3 = world.cell_to_world(sample) + Vector3.UP*0.05
	hero.global_position = feet + Vector3(3.35,0,0)
	director._physics_process(0.11)
	_freeze()
	var cap: int = director.regular_limit()
	check(cap == (10 if index == 0 else 8) and director.active_enemy_count() <= cap, "awake cap")
	check(director.performance_counts().separation_pairs <= cap*(cap-1)/2, "bounded local avoidance")
	check(director.uses_squads() and director.threatened, "near squad engages")
	var build: int = director._flow_build_count
	var nearby: Node
	for actor in director.enemies:
		if world.world_to_cell(actor.global_position) == sample:
			nearby = actor
			break
	check(is_instance_valid(nearby), "actual pack on the road")
	if is_instance_valid(nearby):
		nearby.global_position = feet + Vector3(-2.25,0,0)
		var chase: Vector3 = director.navigation_target(nearby.global_position,nearby)
		check(chase.is_equal_approx(hero.global_position), "same tile targets moving hero, not nine-metre cell centre")
		hero.global_position.z += 0.6
		director._physics_process(0.11)
		_freeze()
		check(director._flow_build_count == build, "same-cell motion reuses flow")
		nearby.profile.combat_level = state.get_combat_rating() + 2
		director.stress_awake = false
		director._physics_process(0.11)
		_freeze()
		check(nearby.pursuing and nearby.awake, "stronger foe gives chase")
		nearby.profile.combat_level = state.get_combat_rating() - 3
		director._physics_process(0.11)
		_freeze()
		check(nearby.fleeing and not nearby.pursuing, "weaker foe yields ground")
	director.stress_awake = false
	hero.global_position = world.cell_to_world(Vector2i(1,1))
	director._physics_process(0.11)
	check(director.active_enemy_count() == 0 and not director.threatened, "safe entry ends pursuit")
	var forbidden := [Vector2i(6,8),Vector2i(27,9),Vector2i(25,19),Vector2i(23,7),Vector2i(16,21)]
	var edge: Vector3 = world.cell_to_world(forbidden[index])
	check(not director.can_advance(edge+Vector3.LEFT*4.6,Vector3.RIGHT*0.3), "a charge cannot cross a closed gap")
	if index == 4:
		world.archive.lit = true
		world.refresh_features()
		check(world.is_walkable(forbidden[index]) and not world.can_enemy_enter(edge), "silver bridge remains for the hero only")
		world.archive.lit = false
		world.refresh_features()

func _input_path() -> void:
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_DPAD_DOWN
	pad.pressed = true
	game.hud._input(pad)
	game.hud._update_map()
	var guide = game.hud.compass
	check(guide.enabled and game.hud.controller and not guide.trail.is_empty(), "gamepad opens guide")
	var count: int = guide.builds
	for i in range(10):
		game.hud._update_map()
	check(guide.builds == count, "stationary map does not pathfind again")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_G
	key.pressed = true
	game.hud._input(key)
	game.hud._update_map()
	check(not guide.enabled and guide.trail.is_empty() and not game.hud.controller, "G toggles guide off")
	hero.rotation.y = -PI*0.5
	director.threatened = false
	hero.stamina = hero.max_stamina
	Input.action_press("adventure_sprint")
	Input.action_press("adventure_forward")
	await step(16)
	check(is_equal_approx(hero.stamina,hero.max_stamina) and hero.velocity.length() > 7.0,"peaceful sprint saves stamina")
	director.threatened = true
	await step(16)
	check(hero.stamina < hero.max_stamina-2.0,"combat sprint drains stamina")
	Input.action_release("adventure_forward")
	Input.action_release("adventure_sprint")
	director.threatened = false
	await step()

func _run() -> void:
	state = root.get_node("Adventure")
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--test-save="):
			suite_path = argument.trim_prefix("--test-save=")
	if not state.save_path.contains(".codex-local") or not suite_path.contains(".codex-local") or state.save_path == suite_path:
		quit(2)
		return
	await _storage()
	state.auto_save_enabled = false
	state.new_game()
	game = Main.new()
	root.add_child(game)
	current_scene = game
	world = game.world
	director = game.director
	hero = game.player
	await step()
	_freeze()
	await _input_path()
	_feature_updates()
	_late_hero()
	await step()
	state.new_game()
	await step()
	for index in 5:
		if index == 4:
			state.acquire_item("sun_seal")
			state.acquire_item("moon_seal")
		check(state.change_floor(index), "campaign enters " + str(index))
		await step()
		_freeze()
		check(world.current_floor == index and not state.has_flag(index,"boss_defeated"), "loaded before victory")
		await _patrols(index)
		await _road(index)
		await step()
	check(fires == 26 and patrols == 62, "complete set of 26 fires and 62 patrol slots")
	check(state.has_item("tower_heart") and not state.return_to_shore(),"no return-home choice until dawn")
	state.set_flag(4,"dawn")
	check(state.return_to_shore(), "dawn unlocks home")
	await step()
	check(world.current_floor == 0 and state.checkpoint_cell == Vector2i(1,1) and state.checkpoint_floor == 0 and state.has_item("tower_heart"), "return retains equipment and respawn")
	await state.finish_audio_for_exit()
	print("ROADS_RESULT checks=",checks," failures=",failures," fires=",fires," patrol_members=",patrols)
	quit(1 if failures else 0)
