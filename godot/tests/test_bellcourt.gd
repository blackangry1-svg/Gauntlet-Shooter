extends SceneTree

const World = preload("res:/" + "/scripts/adventure_world.gd")
const Player = preload("res:/" + "/scripts/adventure_player.gd")
const Maze = preload("res:/" + "/scripts/adventure_maze.gd")
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(description)

func _ticks(count: int) -> void:
	for _i: int in count:
		await physics_frame

func _jump_right_to(hero: CharacterBody3D, departure: float, destination: float, top: float) -> void:
	Input.action_press("adventure_right")
	for _i: int in 65:
		if hero.position.x >= departure:
			break
		await physics_frame
	Input.action_press("adventure_jump")
	await _ticks(2)
	Input.action_release("adventure_jump")
	for _i: int in 60:
		if hero.position.x >= destination:
			break
		await physics_frame
	Input.action_release("adventure_right")
	await _ticks(40)
	expect(hero.is_on_floor() and absf(hero.position.y - top) < 0.08 and absf(hero.position.x - destination) < 0.14, "Player lands on real plinth at %.2f m, actual %s" % [top, hero.position])

func _gate_hit(world: Node3D, gate: Node3D, lateral: float) -> Dictionary:
	var start := gate.global_position + Vector3(lateral, -1.8, -2)
	var query := PhysicsRayQueryParameters3D.create(start, start + Vector3.BACK * 4.0, 1)
	return world.get_world_3d().direct_space_state.intersect_ray(query)

func _run() -> void:
	var state: Node = root.get_node("Adventure")
	if not state.save_path.contains(".codex-local"):
		push_error("An isolated adventure save path is required.")
		quit(1)
		return
	state.new_game()
	var world := World.new()
	root.add_child(world)
	world.configure(state)
	world.load_floor(0)
	var hero := Player.new()
	hero.configure(state)
	root.add_child(hero)
	var bell: Node3D = world.get_feature("warden_bell")
	var gate: Node3D = world.get_feature("bellcourt_postern")
	var origin: Vector3 = world.cell_to_world(world.BELLCOURT_DAIS)
	var north := Vector2i(7, 5)
	var south := Vector2i(7, 7)
	var closed_path: Array = Maze.path(world.grid, north, south, world._blocked_cells())
	var entry := Vector2i(1, 1)
	var key := Vector2i(21, 25)
	var boss := Vector2i(3, 27)
	expect(not Maze.path(world.grid, entry, south, world._blocked_cells()).is_empty() and closed_path.size() > 3, "Court accessible from shore before optional postern is opened")
	expect(not Maze.path(world.grid, entry, key, world._blocked_cells()).is_empty() and Maze.path(world.grid, entry, boss, world._blocked_cells()).is_empty(), "Existing key and boss progression remains gated")
	var chamber_open := 0
	for z in range(7, 10):
		for x in range(5, 8):
			if world.grid[z][x] == ".":
				chamber_open += 1
	expect(chamber_open == 9 and is_equal_approx(world.cell_size * 3.0, 27.0), "Court spans nine floor cells and 27 metres in both dimensions")
	expect(world.current_floor_node.get_node("BellcourtStones").multimesh.instance_count == 3 and world.current_floor_node.get_node("BellcourtPlinths").get_child_count() == 3, "Three solid plinths use one mesh batch and one physics body")
	expect(not world.is_walkable(world.BELLCOURT_DAIS) and not world.is_walkable(world.BELLCOURT_POSTERN), "Pursuit avoids tall stones and closed postern")
	var spawns: Array = world.active_spec.enemy_spawns
	expect(spawns.filter(func(s: Dictionary): return s.cell == Vector2i(5, 7)).size() == 3 and spawns.size() == 25, "Existing squad occupies court within existing spawn budget")
	hero.position = origin + Vector3(-5.6, 0.05, 0)
	await _ticks(6)
	bell.interact(hero)
	expect(state.get_node_or_null("BellcourtResonance") == null, "Unreachable bell stays silent")
	expect(not state.has_flag(0, "bellcourt_open") and state.souls == 0, "Ground-level activation cannot collect bell reward")
	for lane: float in [-4.1, 0.0, 4.1]:
		expect(_gate_hit(world, gate, lane).get("collider") == gate, "Closed full-width postern blocks at %.1f m" % lane)
	await _jump_right_to(hero, origin.x - 5.45, origin.x - 3.1, 0.6)
	await _jump_right_to(hero, origin.x - 2.45, origin.x - 0.1, 1.2)
	await _jump_right_to(hero, origin.x + 0.55, origin.x + 2.35, 1.8)
	var revision: int = world.get_navigation_revision()
	hero.camera.look_at(bell.global_position, Vector3.UP)
	expect(hero._interaction_hit().get("collider") == bell, "Bell rope reachable with real interaction ray from highest plinth")
	hero.interact()
	await _ticks(2)
	expect(state.has_flag(0, "bellcourt_open") and state.souls == 25, "Ringing bell opens postern and awards 25 Embers")
	var resonance: AudioStreamPlayer = state.get_node_or_null("BellcourtResonance")
	expect(resonance != null and resonance.playing and resonance.stream == state._cues.get("bell"), "Success plays the registered bell tone")
	expect(world.get_navigation_revision() > revision and Maze.path(world.grid, north, south, world._blocked_cells()).size() == 3, "Postern provides direct two-step return and invalidates enemy navigation")
	expect(Maze.path(world.grid, entry, boss, world._blocked_cells()).is_empty(), "Optional return does not bypass Earth boss gate")
	for lane: float in [-4.1, 0.0, 4.1]:
		expect(_gate_hit(world, gate, lane).is_empty(), "Opened postern clears physics at %.1f m" % lane)
	var count_before_repeat: int = state.get_child_count()
	hero.interact()
	expect(state.get_node_or_null("BellcourtResonance") == resonance and state.get_child_count() == count_before_repeat, "Completed bell produces no second chime")
	expect(state.souls == 25, "Bell cannot pay a second reward")
	state.auto_save_enabled = false
	state.new_game()
	expect(state.load_game() and state.has_flag(0, "bellcourt_open") and state.souls == 25, "Real disk reload restores gate and reward atomically")
	world.load_floor(1)
	expect(world.get_feature("warden_bell") == null and world.current_floor_node.get_node_or_null("BellcourtPlinths") == null, "Court and its geometry unload with Earth")
	world.load_floor(0)
	expect(world.is_walkable(world.BELLCOURT_POSTERN) and world.get_feature("bellcourt_postern").collision_layer == 0, "Returning to Earth rebuilds an open postern")
	hero.queue_free()
	world.queue_free()
	await _ticks(2)
	var deadline: int = Time.get_ticks_msec() + 3500
	while is_instance_valid(resonance) and Time.get_ticks_msec() < deadline:
		await physics_frame
	expect(not is_instance_valid(resonance), "Bell voice finishes and releases after the source floor unloads")
	print("BELLCOURT_RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
