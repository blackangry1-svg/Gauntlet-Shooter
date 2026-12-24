extends SceneTree

# Load the campaign at the approach to each court. From first aggro until victory
# the hero uses action inputs and the normal weapon/collision code, with live AI.
const Main = preload("res:/" + "/scripts/adventure_main.gd")
const Maze = preload("res:/" + "/scripts/adventure_maze.gd")
const ARMS := ["sword", "bow", "staff", "spear", "spear"]
const ATTRIBUTES := ["strength", "dexterity", "focus", "strength"]
const REWARDS := ["bow", "staff", "spear", "aether_sight", "tower_heart"]
const FIRST := ["charge", "fan", "breath", "dive", "fan"]
const SIDE := [Vector3.FORWARD, Vector3.FORWARD, Vector3.RIGHT, Vector3.RIGHT, Vector3.RIGHT]
var checks := 0
var failures := 0
var duels := 0
var deaths := 0
var game: Node
var state: Node
var hero: CharacterBody3D
var director: Node
var world: Node
var index := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("Court %d · %s" % [index+1,label])

func step(ticks := 3) -> void:
	for tick in ticks:
		await physics_frame

func _lanes() -> void:
	var spec: Dictionary = world.active_spec
	var court: Rect2i = spec.court
	var center := court.get_center()
	var markers: Dictionary = spec.markers
	var guardian := Maze.point(markers.boss)
	var entry := Maze.point(markers.entry)
	var walls := {Maze.cell_key(Maze.point(markers.gate)):true, Maze.cell_key(Maze.point(markers.shortcut)):true}
	var approach := Maze.reachable(world.grid, entry, walls)
	check(approach.has(Maze.cell_key(Maze.point(markers.key))), "key precedes gate")
	check(not approach.has(Maze.cell_key(guardian)), "no shortcut past gate even if elemental crossing is solved")
	walls.erase(Maze.cell_key(Maze.point(markers.gate)))
	var after := Maze.reachable(world.grid, entry, walls)
	check(after.has(Maze.cell_key(guardian)) and after.has(Maze.cell_key(Maze.point(markers.exit))), "gate leads to both court and exit")
	check(court.has_point(guardian) and court.size == Vector2i(5,5) and is_equal_approx(world.cell_size,9.0), "45 m court contains guardian")
	check(world.current_floor_node.has_node("GuardianPiers") and world.current_floor_node.has_node("CourtPaving"), "elemental piers and paving")
	var links := 0
	var spaces := 0
	var side := {}
	for y in range(court.position.y,court.end.y):
		for x in range(court.position.x,court.end.x):
			var cell := Vector2i(x,y)
			if not Maze.is_open(world.grid,cell):
				continue
			spaces += 1
			for d in [Vector2i.DOWN,Vector2i.RIGHT]:
				if court.has_point(cell+d) and Maze.is_open(world.grid,cell+d):
					links += 1
	var original_mask := hero.collision_mask
	hero.collision_mask = 1
	for x in [-1,1]:
		for z in [-1,1]:
			var pier := center+Vector2i(x,z)
			var adjacent := center+Vector2i(0,z)
			var from: Vector3 = world.cell_to_world(adjacent)+Vector3.UP*0.15
			check(not Maze.is_open(world.grid,pier) and hero.test_move(Transform3D(Basis(),from),Vector3(x*8.0,0,0)),"solid cover at "+str(pier))
	for d in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
		var lane: Vector3 = world.cell_to_world(center)+Vector3.UP*0.15
		var clear := not hero.test_move(Transform3D(Basis(),lane),Vector3(d.x*8.0,0,d.y*8.0))
		if clear:
			side[d] = true
	hero.collision_mask = original_mask
	check(spaces >= 18 and links >= spaces+1 and side.size() >= 3, "multiple flanking lanes and open center")
	check(not director.boss.awake and not director.boss._cue.visible,"no wake at distant refuge")

func _prepare() -> void:
	if index == 0:
		state.acquire_item("sword")
		state.acquire_item("buckler")
	if index < ATTRIBUTES.size():
		state.award_combat_reward(0, maxi(0,state.level_up_cost()-state.experience))
		check(state.level_up(ATTRIBUTES[index]), "train next weapon with earned XP")
	check(state.equip_weapon(ARMS[index]),"previous victory unlocks next weapon")
	state.set_flag(index,"key_collected")
	state.set_flag(index,"gate_open")
	if index == 2:
		state.set_flag(index,"bridge_lowered")
	if index == 3:
		state.set_flag(index,"wind_open")
	if index == 4:
		state.set_flag(index,"archive_bound")
	state.set_flag(index,"shortcut_open")
	world.refresh_features()

func _aim(at: Vector3) -> void:
	var direction: Vector3 = (at-hero.camera.global_position).normalized()
	hero.rotation.y = atan2(-direction.x,-direction.z)
	hero.camera.rotation.x = asin(clampf(direction.y,-1.0,1.0))

func _release() -> void:
	for action in ["adventure_heavy","adventure_heal","adventure_forward","adventure_guard","adventure_right"]:
		Input.action_release(action)

func _echo_rehearsal() -> void:
	# This separate warning fixture is discarded before the full-health duel.
	var boss: CharacterBody3D = director.boss
	var origin := boss.global_position
	director.set_physics_process(false)
	hero.checkpoint_respawn(origin + Vector3.RIGHT*7.15)
	_aim(origin + Vector3.UP*1.0)
	director._build_flow(world.world_to_cell(hero.global_position))
	boss.set_awake(true)
	await step(3)
	boss.hp = boss.max_hp * 0.4
	boss._attack_index = 2
	boss.begin_attack(boss.choose_attack())
	var landing: Vector3 = boss._attack.get("landing",origin)
	check(boss._attack.pattern == "blink" and landing.distance_to(origin)>6.0, "second phase glass step commits a landing")
	check(world.is_walkable(world.world_to_cell(landing)) and not world.is_safe_refuge(landing) and director.has_cover_clear(origin,landing), "blink plan stays on open court stone")
	var blocked: Vector3 = world.cell_to_world(Vector2i(12,10))
	check(not boss._blink_clear(blocked),"solid pier rejects blink")
	check(not world.archive.lit and not boss._echo.is_visible_in_tree(),"landing hidden without Sight")
	Input.action_press("adventure_sight")
	await step(3)
	Input.action_release("adventure_sight")
	check(world.archive.lit and boss._echo.is_visible_in_tree() and boss._echo.global_position == landing, "live Sight reveals the committed echo")
	game.hud._boss_status(boss.profile.name,boss.hp,boss.max_hp)
	game.hud._combat_readout()
	check(game.hud.trim.danger.contains("echo"),"encounter teaches Sight")
	for tick in range(66):
		await physics_frame
	check(boss.global_position.distance_to(landing)<0.2 and boss.phase == boss.Phase.RECOVERY and not boss._echo.is_visible_in_tree(),"guardian lands on echo and can be punished")
	world.toggle_sight(hero)
	boss._attack_index = 5
	boss.begin_attack(boss.choose_attack())
	var second: Vector3 = boss._attack.landing
	await step(66)
	check(not world.archive.lit and not boss._echo.is_visible_in_tree() and boss.global_position.distance_to(second)<0.2,"unlit combat remains viable")
	hero.checkpoint_respawn(world.get_spawn_position())
	director.load_floor(index,world.active_spec)
	director.set_physics_process(true)
	await step(8)
	check(director.boss.hp == director.boss.max_hp and not director.boss.awake,"fresh Magister for independent fight")

func _duel() -> void:
	var boss: CharacterBody3D = director.boss
	var origin: Vector3 = boss.global_position
	var approach: Vector3 = SIDE[index]
	hero.checkpoint_respawn(origin + approach*7.15)
	_aim(origin + Vector3.UP*1.15)
	var start := Engine.get_physics_frames()
	# Activation can straddle two 10 Hz AI ticks around a half-second cooldown.
	for _tick in range(70):
		await physics_frame
		if boss._cue.visible:
			break
	var response := Engine.get_physics_frames()-start
	check(boss.awake and boss._cue.visible and boss._attack.get("pattern","") == FIRST[index],"live AI telegraphs "+FIRST[index])
	check(boss._warning.get_shader_parameter("pattern") == [2,3,3,2,3][index],"correct ground warning shape")
	check(boss._warning.get_shader_parameter("shots") == [1,3,1,1,5][index],"draw correct number of lanes")
	var locked: Vector3 = boss._aim
	check(locked.dot(approach) > 0.99 and (-boss._cue.basis.z).normalized().dot(locked)>0.999,"warning aligned to incoming attack")
	Input.action_press("adventure_right")
	await step(13)
	_release()
	check(boss._aim.is_equal_approx(locked) and boss._warning.get_shader_parameter("progress") > 0.1, "can step aside after commitment")
	var previous: float = boss.hp
	var hits := 0
	var swings := 0
	var was_attacking := false
	var cue_released := false
	var max_adds := 0
	for frame in range(2700):
		_release()
		if hero.hp <= 0.0 or not is_instance_valid(boss) or boss.hp <= 0:
			break
		var distance := hero.global_position.distance_to(boss.global_position)
		max_adds = maxi(max_adds,director.active_enemy_count())
		cue_released = cue_released or not boss._cue.visible
		if boss.hp < previous:
			hits += 1
			previous = boss.hp
		if hero.is_attacking and not was_attacking:
			swings += 1
		was_attacking = hero.is_attacking
		if state.equipped_weapon == "staff" and state.staff_charges == 0 and not hero.is_attacking:
			state.equip_weapon("sword")
		var arm: String = state.equipped_weapon
		var ranged := arm == "bow" or arm == "staff"
		var target: Vector3 = boss.global_position+Vector3.UP*(1.27 if ranged else 0.95)
		_aim(target)
		if (not ranged and distance > (2.85 if arm=="spear" else 1.9)) or distance > 12.0:
			Input.action_press("adventure_forward")
		if not hero.is_attacking and frame % 2 == 0:
			if hero.hp < 68.0 and hero.flasks > 0:
				Input.action_press("adventure_heal")
			elif distance < (13.0 if ranged else (3.6 if arm=="spear" else 2.6)) and hero.stamina >= float(state.weapon_def(arm).heavy_stamina):
				Input.action_press("adventure_heavy")
		await physics_frame
	_release()
	var won: bool = state.has_flag(index,"boss_defeated")
	var duration := (Engine.get_physics_frames()-start)/60.0
	print("DUEL floor=",index+1," cue_frames=",response," weapon=",ARMS[index]," s=",snappedf(duration,0.1)," hits=",hits+int(won)," swings=",swings," hp=",hero.hp," flasks=",hero.flasks," foe=",boss.hp if is_instance_valid(boss) else -1," adds_awake=",max_adds)
	check(hits >= 3 and swings >= 4 and cue_released, "multiple damaging attacks and recovery")
	check(won and hero.hp > 0 and deaths == 0, "input-only victory during duel")
	check(state.has_item(REWARDS[index]),"boss reward")
	if not won:
		return
	duels += 1
	check(not boss._cue.visible, "no stale warning on death")
	await step(58)
	check(not is_instance_valid(boss) and not game.hud.boss_health.visible, "guardian retires and hides HUD")
	check(world.get_feature("crown" if index == 4 else "guardian_exit") != null, "victory route exists")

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
	director = game.director
	world = game.world
	hero.died.connect(func(): deaths += 1)
	await step(10)
	for stage in 5:
		index = stage
		if index == 4:
			state.acquire_item("sun_seal")
			state.acquire_item("moon_seal")
		check(state.change_floor(index),"advance from previous guardian")
		await step(12)
		_lanes()
		_prepare()
		await step(8)
		if index == 4:
			await _echo_rehearsal()
		await _duel()
		if not state.has_flag(index,"boss_defeated"):
			break
	check(duels == 5 and deaths == 0,"all five courts survived")
	await state.finish_audio_for_exit()
	print("COURT_RESULT checks=",checks," failures=",failures," duels=",duels," deaths=",deaths)
	quit(1 if failures else 0)
