class_name AdventureHostileProjectile
extends Node3D

var director: Node
var source: Node
var direction: Vector3 = Vector3.FORWARD
var damage: float = 12.0
var speed: float = 8.0
var color: Color = Color.ORANGE
var _age: float = 0.0
var _returned := false
var visual: MeshInstance3D
var _source_position: Vector3
const Spellfire = preload("res:/" + "/scripts/spellfire.gd")
var _sweep := PhysicsRayQueryParameters3D.new()

func _ready() -> void:
	add_to_group("adventure_projectile")
	add_to_group("adventure_hostile_projectile")
	_source_position = source.global_position if is_instance_valid(source) else global_position
	visual = MeshInstance3D.new()
	visual.mesh = Spellfire.orb(color)
	visual.extra_cull_margin = 0.27
	_sweep.collision_mask = 5
	if is_instance_valid(source) and source is CollisionObject3D:
		_sweep.exclude = [source.get_rid()]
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
		if _returned:
			if body is Node and body.is_in_group("adventure_enemy") and body.has_method("take_damage"):
				body.take_damage(damage,0.36,_source_position)
		elif body == director.player and body.has_method("take_damage"):
			if damage > 0.0 and body.has_method("try_return_bolt") and body.try_return_bolt(direction):
				global_position = hit.position
				_return_to_sender(body)
				return
			body.take_damage(damage, _source_position)
		queue_free()
		return
	global_position = destination

func _return_to_sender(hero: CollisionObject3D) -> void:
	# Reverse the original flight, including any intervening wall. Never create a
	# second shot or use the weapon-trigger layer to operate a puzzle remotely.
	_returned = true
	source = hero
	_source_position = hero.global_position
	_sweep.collision_mask = 3
	_sweep.exclude = [hero.get_rid()]
	direction = -direction
	speed = maxf(speed * 1.55,15.0)
	damage *= 2.0
	_age = 0.0
	visual.mesh = Spellfire.orb(Color("32ddec"))
