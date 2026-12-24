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
var earth_sky: Sky
var wind_sky: Sky
var archive_sky: Sky
var pending_floor: int = -1
var state: Node

func _ready() -> void:
	state = get_tree().root.get_node("Adventure")
	var legacy: Node = get_tree().root.get_node_or_null("Global")
	if legacy != null:
		legacy.process_mode = Node.PROCESS_MODE_DISABLED
	if DisplayServer.get_name() != "headless":
		Engine.max_fps = 60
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
	var sky_material := ShaderMaterial.new()
	sky_material.shader = preload("res:/" + "/assets/saltwatch.gdshader")
	sky_material.set_shader_parameter("horizon", load("res:/" + "/assets/biomes/saltwatch_v1.png"))
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.sky_material = sky_material
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	earth_sky = sky
	environment.sky = sky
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
	if index == 3 and wind_sky == null:
		var material := ShaderMaterial.new()
		material.shader = load("res:/" + "/assets/wind_horizon.gdshader")
		wind_sky = Sky.new()
		wind_sky.radiance_size = Sky.RADIANCE_SIZE_32
		wind_sky.process_mode = Sky.PROCESS_MODE_QUALITY
		wind_sky.sky_material = material
	environment.sky = wind_sky if index == 3 else earth_sky
	if index == 4:
		if archive_sky == null:
			var heavens := ShaderMaterial.new()
			heavens.shader = preload("res:/" + "/assets/aether_sky.gdshader")
			archive_sky = Sky.new()
			archive_sky.sky_material = heavens
			archive_sky.process_mode = Sky.PROCESS_MODE_QUALITY
			archive_sky.radiance_size = Sky.RADIANCE_SIZE_32
		environment.sky = archive_sky
	var open_sky: bool = index in [0, 3, 4]
	environment.background_mode = Environment.BG_SKY if open_sky else Environment.BG_COLOR
	environment.fog_density = 0.0035 if index == 0 else 0.016
	if index == 1 or index == 2:
		environment.fog_density = 0.006
	if index == 3:
		environment.fog_density = 0.0045
	environment.fog_sky_affect = 0.0 if open_sky else 1.0
	environment.background_color = Color(0.09, 0.065, 0.075) if index == 2 else color.darkened(0.55)
	environment.fog_light_color = Color(0.28, 0.20, 0.22) if index == 2 else color.lightened(0.2)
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
