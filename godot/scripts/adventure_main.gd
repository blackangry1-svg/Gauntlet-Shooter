class_name AdventureGame
extends Node3D

var WorldScript = load("res:/" + "/scripts/adventure_world.gd")
var PlayerScript = load("res:/" + "/scripts/adventure_player.gd")
var DirectorScript = load("res:/" + "/scripts/adventure_director.gd")
var HUDScript = load("res:/" + "/scripts/adventure_hud.gd")
var world
var player
var director
var hud
var environment: Environment
const HORIZONS := ["saltwatch","bellways","oathforge","windglass","witnesses"]
const ZENITH := [Color("544066"),Color("061322"),Color("180e19"),Color("0d47a7"),Color("090820")]
const DEPTH := [Color("244658"),Color("07252b"),Color("602422"),Color("acb7ef"),Color("0b0921")]
var sky_floor := -1
var pending_floor: int = -1
var state: Node
var books: CanvasLayer

# The title opens before a hero exists. Preserve existing bindings and provide
# the same pad navigation for the books, refuge, forge and ending.
func _bind_menus() -> void:
	var keys := {"ui_accept":JOY_BUTTON_A, "ui_cancel":JOY_BUTTON_B,
		"ui_up":JOY_BUTTON_DPAD_UP, "ui_down":JOY_BUTTON_DPAD_DOWN,
		"ui_left":JOY_BUTTON_DPAD_LEFT, "ui_right":JOY_BUTTON_DPAD_RIGHT}
	for action: String in keys:
		var button := InputEventJoypadButton.new()
		button.device = -1
		button.button_index = keys[action]
		if not InputMap.action_has_event(action,button):
			InputMap.action_add_event(action,button)
		if action in ["ui_accept","ui_cancel"]:
			continue
		var axis := InputEventJoypadMotion.new()
		axis.device = -1
		axis.axis = JOY_AXIS_LEFT_Y if action in ["ui_up","ui_down"] else JOY_AXIS_LEFT_X
		axis.axis_value = -1.0 if action in ["ui_up","ui_left"] else 1.0
		if not InputMap.action_has_event(action,axis):
			InputMap.action_add_event(action,axis)

func _ready() -> void:
	_bind_menus()
	state = get_tree().root.get_node("Adventure")
	var legacy: Node = get_tree().root.get_node_or_null("Global")
	if legacy != null:
		legacy.process_mode = Node.PROCESS_MODE_DISABLED
	if state.awaiting_book:
		books = load("res:/" + "/scripts/journey_books.gd").new()
		add_child(books)
		books.chosen.connect(_open_book)
		books.open(state)
		Engine.max_fps = 30
		return
	_start_adventure()

func _open_book(index: int) -> void:
	# Retire title input before the same button can use a lever or swing a weapon.
	await get_tree().process_frame
	await get_tree().process_frame
	if not state.select_book(index):
		books.retry()
		return
	books.queue_free()
	books = null
	_start_adventure()

func _start_adventure() -> void:
	if DisplayServer.get_name() != "headless":
		Engine.max_fps = 60
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_setup_environment()
	world = WorldScript.new()
	world.name = "MazeWorld"
	add_child(world)
	world.configure(state)
	player = PlayerScript.new()
	player.name = "Hero"
	player.configure(state)
	add_child(player)
	director = DirectorScript.new()
	director.name = "Encounters"
	add_child(director)
	director.configure(state, world, player)
	player.encounters = director
	hud = HUDScript.new()
	hud.name = "AdventureHUD"
	add_child(hud)
	hud.configure(state, world, player, director)
	world.floor_built.connect(_on_floor_built)
	world.travel_requested.connect(_travel)
	world.message.connect(hud.show_message)
	world.merchant_requested.connect(hud.show_merchant)
	world.refuge_requested.connect(hud.show_refuge)
	player.message.connect(hud.show_message)
	state.message.connect(hud.show_message)
	director.message.connect(hud.show_message)
	state.floor_changed.connect(_request_floor)
	player.died.connect(_on_died)
	player.sight_requested.connect(world.toggle_sight.bind(player))
	world.chart_changed.connect(hud._mark_landmarks_dirty)
	_load_floor(state.current_floor)
	if not state.startup_notice.is_empty():
		hud.show_message(state.startup_notice)
		hud.notice_time = 12.0
		hud.save_status.text = state.startup_notice

func _setup_environment() -> void:
	var holder := WorldEnvironment.new()
	environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.62, 0.68, 0.75)
	environment.ambient_light_energy = 0.8
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	environment.fog_enabled = true
	environment.fog_density = 0.016
	holder.environment = environment
	add_child(holder)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -25, 0)
	sun.light_energy = 0.65
	sun.shadow_enabled = false
	add_child(sun)

func _horizon(index: int) -> void:
	if index == sky_floor:
		return
	# Hold one panorama at a time. No streaming, simulation or animated lighting.
	var sky := Sky.new()
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	var material := ShaderMaterial.new()
	var path: String = "res:/" + "/assets/biomes/" + HORIZONS[index] + "_v1.png"
	if ResourceLoader.exists(path):
		material.shader = preload("res:/" + "/assets/saltwatch.gdshader")
		material.set_shader_parameter("horizon", load(path))
		material.set_shader_parameter("ceiling_color", ZENITH[index])
		material.set_shader_parameter("floor_color", DEPTH[index])
		material.set_shader_parameter("rotation", [0.705,0.216,0.382,0.364,0.162][index])
		material.set_shader_parameter("equator", [0.529,0.56,0.61,0.55,0.492][index])
		material.set_shader_parameter("exposure", [1.0,0.88,0.93,0.92,1.0][index])
		material.set_shader_parameter("shore", index == 0)
	elif index == 4 or index == 3:
		material.shader = preload("res:/" + "/assets/aether_sky.gdshader") if index == 4 else preload("res:/" + "/assets/wind_horizon.gdshader")
	else:
		environment.background_mode = Environment.BG_COLOR
		return
	sky.sky_material = material
	environment.sky = sky
	environment.background_mode = Environment.BG_SKY
	sky_floor = index

func _request_floor(index: int) -> void:
	pending_floor = index
	call_deferred("_apply_floor_request")

func _apply_floor_request() -> void:
	if pending_floor < 0:
		return
	var index: int = pending_floor
	pending_floor = -1
	_load_floor(index)

func _load_floor(index: int) -> void:
	world.load_floor(index)

func _on_floor_built(index: int) -> void:
	player.cancel_combat()
	player.camera.environment = null
	player.global_position = world.get_spawn_position()
	player.velocity = Vector3.ZERO
	if player.has_method("set_diving"):
		player.set_diving(false)
	var cell: Vector2i = world.world_to_cell(player.global_position)
	for direction in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
		if world.is_walkable(cell + direction):
			player.rotation.y = atan2(-float(direction.x), -float(direction.y))
			break
	player.camera.rotation.x = 0.0
	if (index == 4 and cell == Vector2i(5, 23)) or (index == 0 and cell == Vector2i(1, 1)):
		player.rotation.y = -PI * 0.5
	var spec: Dictionary = world.active_spec
	var color: Color = spec.get("color", Color(0.25, 0.35, 0.3))
	_horizon(index)
	environment.fog_density = 0.0035 if index == 0 else 0.016
	if index == 1 or index == 2:
		environment.fog_density = 0.006
	if index == 3:
		environment.fog_density = 0.0045
	environment.fog_sky_affect = 0.0
	environment.background_color = Color(0.09, 0.065, 0.075) if index == 2 else color.darkened(0.55)
	environment.fog_light_color = Color(0.28, 0.20, 0.22) if index == 2 else color.lightened(0.2)
	if index == 1:
		environment.fog_light_color = Color("336174")
	if index == 0:
		environment.fog_light_color = Color("b28a7c")
	if index == 3:
		environment.fog_light_color = Color(0.52, 0.56, 0.65)
	if index == 4:
		environment.fog_density = 0.0043
		environment.fog_light_color = Color("534772")
	director.load_floor(index, spec)
	hud.notice_time = 0.0
	hud.timer = 0.0
	hud.refresh_floor()
	if index == 4 and not state.has_flag(4,"arcane_open") and not state.has_flag(4,"gate_open"):
		hud.show_message("The Archivist hid a memory at the end of a silver path.")
	if index == 0 and not state.has_item("sword"):
		hud.show_message("Left stick to move    •    RB to strike    •    A to search" if not Input.get_connected_joypads().is_empty() else "WASD move    •    Left click strike    •    E search")

func _travel(index: int) -> void:
	if not state.change_floor(index):
		hud.show_message("The tower is still sealed. Check your journal for the missing relic.")

func _on_died() -> void:
	hud.show_message("The tower returns you to your last refuge. Earned equipment and opened passages remain.")
	await get_tree().create_timer(1.2).timeout
	var checkpoint: int = state.checkpoint_floor
	var changed_floor: bool = checkpoint != state.current_floor
	if changed_floor:
		state.change_floor(checkpoint)
		await world.floor_built
	player.checkpoint_respawn(world.get_spawn_position())
	player.camera.environment = null
	if not changed_floor:
		director.load_floor(state.current_floor, world.active_spec)
	state.save_game()

func quality(scale: float) -> void:
	get_viewport().scaling_3d_scale = clampf(scale, 0.5, 1.0)
