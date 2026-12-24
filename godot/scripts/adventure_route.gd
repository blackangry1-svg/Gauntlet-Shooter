extends RefCounted

const Destination = preload("res:/" + "/scripts/quest_destination.gd")
const Maze = preload("res:/" + "/scripts/adventure_maze.gd")
var enabled := false
var objective := ""
var bearing := ""
var trail: Array[Vector2i] = []
var builds := 0
var _last := ""

func invalidate() -> void:
	_last = ""
	trail.clear()
	bearing = ""

func update(world: Node, state: Node, player: CharacterBody3D, here: Vector2i, changed: bool) -> bool:
	var key := "%s/%d/%d/%s/%s" % [here,world.current_floor,world.get_navigation_revision(),player.is_diving,enabled]
	if key == _last and not changed:
		return false
	_last = key
	objective = ""
	bearing = ""
	trail.clear()
	if not enabled or world.current_floor != state.current_floor:
		return true
	var id := Destination.objective_id(world,state,player,here)
	var goal: Vector2i
	var spec: Dictionary = world.active_spec
	if id == "guardian":
		goal = Maze.point(spec.markers.boss)
		objective = spec.boss
	else:
		var target: Node = world.get_feature(id)
		if not is_instance_valid(target):
			return true
		goal = target.data.cell
		objective = str(target.data.label)
		if id == "bridge_lever":
			goal = Vector2i(25,21)
			objective = "South bank  ·  aim at the brass target"
		if id == "arcane_barrier":
			objective = "Veiled stacks  ·  R opens Sight"
		if id == "floor_key" and world.current_floor == 1:
			objective = "Tide Key  ·  look down and swim"
		if id == "witness_lock":
			objective = "East bank  ·  anchor the bridge"
	if player.is_riding_gust:
		objective = "Follow the blue vanes"
		return true
	builds += 1
	# A locked goal may be approached, never traversed. Copy only cells relevant to the hero.
	var blocked := {}
	var exceptions := {Maze.cell_key(goal): true}
	if player.is_diving:
		for cell: Vector2i in world._lake_basin_cells():
			exceptions[Maze.cell_key(cell)] = true
	for obstacle in world._blocked_cells():
		if not exceptions.has(obstacle):
			blocked[obstacle] = true
	var path: Array[Vector2i] = Maze.path(world.grid,here,goal,blocked)
	if path.size() < 2:
		if path.is_empty() and world.current_floor == 4 and not world.archive.lit:
			objective = "Open Sight with R or D-pad up"
		return true
	var direction := path[1]-here
	if direction.x:
		bearing = "E" if direction.x > 0 else "W"
	else:
		bearing = "S" if direction.y > 0 else "N"
	for i in range(mini(5,path.size())):
		trail.append(path[i])
	return true
