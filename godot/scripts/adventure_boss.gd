class_name AdventureBoss
extends AdventureEnemy

var _attack_index: int = 0
var _warning: ShaderMaterial
var _echo: Node3D
var _echo_ink: ShaderMaterial

func _build_cue() -> void:
	_warning = ShaderMaterial.new()
	_warning.shader = preload("res:/" + "/assets/guardian_tell.gdshader")
	_cue = MeshInstance3D.new()
	_cue.name = "Telegraph"
	_cue.mesh = PlaneMesh.new()
	_cue.material_override = _warning
	_cue.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cue.hide()
	add_child(_cue)
	if floor_index == 4:
		_make_echo()

# A single, non-colliding image of the Magister's next step. Parenting it
# under the cue also clears it immediately on sleep, stagger or death.
func _make_echo() -> void:
	_echo = Node3D.new()
	_echo.name = "GlassEcho"
	_cue.add_child(_echo)
	_echo.top_level = true
	_echo.hide()
	var seal := MeshInstance3D.new()
	seal.mesh = _cue.mesh
	seal.scale = Vector3(2.26,1.0,2.26)
	seal.position.y = 0.07
	seal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_echo_ink = ShaderMaterial.new()
	_echo_ink.shader = _warning.shader
	_echo_ink.set_shader_parameter("pattern",5)
	_echo_ink.set_shader_parameter("reach",2.15)
	seal.material_override = _echo_ink
	_echo.add_child(seal)
	if animation != null:
		var shade := Sprite3D.new()
		shade.texture = animation.texture
		shade.hframes = animation.hframes
		shade.vframes = animation.vframes
		shade.frame = 0
		shade.pixel_size = animation.pixel_size
		shade.position.y = animation.position.y
		shade.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		shade.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		shade.modulate = Color(0.35,0.94,1.0,0.59)
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_echo.add_child(shade)

func _plan_step() -> void:
	var world: Node = director.world
	var from: Vector2i = world.world_to_cell(global_position)
	var court: Rect2i = world.active_spec.court
	var hero: Vector3 = director.player.global_position
	var best := global_position
	var score := -INF
	# Prefer a visible side lane. A committed step may be intercepted, never re-aimed.
	for direction: Vector2i in [Vector2i.DOWN,Vector2i.UP,Vector2i.LEFT,Vector2i.RIGHT]:
		var cell := from+direction
		if not court.has_point(cell) or not world.is_walkable(cell):
			continue
		var point: Vector3 = world.cell_to_world(cell)
		point.y = global_position.y
		if not director.can_advance(global_position,point-global_position) or not director.has_cover_clear(hero,point):
			continue
		if point.distance_squared_to(hero) < 4.0 or not _blink_clear(point):
			continue
		var offset: Vector3 = (point-global_position).normalized()
		var side := 1.0-absf(offset.dot(_aim))
		var value := side+minf(1.0,hero.distance_to(point)/14.0)
		if value > score:
			score = value
			best = point
	_attack["landing"] = best
	if best != global_position:
		_echo.global_position = best

func _read_step(progress: float) -> void:
	if not _echo:
		return
	_echo.visible = phase == Phase.WINDUP and _attack.has("landing") and global_position.distance_squared_to(_attack.landing) > 1.0 and director.world.archive.lit
	if _echo.visible:
		_echo_ink.set_shader_parameter("progress",progress)

func begin_attack(attack: Dictionary) -> void:
	super.begin_attack(attack)
	if phase != Phase.WINDUP:
		return
	# The same committed direction and attack parameters drive collision and warning.
	var mode := 0
	var reach := float(_attack.get("range", 2.7))
	var shift := 0.0
	var wide := reach + 0.1
	var deep := wide
	match str(_attack.get("pattern","melee")):
		"melee":
			mode = 1
		"charge","dive":
			mode = 2
			reach = float(_attack.speed) * float(_attack.duration)
			wide = 2.35
			deep = (reach + wide)*0.5
			shift = deep
		"fan","breath":
			mode = 3
			# Mark the first 16 metres of each projectile lane.
			reach = 16.0
			var count := int(_attack.get("shots",1))
			wide = 0.64 + reach*tan(0.17*float(count-1)*0.5)
			deep = reach * 0.5
			shift = deep
		"blink":
			mode = 4
			if _echo and hp < max_hp*0.5 and director.world.get("archive") != null:
				_plan_step()
	_warning.set_shader_parameter("pattern",mode)
	_warning.set_shader_parameter("reach",reach)
	_warning.set_shader_parameter("forward_shift",shift)
	_warning.set_shader_parameter("progress",0.0)
	_warning.set_shader_parameter("shots",int(_attack.get("shots",1)))
	_cue.position = _aim*shift + Vector3.UP*0.062
	_cue.rotation.y = atan2(-_aim.x,-_aim.z)
	_cue.scale = Vector3(wide,1.0,deep)
	_read_step(0.0)

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if phase == Phase.WINDUP:
		var progress := clampf(1.0-_timer/float(_attack.tell),0.0,1.0)
		_warning.set_shader_parameter("progress",progress)
		_read_step(progress)

func build_visuals() -> void:
	var color: Color = profile.get("color", Color(0.5, 0.4, 0.6))
	match floor_index:
		0:
			add_box(Vector3(1.15, 1.15, 1.7), Vector3(0, 1.45, 0), color)
			for x in [-0.42, 0.42]:
				for z in [-0.52, 0.52]:
					add_box(Vector3(0.26, 1.15, 0.3), Vector3(x, 0.58, z), color.darkened(0.15))
			add_box(Vector3(0.48, 1.2, 0.5), Vector3(0, 2.25, -0.65), color)
			add_box(Vector3(0.65, 0.55, 0.95), Vector3(0, 2.9, -0.95), color.lightened(0.1))
			for side in [-1.0, 1.0]:
				var antler = add_box(Vector3(0.13, 1.0, 0.15), Vector3(side * 0.4, 3.6, -0.78), Color(0.7, 0.57, 0.29))
				antler.rotation.z = side * -0.4
				for tine in [0.0, 0.33]:
					var branch = add_box(Vector3(0.12, 0.47, 0.12), Vector3(side * (0.47 + tine), 3.65 + tine * 0.6, -0.78), Color(0.7, 0.57, 0.29))
					branch.rotation.z = side * 0.5
			add_sphere(0.25, Vector3(0, 1.72, -0.84), Color(1.0, 0.65, 0.08))
		1, 4:
			var robe = CylinderMesh.new()
			robe.top_radius = 0.28
			robe.bottom_radius = 0.65
			robe.height = 2.45
			robe.radial_segments = 8
			add_mesh(robe, Vector3(0, 1.25, 0), color)
			add_sphere(0.36, Vector3(0, 2.85, 0), color.lightened(0.35))
			add_box(Vector3(0.14, 3.2, 0.14), Vector3(-0.75, 1.65, -0.12), Color(0.45, 0.39, 0.28))
			add_sphere(0.25, Vector3(-0.75, 3.3, -0.12), Color(0.55, 0.85, 1.0) if floor_index == 1 else Color(0.9, 0.6, 1.0))
			if floor_index == 1:
				var bell = CylinderMesh.new()
				bell.top_radius = 0.12
				bell.bottom_radius = 0.35
				bell.height = 0.5
				bell.radial_segments = 8
				add_mesh(bell, Vector3(0.78, 1.68, -0.25), Color(0.65, 0.55, 0.3))
			else:
				for i in range(5):
					var angle: float = float(i) * TAU / 5.0
					var crystal = add_box(Vector3(0.22, 0.55, 0.2), Vector3(cos(angle) * 0.7, 3.55, sin(angle) * 0.7), Color(0.7, 0.48, 0.9))
					crystal.rotation.z = angle * 0.25
		2:
			add_box(Vector3(1.15, 0.95, 1.8), Vector3(0, 1.3, 0), color)
			for x in [-0.44, 0.44]:
				for z in [-0.55, 0.55]:
					add_box(Vector3(0.3, 1.1, 0.4), Vector3(x, 0.55, z), color.darkened(0.12))
			add_box(Vector3(0.65, 0.7, 1.1), Vector3(0, 1.55, -1.1), color)
			add_box(Vector3(0.58, 0.25, 0.7), Vector3(0, 1.25, -1.55), Color(0.95, 0.38, 0.1))
			for side in [-1.0, 1.0]:
				var wing = add_box(Vector3(0.8, 0.1, 1.4), Vector3(side * 0.96, 1.9, 0.1), color.darkened(0.3))
				wing.rotation.z = side * 0.35
				var horn = add_box(Vector3(0.15, 0.6, 0.15), Vector3(side * 0.24, 2.1, -1.0), Color(0.6, 0.52, 0.33))
				horn.rotation.x = 0.4
			add_box(Vector3(0.25, 0.25, 1.3), Vector3(0, 0.85, 1.35), color)
		3:
			add_sphere(0.65, Vector3(0, 1.85, 0), color)
			add_sphere(0.36, Vector3(0, 2.75, -0.28), color.lightened(0.14))
			add_box(Vector3(0.2, 0.2, 0.45), Vector3(0, 2.69, -0.6), Color(0.85, 0.64, 0.22))
			for side in [-1.0, 1.0]:
				var wing = add_box(Vector3(0.9, 0.14, 1.0), Vector3(side * 0.98, 2.2, 0), color.lightened(0.12))
				wing.rotation.z = side * 0.22
				for i in range(3):
					add_box(Vector3(0.13, 0.1, 0.65), Vector3(side * (1.15 + float(i) * 0.14), 2.18, 0.55), color)
				add_box(Vector3(0.18, 0.8, 0.18), Vector3(side * 0.28, 0.7, 0), Color(0.7, 0.55, 0.25))
				add_box(Vector3(0.4, 0.12, 0.55), Vector3(side * 0.28, 0.28, -0.2), Color(0.7, 0.55, 0.25))
			add_box(Vector3(0.65, 0.12, 1.0), Vector3(0, 1.32, 0.85), color)

func choose_attack() -> Dictionary:
	_attack_index += 1
	var distance: float = global_position.distance_to(director.player.global_position)
	var pattern: String = "melee"
	var data: Dictionary = {"damage": 24.0, "range": 2.7, "tell": 0.8, "recovery": 1.1, "duration": 0.2}
	match floor_index:
		0:
			pattern = "charge" if distance > 2.8 else ("slam" if _attack_index % 2 == 0 else "melee")
			data.merge({"range": 3.4 if pattern == "slam" else 2.8, "tell": 1.0, "speed": 7.0, "duration": 0.85 if pattern == "charge" else 0.2, "recovery": 1.35}, true)
		1:
			pattern = "fan" if distance > 2.7 else ("slam" if _attack_index % 2 == 0 else "melee")
			data.merge({"damage": 17.0 if pattern == "fan" else 23.0, "range": 3.8 if pattern == "slam" else 2.7, "tell": 1.0, "shots": 3, "projectile_speed": 7.0, "recovery": 1.25}, true)
		2:
			pattern = "breath" if distance > 3.1 else ("slam" if _attack_index % 3 == 0 else "melee")
			data.merge({"damage": 12.0 if pattern == "breath" else 27.0, "range": 3.1, "tell": 1.1, "duration": 0.85 if pattern == "breath" else 0.2, "recovery": 1.4}, true)
		3:
			pattern = "dive" if distance > 2.7 else ("fan" if _attack_index % 2 == 0 else "melee")
			data.merge({"damage": 25.0 if pattern == "dive" else 17.0, "tell": 0.85, "speed": 8.0, "duration": 0.7, "shots": 3 if pattern == "fan" else 1, "projectile_speed": 10.0, "recovery": 1.4}, true)
		4:
			pattern = "blink" if _attack_index % 3 == 0 else ("fan" if distance > 3.4 else "slam")
			data.merge({"damage": 18.0 if pattern == "fan" else 26.0, "range": 3.4, "tell": 0.95, "shots": 5, "projectile_speed": 9.0, "recovery": 1.35}, true)
	if hp < max_hp * 0.5:
		data["tell"] = maxf(0.6, float(data["tell"]) * 0.85)
		data["recovery"] = maxf(0.9, float(data["recovery"]) * 0.9)
	data["pattern"] = pattern
	return data
