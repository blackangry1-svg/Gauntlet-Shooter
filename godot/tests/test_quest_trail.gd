extends SceneTree

# A strategic route check on the live maze and actual HUD solver. Movement and
# interactions at the set pieces are tested separately with first-person inputs.
const Main = preload("res:/" + "/scripts/adventure_main.gd")
const Guide = preload("res:/" + "/scripts/adventure_route.gd")
const Maze = preload("res:/" + "/scripts/adventure_maze.gd")
const Hall = preload("res:/" + "/scripts/aether_archive.gd")
const Wind = preload("res:/" + "/scripts/wind_chasm.gd")
const ENTRY := Vector2i(1,1)
var checks := 0
var failures := 0
var walked := 0
var legs := 0
var game: Node
var hero: CharacterBody3D
var state: Node
var world: Node
var trail := Guide.new()

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("Trail %d · %s" % [world.current_floor + 1,label])

func _cell(id: String) -> Vector2i:
	return world.get_feature(id).data.cell

func _walk(from: Vector2i, to: Vector2i, reason: String) -> void:
	var here := from
	var visited := {}
	var initial := trail.builds
	legs += 1
	var blocked: Dictionary = world._blocked_cells().duplicate()
	if hero.is_diving:
		for tile in world._lake_basin_cells():
			blocked.erase(Maze.cell_key(tile))
	blocked.erase(Maze.cell_key(to))
	var control := Maze.path(world.grid,from,to,blocked)
	while not visited.has(here):
		trail.update(world,state,hero,here,here == from)
		if here == to or trail.trail.size() < 2:
			break
		var next := trail.trail[1]
		check(trail.trail.size() <= 5 and trail.trail[0] == here and next.distance_squared_to(here) == 1 and Maze.is_open(world.grid,next,blocked),reason+" legal step "+str(here))
		var expected := "W" if next.x < here.x else ("E" if next.x > here.x else ("S" if next.y > here.y else "N"))
		check(expected == trail.bearing, reason+" compass")
		visited[here] = true
		walked += 1
		here = next
	check(here == to and not trail.objective.is_empty(), "%s expected %s, ended %s with %s" % [reason,to,here,trail.objective])
	check(control.size() == visited.size()+1, reason+" length matches independent BFS")
	check(trail.builds-initial <= 1,reason+" one cost field per objective")

func _flag(id: String) -> void:
	state.set_flag(world.current_floor,id)
	world.refresh_features()

func _floor(index: int) -> void:
	check(state.change_floor(index),"travel")
	for tick in 10:
		await physics_frame
	check(world.current_floor == index,"arrived")

func _earth() -> void:
	_walk(ENTRY,_cell("weapon_chest"),"washed ashore")
	state.acquire_item("sword")
	state.acquire_item("buckler")
	_walk(_cell("weapon_chest"),_cell("floor_key"),"roots")

func _water() -> void:
	var station := _cell("dive_station")
	var away := _cell("far_bank_dive")
	_walk(ENTRY,station,"lake")
	trail.update(world,state,hero,away,true)
	check(trail.objective.contains("Dive"),"premature west-bank arrival has a way back")
	hero.set_diving(true)
	_walk(_cell("return_bubble"),_cell("floor_key"),"Tide Key")
	_flag("key_collected")
	_walk(_cell("floor_key"),_cell("far_return_bubble"),"west bubble")
	hero.set_diving(false)
	trail.update(world,state,hero,away,true)
	check(trail.objective.contains("winch"),"use west winch")
	_flag("lake_shortcut_open")
	_walk(away,_cell("key_gate"),"sluice")

func _fire() -> void:
	var gate := _cell("key_gate")
	var bank := Vector2i(25,21)
	trail.update(world,state,hero,gate,true)
	check(not state.can_equip("bow") and trail.objective.contains("Dexterity"),"training required before using bow")
	check(state.level_up("dexterity"),"learn bow")
	state.arrows = 0
	trail.update(world,state,hero,gate,true)
	check(trail.objective.contains("arrow rack"),"arrows on empty")
	state.add_ammo("bow",3)
	_walk(gate,bank,"firing position")
	var builds := trail.builds
	state.consume_ammo("bow")
	trail.invalidate()
	trail.update(world,state,hero,bank,true)
	check(trail.builds == builds, "spending an arrow keeps the same field")
	_flag("bridge_lowered")
	trail.update(world,state,hero,bank,true)
	check(trail.trail.is_empty() and trail.objective.contains("settle"), "no route over moving deck")
	for tick in 125:
		await physics_frame
	_walk(bank,_cell("return_lever"),"foundry return")

func _wind() -> void:
	_walk(_cell("key_gate"),Wind.EAST,"gust entrance")
	hero.is_riding_gust = true
	trail.update(world,state,hero,Wind.EAST,false)
	check(trail.trail.is_empty() and trail.objective.contains("current"),"no bridge path in flight")
	hero.is_riding_gust = false
	for i in range(1,4):
		trail.update(world,state,hero,Wind.ROUTE[i],true)
		check(trail.objective.contains("Westward"), "blue outbound vane")
	_flag("wind_open")
	trail.update(world,state,hero,Wind.WEST,true)
	check(trail.objective.contains("windlass"), "windlass after final gust")

func _seals() -> void:
	await _floor(2)
	trail.update(world,state,hero,ENTRY,true)
	check(trail.objective.contains("Strength") and trail.trail.is_empty(),"train at entry for the spear")
	check(state.level_up("strength") and state.level_up("strength"),"learn spear")
	_walk(ENTRY,_cell("moon_grate"),"Moon Seal")
	state.acquire_item("moon_seal")
	check(not game.hud._objective().contains("Moon Seal") and game.hud._objective().contains("Sun Seal"), "only missing seal remains")
	_walk(_cell("moon_grate"),ENTRY,"descend to Water")
	await _floor(1)
	trail.update(world,state,hero,ENTRY,true)
	check(trail.objective == world.get_feature("lift_down").data.label,"descend to Earth")
	await _floor(0)
	trail.update(world,state,hero,ENTRY,true)
	check(trail.objective.contains("Focus"), "staff needs Focus")
	state.award_combat_reward(0,state.level_up_cost())
	check(state.level_up("focus"),"learn staff")
	state.staff_charges = 0
	trail.update(world,state,hero,ENTRY,true)
	check(trail.objective.contains("refill"),"charge at fire before roots")
	state.restock_at_checkpoint()
	_walk(ENTRY,_cell("sun_roots"),"Sun Seal")
	state.acquire_item("sun_seal")
	_walk(_cell("sun_roots"),ENTRY,"return for ascent")
	for i in range(1,4):
		await _floor(i)
		trail.update(world,state,hero,ENTRY,true)
		check(trail.objective == world.get_feature("lift_up").data.label,"ascending after both seals")

func _archive() -> void:
	_walk(ENTRY,Hall.DOORS[0],"first veil")
	trail.update(world,state,hero,Vector2i(7,23),true,true)
	check(trail.objective.contains("D-pad") and trail.trail[-1] == Hall.DOORS[1], "reveal second veil by controller")
	trail.update(world,state,hero,Hall.WEST,true)
	check(trail.objective.contains("Sight") and trail.trail.is_empty(),"dark at cliff")
	world.toggle_sight(hero)
	_walk(Hall.WEST,Hall.KEY,"silver road")
	_flag("key_collected")
	world.toggle_sight(hero)
	trail.update(world,state,hero,Hall.KEY,true)
	check(trail.objective.contains("Sight") and trail.trail.is_empty(),"recover when dark on island")
	world.toggle_sight(hero)
	_walk(Hall.KEY,Hall.EAST,"east lock")
	_flag("archive_bound")
	world.toggle_sight(hero)
	_walk(Hall.EAST,_cell("key_gate"),"north stair")

func _run() -> void:
	state = root.get_node("Adventure")
	if not state.save_path.contains(".codex-local"):
		quit(2)
		return
	state.auto_save_enabled = false
	state.new_game()
	game = Main.new()
	root.add_child(game)
	current_scene = game
	hero = game.player
	world = game.world
	trail.enabled = true
	for index in 5:
		if index == 4:
			await _seals()
		await _floor(index)
		var key := _cell("floor_key")
		var gate := _cell("key_gate")
		var lever := _cell("return_lever")
		var guardian := Maze.point(world.active_spec.markers.boss)
		match index:
			0: _earth()
			1: _water()
			4: _archive()
			_: _walk(ENTRY,key,"local key")
		if index not in [1,4]:
			_flag("key_collected")
			_walk(key,gate,"key gate")
		_flag("gate_open")
		match index:
			2: await _fire()
			3: _wind()
			_: _walk(gate,lever,"far-side lever")
		_flag("shortcut_open")
		_walk(lever,guardian,"approach guardian")
		state.defeat_boss(index)
		if index < 3:
			trail.update(world,state,hero,guardian,true)
			check(trail.objective.contains("Lift") and not trail.trail.is_empty(),"nearest ascent")
		elif index == 3:
			for tick in 125:
				await physics_frame
			_walk(guardian,ENTRY,"Wind return lift")
		else:
			_walk(guardian,_cell("crown"),"dawn")
	await state.finish_audio_for_exit()
	print("TRAIL_RESULT checks=",checks," failures=",failures," legs=",legs," steps=",walked," builds=",trail.builds)
	quit(1 if failures else 0)
