extends SceneTree

const Main = preload("res:/" + "/scripts/adventure_main.gd")
const Save = preload("res:/" + "/scripts/adventure_state.gd")
const Guide = preload("res:/" + "/scripts/adventure_route.gd")
const Maze = preload("res:/" + "/scripts/adventure_maze.gd")
const Forge = preload("res:/" + "/scripts/inga_forge.gd")
var checks := 0
var failed := 0
var game: Node
var state: Node
var hero: CharacterBody3D
var world: Node
var hud: CanvasLayer
var capture := ""
var reached := 0
var arches := 0
var legs := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("FAIL ",label)

func frames(n := 3) -> void:
	for _i in n:
		await process_frame

func shot(id: String) -> void:
	if capture.is_empty() or DisplayServer.get_name() == "headless":
		return
	await frames(4)
	RenderingServer.force_draw()
	var image := root.get_texture().get_image()
	check(not image.is_empty() and image.save_png(capture.path_join(id+".png")) == OK,"capture "+id)

func key(code: Key) -> void:
	for press in [true,false]:
		var event := InputEventKey.new()
		event.pressed = press
		event.keycode = code
		event.physical_keycode = code
		Input.parse_input_event(event)
		await frames(2)

func pad(code: JoyButton) -> void:
	for press in [true,false]:
		var event := InputEventJoypadButton.new()
		event.pressed = press
		event.button_index = code
		Input.parse_input_event(event)
		await frames(2)

func approach(feature: Node3D, delta: Vector3) -> void:
	hero.checkpoint_respawn(world.cell_to_world(feature.data.cell)+delta+Vector3.UP*0.06)
	await frames(8)
	aim(feature.global_position)

func aim(at: Vector3) -> void:
	var dir: Vector3 = (at-hero.camera.global_position).normalized()
	hero.rotation.y = atan2(-dir.x,-dir.z)
	hero.camera.rotation.x = asin(dir.y)

func use(feature: Node3D) -> void:
	aim(feature.global_position)
	check(hero._interaction_hit().get("collider") == feature, "eye ray "+feature.name)
	Input.action_press("adventure_interact")
	await physics_frame
	await physics_frame
	Input.action_release("adventure_interact")
	await frames()

func _fire() -> void:
	game.director.set_physics_process(false)
	var shrine: Node3D = world.get_feature("checkpoint")
	var book: RefCounted = hud.hearth
	var tales: Node = book.stories
	await approach(shrine, Vector3(0.5,0,0.42))
	hud.notice_time = 0.0
	await shot("01_fire")
	await use(shrine)
	check(hud.refuge.visible and root.gui_get_focus_owner() == book.listen,"rest without XP offers tales")
	if not hud.refuge.visible:
		return
	await shot("02_rest")
	await key(KEY_ENTER)
	check(tales.visible and tales.choices.has("merchant") and tales.choices.has("warden_bell"),"Earth leads")
	if tales.choices.get("merchant") == null:
		hud._close_refuge()
		return
	check(not tales.choices.merchant.disabled and not tales.choices.has("forge"),"captive smith is reachable, no premature forge")
	await shot("03_tales")
	await key(KEY_ENTER)
	check(hud.compass.lead == "merchant" and not paused,"take lead by keyboard")
	if paused:
		hud._close_refuge()
	await frames(12)
	check(hud.compass.trail.size() >= 2 and hud.compass.objective.contains("Inga"),"gold shows actual turns")
	await shot("04_lead")
	await pad(JOY_BUTTON_DPAD_DOWN)
	check(hud.compass.lead.is_empty() and not hud.compass.enabled,"cancel restores unaided exploration")
	await key(KEY_G)
	await use(shrine)
	await pad(JOY_BUTTON_A)
	check(tales.visible and hud.refuge.visible,"controller accepts tales")
	await pad(JOY_BUTTON_A)
	check(not paused and hud.compass.lead == "merchant","controller chooses lead")
	if paused:
		hud._close_refuge()
	var smith: Node3D = world.get_feature("merchant")
	await approach(smith,Vector3(0,0,2.6))
	await use(smith)
	await frames(12)
	check(state.has_flag(0,"merchant_free") and hud.compass.enabled and hud.compass.lead.is_empty(),"freeing Inga restores main trail")
	state.acquire_item("sword")
	state.acquire_item("buckler")
	state.award_combat_reward(75,0)
	await approach(shrine,Vector3(0.5,0,0.42))
	await use(shrine)
	book.listen.pressed.emit()
	check(tales.choices.has("forge") and not tales.choices.has("merchant"),"on site service available")
	if not tales.choices.has("forge"):
		hud._close_refuge()
		return
	tales.choices.forge.pressed.emit()
	check(hud.shop.visible and not hud.refuge.visible,"shop from this floor's fire")
	var second: Button = hud.shop_list.get_child(1)
	check(second.text.contains("30/54") and second.text.contains("38/68"),"damage matches hero before and after")
	second.grab_focus()
	await key(KEY_ENTER)
	check(state.tool_level("sword") == 2 and state.souls == 50,"paid blade improvement")
	check(root.gui_get_focus_owner() == hud.shop_list.get_child(1),"keep focus on second weapon")
	await shot("05_upgrade")
	await pad(JOY_BUTTON_A)
	check(state.tool_level("sword")==3 and state.souls==0,"affordable final purchase")
	check(root.gui_get_focus_owner() is Button and root.gui_get_focus_owner().text.contains("Return"),"leave with no funds")
	await pad(JOY_BUTTON_B)
	check(not paused and not hud.shop.visible,"leave forge")
	hud.compass.enabled = false

func _sweep(cells: Array[Vector2i], id: String) -> void:
	# Sleeping foes can be fought. Check just the unyielding walls, gates
	# and support surfaces, retaining the player's actual collision shape.
	var mask := hero.collision_mask
	hero.collision_mask = 1
	var clear := true
	var at := Vector2i.ZERO
	for i in range(1,cells.size()):
		at = cells[i]
		var a: Vector3 = world.cell_to_world(cells[i-1])
		var b: Vector3 = world.cell_to_world(at)
		var ray := PhysicsRayQueryParameters3D.create(b+Vector3.UP,b-Vector3.UP,1)
		if hero.test_move(Transform3D(Basis.IDENTITY,a+Vector3.UP*0.08),b-a) or world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			clear = false
			break
		legs += 1
	hero.collision_mask = mask
	check(clear,"floor %d physical detour to %s at %s" % [world.current_floor+1,id,at])

func _all_detours() -> void:
	for f in 5:
		state.set_flag(f,"gate_open")
		state.set_flag(f,"shortcut_open")
		state.set_flag(f,"key_collected")
		state.defeat_boss(f)
	state.acquire_item("moon_seal")
	state.acquire_item("sun_seal")
	state.set_flag(1,"lake_shortcut_open")
	state.set_flag(2,"bridge_lowered")
	state.set_flag(3,"wind_open")
	state.set_flag(4,"archive_bound")
	check(state.caches_found()==0 and hero.flasks==3,"base capacity")
	for f in 5:
		state.change_floor(f)
		await frames(10)
		if f == 4:
			world.toggle_sight(hero)
			await frames(2)
		var origin := Vector2i(1,1)
		var guide := Guide.new()
		if f != 0:
			check(not state.has_flag(f,"merchant_free"),"smith still captive on floor %d" % f)
		for id: String in Guide.LEADS:
			var feature: Node3D = world.get_feature(id)
			if feature == null or feature._done():
				continue
			var destination: Vector2i = Vector2i(5,8) if id == "warden_bell" else feature.data.cell
			var control := Maze.path(world.grid,origin,destination,world._blocked_cells())
			check(not control.is_empty(),"%s reachable on floor %d" % [id,f])
			_sweep(control,id)
			check(guide.follow(world,id),"start "+id)
			var here := origin
			var steps := 0
			for i in range(460):
				guide.update(world,state,hero,here,false)
				if guide.trail.size() < 2:
					break
				here = guide.trail[1]
				steps += 1
			check(here == destination and steps+1 == control.size(),"shortest route to %s on %d" % [id,f])
			if here == destination:
				reached += 1
		# All claims are made through the original chest's collision, including
		# the fifth floor, whose side chest starts on the far side of the hall.
		var cache: Node3D = world.get_feature("supply_cache")
		var start: int = state.souls
		await approach(cache,Vector3(0,0,2.7))
		await use(cache)
		cache.interact(hero)
		check(state.souls == start+20 and state.caches_found() == f+1,"one claim per floor")
		var count := 3 if f==0 else (5 if f==4 else 4)
		hero.heal_to_full()
		check(hero.flasks == count and state.flask_capacity()==count,"flask award on rest")
		if f == 4:
			await approach(world.get_feature("checkpoint"),Vector3(0.5,0,0.42))
			await use(world.get_feature("checkpoint"))
			hud.hearth.listen.pressed.emit()
			await shot("06_last_tale")
			check(hud.hearth.stories.choices.has("lost_page"),"last page offered")
			hud._close_refuge()
			hud.show_merchant()
			await shot("07_full_forge")
			hud._close_shop()
			await key(KEY_F9)
			await frames(38)
			await shot("08_frame_cost")
			await key(KEY_F9)
	var reader := Save.new()
	reader.save_path = state.save_path
	check(reader.load_game() and reader.flask_capacity()==5,"capacity survives reload")
	reader.free()

func _keeper() -> Node3D:
	for actor in game.director.enemies:
		if is_instance_valid(actor) and actor.profile.get("keeper",false):
			return actor
	return null

func _road(f: int) -> void:
	state.change_floor(f)
	await frames(10)
	var seal: Node3D = world.get_feature("sun_roots" if f == 0 else "moon_grate")
	var knight := _keeper()
	check(is_instance_valid(knight) and not knight.visible and knight.collision_layer == 0,"cache cannot start distant duel")
	if not is_instance_valid(knight):
		return
	await approach(seal, Vector3(0,0,3.1))
	check(not world.take_seal_road(hero,seal),"unbroken ward")
	seal.hit_weapon("staff" if f == 0 else "spear")
	check(not world.take_seal_road(hero,seal) and not seal.visual.visible,"seal alone gives no portal")
	game.director.set_physics_process(true)
	await frames(22)
	check(knight.awake and not knight.fleeing and knight.collision_layer == 2,"keeper fights")
	await shot("10_sun_warden" if f == 0 else "12_moon_warden")
	var currency: int = state.souls
	var xp: int = state.experience
	knight.take_damage(9000.0,0.0,hero.global_position)
	game.director._on_defeated(knight)
	check(state.souls == currency + 75 and state.experience == xp+72 and state.seal_road_open(f),"keeper reward and route exactly once")
	var reader := Save.new()
	reader.save_path = state.save_path
	check(reader.load_game() and reader.seal_road_open(f) and reader.souls == state.souls,"saved arch with kill reward")
	reader.free()
	world.load_floor(f)
	await frames(5)
	seal = world.get_feature("sun_roots" if f==0 else "moon_grate")
	check(_keeper() == null and seal.visual.visible,"persistent arch without farmable keeper")
	check(not world.take_seal_road(hero,seal),"cannot operate across floor")
	await approach(seal,Vector3(0,0,2.96))
	hud.notice_time = 0.0
	await frames(10)
	await shot("11_sun_arch" if f == 0 else "13_moon_arch")
	check(hero.get_interaction_prompt().contains("entrance"),"arch prompt")
	await use(seal)
	check(world.current_floor == f and world.world_to_cell(hero.global_position) == Vector2i(1,1) and state.checkpoint_cell == Vector2i(1,1) and state.checkpoint_floor==f,"same floor homecoming")
	check(world.is_safe_refuge(hero.global_position) and hero.flasks==5,"safe arrival with full flask capacity")
	arches += 1
	game.director.set_physics_process(false)

func _run() -> void:
	state = root.get_node("Adventure")
	if not state.save_path.contains(".codex-local") or state.awaiting_book:
		quit(2)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir=") and arg.contains(".codex-local"):
			capture = arg.trim_prefix("--capture-dir=")
	state.new_game()
	game = Main.new()
	root.add_child(game)
	current_scene = game
	hero = game.player
	world = game.world
	hud = game.hud
	await frames(10)
	await _fire()
	await _all_detours()
	await _road(2)
	await _road(0)
	state.change_floor(4)
	await frames(12)
	state.set_flag(4,"dawn")
	hud.show_end()
	await frames()
	check(root.gui_get_focus_owner() == hud.end_screen.find_children("*","Button",true,false)[0],"ending focuses explore")
	await key(KEY_RIGHT)
	var focus := root.gui_get_focus_owner() as Button
	check(focus != null and focus.text.contains("shore"),"choose the return")
	await key(KEY_ENTER)
	await frames(10)
	check(not paused and world.current_floor == 0 and state.has_item("tower_heart"),"Enter honors selected ending button")
	await state.finish_audio_for_exit()
	print("FIRESIDE_RESULT checks=",checks," failures=",failed," leads=",reached," arches=",arches," physical_legs=",legs)
	quit(0 if failed == 0 else 1)
