extends "fire_bridge.gd"

const WindFittings = preload("res:/" + "/scripts/wind_fittings.gd")
const BANK_PANELS := 12
const FOLDED_ANGLE := 1.49

var sections := MultiMeshInstance3D.new()
var panel_length: float
var bank_distance: float

func configure(world: Node, width: float, span: float) -> void:
	_world = world
	panel_length = span / (2.0 * BANK_PANELS)
	bank_distance = span * 0.5
	deck.name = "ReturnBridgeDeck"
	deck.collision_layer = 0
	deck.collision_mask = 0
	add_child(deck)
	_shape(deck, width, span, 0.0)
	flat.mesh = WindFittings.walkway(width, panel_length, BANK_PANELS * 2)
	add_child(flat)
	var folding := MultiMesh.new()
	folding.transform_format = MultiMesh.TRANSFORM_3D
	folding.mesh = WindFittings.walkway(width, panel_length, 1)
	folding.instance_count = BANK_PANELS * 2
	sections.multimesh = folding
	add_child(sections)
	# Two compact stacks protect the folded boards while the channel is open.
	var depth := bank_distance * cos(FOLDED_ANGLE)
	var height := panel_length * sin(FOLDED_ANGLE)
	for side: float in [-1.0, 1.0]:
		var stack := StaticBody3D.new()
		stack.collision_mask = 0
		add_child(stack)
		hinges.append(stack)
		_add_box(stack, Vector3(width, height, depth), Vector3(0, height * 0.5, side * (bank_distance - depth * 0.5)))

func refresh(lowered: bool) -> void:
	if _initialized and lowered == _lowered:
		return
	var animate := _initialized and lowered and is_inside_tree()
	_initialized = true
	_lowered = lowered
	if _lowering != null:
		_lowering.kill()
		_lowering = null
	if lowered and not animate:
		_seat(false)
		return
	flat.hide()
	sections.show()
	deck.collision_layer = 0
	for stack in hinges:
		stack.collision_layer = 0 if animate else 1
	_pose(FOLDED_ANGLE)
	if animate:
		_lowering = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		_lowering.tween_method(_pose, FOLDED_ANGLE, 0.0, LOWER_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_lowering.tween_callback(_seat.bind(true))

func _pose(angle: float) -> void:
	var rise := panel_length * sin(angle) * 0.5
	var advance := panel_length * cos(angle)
	var index := 0
	for side: float in [-1.0, 1.0]:
		for i: int in range(BANK_PANELS):
			var fold := 1.0 if i % 2 == 0 else -1.0
			var pivot := Basis(Vector3.RIGHT, side * fold * angle)
			var center := Vector3(0, rise, side * (bank_distance - (i + 0.5) * advance))
			sections.multimesh.set_instance_transform(index, Transform3D(pivot, center))
			index += 1

func _seat(notify_world: bool) -> void:
	sections.hide()
	super._seat(notify_world)
