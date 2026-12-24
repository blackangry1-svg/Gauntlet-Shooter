extends RefCounted

const Destination = preload("res:/" + "/scripts/quest_destination.gd")
const Maze = preload("res:/" + "/scripts/adventure_maze.gd")
const Field = preload("res:/" + "/scripts/maze_field.gd")
const STEPS := [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]
const LEADS := ["merchant","supply_cache","warden_bell","lost_page"]
var enabled := false
var lead := ""
var _prior := false
var _floor := -1
var objective := ""
var bearing := ""
var trail: Array[Vector2i] = []
var builds := 0
var _last := ""
var _field := Field.new()
var _topology := ""
var _distance := {}
var _destinations: Array[Vector2i] = []

# Lead walkers to the west foot of the first jump. The raised dais itself
# is correctly excluded from the shared ground graph.
static func destination_cell(feature: Node) -> Vector2i:
	return feature.data.cell + Vector2i.LEFT if feature.data.id == "warden_bell" else feature.data.cell

func follow(world: Node, id: String) -> bool:
	if id not in LEADS:
		return false
	var place: Node = world.get_feature(id)
	if place == null or place._done():
		return false
	if lead.is_empty():
		_prior = enabled
	lead = id
	_floor = world.current_floor
	enabled = true
	invalidate()
	return true

func dismiss() -> void:
	if lead.is_empty():
		return
	lead = ""
	_floor = -1
	enabled = _prior
	invalidate()

func invalidate() -> void:
	_last = ""
	trail.clear()
	bearing = ""

func _solve(world: Node, diving: bool, goals: Array[Vector2i]) -> void:
	var topology := "%d/%d/%s" % [world.current_floor,world.get_navigation_revision(),diving]
	if _topology == topology and _destinations == goals:
		return
	builds += 1
	_topology = topology
	_destinations = goals
	# The actor field must never inherit these permissions. A locked objective
	# may be approached, and a diver may navigate the otherwise closed basin.
	var blocked := {}
	for obstacle: String in world._blocked_cells():
		var parts := obstacle.split(":")
		blocked[Vector2i(int(parts[0]),int(parts[1]))] = true
	if diving:
		for cell: Vector2i in world._lake_basin_cells():
			blocked.erase(cell)
	for goal in goals:
		blocked.erase(goal)
	_field.configure(world.grid,blocked,world.grid.size())
	_field.solve(goals,_distance)

func _turns(here: Vector2i) -> void:
	var cost := int(_distance.get(here,0))
	if cost <= 0:
		return
	trail.append(here)
	for i in range(mini(cost,4)):
		for step: Vector2i in STEPS:
			if _distance.get(here+step,-1) != cost-i-1:
				continue
			here += step
			trail.append(here)
			if i == 0:
				bearing = "E" if step.x > 0 else ("W" if step.x < 0 else ("S" if step.y > 0 else "N"))
			break

func update(world: Node, state: Node, player: CharacterBody3D, here: Vector2i, changed: bool, pad := false) -> bool:
	if not lead.is_empty():
		var stop: Node = world.get_feature(lead) if world.current_floor == _floor else null
		if stop == null or stop._done():
			dismiss()
	var pursuit := Vector2i(-1,-1)
	if enabled and player.encounters != null and is_instance_valid(player.encounters.boss) and player.encounters.boss.awake:
		pursuit = world.world_to_cell(player.encounters.boss.global_position)
	var key := "%s/%d/%d/%s/%s/%s/%s/%s" % [here,world.current_floor,world.get_navigation_revision(),player.is_diving,player.is_riding_gust,enabled,pad,pursuit]
	if key == _last and not changed:
		return false
	_last = key
	objective = ""
	bearing = ""
	trail.clear()
	if not enabled or world.current_floor != state.current_floor:
		return true
	if player.is_riding_gust:
		objective = "Ride the current to the blue vane"
		return true
	var sight := "D-pad up" if pad else "R"
	var id := Destination.objective_id(world,state,player,here) if lead.is_empty() or player.is_diving else lead
	var goals: Array[Vector2i] = []
	var spec: Dictionary = world.active_spec
	if id == "guardian":
		goals.append(pursuit if pursuit.x >= 0 else Maze.point(spec.markers.boss))
		objective = spec.boss
	elif id == "nearest_fire":
		for point in spec.features:
			if point.kind == "checkpoint":
				goals.append(point.cell)
		var arm := "staff" if world.current_floor == 0 else ("spear" if state.has_flag(3,"boss_defeated") else "bow")
		objective = "Rest to refill your staff" if state.can_equip(arm) else Destination.training(state,arm)
	elif id == "ascend":
		for lift in ["guardian_exit","lift_up"]:
			goals.append(world.get_feature(lift).data.cell)
		objective = "Lift to floor " + str(world.current_floor+2)
	else:
		var target: Node = world.get_feature(id)
		if not is_instance_valid(target):
			return true
		goals.append(destination_cell(target))
		objective = str(target.data.label)
		match id:
			"merchant":
				objective = "The captive smith   ·   Break Inga’s binding"
			"supply_cache":
				objective = "The missing satchel   ·   Search for supplies"
			"warden_bell":
				objective = "Warden’s Bellcourt   ·   Climb the three stones"
			"lost_page":
				objective = "The last page   ·   Read the Magister’s secret"
				if not world.archive.lit:
					objective = "Uncover the page with " + sight
			"bridge_lever":
				goals[0] = Vector2i(25,21)
				objective = "South bank  ·  Shoot the brass ring"
			"fletcher_cache":
				objective = "Fit a draw aid at the arrow rack" if state.can_fit_forge_bow() else "Refill at the arrow rack"
			"arcane_barrier", "archive_screen":
				objective = "Veiled stacks  ·  Open Sight with " + sight
			"floor_key":
				if world.current_floor == 1:
					objective = "Tide Key  ·  Look down and swim"
			"witness_lock":
				objective = "East bank  ·  Anchor the bridge"
			"sun_roots":
				objective = "Sun Seal  ·  Shoot the roots with the staff"
			"moon_grate":
				objective = "Moon Seal  ·  Strike the grate with the spear"
	_solve(world,player.is_diving,goals)
	if not _distance.has(here):
		if world.current_floor == 4 and not world.archive.lit:
			objective = "Open Aether Sight with " + sight
		elif world.current_floor == 2 and state.has_flag(2,"bridge_lowered") and not world._fire_deck_seated():
			objective = "Wait for the iron span to settle"
		elif world.current_floor == 3 and state.has_flag(3,"shortcut_open") and not world._wind_deck_seated():
			objective = "Wait for the wind bridge to settle"
		return true
	_turns(here)
	return true
