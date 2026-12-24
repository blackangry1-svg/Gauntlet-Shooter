extends SceneTree

var output_dir: String
var reports: Array = []
var game
var state
var failures: int = 0
var low_power: bool = false

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)
	print(("PASS " if condition else "FAIL ") + label)

func _run() -> void:
	low_power = "--adventure-low-power" in OS.get_cmdline_user_args()
	var trial_mode: bool = "--earth-width-trial" in OS.get_cmdline_user_args()
	output_dir = ProjectSettings.globalize_path("res:/" + "/../.codex-local/overhaul/render")
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			output_dir = argument.trim_prefix("--capture-dir=")
	DirAccess.make_dir_recursive_absolute(output_dir)
	state = root.get_node("Adventure")
	if not state.save_path.contains(".codex-local"):
		push_error("Capture requires an isolated adventure save")
		quit(1)
		return
	var capture_archive := "--aether-capture" in OS.get_cmdline_user_args()
	var capture_wind: bool = "--wind-chasm-capture" in OS.get_cmdline_user_args()
	var capture_fire: bool = "--fire-lake-capture" in OS.get_cmdline_user_args()
	var capture_lake: bool = "--water-lake-capture" in OS.get_cmdline_user_args()
	if capture_archive:
		state._begin_elemental_trial(4)
	elif capture_wind or capture_fire or capture_lake:
		state._begin_elemental_trial(3 if capture_wind else (2 if capture_fire else 1))
	else:
		state.new_game()
	game = load("res:/" + "/scripts/adventure_main.gd").new()
	root.add_child(game)
	current_scene = game
	await process_frame
	await physics_frame
	await physics_frame
	if low_power:
		check(game.hud.quality_index == 0 and Engine.max_fps == 45 and is_equal_approx(root.scaling_3d_scale, 0.6), "launcher selects 45 FPS and 60 percent rendering")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	check(game.player.state == state, "single hero shares adventure state")
	if capture_archive:
		await _capture_archive()
		_write_report(false)
		return
	if capture_wind or capture_fire or capture_lake:
		if capture_wind:
			await _capture_wind_chasm()
		elif capture_fire:
			await _capture_fire_lake()
		else:
			await _capture_water_lake()
		_write_report(trial_mode)
		return
	check(not state.has_item("bow") and state.has_item("driftwood"), "shore starts with driftwood only")
	await _capture("00_shore")
	if "--coast" in OS.get_cmdline_user_args():
		var start: Vector3 = game.player.global_position
		_aim_from(start, start + Vector3(9, 1, -8))
		await _capture("01_saltwatch")
		_aim_from(start + Vector3(7.0, 0, 0), start + Vector3(17, 1, 1))
		await _capture("02_flotsam")
		_aim_from(start + Vector3(18, 0, 1), start + Vector3(18, 1, 25))
		await _capture("03_dunes")
		_write_report(false)
		return
	if trial_mode:
		game.player.camera.rotation.x = 0.55
		await physics_frame
		await physics_frame
		await _capture("00_skyline")
		game.player.camera.rotation.x = 0.0
	if trial_mode:
		await _capture_bellcourt()
	state.award_combat_reward(0, 1100)
	for attribute: String in ["strength", "strength", "dexterity", "focus"]:
		check(state.level_up(attribute), "render fixture legitimately earns attribute " + attribute)
	game.player.sync_character_stats()
	for item: String in ["sword", "buckler", "bow", "staff", "spear", "tide_charm", "ember_sigil", "gale_mantle", "aether_sight", "sun_seal", "moon_seal"]:
		state.acquire_item(item)
	state.add_ammo("bow", 30)
	state.add_ammo("staff", 12)
	for index: int in range(1 if trial_mode or (low_power and "--five" not in OS.get_cmdline_user_args()) else 5):
		if index > 0:
			state.defeat_boss(index - 1)
			check(state.change_floor(index), "guardian admits the render party to floor %d" % (index + 1))
			await game.world.floor_built
		else:
			game.world.load_floor(index)
		state.set_flag(index, "hidden_guardian_awake", true)
		check(state.save_game(), "render checkpoint is a valid campaign save on floor %d" % (index + 1))
		await process_frame
		await physics_frame
		await physics_frame
		game.player.hp = game.player.max_hp
		game.hud.refresh_floor()
		check(game.world.get_map_data().grid.size() == 31, "floor%d contains31-row maze" % index)
		check(game.director.active_enemy_count() <= (game.director.earth_awake_budget if index == 0 else 8), "floor%d bounded actor count" % index)
		if "--courts" in OS.get_cmdline_user_args():
			await _capture_court(index)
			continue
		if index == 0:
			var squad_position: Vector3 = spec_squad_position()
			var squad_cell: Vector2i = game.world.world_to_cell(squad_position)
			var facing := Vector3.FORWARD
			for direction: Vector2i in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)]:
				if game.world.is_walkable(squad_cell + direction):
					facing = Vector3(direction.x, 0, direction.y)
					break
			game.player.global_position = squad_position - facing * 3.4 + Vector3(0, 0.1, 0)
			game.player.velocity = Vector3.ZERO
			game.player.look_at(Vector3(squad_position.x, game.player.global_position.y, squad_position.z), Vector3.UP)
			game.player.camera.rotation.x = -0.07
			await physics_frame
			await physics_frame
		await _capture("%02d_corridor" % (index + 1))
		if index == 1:
			game.player.global_position = game.world.get_feature("dive_station").global_position + Vector3(0, -0.52, 0)
			game.world.get_feature("dive_station").interact(game.player)
			check(game.player.is_diving, "Water corridor capture enters the lake")
			await physics_frame
			await physics_frame
			await _capture("02_underwater")
			game.player.global_position = game.world.get_feature("return_bubble").global_position - Vector3.UP
			game.world.get_feature("return_bubble").interact(game.player)
			check(not game.player.is_diving, "Water corridor capture resurfaces")
			await physics_frame
		if index == 2:
			var old_weapon: String = state.equipped_weapon
			check(state.equip_weapon("bow"), "campaign capture equips the bow")
			_open_fire_gate()
			await _capture_lowered_bridge(game.world.cell_to_world(Vector2i(25, 21)) + Vector3(0, 0.08, 2), "03_lava_bridge")
			state.equip_weapon(old_weapon)
		var spec: Dictionary = game.world.get_floor_spec(index)
		var boss_pos: Vector3 = spec.get("boss_spawn", game.player.position)
		var boss_cell: Vector2i = game.world.world_to_cell(boss_pos)
		var chosen: Vector2i = boss_cell
		var best_score: float = INF
		for y: int in range(-4, 5):
			for x: int in range(-4, 5):
				var candidate: Vector2i = boss_cell + Vector2i(x, y)
				if not game.world.is_walkable(candidate):
					continue
				var origin: Vector3 = game.world.cell_to_world(candidate) + Vector3(0, 1.65, 0)
				var distance: float = origin.distance_to(boss_pos + Vector3(0, 1.65, 0))
				if distance < 5.0 or distance > 12.0:
					continue
				var query := PhysicsRayQueryParameters3D.create(origin, boss_pos + Vector3(0, 1.65, 0), 1)
				if not game.world.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
					continue
				var score: float = absf(distance - 7.5)
				if score < best_score:
					chosen = candidate
					best_score = score
		if chosen == boss_cell:
			for offset: Vector2i in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
				if game.world.is_walkable(boss_cell + offset):
					chosen = boss_cell + offset
					break
		game.player.global_position = game.world.cell_to_world(chosen) + Vector3(0, 0.1, 0)
		game.player.velocity = Vector3.ZERO
		var look_target: Vector3 = boss_pos + Vector3(0, 1.6, 0)
		if game.player.global_position.distance_squared_to(look_target) > 0.1:
			game.player.look_at(Vector3(look_target.x, game.player.global_position.y, look_target.z), Vector3.UP)
			game.player.camera.rotation.x = -0.04
		await create_timer(0.1).timeout
		game.player.hp = game.player.max_hp
		await _capture("%02d_boss" % (index + 1))
		# Expose the connected population to the scheduler, even in the boss-sector sample.
		state.set_flag(index, "gate_open")
		state.set_flag(index, "shortcut_open")
		await physics_frame
		await physics_frame
		await _sample(index)
	if "--courts" in OS.get_cmdline_user_args():
		_write_report(false)
		return
	if trial_mode:
		state.award_combat_reward(0, 500)
		game.player.global_position = game.world.get_feature("checkpoint").global_position + Vector3(0, 0.08, 0)
		game.world.get_feature("checkpoint").interact(game.player)
		check(game.hud.refuge.visible and paused, "actual checkpoint opens refuge level panel")
		await _capture("09_refuge")
		game.hud._close_refuge()
		check(not paused and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "rendered refuge closes and captures mouse")
	game.hud.show_merchant()
	await _capture("08_merchant")
	game.hud._close_shop()
	game.hud._toggle_pause()
	await _capture("06_pause")
	game.hud._toggle_pause()
	game.hud.journal.visible = true
	await _capture("07_journal")
	game.hud.journal.visible = false
	_write_report(trial_mode)

func _write_report(trial_mode: bool) -> void:
	var file := FileAccess.open(output_dir.path_join("render_performance.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"schema": 1, "render_driver": ProjectSettings.get_setting("rendering/renderer/rendering_method"), "render_scale": root.scaling_3d_scale, "frame_cap": Engine.max_fps, "low_power": low_power, "earth_width_trial": trial_mode, "archive_capture": "--aether-capture" in OS.get_cmdline_user_args(), "wind_chasm_capture": "--wind-chasm-capture" in OS.get_cmdline_user_args(), "fire_lake_capture": "--fire-lake-capture" in OS.get_cmdline_user_args(), "water_lake_capture": "--water-lake-capture" in OS.get_cmdline_user_args(), "gpu": RenderingServer.get_video_adapter_name(), "processor": OS.get_processor_name(), "sky_background_mode": game.environment.background_mode, "sky_material": str(game.environment.sky.sky_material.get_class()), "window": str(root.size), "failures": failures, "floors": reports, "note": "Scripted local rendering and bounded combat sample; physical user input not certified."}, "\t"))
	file.close()
	print("RENDER_REPORT " + output_dir.path_join("render_performance.json"))
	quit(0 if failures == 0 else 1)

func _capture(id: String) -> void:
	await process_frame
	RenderingServer.force_draw()
	var pixels: Image = root.get_texture().get_image()
	check(not pixels.is_empty(), "render image " + id)
	check(pixels.save_png(output_dir.path_join(id + ".png")) == OK, "write image " + id)

func _sample(index: int) -> void:
	game.director.stress_awake = true
	var samples: Array[float] = []
	var process_samples: Array[float] = []
	var physics_samples: Array[float] = []
	var last_tick: int = Time.get_ticks_usec()
	var max_draws: int = 0
	var max_nodes: int = 0
	var max_shots: int = 0
	var max_hostile: int = 0
	var max_regular: int = 0
	var projectile_stress: bool = "--earth-projectile-stress" in OS.get_cmdline_user_args() or "--projectile-stress" in OS.get_cmdline_user_args()
	for frame: int in range(360):
		if projectile_stress:
			for _shot: int in range(12 - get_nodes_in_group("adventure_hostile_projectile").size()):
				game.director.fire_projectile(game.player, -game.player.global_basis.z, 0.0, 10.0, Color(0.8, 0.4, 0.2))
		game.player.hp = game.player.max_hp
		game.player.rotation.y += sin(float(frame) * 0.13) * 0.001
		if frame % 45 == 0:
			game.player.attempt_attack(false)
		await process_frame
		var tick: int = Time.get_ticks_usec()
		if frame >= 120:
			samples.append(float(tick - last_tick) / 1000.0)
			process_samples.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
			physics_samples.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		last_tick = tick
		max_draws = maxi(max_draws, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		max_nodes = maxi(max_nodes, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
		max_shots = maxi(max_shots, game.director.projectile_count())
		max_hostile = maxi(max_hostile, get_nodes_in_group("adventure_hostile_projectile").size())
		max_regular = maxi(max_regular, game.director.active_enemy_count())
	samples.sort()
	process_samples.sort()
	physics_samples.sort()
	var result: Dictionary = {"floor": index, "frame_ms_median": samples[samples.size()/2], "frame_ms_p95": samples[int(samples.size()*0.95)], "process_ms_p95": process_samples[int(process_samples.size()*0.95)], "physics_ms_p95": physics_samples[int(physics_samples.size()*0.95)], "max_draw_calls": max_draws, "max_nodes": max_nodes, "max_projectiles": max_shots, "max_hostile_projectiles": max_hostile, "max_regular_active": max_regular, "active_actors": game.director.active_enemy_count()}
	result["frame_ms_p99"] = samples[int(samples.size()*0.99)]
	result["frame_ms_max"] = samples[-1]
	result["slow_frames_33ms"] = samples.filter(func(value: float) -> bool: return value > 33.34).size()
	result["sample_frames"] = samples.size()
	result["scripted_projectile_load"] = projectile_stress
	check(max_regular <= game.director.regular_limit() and max_hostile <= 12 and max_shots <= 24,"combat budgets hold")
	if projectile_stress:
		check(max_hostile == 12,"stress reaches twelve hostile shots")
	result["simulation"] = game.director.performance_counts()
	game.director.stress_awake = false
	reports.append(result)
	print("PERF " + JSON.stringify(result))
func spec_squad_position() -> Vector3:
	var spec: Dictionary = game.world.get_floor_spec(0)
	for spawn: Dictionary in spec.get("enemy_spawns", []):
		if not spawn.get("requires_flag", "") == "hidden_guardian_awake":
			return spawn.get("position", game.player.global_position)
	return game.player.global_position

func _capture_bellcourt() -> void:
	var bell: Node3D = game.world.get_feature("warden_bell")
	var entrance: Vector3 = game.world.cell_to_world(Vector2i(5, 9))
	game.player.global_position = entrance + Vector3(2.0, 0.1, -2.0)
	game.player.velocity = Vector3.ZERO
	var aim := Vector3(bell.global_position.x, game.player.global_position.y, bell.global_position.z)
	game.player.look_at(aim, Vector3.UP)
	game.player.camera.rotation.x = 0.065
	game.hud.notice_time = 0
	game.hud._update_map()
	check(game.hud._return_notes().contains("Bellcourt"), "journal records the discovered bell")
	await physics_frame
	await physics_frame
	await _capture("bellcourt")
	game.hud.journal.visible = true
	game.hud.timer = 0
	game.hud._process(0.1)
	await _capture("field_journal")
	game.hud.journal.visible = false

func _aim_from(feet: Vector3, target: Vector3) -> void:
	game.player.global_position = feet
	game.player.velocity = Vector3.ZERO
	_aim_at(target)

func _aim_at(target: Vector3) -> void:
	var direction: Vector3 = (target - game.player.camera.global_position).normalized()
	game.player.rotation.y = atan2(-direction.x, -direction.z)
	game.player.camera.rotation.x = asin(clampf(direction.y, -1.0, 1.0))

func _capture_archive() -> void:
	var world: Node = game.world
	var hero: CharacterBody3D = game.player
	var west: Vector3 = world.cell_to_world(world.Archive.WEST)
	var east: Vector3 = world.cell_to_world(world.Archive.EAST)
	var eye := west + Vector3(1.2, 0.06, 0.1)
	check(world.current_floor == 4 and world.cell_size == 9.0, "trial loads wide Aether")
	await _capture("10_veil")
	game.hud.notice_time = 0
	_aim_from(eye, Vector3(44, 4, 72))
	await physics_frame
	await _capture("11_hall")
	world.toggle_sight(hero)
	game.hud.notice_time = 0
	await physics_frame
	await _capture("12_revealed")
	_aim_from(west+Vector3(-2.94,0.08,-1.36), Vector3(36,7.3,70))
	await create_timer(0.17).timeout
	await _capture("12_constellation")
	_aim_from(Vector3(17.3,0.08,54), Vector3(22,0.4,83))
	await physics_frame
	await _capture("13_silver")
	var key: Node = world.get_feature("floor_key")
	_aim_from(key.global_position + Vector3(-3, -0.48, 0), key.global_position)
	await physics_frame
	await _capture("14_key")
	hero.interact()
	check(state.has_flag(4, "key_collected"), "take key through the camera ray")
	var lock: Node = world.get_feature("witness_lock")
	_aim_from(east + Vector3(-0.8, 0.02, 0.08), lock.global_position)
	await physics_frame
	await physics_frame
	await physics_frame
	hero.interact()
	check(state.has_flag(4, "archive_bound"), "east bank binds the road")
	world.toggle_sight(hero)
	game.hud.notice_time = 0
	_aim_from(east + Vector3(-1.0, 0.08, -0.8), west + Vector3(0, -3, 0))
	await physics_frame
	await create_timer(0.13).timeout
	await _capture("15_causeway")
	if "--journey" in OS.get_cmdline_user_args():
		await _capture_journey()
		return
	if "--echo" in OS.get_cmdline_user_args():
		await _capture_echo()
		return
	if "--poses" in OS.get_cmdline_user_args():
		await _capture_poses()
		return
	if "--views-only" in OS.get_cmdline_user_args():
		return
	world.toggle_sight(hero)
	state.set_flag(4, "gate_open")
	state.set_flag(4, "shortcut_open")
	_aim_from(eye, Vector3(44, 4, 72))
	await _sample(4)
	reports[-1]["scene"] = "illuminated crossing"
	# The all-awake load deliberately pulls the guardian out of its court.
	# Restore the fight start so the second sample measures the visible guardian.
	var target: Vector3 = world.active_spec.boss_spawn
	var guardian: CharacterBody3D = game.director.boss
	guardian.clear_hostile_intent()
	guardian.global_position = target
	guardian.velocity = Vector3.ZERO
	state.restock_at_checkpoint()
	game.hud.notice_time = 0
	_aim_from(target + Vector3(9, 0.08, 0), target + Vector3.UP * 2.2)
	await create_timer(0.26).timeout
	check(guardian.visible and game.hud.boss_health.visible and guardian.awake, "measured Magister is in view and active")
	await _capture("16_magister")
	await _sample(4)
	reports[-1]["scene"] = "magister"

func _capture_echo() -> void:
	var boss: CharacterBody3D = game.director.boss
	var origin := boss.global_position
	game.director.set_physics_process(false)
	state.set_flag(4,"gate_open")
	state.set_flag(4,"shortcut_open")
	_aim_from(origin+Vector3(6.75,0.05,0),origin+Vector3.UP*1.25)
	await physics_frame
	await physics_frame
	boss.set_awake(true)
	boss.hp = boss.max_hp * 0.41
	boss._attack_index = 2
	boss.begin_attack(boss.choose_attack())
	var landing: Vector3 = boss._attack.get("landing",origin)
	check(landing.distance_to(origin)>6.0 and not boss._echo.is_visible_in_tree(), "hidden glass step has a clear lane")
	_aim_at(origin.lerp(landing,0.45)+Vector3.UP*1.3)
	game.hud._boss_status(boss.profile.name,boss.hp,boss.max_hp)
	game.hud.notice_time = 0.0
	game.hud.timer = 0.0
	await create_timer(0.17).timeout
	await _capture("17_glass")
	game.world.toggle_sight(game.player)
	game.hud.notice_time = 0.0
	await physics_frame
	await physics_frame
	await physics_frame
	check(boss._echo.is_visible_in_tree(),"echo visible to Sight")
	await _capture("18_echo")
	await create_timer(0.93).timeout
	check(boss.global_position.distance_to(landing)<0.25,"blink lands on the visible mark")
	await _capture("19_landing")

func _capture_court(index: int) -> void:
	var room: Rect2i = game.world.active_spec.court
	var middle: Vector3 = game.world.cell_to_world(room.position + Vector2i(2,2))
	var boss: CharacterBody3D = game.director.boss
	var feet: Vector3 = boss.global_position
	var toward: Vector3 = middle - feet
	toward.y = 0.0
	toward = toward.normalized() if toward.length_squared() > 0.01 else Vector3.BACK
	if index == 1:
		toward = Vector3.FORWARD
	if index == 2:
		toward = Vector3.RIGHT
	game.director.set_physics_process(false)
	for child in game.director.get_children():
		if child is CharacterBody3D:
			child.set_physics_process(false)
	game.hud.notice_time = 0.0
	state.equip_weapon(["sword","bow","staff","spear","staff"][index])
	_aim_from(feet+toward*11.5,feet+Vector3.UP*4.10)
	await create_timer(0.21).timeout
	await _capture("court_"+str(index))
	_aim_from(feet+toward*7.48,feet+Vector3.UP*0.98)
	await physics_frame
	check(game.director.has_cover_clear(game.player.global_position,feet),"open court view")
	boss.set_awake(true)
	boss.begin_attack(boss.choose_attack())
	game.hud._boss_status(boss.profile.name,boss.hp,boss.max_hp)
	await create_timer(0.35).timeout
	await _capture("tell_"+str(index))
	boss.set_physics_process(false)
	game.director.set_physics_process(true)

func _capture_journey() -> void:
	var world: Node = game.world
	var hud: CanvasLayer = game.hud
	var hero: CharacterBody3D = game.player
	var feature: Node3D = world.get_feature("witness_lock")
	_aim_from(feature.global_position+Vector3(-2.6,-0.88,1.0),feature.global_position)
	hud.compass.enabled = true
	hud.timer = 0.0
	await create_timer(0.2).timeout
	await _capture("30_lock")
	state.set_flag(4,"gate_open")
	state.set_flag(4,"shortcut_open")
	hud.show_merchant()
	await _capture("31_smith")
	hud._close_shop()
	hud.show_refuge()
	await _capture("32_refuge")
	hud._close_refuge()
	hud._toggle_pause()
	await _capture("33_pause")
	hud._toggle_pause()
	hud.journal.visible = true
	paused = true
	hud.timer = 0.0
	await process_frame
	await _capture("34_map")
	hud.journal.visible = false
	paused = false
	var boss: CharacterBody3D = game.director.boss
	_aim_from(boss.global_position + Vector3(7,0.04,0),boss.global_position + Vector3.UP * 1.98)
	hud.notice_time = 0.0
	await create_timer(0.31).timeout
	await _capture("35_throne")
	boss.take_damage(boss.max_hp)
	await create_timer(0.25).timeout
	var crown: Node3D = world.get_feature("crown")
	_aim_from(crown.global_position + Vector3(2.5,-1.02,0.5),crown.global_position)
	await physics_frame
	hero.interact()
	check(hud.end_screen.visible and paused,"first dawn panel")
	await _capture("36_dawn")
	hud._close_end()
	state.set_flag(4,"lost_page")
	hero.interact()
	check(hud.end_screen.visible and paused and hud.ending.text.contains("promise"),"second dawn panel")
	await _capture("37_memory")
	hud._return_home()
	await world.floor_built
	check(world.current_floor == 0 and state.has_item("tower_heart"),"shore retains the Heart")
	hud.notice_time = 0
	await create_timer(0.24).timeout
	await _capture("38_shore")
	for id in ["weapon_chest","key_gate","return_lever","merchant","sun_roots"]:
		var obj: Node3D = world.get_feature(id)
		var here: Vector3 = world.cell_to_world(obj.data.cell)
		var direction := Vector3.LEFT if absf(obj.rotation.y) > 1.0 else Vector3.BACK
		_aim_from(here+Vector3.UP*0.02+direction*3.16,obj.global_position)
		await create_timer(0.13).timeout
		await _capture("39_"+id)

func _capture_poses() -> void:
	var foe: CharacterBody3D = game.director.boss
	var hero: CharacterBody3D = game.player
	game.director.set_physics_process(false)
	foe.set_awake(true)
	foe.set_physics_process(false)
	foe.visible = true
	_aim_from(foe.global_position + Vector3(6.8,0.04,0),foe.global_position + Vector3.UP * 2.0)
	check(state.equip_weapon("sword"),"blade equipped")
	check(foe.animation != null and hero.hands.has_weapon and hero.hands.has_shield,"first art slice is present")
	game.hud.notice_time = 0.0
	await create_timer(0.36).timeout
	await _capture("20_ready")
	var original_hp: float = foe.hp
	var full_hp: float = hero.hp
	check(game.director.fire_projectile(foe,Vector3.RIGHT,20.0,9.0,Color("ff8657")),"incoming bolt")
	for frame in 29:
		await physics_frame
	Input.action_press("adventure_guard")
	for frame in 4:
		await physics_frame
	await _capture("21_raised")
	for frame in 18:
		await physics_frame
		if game.hud.trim._counter > 0.0:
			break
	check(hero.hands.shield.frame == 2 and game.hud.trim._counter > 0.0 and hero.hp == full_hp,"returned with buckler")
	await _capture("22_parry")
	Input.action_release("adventure_guard")
	await create_timer(0.46).timeout
	check(foe.hp == original_hp-40.0,"reflected bolt finds the caster")
	hero.take_damage(2.0,hero.global_position+hero.global_basis.x*4.0)
	await create_timer(0.14).timeout
	await _capture("22_side")
	foe.set_physics_process(true)
	hero.attempt_attack(true)
	await create_timer(0.15).timeout
	await _capture("23_windup")
	await create_timer(0.22).timeout
	await _capture("24_impact")
	foe.take_damage(foe.max_hp)
	await create_timer(0.62).timeout
	await _capture("25_fall")

func _capture_water_lake() -> void:
	check(state.current_floor == 1 and state.has_item("tide_charm"), "Water trial reaches the lake floor with its Earth reward")
	check(not state.has_flag(1, "key_collected"), "lake trial starts before the key")
	var dock: Vector3 = game.world.get_feature("dive_station").global_position
	var far_bubbles: Node3D = game.world.get_feature("far_return_bubble")
	var key: Node3D = game.world.get_feature("floor_key")
	check(far_bubbles != null, "west landing has a return marker")
	if far_bubbles == null:
		return
	_aim_from(Vector3(125.5, 0.08, -52.5), Vector3(101, -0.8, -69))
	await physics_frame
	game.hud.notice_time = 0
	game.hud.notice.hide()
	await _capture("01_east_landing")
	state.set_flag(1, "hidden_guardian_awake", true)
	await _sample(1)
	var measured: Dictionary = reports.back()
	check(measured.max_regular_active <= 8 and measured.max_hostile_projectiles <= 12 and measured.max_projectiles <= 24, "lake render stays within actor and projectile limits")
	_aim_from(dock - Vector3(0, 0.52, 0), key.global_position)
	game.world.get_feature("dive_station").interact(game.player)
	check(game.player.is_diving, "Tide Charm enters the lake")
	_aim_from(Vector3(116.0, -3.8, -53.5), key.global_position)
	await physics_frame
	await _capture("02_submerged_key")
	_aim_from(key.global_position - Vector3.UP, key.global_position)
	key.interact(game.player)
	check(state.has_flag(1, "key_collected"), "lakebed key collected")
	game.player.global_position = far_bubbles.global_position - Vector3.UP
	far_bubbles.interact(game.player)
	check(not game.player.is_diving, "west landing resurfaces")
	var winch: Node3D = game.world.get_feature("lake_winch")
	check(winch != null, "west landing has winch")
	if winch == null:
		return
	_aim_from(winch.global_position + Vector3(2, -0.6, 0), winch.global_position)
	winch.interact(game.player)
	check(state.has_flag(1, "lake_shortcut_open"), "west winch opens return")
	await physics_frame
	_aim_from(winch.global_position + Vector3(4.0, -0.72, 2.0), winch.global_position + Vector3(-3.0, 0.5, 0.0))
	await _capture("03_return_winch")

func _capture_fire_lake() -> void:
	check(state.current_floor == 2 and state.equipped_weapon == "bow" and state.arrows > 0, "Fire trial starts with an equipped bow and arrows")
	check(not state.has_flag(2, "bridge_lowered") and not state.has_flag(2, "shortcut_open"), "Fire trial starts before the forge puzzle")
	var winch: Node3D = game.world.get_feature("return_lever")
	var bank: Vector3 = game.world.cell_to_world(Vector2i(25, 21)) + Vector3(0, 0.08, 2)
	_open_fire_gate()
	_aim_from(bank + Vector3(15, 0, 1.5), Vector3(107, 2.5, 25))
	game.hud.notice_time = 0
	game.hud.notice.hide()
	await create_timer(0.15).timeout
	await _capture("01_south_bank")
	state.set_flag(2, "hidden_guardian_awake", true)
	await _sample(2)
	var measured: Dictionary = reports.back()
	check(measured.max_regular_active <= 8 and measured.max_hostile_projectiles <= 12 and measured.max_projectiles <= 24, "Fire lake stays within actor and projectile budgets")
	await _capture_lowered_bridge(bank, "02_lowered_bridge")
	_aim_from(winch.global_position + Vector3(1.8, -0.77, 1.7), winch.global_position)
	await physics_frame
	game.player.interact()
	check(state.has_flag(2, "shortcut_open"), "far winch releases the dry return")
	_aim_from(winch.global_position + Vector3(-4.9, -0.77, -2.0), Vector3(98, 0.8, 27))
	await create_timer(0.15).timeout
	await _capture("03_far_bank")

func _open_fire_gate() -> void:
	var key: Node3D = game.world.get_feature("floor_key")
	var gate: Node3D = game.world.get_feature("key_gate")
	game.player.global_position = key.global_position + Vector3.BACK
	key.interact(game.player)
	game.player.global_position = gate.global_position + Vector3.BACK
	gate.interact(game.player)
	check(state.has_flag(2, "gate_open"), "Cinder Key opens the south bank")

func _capture_lowered_bridge(bank: Vector3, image_name: String) -> void:
	for tick: int in range(55):
		await physics_frame
	_aim_from(bank, game.world.get_feature("bridge_lever").global_position)
	var arrows_before: int = state.arrows
	check(game.player.attempt_attack(false), "bow fires at the forge lever")
	for tick: int in range(150):
		await physics_frame
	check(state.arrows == arrows_before - 1 and state.has_flag(2, "bridge_lowered") and game.world.is_walkable(Vector2i(25, 19)), "one arrow trips the chain lever and seats the bridge")
	_aim_from(bank + Vector3(7, 0, 1.8), Vector3(87, 0.2, 23))
	game.hud.notice_time = 0
	await create_timer(0.15).timeout
	await _capture(image_name)

func _capture_wind_chasm() -> void:
	check(state.current_floor == 3 and state.has_item("gale_mantle"), "Wind trial starts with the Gale Mantle")
	check(not state.has_flag(3, "shortcut_open"), "return bridge starts raised")
	var key: Node3D = game.world.get_feature("floor_key")
	var gate: Node3D = game.world.get_feature("key_gate")
	game.player.global_position = key.global_position + Vector3.BACK
	key.interact(game.player)
	game.player.global_position = gate.global_position + Vector3.BACK
	gate.interact(game.player)
	check(state.has_flag(3, "gate_open"), "storm key unlocks the chasm approach")
	var east: Vector3 = game.world.cell_to_world(Vector2i(27, 7)) + Vector3.UP * 0.08
	var west: Vector3 = game.world.cell_to_world(Vector2i(19, 7)) + Vector3.UP * 0.08
	_aim_from(east + Vector3(1, 0, 14), Vector3(72, 1, -76))
	game.hud.notice_time = 0
	await create_timer(0.15).timeout
	await _capture("01_east_rim")
	state.set_flag(3, "hidden_guardian_awake", true)
	await _sample(3)
	var measured: Dictionary = reports.back()
	check(measured.max_regular_active <= 8 and measured.max_hostile_projectiles <= 12 and measured.max_projectiles <= 24, "chasm stress respects combat budgets")
	game.hud.notice_time = 0
	_aim_from(east, west)
	var moments: Array[float] = []
	var leg_index := 0
	for vane_id: String in ["wind_barrier", "gust_vane_2", "gust_vane_3", "gust_vane_4"]:
		var vane: Node3D = game.world.get_feature(vane_id)
		if vane == null:
			check(false, "missing gust vane " + vane_id)
			return
		for settle in range(8):
			await physics_frame
		_aim_at(vane.global_position)
		game.player.interact()
		check(game.player.is_riding_gust, "catch current from " + vane_id)
		if not game.player.is_riding_gust:
			return
		var landing: Vector3 = vane.data["landing"]
		_aim_at(landing + Vector3.UP)
		var started := Time.get_ticks_msec()
		var previous := Time.get_ticks_usec()
		var photographed := false
		while game.player.is_riding_gust and Time.get_ticks_msec() - started < 6000:
			await process_frame
			var now := Time.get_ticks_usec()
			moments.append(float(now - previous) / 1000.0)
			previous = now
			if leg_index == 1 and not photographed and Time.get_ticks_msec() - started > 1000:
				_aim_at(landing + Vector3(0, -0.5, 0))
				await _capture("02_riding_the_current")
				previous = Time.get_ticks_usec()
				photographed = true
		check(not game.player.is_riding_gust and game.player.global_position.distance_to(landing) < 1.0, "land on " + vane_id + " destination")
		leg_index += 1
	check(state.has_flag(3, "wind_open"), "fourth gust reaches the far bank")
	if not moments.is_empty():
		moments.sort()
		measured["gust_frames"] = moments.size()
		measured["gust_frame_ms_median"] = moments[moments.size() / 2]
		measured["gust_frame_ms_p95"] = moments[int(moments.size() * 0.95)]
	for settle in range(12):
		await physics_frame
	var winch: Node3D = game.world.get_feature("return_lever")
	_aim_at(winch.global_position)
	game.player.interact()
	for settle in range(84):
		await physics_frame
	check(state.has_flag(3, "shortcut_open") and game.world.is_walkable(Vector2i(23, 7)), "far-bank winch seats the return bridge")
	_aim_from(west + Vector3(-1, 0, 4), east)
	game.hud.notice_time = 0
	await create_timer(0.15).timeout
	await _capture("03_return_bridge")
