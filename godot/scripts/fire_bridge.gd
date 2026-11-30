extends Node3D

const Fittings = preload("res:/" + "/scripts/fire_fittings.gd")
const RAISED_ANGLE := 1.16
const LOWER_TIME := 0.85
var deck := StaticBody3D.new()
var flat := MeshInstance3D.new()
var hinges: Array[StaticBody3D] = []
var _world: Node
var _lowering: Tween
var _initialized := false
var _lowered := false

func configure(world: Node, width: float, span: float) -> void:
	_world = world
	deck.name = "BridgeDeck"
	deck.collision_layer = 0
	deck.collision_mask = 0
	add_child(deck)
	_shape(deck, width, span, 0.0)
	flat.mesh = Fittings.deck(width, span)
	add_child(flat)
	for side: float in [-1.0, 1.0]:
		var hinge := StaticBody3D.new()
		hinge.collision_layer = 1
		hinge.collision_mask = 0
		hinge.position.z = side * span * 0.5
		add_child(hinge)
		hinges.append(hinge)
		var leaf := MeshInstance3D.new()
		leaf.mesh = Fittings.deck(width, span * 0.5)
		leaf.position.z = -side * span * 0.25
		hinge.add_child(leaf)
		_shape(hinge, width, span * 0.5, leaf.position.z)

func _shape(body: StaticBody3D, width: float, length: float, z: float) -> void:
	_add_box(body, Vector3(width, 0.5, length), Vector3(0, -0.25, z))
	for side: float in [-1.0, 1.0]:
		_add_box(body, Vector3(0.20, 0.87, length - 0.30), Vector3(side * (width * 0.5 - 0.20), 0.435, z))

func _add_box(body: StaticBody3D, size: Vector3, center: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = center
	body.add_child(collision)

func refresh(lowered: bool) -> void:
	if _initialized and lowered == _lowered:
		return
	var animate: bool = _initialized and lowered and is_inside_tree()
	_initialized = true
	_lowered = lowered
	if _lowering != null:
		_lowering.kill()
		_lowering = null
	if lowered and not animate:
		_seat(false)
		return
	flat.hide()
	deck.collision_layer = 0
	for hinge in hinges:
		hinge.show()
		hinge.collision_layer = 1
	_pose(RAISED_ANGLE)
	if animate:
		_lowering = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		_lowering.tween_method(_pose, RAISED_ANGLE, 0.0, LOWER_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_lowering.tween_callback(_seat.bind(true))

func _pose(angle: float) -> void:
	hinges[0].rotation.x = -angle
	hinges[1].rotation.x = angle

func _seat(notify_world: bool) -> void:
	for hinge in hinges:
		hinge.hide()
		hinge.collision_layer = 0
	flat.show()
	deck.collision_layer = 1
	if notify_world:
		_world._rebuild_navigation_cache()
