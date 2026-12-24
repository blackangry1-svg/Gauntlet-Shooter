extends SceneTree

const Main = preload("res:/" + "/scripts/adventure_main.gd")
const Saved = preload("res:/" + "/scripts/adventure_state.gd")
var checks := 0
var failures := 0
var state: Node
var game: Node
var path := ""
var capture := ""

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("Journey books · " + label)

func _frames(count := 3) -> void:
	for i in count:
		await process_frame

func _shot(id: String) -> void:
	if capture.is_empty() or DisplayServer.get_name() == "headless":
		return
	await _frames(4)
	RenderingServer.force_draw()
	var image := root.get_texture().get_image()
	check(not image.is_empty() and image.save_png(capture.path_join(id+".png")) == OK,"capture "+id)

func _button(key: Key) -> void:
	for press in [true,false]:
		var event := InputEventKey.new()
		event.pressed = press
		event.keycode = key
		event.physical_keycode = key
		Input.parse_input_event(event)
		await _frames(2)

func _pad(code: JoyButton) -> void:
	for press in [true,false]:
		var event := InputEventJoypadButton.new()
		event.pressed = press
		event.button_index = code
		Input.parse_input_event(event)
		await _frames(2)

func _write_fixture(file_name: String, data: String) -> void:
	var file := FileAccess.open(file_name,FileAccess.WRITE)
	file.store_string(data)
	file.close()

func _trial_book() -> void:
	var alternate: String = state._book_path(1)
	var other: String = state._book_path(2)
	check(not state.save_game() and not FileAccess.file_exists(path),"title does not start a save")
	check(state.preview_book(0).status == "new" and state.preview_book(1).status == "new", "blank books stay blank")
	check(not state.select_book(-1) and not state.select_book(3), "bounds")
	var writer := Saved.new()
	writer.auto_save_enabled = false
	writer.save_path = path
	writer.new_game()
	writer.defeat_boss(0)
	writer.level_up("strength")
	writer.change_floor(1)
	check(writer.save_game(),"older campaign")
	var original := FileAccess.get_sha256(path)
	_write_fixture(other+".bak",FileAccess.get_file_as_string(path))
	check(state.preview_book(2).status == "continue" and state.preview_book(2).recovered, "a valid backup is a continuation")
	_write_fixture(other,JSON.stringify({"schema":Saved.SCHEMA_VERSION+1}))
	var protected_sum := FileAccess.get_sha256(other)
	check(state.preview_book(2).status == "recovery" and not FileAccess.file_exists(other+".recovery"),"future format remains protected")
	writer.save_path = other+".recovery"
	writer.new_game()
	writer.award_combat_reward(128,75)
	check(writer.save_game() and state.preview_book(2).recovered, "recovery book preview")
	check(state.preview_book(0).floor == 1 and state.preview_book(0).level == 2 and state.current_floor == 0, "read-only original preview")
	game = Main.new()
	root.add_child(game)
	current_scene = game
	await _frames()
	var title: CanvasLayer = game.books
	check(game.world == null and game.player == null and Engine.max_fps == 30,"menu defers 3D and limits rendering")
	check(title.slots.size() == 3 and root.gui_get_focus_owner() == title.slots[0], "three campaign books and initial focus")
	check(title.slots[2].get_global_rect().end.y < root.get_visible_rect().end.y,"all slots fit")
	await _shot("00_books")
	await _button(KEY_DOWN)
	check(root.gui_get_focus_owner() == title.slots[1], "navigate to second book")
	await _shot("01_new")
	await _pad(JOY_BUTTON_DPAD_UP)
	check(root.gui_get_focus_owner() == title.slots[0], "D-pad up returns to first book")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	check(root.gui_get_focus_owner() == title.slots[1], "D-pad down selects second book")
	if root.gui_get_focus_owner() == title.slots[1]:
		await _pad(JOY_BUTTON_A)
	await _frames(8)
	check(not state.awaiting_book and state.save_path == alternate and FileAccess.file_exists(alternate),"selection creates only its own profile")
	check(not state.select_book(0) and not is_instance_valid(game.books) and game.world != null,"no duplicate selection or retained menu")
	if game.world != null:
		check(game.world.current_floor == 0 and state.hero_level == 1 and state.equipped_weapon == "driftwood" and not state.has_item("bow"), "fresh beach and no borrowed items")
		check(not game.player.is_attacking and not paused,"selection input does not spill into play")
		if "--adventure-low-power" in OS.get_cmdline_user_args():
			check(Engine.max_fps == 45 and game.hud.quality_index == 0 and is_equal_approx(root.scaling_3d_scale,0.6),"low power persists through selection")
		await _shot("02_shore")
		await _forge()
	check(FileAccess.get_sha256(path) == original and FileAccess.get_sha256(other) == protected_sum and FileAccess.get_sha256(other+".bak") == original, "other books and backup unchanged")
	writer.save_path = path
	writer.awaiting_book = true
	check(writer.select_book(0) and writer.current_floor == 1 and writer.hero_level == 2 and writer.has_item("bow"),"continue first campaign")
	writer.save_path = path
	writer.awaiting_book = true
	check(writer.select_book(2) and writer.souls == 128 and writer.save_path == other+".recovery","continue protected campaign via recovery")
	check(FileAccess.get_sha256(other) == protected_sum,"newer file survives selection")
	writer.free()

func _forge() -> void:
	var hero: CharacterBody3D = game.player
	game.director.set_physics_process(false)
	state.award_combat_reward(150,0)
	var shop: Node3D = game.world.get_feature("merchant")
	var feet: Vector3 = game.world.cell_to_world(shop.data.cell)
	hero.global_position = feet+Vector3(0,0.08,2.95)
	hero.velocity = Vector3.ZERO
	hero.rotation = Vector3.ZERO
	hero.camera.rotation.x = -0.14
	game.hud.notice_time = 0.0
	await _frames(14)
	check(shop.smith.fetters.visible and shop.smith.get_node("ForgeStand").texture.get_size() == Vector2(1024,1536),"installed forge and binding")
	var pixels: Image = shop.smith.get_node("ForgeStand").texture.get_image()
	check(pixels.get_pixel(0,0).a < 0.1 and pixels.get_pixel(512,840).a > 0.9,"real alpha on smith")
	check(hero.get_interaction_prompt().contains("Inga"),"visible binding uses interaction ray")
	await _shot("03_binding")
	hero.camera.rotation.x = 0
	hero.interact()
	check(state.has_flag(0,"merchant_free") and not shop.smith.fetters.visible and not paused,"first use releases Inga at eye level")
	hero.camera.rotation.x = -0.14
	game.hud.notice_time = 0.0
	await _shot("04_free")
	hero.interact()
	check(paused and game.hud.shop.visible and game.hud.smith_advice.text.contains("bell"),"second use opens forge with local clue")
	if game.hud.shop.visible:
		await _shot("05_forge")
		var price: int = state.upgrade_cost("driftwood")
		game.hud.shop_list.get_child(0).pressed.emit()
		check(state.tool_level("driftwood")==2 and state.souls == 150-price,"upgrade bought")
		game.hud._close_shop()
		game.world.load_floor(0)
		await _frames(4)
		check(not game.world.get_feature("merchant").smith.fetters.visible,"release persists after rebuild")
	check(state.save_game(), "alternate book updates")
	var copy := Saved.new()
	copy.save_path = state.save_path
	check(copy.load_game() and copy.has_flag(0,"merchant_free") and copy.tool_level("driftwood") == 2,"purchases persist")
	copy.free()

func _run() -> void:
	state = root.get_node("Adventure")
	if not state.awaiting_book or not state.save_path.contains(".codex-local"):
		quit(2)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir=") and arg.contains(".codex-local"):
			capture = arg.trim_prefix("--capture-dir=")
	path = state.save_path.get_basename()+"_"+str(Time.get_ticks_usec())+".json"
	state.save_path = path
	await _trial_book()
	await state.finish_audio_for_exit()
	print("BOOK_RESULT checks=",checks," failures=",failures)
	quit(1 if failures else 0)
