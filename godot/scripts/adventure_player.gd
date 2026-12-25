class_name AdventurePlayer
extends CharacterBody3D

signal died
signal stats_changed
signal message(text: String)

const ProjectileScript = preload("res:/" + "/scripts/adventure_projectile.gd")
const WEAPONS: Array[String] = ["driftwood", "sword", "bow", "staff", "spear"]
const JUMP_SPEED: float = 6.0
const GRAVITY: float = 18.0
const JUMP_GRACE: float = 0.09
const JUMP_BUFFER: float = 0.12
var _ground_grace: float = 0.0
var _jump_buffer: float = 0.0
signal sight_requested
signal bolt_returned
signal damage_from(offset: Vector3)

var state: Node
var encounters: Node
var _winded := false
var hp: float = 120.0
var max_hp: float = 120.0
var stamina: float = 100.0
var max_stamina: float = 100.0
var camera: Camera3D
var flasks: int = 3
var is_blocking: bool = false
var is_diving: bool = false
var is_riding_gust := false
var _gust_start := Vector3.ZERO
var _gust_landing := Vector3.ZERO
var _gust_elapsed := 0.0
var _gust_duration := 0.0
var _gust_height := 0.0
var _gust_right := Vector3.RIGHT
var _gust_trim := 0.0
var _gust_opens_wind := false
var is_dodging: bool = false
var is_guard_broken: bool = false
var is_attacking: bool = false
var mouse_sensitivity: float = 0.002
var controller_sensitivity: float = 2.5
var stick_deadzone := 0.18
var vertical_sign := 1.0
var steady_hands := false
var tap_sprint := false
var _running := false
var _ignore_edges_through := -1
var _dead: bool = false
var _dodge_time: float = 0.0
var _invulnerability_time: float = 0.0
var _dodge_direction: Vector3 = Vector3.ZERO
var _guard_time: float = 0.0
var _counter_time := 0.0
var _counter_lock := 0.0
var _regen_delay: float = 0.0
var _attack_time: float = 0.0
var _attack_duration: float = 0.0
var _windup_time: float = 0.0
var _pending_attack: Dictionary = {}
var _stats_clock: float = 0.0
var _swim_bottom: float = -INF
var _swim_top: float = INF
const Hands = preload("res:/" + "/scripts/adventure_hands.gd")
var hands: Hands
var _weapon_pivot: Node3D
var _shield_visual: Node3D
var _visual_key: String = ""

func configure(adventure_state: Node) -> void:
	state = adventure_state
	if state != null and not state.inventory_changed.is_connected(_on_inventory_changed):
		state.inventory_changed.connect(_on_inventory_changed)
	if state != null and not state.progression_changed.is_connected(sync_character_stats):
		state.progression_changed.connect(sync_character_stats)
	sync_character_stats()

func _ready() -> void:
	add_to_group("adventure_player")
	add_to_group("player")
	collision_layer = 4
	collision_mask = 3
	if state == null:
		configure(get_tree().root.get_node_or_null("Adventure"))
	heal_to_full()
	_setup_inputs()
	var collision: CollisionShape3D = CollisionShape3D.new()
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.70
	collision.shape = capsule
	collision.position.y = 0.85
	add_child(collision)
	camera = Camera3D.new()
	camera.position.y = 1.52
	camera.fov = 80.0
	camera.near = 0.06
	camera.current = true
	add_child(camera)
	hands = Hands.new()
	add_child(hands)
	_weapon_pivot = Node3D.new()
	_weapon_pivot.position = Vector3(0.37, -0.32, -0.68)
	camera.add_child(_weapon_pivot)
	_shield_visual = Node3D.new()
	_shield_visual.position = Vector3(-0.40, -0.32, -0.64)
	camera.add_child(_shield_visual)
	_update_viewmodel()

func _setup_inputs() -> void:
	var bindings: Dictionary = {
		"adventure_forward": [KEY_W, KEY_UP], "adventure_back": [KEY_S, KEY_DOWN],
		"adventure_left": [KEY_A, KEY_LEFT], "adventure_right": [KEY_D, KEY_RIGHT],
		"adventure_jump": [KEY_C, KEY_J], "adventure_dodge": [KEY_SPACE], "adventure_guard": [KEY_Q],
		"adventure_interact": [KEY_E], "adventure_heal": [KEY_F], "adventure_sight": [KEY_R],
		"adventure_sprint": [KEY_SHIFT], "adventure_previous": [KEY_BRACKETLEFT],
		"adventure_next": [KEY_BRACKETRIGHT]
	}
	for action: String in bindings:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.18)
		for key: int in bindings[action]:
			var event: InputEventKey = InputEventKey.new()
			event.physical_keycode = key
			if not InputMap.action_has_event(action, event):
				InputMap.action_add_event(action, event)
	_bind_mouse("adventure_light", MOUSE_BUTTON_LEFT)
	_bind_mouse("adventure_heavy", MOUSE_BUTTON_RIGHT)
	_bind_button("adventure_light", JOY_BUTTON_RIGHT_SHOULDER)
	_bind_button("adventure_heavy", JOY_BUTTON_Y)
	_bind_button("adventure_guard", JOY_BUTTON_LEFT_SHOULDER)
	_bind_button("adventure_dodge", JOY_BUTTON_B)
	_bind_button("adventure_jump", JOY_BUTTON_RIGHT_STICK)
	_bind_button("adventure_interact", JOY_BUTTON_A)
	_bind_button("adventure_heal", JOY_BUTTON_X)
	_bind_button("adventure_sight", JOY_BUTTON_DPAD_UP)
	_bind_button("adventure_previous", JOY_BUTTON_DPAD_LEFT)
	_bind_button("adventure_next", JOY_BUTTON_DPAD_RIGHT)
	_bind_button("adventure_sprint", JOY_BUTTON_LEFT_STICK)
	_bind_axis("move_west", "move_east", JOY_AXIS_LEFT_X)
	_bind_axis("move_north", "move_south", JOY_AXIS_LEFT_Y)
	_bind_axis("look_west", "look_east", JOY_AXIS_RIGHT_X)
	_bind_axis("look_north", "look_south", JOY_AXIS_RIGHT_Y)

func _bind_axis(negative: String, positive: String, axis: JoyAxis) -> void:
	for label: String in [negative, positive]:
		var action := "adventure_" + label
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.0)
		var event := InputEventJoypadMotion.new()
		event.device = -1
		event.axis = axis
		event.axis_value = -1.0 if label == negative else 1.0
		if not InputMap.action_has_event(action, event):
			InputMap.action_add_event(action, event)

func _left_stick() -> Vector2:
	return Input.get_vector("adventure_move_west", "adventure_move_east", "adventure_move_north", "adventure_move_south", stick_deadzone)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_running = false
	if what == NOTIFICATION_UNPAUSED:
		# UI consumption does not clear just-pressed actions for the next physics tick.
		_ignore_edges_through = Engine.get_physics_frames() + 1

func _bind_mouse(action: String, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = button
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)

func _bind_button(action: String, button: JoyButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var event: InputEventJoypadButton = InputEventJoypadButton.new()
	event.device = -1
	event.button_index = button
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)

func _unhandled_input(event: InputEvent) -> void:
	if _dead:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		camera.rotation.x = clampf(camera.rotation.x - event.relative.y * mouse_sensitivity * vertical_sign, -1.35, 1.35)
	if event is InputEventKey and event.pressed and not event.echo and _attack_time <= 0.0 and state != null:
		if event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_5:
			state.equip_weapon(WEAPONS[event.physical_keycode - KEY_1])
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _physics_process(delta: float) -> void:
	if _dead:
		velocity = Vector3.ZERO
		return
	_advance_combat(delta)
	var accept_press := Engine.get_physics_frames() > _ignore_edges_through
	var look := Input.get_vector("adventure_look_west", "adventure_look_east", "adventure_look_north", "adventure_look_south", stick_deadzone)
	if not look.is_zero_approx():
		var turn := controller_sensitivity * delta * lerpf(0.55, 1.0, look.length())
		rotate_y(-look.x * turn)
		camera.rotation.x = clampf(camera.rotation.x - look.y * turn * vertical_sign, -1.35, 1.35)
	if is_riding_gust:
		_advance_gust(delta)
		return
	if state != null and _attack_time <= 0.0:
		if accept_press and Input.is_action_just_pressed("adventure_previous"):
			state.cycle_weapon(-1)
		if accept_press and Input.is_action_just_pressed("adventure_next"):
			state.cycle_weapon(1)
	is_blocking = state != null and state.has_item("buckler") and Input.is_action_pressed("adventure_guard") and not is_attacking and not is_dodging and not is_guard_broken
	if not is_blocking:
		_counter_time = 0.0
	elif accept_press and Input.is_action_just_pressed("adventure_guard") and _counter_lock <= 0.0:
		_counter_time = 0.22
		_counter_lock = 0.65
	if accept_press and Input.is_action_just_pressed("adventure_sight"):
		sight_requested.emit()
	if accept_press and Input.is_action_just_pressed("adventure_dodge"):
		attempt_dodge()
	if accept_press and Input.is_action_just_pressed("adventure_light"):
		attempt_attack(false)
	elif accept_press and Input.is_action_just_pressed("adventure_heavy"):
		attempt_attack(true)
	if accept_press and Input.is_action_just_pressed("adventure_interact"):
		interact()
		if is_riding_gust:
			return
	if accept_press and Input.is_action_just_pressed("adventure_heal"):
		use_healing()
	var movement: Vector2 = Input.get_vector("adventure_left", "adventure_right", "adventure_forward", "adventure_back")
	var stick := _left_stick()
	if not stick.is_zero_approx():
		movement = stick
	var sprint_held := Input.is_action_pressed("adventure_sprint")
	if tap_sprint:
		if accept_press and Input.is_action_just_pressed("adventure_sprint"):
			_running = not _running
		if is_diving or (not sprint_held and movement.length_squared() < 0.01):
			_running = false
	var direction: Vector3 = (transform.basis * Vector3(movement.x, 0.0, movement.y)).normalized()
	var speed: float = 4.8
	var in_danger: bool = encounters == null or encounters.threatened
	if stamina >= max_stamina * 0.22 or not in_danger:
		_winded = false
	if is_diving:
		direction = (global_basis.x * movement.x + camera.global_basis.z * movement.y).normalized()
		speed = 2.7 + (0.35 * maxi(0, state.tool_level("tide_charm") - 1) if state != null else 0.0)
	elif (_running if tap_sprint else sprint_held) and movement.length() > 0.1 and not _winded and not is_blocking and not is_attacking and not is_dodging and not is_guard_broken and (stamina > 0.0 or not in_danger):
		speed = 7.1
		if in_danger:
			stamina = maxf(0.0, stamina - 15.0 * delta)
			_winded = stamina <= 0.0
			_regen_delay = 0.6
	if is_blocking:
		speed *= 0.65
	if is_guard_broken:
		speed *= 0.25
	if is_dodging:
		direction = _dodge_direction
		speed = 9.5
	velocity.x = direction.x * speed * movement.length() if not is_dodging else direction.x * speed
	velocity.z = direction.z * speed * movement.length() if not is_dodging else direction.z * speed
	if is_diving:
		var swim_rise: float = direction.y * speed * movement.length()
		velocity.y = clampf(swim_rise, (_swim_bottom - global_position.y) / delta, (_swim_top - global_position.y) / delta)
	else:
		_update_vertical_motion(delta, accept_press and Input.is_action_just_pressed("adventure_jump"))
	move_and_slide()
	if _regen_delay <= 0.0 and not is_guard_broken:
		stamina = minf(max_stamina, stamina + delta * (12.0 if is_blocking else 27.0))
	hands.tick(self, delta)
	_shield_visual.visible = state != null and state.has_item("buckler") and not hands.has_shield
	_shield_visual.position.y = -0.18 if is_blocking else -0.36
	if is_attacking:
		var progress: float = 1.0 - _attack_time / maxf(0.01, _attack_duration)
		_weapon_pivot.rotation = Vector3(-0.35 * sin(progress * PI), 0.0, -0.85 * sin(progress * PI))
	else:
		_weapon_pivot.rotation = Vector3.ZERO
	_stats_clock += delta
	if _stats_clock >= 0.10:
		_stats_clock = 0.0
		stats_changed.emit()

func _advance_combat(delta: float) -> void:
	_regen_delay = maxf(0.0, _regen_delay - delta)
	_invulnerability_time = maxf(0.0, _invulnerability_time - delta)
	_dodge_time = maxf(0.0, _dodge_time - delta)
	_guard_time = maxf(0.0, _guard_time - delta)
	_counter_time = maxf(0.0, _counter_time - delta)
	_counter_lock = maxf(0.0, _counter_lock - delta)
	is_dodging = _dodge_time > 0.0
	is_guard_broken = _guard_time > 0.0
	if not _pending_attack.is_empty():
		_windup_time -= delta
		if _windup_time <= 0.0:
			hands.swing()
			var attack: Dictionary = _pending_attack
			_pending_attack = {}
			if attack["weapon"] in ["bow", "staff"]:
				_fire_projectile(attack)
			else:
				_perform_melee(attack)
	_attack_time = maxf(0.0, _attack_time - delta)
	is_attacking = _attack_time > 0.0

func attempt_attack(heavy: bool = false) -> bool:
	if state == null or _dead or is_riding_gust or is_guard_broken or is_dodging or is_blocking or _attack_time > 0.0:
		return false
	var weapon: String = state.equipped_weapon
	if not state.can_equip(weapon):
		message.emit("This weapon requires greater attributes. Rest at a refuge to level up.")
		return false
	var definition: Dictionary = state.weapon_def(weapon)
	var cost: float = float(definition.get("heavy_stamina" if heavy else "stamina", 12.0))
	if stamina < cost:
		message.emit("Catch your breath.")
		return false
	if weapon in ["bow", "staff"]:
		if get_tree().get_nodes_in_group("adventure_projectile").size() >= 24:
			return false
		if not state.consume_ammo(weapon):
			message.emit("No arrows." if weapon == "bow" else "Staff empty. Rest at a fire to refill it.")
			return false
	stamina -= cost
	_regen_delay = 0.8
	_attack_duration = float(definition.get("heavy_cooldown" if heavy else "cooldown", 0.5))
	_attack_time = _attack_duration
	_windup_time = float(definition.get("heavy_windup" if heavy else "windup", 0.12))
	_pending_attack = {"weapon": weapon, "damage": float(definition.get("heavy_damage" if heavy else "damage", 18.0)), "reach": float(definition.get("reach", 2.25)), "speed": float(definition.get("speed", 25.0)), "stagger": 0.72 if heavy else 0.18, "heavy": heavy}
	is_attacking = true
	state.play_cue("spell" if weapon == "staff" else "swing")
	stats_changed.emit()
	return true

func _perform_melee(attack: Dictionary) -> void:
	if camera == null or not is_inside_tree():
		return
	var reach: float = float(attack["reach"])
	var origin: Vector3 = camera.global_position
	var forward: Vector3 = -camera.global_transform.basis.z
	var shape: SphereShape3D = SphereShape3D.new()
	shape.radius = reach * 0.58
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis(), origin + forward * reach * 0.50)
	query.collision_mask = 10
	query.collide_with_areas = true
	query.exclude = [get_rid()]
	var hits: Array[Dictionary] = get_world_3d().direct_space_state.intersect_shape(query, 16)
	var touched: Dictionary = {}
	for result: Dictionary in hits:
		var target: Node3D = result.get("collider") as Node3D
		if target == null or touched.has(target.get_instance_id()):
			continue
		touched[target.get_instance_id()] = true
		var aim: Vector3 = target.global_position + Vector3.UP * 0.65
		var offset: Vector3 = aim - origin
		if offset.length() > reach + 0.45 or forward.dot(offset.normalized()) < 0.20:
			continue
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, aim, 11)
		ray.exclude = [get_rid()]
		ray.collide_with_areas = true
		var obstacle: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
		if not obstacle.is_empty() and obstacle.get("collider") != target:
			continue
		if target.has_method("hit_weapon"):
			target.hit_weapon(str(attack["weapon"]))
		if target.has_method("take_damage"):
			target.take_damage(float(attack["damage"]), float(attack["stagger"]), global_position)

func _fire_projectile(attack: Dictionary) -> void:
	if get_tree().get_nodes_in_group("adventure_projectile").size() >= 24:
		state.add_ammo(str(attack["weapon"]), 1)
		return
	var projectile: Area3D = ProjectileScript.new()
	projectile.weapon_id = str(attack["weapon"])
	projectile.damage = float(attack["damage"])
	projectile.stagger = float(attack["stagger"])
	projectile.speed = float(attack["speed"])
	projectile.remaining_life = float(attack["reach"]) / maxf(projectile.speed, 0.01)
	projectile.direction = -camera.global_transform.basis.z
	projectile.owner_actor = self
	projectile.source_position = global_position
	projectile.blast_radius = (1.8 if bool(attack["heavy"]) else 1.3) if str(attack["weapon"]) == "staff" else 0.0
	get_tree().current_scene.add_child(projectile)
	projectile.global_position = camera.global_position

func _update_vertical_motion(delta: float, jump_pressed: bool) -> void:
	_ground_grace = JUMP_GRACE if is_on_floor() else maxf(_ground_grace - delta, 0.0)
	var can_jump: bool = not (is_attacking or is_dodging or is_guard_broken or is_blocking)
	if not can_jump:
		_jump_buffer = 0.0
	elif jump_pressed:
		_jump_buffer = JUMP_BUFFER
	else:
		_jump_buffer = maxf(_jump_buffer - delta, 0.0)
	if _jump_buffer > 0.0 and _ground_grace > 0.0:
		velocity.y = JUMP_SPEED
		_ground_grace = 0.0
		_jump_buffer = 0.0
	else:
		velocity.y -= GRAVITY * delta

func dodge_stamina_cost() -> float:
	if state == null or not state.has_item("gale_mantle"):
		return 20.0
	return 20.0 - 4.0 * float(clampi(state.tool_level("gale_mantle"), 1, 3) - 1)

func attempt_dodge() -> bool:
	var cost: float = dodge_stamina_cost()
	if _dead or is_diving or is_riding_gust or is_dodging or is_guard_broken or is_attacking or stamina < cost:
		return false
	stamina -= cost
	_regen_delay = 0.9
	_dodge_time = 0.32
	_invulnerability_time = 0.22
	_dodge_direction = Vector3(velocity.x, 0.0, velocity.z).normalized()
	if _dodge_direction.length_squared() < 0.1:
		_dodge_direction = -transform.basis.z
	is_dodging = true
	return true

func try_return_bolt(incoming: Vector3) -> bool:
	if _dead or not is_blocking or _counter_time <= 0.0 or is_dodging or is_guard_broken or is_riding_gust or _invulnerability_time > 0.0:
		return false
	if state == null or not state.has_item("buckler") or stamina < 10.0:
		return false
	if camera.global_basis.z.dot(incoming.normalized()) < 0.48:
		return false
	_counter_time = 0.0
	stamina -= 10.0
	_regen_delay = 0.8
	hands.parry()
	state.play_cue("guard")
	bolt_returned.emit()
	stats_changed.emit()
	return true

func take_damage(amount: float, source_position: Vector3 = Vector3.ZERO) -> void:
	if _dead or amount <= 0.0 or _invulnerability_time > 0.0:
		return
	var received: float = amount
	var toward_source: Vector3 = (source_position - global_position).normalized()
	var forward: Vector3 = -camera.global_transform.basis.z if camera != null else -global_transform.basis.z
	var facing: bool = source_position == Vector3.ZERO or forward.dot(toward_source) > 0.0
	if is_blocking and facing and state != null and state.has_item("buckler"):
		var level: int = state.tool_level("buckler")
		var cost: float = amount * (0.7 - 0.07 * (level - 1))
		if stamina >= cost:
			stamina -= cost
			if hands != null:
				hands.parry()
			state.play_cue("guard")
			received *= 1.0 - (0.65 + 0.10 * (level - 1))
		else:
			stamina = 0.0
			_guard_time = 0.65
			is_guard_broken = true
			is_blocking = false
		_regen_delay = 1.0
	hp = maxf(0.0, hp - received)
	damage_from.emit(source_position-global_position if source_position != Vector3.ZERO else Vector3.ZERO)
	if state != null:
		state.play_cue("hurt")
	stats_changed.emit()
	if hp <= 0.0:
		_dead = true
		if hands != null:
			hands.visible = false
		cancel_gust_ride()
		_pending_attack = {}
		died.emit()

func sync_character_stats() -> void:
	if state == null:
		return
	var values: Dictionary = state.get_character_stats()
	max_hp = float(values["max_hp"])
	max_stamina = float(values["max_stamina"])
	hp = minf(hp, max_hp)
	stamina = minf(stamina, max_stamina)
	stats_changed.emit()

func rest_at_checkpoint() -> void:
	heal_to_full()
	if state != null:
		state.restock_at_checkpoint()

func heal_to_full() -> void:
	sync_character_stats()
	hp = max_hp
	stamina = max_stamina
	flasks = state.flask_capacity() if state != null and state.has_method("flask_capacity") else 3
	stats_changed.emit()

func use_healing() -> bool:
	if _dead or flasks <= 0 or hp >= max_hp or is_attacking:
		return false
	flasks -= 1
	hp = minf(max_hp, hp + 55.0)
	stats_changed.emit()
	return true

func start_gust_ride(landing: Vector3, opens_wind: bool = false) -> bool:
	if _dead or is_riding_gust or is_diving or is_attacking or is_dodging or is_guard_broken or not is_on_floor():
		return false
	if state == null or state.current_floor != 3 or not state.has_item("gale_mantle") or not state.has_flag(3, "gate_open"):
		return false
	_gust_start = global_position
	_gust_landing = landing
	var horizontal := Vector3(landing.x - _gust_start.x, 0.0, landing.z - _gust_start.z)
	var span := horizontal.length()
	_gust_right = horizontal.normalized().cross(Vector3.UP)
	_gust_trim = 0.0
	_gust_duration = clampf(span / 15.0, 1.0, 4.0)
	_gust_height = clampf(span * 0.20, 3.0, 8.0)
	_gust_elapsed = 0.0
	_gust_opens_wind = opens_wind
	is_riding_gust = true
	hands.visible = false
	_weapon_pivot.position.y = -0.85
	_shield_visual.position.y = -0.84
	is_blocking = false
	_ground_grace = 0.0
	_jump_buffer = 0.0
	velocity = Vector3.ZERO
	state.play_cue("swing")
	return true

func _advance_gust(delta: float) -> void:
	if state.current_floor != 3:
		cancel_gust_ride()
		return
	_gust_elapsed = minf(_gust_elapsed + delta, _gust_duration)
	var progress := _gust_elapsed / _gust_duration
	var next := _gust_start.lerp(_gust_landing, progress)
	next.y += 4.0 * _gust_height * progress * (1.0 - progress)
	var steer := Input.get_axis("adventure_left", "adventure_right")
	var stick := _left_stick().x
	if absf(stick) > absf(steer):
		steer = stick
	_gust_trim = move_toward(_gust_trim, steer * 1.7, 4.2 * delta)
	var envelope := sin(PI * progress)
	next += _gust_right * (_gust_trim * envelope * envelope)
	velocity = (next - global_position) / delta
	move_and_slide()
	# A solid obstruction breaks the current. Floor snap may settle the last centimetres.
	if global_position.distance_squared_to(next) > 0.025:
		cancel_gust_ride()
		message.emit("The gust breaks against an obstacle.")
		return
	if _gust_elapsed >= _gust_duration:
		var ground := KinematicCollision3D.new()
		var supported := test_move(global_transform, Vector3.DOWN * 0.28, ground)
		var reached_west := _gust_opens_wind and supported and ground.get_normal().y > 0.7
		cancel_gust_ride()
		if reached_west and not state.has_flag(3, "wind_open"):
			state.set_flag(3, "wind_open")
			message.emit("West landing. Turn the winch to lower the return bridge.")

func cancel_gust_ride() -> void:
	if is_riding_gust:
		is_riding_gust = false
		_weapon_pivot.position.y = -0.32
		_shield_visual.position.y = -0.36
		_gust_opens_wind = false
		velocity = Vector3.ZERO

func set_diving(active: bool) -> void:
	cancel_gust_ride()
	is_diving = active
	_ground_grace = 0.0
	_jump_buffer = 0.0
	motion_mode = MOTION_MODE_FLOATING if active else MOTION_MODE_GROUNDED
	if active and is_dodging:
		_dodge_time = 0.0
		_invulnerability_time = 0.0
		is_dodging = false
	_swim_bottom = -INF
	_swim_top = INF
	velocity.y = 0.0

func set_swim_limits(bottom: float, top: float) -> void:
	_swim_bottom = bottom
	_swim_top = top

func cancel_combat() -> void:
	_running = false
	cancel_gust_ride()
	_ground_grace = 0.0
	_jump_buffer = 0.0
	is_blocking = false
	is_guard_broken = false
	is_dodging = false
	is_attacking = false
	_pending_attack = {}
	_attack_time = 0.0
	_windup_time = 0.0
	_guard_time = 0.0
	_counter_time = 0.0
	_counter_lock = 0.0
	_dodge_time = 0.0
	_invulnerability_time = 0.0
	velocity = Vector3.ZERO

func checkpoint_respawn(position: Vector3) -> void:
	_dead = false
	cancel_combat()
	_invulnerability_time = 0.8
	set_diving(false)
	global_position = position
	velocity = Vector3.ZERO
	heal_to_full()

func _interaction_hit() -> Dictionary:
	if camera == null or not is_inside_tree():
		return {}
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(camera.global_position, camera.global_position - camera.global_transform.basis.z * 3.4, 9)
	ray.exclude = [get_rid()]
	ray.collide_with_areas = true
	return get_world_3d().direct_space_state.intersect_ray(ray)

func get_interaction_prompt() -> String:
	if is_riding_gust:
		return ""
	var hit: Dictionary = _interaction_hit()
	var feature: Node = hit.get("collider") as Node
	if feature != null and feature.has_method("prompt") and feature.has_method("interact"):
		return str(feature.prompt())
	return ""

func interact() -> void:
	if _dead or is_riding_gust:
		return
	var hit: Dictionary = _interaction_hit()
	var feature: Node = hit.get("collider") as Node
	if feature != null and feature.has_method("interact"):
		feature.interact(self)

func _on_inventory_changed() -> void:
	if is_inside_tree() and _weapon_pivot != null:
		_update_viewmodel()

func _part(parent: Node3D, mesh: Mesh, position: Vector3, color: Color, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var visual: MeshInstance3D = MeshInstance3D.new()
	visual.mesh = mesh
	visual.position = position
	visual.rotation = rotation
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	visual.material_override = material
	parent.add_child(visual)
	return visual

func _update_viewmodel() -> void:
	var weapon: String = str(state.equipped_weapon) if state != null else "driftwood"
	var level: int = state.tool_level(weapon) if state != null else 1
	var shield_level: int = state.tool_level("buckler") if state != null else 0
	var key: String = weapon + str(level) + str(shield_level)
	if key == _visual_key:
		return
	_visual_key = key
	hands.equip(weapon, shield_level > 0)
	hands.tick(self, 0.0)
	_weapon_pivot.visible = not hands.has_weapon
	_shield_visual.visible = not hands.has_shield and shield_level > 0
	for child: Node in _weapon_pivot.get_children():
		child.queue_free()
	for child: Node in _shield_visual.get_children():
		child.queue_free()
	if hands.has_weapon and (shield_level == 0 or hands.has_shield):
		return
	var wood: Color = Color(0.34, 0.19, 0.08)
	var steel: Color = Color(0.65, 0.76, 0.81)
	var shaft: CylinderMesh = CylinderMesh.new()
	shaft.top_radius = 0.045 if weapon == "driftwood" else 0.025
	shaft.bottom_radius = 0.065 if weapon == "driftwood" else 0.030
	shaft.height = 0.68 if weapon == "driftwood" else 0.85
	shaft.radial_segments = 6
	var shaft_visual := _part(_weapon_pivot, shaft, Vector3(0.0, 0.15, 0.0), wood, Vector3(0.35, 0.0, -0.2))
	if weapon == "sword":
		var blade: BoxMesh = BoxMesh.new()
		blade.size = Vector3(0.13, 0.67, 0.035)
		_part(_weapon_pivot, blade, Vector3(0.0, 0.53, -0.15), steel, Vector3(0.35, 0.0, -0.2))
		var guard: BoxMesh = BoxMesh.new()
		guard.size = Vector3(0.34, 0.045, 0.06)
		_part(_weapon_pivot, guard, Vector3(0.0, 0.19, -0.02), Color(0.58, 0.45, 0.17))
	elif weapon == "spear":
		var socket := CylinderMesh.new()
		socket.top_radius = 0.045
		socket.bottom_radius = 0.035
		socket.height = 0.095
		socket.radial_segments = 8
		socket.rings = 0
		var shaft_end := Vector3.UP * shaft.height * 0.5
		_part(shaft_visual, socket, shaft_end, Color(0.61, 0.48, 0.27))
		var tip := PrismMesh.new()
		tip.size = Vector3(0.145, 0.22, 0.06)
		_part(shaft_visual, tip, shaft_end + Vector3.UP * (tip.size.y * 0.5 - 0.045), steel)
	elif weapon == "staff":
		var crystal: SphereMesh = SphereMesh.new()
		crystal.radius = 0.11
		crystal.height = 0.22
		crystal.radial_segments = 8
		crystal.rings = 4
		_part(_weapon_pivot, crystal, Vector3(0.0, 0.64, -0.20), Color(1.0, 0.31, 0.06))
	elif weapon == "bow":
		var string_mesh: BoxMesh = BoxMesh.new()
		string_mesh.size = Vector3(0.016, 0.81, 0.016)
		_part(_weapon_pivot, string_mesh, Vector3(-0.11, 0.14, 0.0), Color(0.8, 0.75, 0.55))
		for sign_value: float in [-1.0, 1.0]:
			var limb: BoxMesh = BoxMesh.new()
			limb.size = Vector3(0.045, 0.44, 0.055)
			_part(_weapon_pivot, limb, Vector3(-0.03, 0.14 + sign_value * 0.20, 0.0), wood, Vector3(0.0, 0.0, -sign_value * 0.38))
	if shield_level > 0:
		var shield: CylinderMesh = CylinderMesh.new()
		shield.top_radius = 0.22
		shield.bottom_radius = 0.22
		shield.height = 0.045
		shield.radial_segments = 10
		_part(_shield_visual, shield, Vector3.ZERO, Color(0.42, 0.34, 0.18), Vector3(PI * 0.5, 0.0, 0.0))
