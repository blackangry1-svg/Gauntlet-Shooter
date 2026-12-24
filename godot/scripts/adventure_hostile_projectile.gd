class_name AdventureHostileProjectile
extends Node3D

var director: Node
var source: Node
var direction: Vector3 = Vector3.FORWARD
var damage: float = 12.0
var speed: float = 8.0
var color: Color = Color.ORANGE
var _age: float = 0.0
var _source_position: Vector3
static var _orb: SphereMesh
var _sweep := PhysicsRayQueryParameters3D.new()

func _ready() -> void:
	add_to_group("adventure_projectile")
	add_to_group("adventure_hostile_projectile")
	_source_position = source.global_position if is_instance_valid(source) else global_position
	var visual = MeshInstance3D.new()
	if _orb == null:
		_orb = SphereMesh.new()
		_orb.radius = 0.1
		_orb.height = 0.2
		_orb.radial_segments = 6
		_orb.rings = 3
	visual.mesh = _orb
	_sweep.collision_mask = 5
	if is_instance_valid(source) and source is CollisionObject3D:
		_sweep.exclude = [source.get_rid()]
	visual.material_override = director.material_for(color, true)
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)

func _physics_process(delta: float) -> void:
	if is_instance_valid(director) and director.is_player_protected():
		queue_free()
		return
	_age += delta
	if _age >= 3.2:
		queue_free()
		return
	var destination: Vector3 = global_position + direction * speed * delta
	if is_instance_valid(director) and director.is_position_protected(destination):
		queue_free()
		return
	_sweep.from = global_position
	_sweep.to = destination
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_sweep)
	if not hit.is_empty():
		var body: Object = hit.get("collider")
		if body == director.player and body.has_method("take_damage"):
			body.take_damage(damage, _source_position)
		queue_free()
		return
	global_position = destination
