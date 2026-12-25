extends SceneTree

# Opt-in, long, fixed-clock audit. Use a new isolated --adventure-save.
# The pilot sees the route, positions and enemy health. It has perfect aim.
# Its movement, recovery, swings, pickups, gear, checkpoints and XP are real.
const Main = preload("res:/" + "/scripts/adventure_main.gd")
const Guide = preload("res:/" + "/scripts/adventure_route.gd")
const Goal = preload("res:/" + "/scripts/quest_destination.gd")
const TRAIN := ["strength","dexterity","focus","strength"]
const ACTIONS := ["forward","sprint","light","heavy","interact","sight","heal"]
const PUZZLES := {"sun_roots":"staff","moon_grate":"spear","bridge_lever":"bow"}
var game: Node
var state: Node
var hero: CharacterBody3D
var world: Node
var guide := Guide.new()
var rests := {}
var steps := 0
var deaths := 0
var hits := 0
var flasks := 0
var previous := ""
var waypoint := Vector2i(-1,-1)
var wait_to := 0
var last_notice := 0
var longest := 0
var why := ""
var visited := {}
var homeward := {}
var entering := -1
var first_goal := 0
var floors: Array[int] = []
var measured := ""
var delivered: Array[float] = []
var clock := 0
var worst := 0.0
var refuge_max := 0.0
var onset_max := 0.0
var worst_cell := Vector2i.ZERO
var worst_leg := ""

func _frame() -> void:
	var now := Time.get_ticks_usec()
	if clock != 0:
		var ms := float(now-clock)*0.001
		delivered.append(ms)
		if steps < 120:
			onset_max = maxf(onset_max,ms)
		if measured == "opening" and steps >= 1800 and steps < 2100:
			refuge_max = maxf(refuge_max,ms)
		if ms > worst:
			worst = ms
			worst_cell = world.world_to_cell(hero.global_position)
			worst_leg = previous
	clock = now

func _report() -> bool:
	process_frame.disconnect(_frame)
	delivered.sort()
	var n := delivered.size()
	if n < 60:
		return false
	var ok: bool = state.has_flag(4,"archive_bound") if measured == "hall" else (state.hero_level > 1 and state.has_item("sword"))
	print("PLAY_SAMPLE ",JSON.stringify({"area":measured,"cap":Engine.max_fps,"scale":root.scaling_3d_scale,"window":str(root.size),"frames":n,
		"median":delivered[int(n*0.5)],"p95":delivered[int(n*0.95)],"p99":delivered[int(n*0.99)],"worst":worst,"first_2s_max":onset_max,"first_refuge_30_35s_max":refuge_max,"near":str(worst_cell),"goal":worst_leg,
		"over_33ms":delivered.filter(func(t:float): return t>33.34).size(),"ready":ok,"stalled":why}))
	return ok and why.is_empty() and deaths == 0

func _initialize() -> void:
	_run.call_deferred()

func _release() -> void:
	for action in ACTIONS:
		if Input.is_action_pressed("adventure_"+action):
			Input.action_release("adventure_"+action)

func _press(action: String) -> void:
	Input.action_press("adventure_"+action)

func _aim(point: Vector3) -> void:
	var direction: Vector3 = (point-hero.camera.global_position).normalized()
	hero.rotation.y = atan2(-direction.x,-direction.z)
	hero.camera.rotation.x = clampf(asin(clampf(direction.y,-1.0,1.0)),-1.35,1.35)

func _walk(point: Vector3, run := true) -> void:
	_aim(point)
	_press("forward")
	if run and (not game.director.threatened or hero.stamina > 55):
		_press("sprint")

func _equip(id: String) -> bool:
	if state.equipped_weapon != id:
		if hero.is_attacking or not state.can_equip(id):
			return false
		var key := InputEventKey.new()
		key.physical_keycode = KEY_1 + state.WEAPONS.find(id)
		key.pressed = true
		hero._unhandled_input(key)
	return state.equipped_weapon == id

func _closest() -> Node3D:
	if hero.is_diving or not game.director.threatened:
		return null
	var winner: Node3D
	var best_score := 8.0
	for actor in game.director.enemies + [game.director.boss]:
		if not is_instance_valid(actor) or actor.hp <= 0 or not actor.awake:
			continue
		var distance := hero.global_position.distance_to(actor.global_position)
		var score := distance * (0.48 if actor.is_boss else 1.0)
		if score < best_score and game.director.has_cover_clear(hero.global_position,actor.global_position):
			winner = actor
			best_score = score
	return winner

func _fight(foe: Node3D) -> void:
	var arm := "spear" if state.can_equip("spear") else ("sword" if state.can_equip("sword") else "driftwood")
	if not _equip(arm):
		return
	var target := foe.global_position + Vector3.UP*0.94
	var distance := hero.global_position.distance_to(foe.global_position)
	var weapon: Dictionary = state.weapon_def(arm)
	var reach := float(weapon.reach)
	_aim(target)
	if distance > reach*0.76:
		_walk(target,false)
	if distance < reach*0.98 and steps%2 == 0 and not hero.is_attacking:
		if hero.stamina >= float(weapon.heavy_stamina) and foe.hp > float(weapon.damage):
			_press("heavy")
		elif hero.stamina >= float(weapon.stamina):
			_press("light")

func _rest() -> void:
	var start: int = state.hero_level
	while state.can_level_up():
		var choice: String = TRAIN[mini(state.hero_level - 1,TRAIN.size()-1)]
		var before: int = state.hero_level
		game.hud._buy_level(choice)
		if state.hero_level <= before:
			why = "refuge training failed"
			break
	print("REST ",world.current_floor+1," ",state.checkpoint_cell," level ",start," to ",state.hero_level," xp ",state.experience," at ",steps/60.0)
	game.hud._close_refuge()
	guide.invalidate()
	waypoint = Vector2i(-1,-1)

func _die() -> void:
	deaths += 1
	print("FALL ",previous," ",hero.global_position," at ",steps/60.0)
	rests.clear()
	guide.invalidate()
	waypoint = Vector2i(-1,-1)

func _use(feature: Node3D, at: Vector2i) -> void:
	var id: String = feature.data.id
	var point := feature.global_position
	var gap: float = hero.camera.global_position.distance_to(point)
	if PUZZLES.has(id) and not feature._done():
		if id == "bridge_lever" and (hero.global_position - world.cell_to_world(Vector2i(25,21))).length() > 0.8:
			_walk(world.cell_to_world(Vector2i(25,21))+Vector3.UP*1.55)
			return
		if id != "bridge_lever" and gap > 2.65:
			_walk(point)
			return
		if not _equip(PUZZLES[id]):
			return
		_aim(point)
		if not hero.is_attacking and steps%2 == 0 and hero.stamina >= 15.0:
			_press("light")
			wait_to = steps + (85 if id == "bridge_lever" else 36)
		return
	_aim(point)
	var precise: bool = id != "floor_key" or not hero.is_diving or hero.global_position.y <= point.y + 0.7
	if precise and gap < 3.12 and hero._interaction_hit().get("collider") == feature:
		if steps%2 == 0:
			_press("interact")
			if feature.data.kind == "checkpoint":
				rests[str(world.current_floor,at)] = true
			wait_to = steps+7
		return
	_walk(point,false)

func _next(here: Vector2i, id: String) -> void:
	if world.current_floor == 4 and not world.archive.lit and not world.archive.bound:
		_press("sight")
		wait_to = steps+6
		return
	if hero.is_riding_gust or hero._dead:
		return
	var goal := id
	var f: int = world.current_floor
	if entering == f and here == Vector2i(1,1):
		homeward[f] = true
		entering = -1
		print("ARCH floor ",f+1," at ",steps/60.0," hp ",hero.hp)
	if f in [0,2] and state.has_flag(f,"sun_secret" if f == 0 else "moon_secret") and not homeward.has(f):
		var ward: Node3D = world.get_feature("sun_roots" if f == 0 else "moon_grate")
		if hero.global_position.distance_to(ward.global_position) < 8.0:
			if state.seal_road_open(f):
				entering = f
				_use(ward,here)
			return
	if not hero.is_diving and not rests.has(str(world.current_floor,here)):
		for fire in world.local_fires():
			if fire.cell == here and (not state.fire_lit(world.current_floor,here) or state.can_level_up() or hero.flasks < state.flask_capacity()):
				_use(world.get_feature(fire.id),here)
				return
	if id == "ascend":
		goal = "lift_up" if here == Vector2i(1,1) else "guardian_exit"
	elif id == "nearest_fire":
		for fire in world.local_fires():
			if fire.cell == here:
				goal = fire.id
				break
	var feature: Node3D
	if goal != "guardian" and goal != "nearest_fire":
		feature = world.get_feature(goal)
	if is_instance_valid(feature):
		var end: Vector2i = Vector2i(25,21) if goal == "bridge_lever" else feature.data.cell
		if here == end:
			_use(feature,here)
			return
	guide.update(world,state,hero,here,steps%45 == 0)
	if guide.trail.size() < 2:
		if id == "guardian" and is_instance_valid(game.director.boss):
			_fight(game.director.boss)
		return
	if waypoint != here or hero.global_position.distance_squared_to(world.cell_to_world(here) + Vector3.UP*hero.global_position.y) < 0.14:
		waypoint = guide.trail[1]
	var p: Vector3 = world.cell_to_world(waypoint)
	p.y = hero.camera.global_position.y
	_walk(p)

func _navigate() -> void:
	var f: int = world.current_floor
	var here: Vector2i = world.world_to_cell(hero.global_position)
	if floors.is_empty() or floors[-1] != f:
		floors.append(f)
		rests.clear()
	var id := Goal.objective_id(world,state,hero,here)
	var label := str(f+1,"/",id)
	if label != previous:
		previous = label
		first_goal = steps
		print("LEG ",label," ",here," t ",snappedf(steps/60.0,0.1)," level ",state.hero_level," hp ",hero.hp," flasks ",hero.flasks," arrows ",state.arrows," charges ",state.staff_charges)
		waypoint = Vector2i(-1,-1)
		guide.invalidate()
	var key := str(label,here)
	if not visited.has(key):
		visited[key] = true
		longest = maxi(longest,steps-last_notice)
		last_notice = steps
	if steps-maxi(last_notice,first_goal) > 3000 or deaths > 3:
		why = "progress stalled at " + key + " " + str(hero.global_position) + " target " + str(waypoint) + " " + str(guide.trail) + " " + hero.get_interaction_prompt() + " " + game.hud.notice.text
		return
	if not hero.is_riding_gust and not hero._dead and steps >= wait_to:
		if hero.hp <= hero.max_hp*0.5 and hero.flasks > 0 and steps%2 == 0 and not hero.is_attacking:
			_press("heal")
		var target := _closest()
		if target:
			_fight(target)
		else:
			_next(here,id)

func _run() -> void:
	state = root.get_node("Adventure")
	var args := OS.get_cmdline_user_args()
	if "--measure-hall" in args:
		measured = "hall"
	elif "--measure-opening" in args:
		measured = "opening"
	var trial := measured == "hall"
	if not state.save_path.contains(".codex-local") or state.awaiting_book or state.trial_floor != (4 if trial else 0):
		quit(2)
		return
	if not measured.is_empty() and (DisplayServer.get_name() == "headless" or state.has_flag(state.current_floor,"key_collected")):
		quit(2)
		return
	if not trial and (state.current_floor != 0 or state.hero_level != 1 or state.has_item("sword") or state.has_flag(0,"key_collected")):
		push_error("Pilgrimage requires a fresh isolated file. Choose a new destination.")
		quit(2)
		return
	game = Main.new()
	root.add_child(game)
	current_scene = game
	hero = game.player
	world = game.world
	hero.died.connect(_die)
	guide.enabled = true
	for i in 8:
		await physics_frame
	if not measured.is_empty():
		game.hud.compass.enabled = true
		process_frame.connect(_frame)
		# Start the clock before the first input, even on a slow startup.
		await process_frame
		await physics_frame
	var old_hp: float = hero.hp
	var old_flasks: int = hero.flasks
	for i in 300000:
		steps = i
		_release()
		if hero.hp < old_hp:
			hits += 1
		if old_flasks > hero.flasks:
			flasks += 1
		old_flasks = hero.flasks
		old_hp = hero.hp
		if (measured == "opening" and i >= 2400) or (measured == "hall" and state.has_flag(4,"archive_bound") and i >= wait_to+30):
			break
		if not measured.is_empty() and i > 7200:
			why = "sample exceeded its time budget"
		if state.has_flag(4,"dawn") or not why.is_empty():
			break
		if game.hud.refuge.visible:
			_rest()
		elif paused:
			why = "unexpected pause"
		elif world.current_floor == state.current_floor:
			_navigate()
		await physics_frame
	_release()
	if not measured.is_empty():
		var ok := _report()
		paused = false
		await state.finish_audio_for_exit()
		quit(0 if ok else 1)
		return
	var completed: bool = state.has_flag(4,"dawn") and state.has_item("tower_heart") and state.has_flag(4,"archive_bound") and homeward.size() == 2 and floors == [0,1,2,3,2,1,0,1,2,3,4]
	print("PILGRIMAGE complete=",completed," arches=",homeward.size()," floors=",floors," legs_cells=",visited.size()," deaths=",deaths," hits=",hits," heals=",flasks," steps=",steps," longest=",longest," level=",state.hero_level," embers=",state.souls," why=",why)
	paused = false
	await state.finish_audio_for_exit()
	quit(0 if completed else 1)
