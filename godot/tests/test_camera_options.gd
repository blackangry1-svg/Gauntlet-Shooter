extends SceneTree

const Main = preload("res:/" + "/scripts/adventure_main.gd")
const Options = preload("res:/" + "/scripts/camera_options.gd")
var checks := 0
var failures := 0
var capture := ""
var hud: CanvasLayer
var hero: CharacterBody3D
var state: Node

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("Controls | " + label)

func frames(count := 3) -> void:
	for n in count:
		await process_frame

func ticks(count := 3) -> void:
	for n in count:
		await physics_frame

func pad(code: JoyButton, device := 3) -> void:
	for down in [true,false]:
		var event := InputEventJoypadButton.new()
		event.device = device
		event.button_index = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await frames(2)

func key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await frames(2)

func axis(code: JoyAxis, amount: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = 3
	event.axis = code
	event.axis_value = amount
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await ticks(3)

func shot(id: String) -> void:
	if capture.is_empty() or DisplayServer.get_name() == "headless":
		return
	await frames(4)
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	check(not image.is_empty() and image.save_png(capture.path_join(id+".png")) == OK,"render " + id)

func _click(control: Control) -> void:
	for down in [true,false]:
		var tap := InputEventMouseButton.new()
		tap.position = control.get_global_rect().get_center()
		tap.global_position = tap.position
		tap.button_index = MOUSE_BUTTON_LEFT
		tap.pressed = down
		root.push_input(tap,true)
		await frames()

func _resume() -> void:
	var before := hero.global_position
	var stamina: float = hero.stamina
	await pad(JOY_BUTTON_START)
	check(hud.menu.visible and paused and hud.controller, "nonzero controller opens pause")
	await shot("01_pause")
	await pad(JOY_BUTTON_B)
	await ticks()
	check(not paused and not hero.is_dodging and hero.stamina == stamina and before.distance_to(hero.global_position) < 0.02, "B closes pause without dodging")
	await key(KEY_ESCAPE)
	var focus: Control = root.gui_get_focus_owner()
	if focus != null:
		await _click(focus)
	check(not paused and not hero.is_attacking and hero.stamina == stamina,"continue never starts a swing")

func _settings() -> void:
	var settings: RefCounted = hud.options
	var journal_hash := FileAccess.get_sha256(state.save_path)
	check(not journal_hash.is_empty() and not FileAccess.file_exists(settings.path),"reading defaults creates no preference file")
	check(is_equal_approx(hero.camera.fov,80) and is_equal_approx(hero.controller_sensitivity,2.5) and not hero.tap_sprint and not hero.steady_hands,"original starting camera and stance")
	await pad(JOY_BUTTON_START)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_DPAD_DOWN)
	check(root.gui_get_focus_owner() == settings.launcher, "view option in pause order")
	await pad(JOY_BUTTON_A)
	check(settings.shown() and paused and root.gui_get_focus_owner() == settings.rows.get("mouse"),"A opens the first setting")
	if not settings.shown():
		return
	await shot("02_defaults")
	await _click(settings.rows.mouse.get_child(1))
	check(settings.values.mouse == 85,"left chevron steps down with a mouse")
	await _click(settings.rows.mouse.get_child(2))
	check(settings.values.mouse == 100,"right chevron steps up once")
	await key(KEY_RIGHT)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_DPAD_LEFT)
	await key(KEY_DOWN)
	await key(KEY_LEFT)
	for n in 4:
		await key(KEY_DOWN)
		await key(KEY_ENTER)
	await shot("03_controls")
	check(hud.menu.get_global_rect().end.y <= root.get_visible_rect().end.y and hud.menu.global_position.y >= 0,"panel fits the viewport")
	check(settings.rows.size() == 7 and settings.back.get_global_rect().end.y <= hud.menu.get_global_rect().end.y, "all seven rows and Back fit")
	check(is_equal_approx(hero.mouse_sensitivity,0.0023) and is_equal_approx(hero.controller_sensitivity,2.125),"two independent sensitivities")
	check(is_equal_approx(hero.stick_deadzone,0.15) and hero.vertical_sign == -1.0,"stick drift and inverted look")
	check(hero.tap_sprint and hero.steady_hands and is_equal_approx(hero.camera.fov,85),"tap sprint, steady hands and wider view")
	await pad(JOY_BUTTON_B)
	check(not settings.shown() and paused and root.gui_get_focus_owner() == settings.launcher,"B returns to the paused parent")
	check(FileAccess.file_exists(settings.path) and FileAccess.get_sha256(state.save_path) == journal_hash,"only the control file changed")
	var reader := Options.new()
	reader.configure(hud)
	check(reader.values == settings.values and not reader._protected,"reopening preserves every selection")
	await pad(JOY_BUTTON_B)
	await ticks()
	check(not paused and not hero.is_dodging and hero.stamina == hero.max_stamina,"no carry-over after nested controls")

func _axes() -> void:
	await axis(JOY_AXIS_LEFT_Y,-0.13)
	check(hero.velocity.length() < 0.01,"drift stays inside the chosen radius")
	await axis(JOY_AXIS_LEFT_Y,-0.17)
	check(hero.velocity.length() > 0.05 and hero.velocity.length() < 0.2,"short smooth step just past the dead zone")
	await axis(JOY_AXIS_LEFT_Y,-1.0)
	check(absf(hero.velocity.length()-4.8) < 0.05,"nonzero controller gives full forward speed")
	await pad(JOY_BUTTON_LEFT_STICK)
	await ticks()
	check(absf(hero.velocity.length()-7.1) < 0.05,"tap holds the sprint after releasing the stick button")
	await axis(JOY_AXIS_LEFT_Y,0)
	await axis(JOY_AXIS_LEFT_Y,-1.0)
	check(absf(hero.velocity.length()-4.8) < 0.05,"stopping ends a tapped run")
	await axis(JOY_AXIS_LEFT_Y,0)
	hero.camera.rotation.x = 0
	await axis(JOY_AXIS_RIGHT_Y,0.22)
	check(hero.camera.rotation.x > 0 and hero.camera.rotation.x < 0.025, "inverted fine aim is gradual")
	await axis(JOY_AXIS_RIGHT_Y,1)
	check(hero.camera.rotation.x > 0.08,"full tilt retains a quick turn")
	await axis(JOY_AXIS_RIGHT_Y,0)
	await axis(JOY_AXIS_LEFT_X,1)
	check(hero._left_stick().x > 0.999, "full lateral gust steering is available")
	await axis(JOY_AXIS_LEFT_X,0)
	await pad(JOY_BUTTON_B)
	check(hero.is_dodging and hero.stamina < hero.max_stamina,"B still dodges outside menus")
	await ticks(24)

func _defaults_and_files() -> void:
	var settings: RefCounted = hud.options
	hud._toggle_pause()
	await frames()
	settings.open(hud)
	settings.reset.grab_focus()
	await key(KEY_ENTER)
	check(settings.values == Options.DEFAULTS and hero.vertical_sign == 1.0 and hero.camera.fov == 80,"restore defaults")
	await key(KEY_ESCAPE)
	check(paused and not settings.shown(),"Escape saves and returns one level")
	await key(KEY_ESCAPE)
	await ticks()
	var reset := Options.new()
	reset.configure(hud)
	check(reset.values == Options.DEFAULTS and not reset._protected,"defaults persist over a previous file")
	var path: String = settings.path
	for bad: String in ["{broken",JSON.stringify({"version":2,"controls":{"view":95}})]:
		var fixture := FileAccess.open(path,FileAccess.WRITE)
		fixture.store_string(bad)
		fixture.close()
		var guarded := Options.new()
		guarded.configure(hud)
		check(guarded._protected and not guarded._commit() and guarded.values == Options.DEFAULTS and FileAccess.get_file_as_string(path) == bad,"unreadable or newer options are preserved")
	var parsed := Options.new()
	check(parsed._decode(JSON.stringify({"version":1,"controls":{"stick":500,"mouse":0,"view":175,"vertical":"yes","zone":22}}).to_utf8_buffer()) and parsed.values.zone == 22 and parsed.values.stick == 100 and parsed.values.mouse == 100 and parsed.values.view == 80 and parsed.values.vertical == 0, "only known bounded preferences apply")

func _run() -> void:
	state = root.get_node("Adventure")
	if not state.save_path.contains(".codex-local") or state.awaiting_book:
		quit(2)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir=") and arg.contains(".codex-local"):
			capture = arg.trim_prefix("--capture-dir=")
	state.save_path = state.save_path.get_base_dir().path_join("controls-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]).path_join("hero.json")
	state.new_game()
	state.auto_save_enabled = false
	var game := Main.new()
	root.add_child(game)
	current_scene = game
	hud = game.hud
	hero = game.player
	game.director.set_physics_process(false)
	await ticks(15)
	await _resume()
	await _settings()
	if hud.options.rows.size() == 7 and not paused:
		await _axes()
		await _defaults_and_files()
	else:
		check(false,"controls menu must be usable")
	paused = false
	await state.finish_audio_for_exit()
	print("COMFORT_RESULT checks=",checks," failures=",failures)
	quit(0 if failures == 0 else 1)
