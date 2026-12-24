extends Area3D

var weapon_id: String = "bow"
var damage: float = 28.0
var stagger: float = 0.25
var speed: float = 32.0
var direction: Vector3 = Vector3.FORWARD
var source_position: Vector3 = Vector3.ZERO
var owner_actor: Node3D
var blast_radius: float = 0.0
var remaining_life: float = 3.0
var _spent: bool = false
var _sweep := PhysicsRayQueryParameters3D.new()
static var _hit_shape: SphereShape3D
static var _meshes := {}

func _ready() -> void:
	add_to_group("adventure_projectile")
	collision_layer = 0
	collision_mask = 11
	monitorable = false
	body_entered.connect(_impact)
	area_entered.connect(_impact)
	var collision: CollisionShape3D = CollisionShape3D.new()
	if _hit_shape == null:
		_hit_shape = SphereShape3D.new()
		_hit_shape.radius = 0.08
	collision.shape = _hit_shape
	add_child(collision)
	_sweep.collision_mask = collision_mask
	_sweep.collide_with_areas = true
	if is_instance_valid(owner_actor) and owner_actor is CollisionObject3D:
		_sweep.exclude = [get_rid(), owner_actor.get_rid()]
	else:
		_sweep.exclude = [get_rid()]
	var visual := MeshInstance3D.new()
	visual.mesh = _ammunition(weapon_id == "staff")
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)
	if direction.length_squared() > 0.01:
		look_at(global_position + direction, Vector3.UP)

# One immutable mesh and material for each projectile family, shared across floors.
static func _ammunition(magic: bool) -> PrimitiveMesh:
	if _meshes.has(magic):
		return _meshes[magic]
	var mesh: PrimitiveMesh
	if magic:
		var orb := SphereMesh.new()
		orb.radius = 0.13
		orb.height = 0.26
		orb.radial_segments = 10
		orb.rings = 5
		mesh = orb
	else:
		var arrow := BoxMesh.new()
		arrow.size = Vector3(0.045, 0.045, 0.52)
		mesh = arrow
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.37, 0.12) if magic else Color(0.85, 0.73, 0.45)
	mesh.material = material
	_meshes[magic] = mesh
	return mesh

func _physics_process(delta: float) -> void:
	if _spent:
		return
	if remaining_life <= 0.0:
		queue_free()
		return
	var travel_delta: float = minf(delta, remaining_life)
	remaining_life -= delta
	var destination: Vector3 = global_position + direction * speed * travel_delta
	_sweep.from = global_position
	_sweep.to = destination
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_sweep)
	if not hit.is_empty():
		global_position = hit["position"]
		_impact(hit["collider"])
	else:
		global_position = destination
		if remaining_life <= 0.0:
			queue_free()

func _impact(target: Node) -> void:
	if _spent or target == owner_actor:
		return
	_spent = true
	if target != null and target.has_method("hit_weapon"):
		target.hit_weapon(weapon_id)
	if blast_radius > 0.0:
		_explode()
	elif target != null and target.has_method("take_damage"):
		target.take_damage(damage, stagger, source_position)
	queue_free()

func _explode() -> void:
	var shape: SphereShape3D = SphereShape3D.new()
	shape.radius = blast_radius
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis(), global_position)
	query.collision_mask = 2
	var hits: Array[Dictionary] = get_world_3d().direct_space_state.intersect_shape(query, 12)
	var touched: Dictionary = {}
	_sweep.collision_mask = 3
	_sweep.collide_with_areas = false
	_sweep.from = global_position - direction * 0.10
	for hit: Dictionary in hits:
		var target: Node3D = hit.get("collider") as Node3D
		if target == null or target == owner_actor or not target.has_method("take_damage") or touched.has(target.get_instance_id()):
			continue
		touched[target.get_instance_id()] = true
		var point: Vector3 = target.global_position + Vector3.UP * 0.7
		_sweep.to = point
		var obstruction: Dictionary = get_world_3d().direct_space_state.intersect_ray(_sweep)
		if not obstruction.is_empty() and obstruction.get("collider") != target:
			continue
		var falloff: float = clampf(1.0 - global_position.distance_to(point) / (blast_radius * 1.5), 0.4, 1.0)
		target.take_damage(damage * falloff, stagger, source_position)
