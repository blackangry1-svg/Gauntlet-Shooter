extends CanvasLayer

const Trim = preload("res:/" + "/scripts/atlas_trim.gd")
const Guide = preload("res:/" + "/scripts/adventure_route.gd")
const Hearth = preload("res:/" + "/scripts/refuge_book.gd")
var hearth := Hearth.new()
var options := preload("res:/" + "/scripts/camera_options.gd").new()
var backdrop: ColorRect
var portrait: TextureRect
var seal: TextureRect
var trim: Trim
var compass := Guide.new()
var inventory_scroll: ScrollContainer
var end_screen: PanelContainer
var ending: Label
var controller := false

var MapScript = load("res:/" + "/scripts/adventure_map.gd")
var state
var world
var player
var director
var root: Control
var title: Label
var objective: Label
var status: Label
var prompt: Label
var notice: Label
var health: ProgressBar
var stamina: ProgressBar
var boss_name: Label
var boss_health: ProgressBar
var mini
var full_map
var journal: PanelContainer
var inventory: Label
var menu: PanelContainer
var quality_button: Button
var fps_label: Label
var damage_flash: ColorRect
var discoveries: Dictionary = {}
var mapped_flags: Dictionary = {}
var mapped_revision: int = -1
var landmarks_dirty := true
var bellcourt_announced := false
var timer: float = 0.0
var notice_time: float = 0.0
var last_cell := Vector2i(-99, -99)
var last_reveal_radius: int = -1
var last_hp: float = 120.0
var quality_index: int = 1
var controls_hint: Label
var show_fps: bool = false
var _sample_start := 0
var _delivery_frames := 0
var _frame_ms := 0.0
var shop: PanelContainer
var shop_list: VBoxContainer
var shop_title: Label
var smith_advice: Label
var save_status: Label
var save_alert: Label
var _quit_pending: bool = false
var refuge: PanelContainer
var refuge_summary: Label
var refuge_buttons: Dictionary = {}

func configure(s: Node, w: Node, p: Node, d: Node) -> void:
	state = s
	world = w
	player = p
	director = d
	options.configure(self)
	state.progression_changed.connect(_mark_landmarks_dirty)
	state.ammunition_changed.connect(compass.invalidate)
	state.save_warning_changed.connect(_on_save_warning)
	_on_save_warning(state.save_warning)
	world.ending_requested.connect(show_end)
	director.hit_confirmed.connect(trim.hit)
	if player.has_signal("bolt_returned"):
		player.bolt_returned.connect(trim.returned)
	if player.has_signal("damage_from"):
		player.damage_from.connect(trim.hurt)
	director.boss_status.connect(_boss_status)
	if "--adventure-low-power" in OS.get_cmdline_user_args():
		_set_quality(0)
	else:
		director.set_quality_budget([8, 10, 12][quality_index])
	refresh_floor()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	trim = Trim.new()
	root.add_child(trim)
	title = _label(Vector2.ZERO,Vector2.ZERO,17)
	_place(title, Vector2(-128,10), Vector2(256,26), Control.PRESET_CENTER_TOP)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font",Trim.book())
	title.add_theme_color_override("font_color",Trim.PEARL)
	objective = _label(Vector2.ZERO, Vector2.ZERO, 13)
	_place(objective, Vector2(-196,42),Vector2(392,42), Control.PRESET_CENTER_TOP)
	objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective.add_theme_color_override("font_color",Color("f6e7cc"))
	health = _bar(Vector2.ZERO, Vector2.ZERO, Color("cc4145"))
	_place(health, Vector2(55,22), Vector2(176,11),Control.PRESET_TOP_LEFT)
	stamina = _bar(Vector2.ZERO, Vector2.ZERO, Color("3ab6a2"))
	_place(stamina, Vector2(55,36), Vector2(176,9),Control.PRESET_TOP_LEFT)
	status = _label(Vector2(58,18),Vector2(169,18),11)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	save_alert = _label(Vector2(14,71),Vector2(216,25),13)
	save_alert.add_theme_color_override("font_color",Color("ffcb8c"))
	save_alert.add_theme_stylebox_override("normal",Trim.box(Color("301420ee"),Color("db805c"),3))
	save_alert.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	save_alert.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	save_alert.hide()
	prompt = _label(Vector2.ZERO,Vector2.ZERO,16)
	_place(prompt, Vector2(-272,-125), Vector2(544,35), Control.PRESET_CENTER_BOTTOM)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt.add_theme_stylebox_override("normal",Trim.box(Trim.INK,Trim.BRASS,4))
	prompt.add_theme_color_override("font_color",Trim.PEARL)
	prompt.clip_text = true
	prompt.hide()
	notice = _label(Vector2.ZERO, Vector2.ZERO, 15)
	_place(notice, Vector2(-224,92), Vector2(448,55),Control.PRESET_CENTER_TOP)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	notice.add_theme_stylebox_override("normal",Trim.box(Color("0c0a16de"),Color("83684c"),5))
	mini = MapScript.new()
	mini.compact = true
	root.add_child(mini)
	_place(mini,Vector2(-140,15),Vector2(122,122),Control.PRESET_TOP_RIGHT)
	fps_label = _label(Vector2.ZERO,Vector2.ZERO,12)
	_place(fps_label,Vector2(-253,166),Vector2(237,46),Control.PRESET_TOP_RIGHT)
	fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fps_label.hide()
	boss_name = _label(Vector2.ZERO, Vector2.ZERO, 16)
	_place(boss_name, Vector2(-175,-81), Vector2(350,23), Control.PRESET_CENTER_BOTTOM)
	boss_name.add_theme_font_override("font",Trim.book())
	boss_name.add_theme_color_override("font_color",Trim.PEARL)
	boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_health = _bar(Vector2.ZERO, Vector2.ZERO, Color("c54058"))
	_place(boss_health,Vector2(-174,-56),Vector2(348,9),Control.PRESET_CENTER_BOTTOM)
	boss_health.hide()
	boss_name.hide()
	backdrop = ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color("080713bb")
	backdrop.hide()
	root.add_child(backdrop)
	journal = _panel(Vector2(-410, -225), Vector2(820, 450))
	var row := HBoxContainer.new()
	journal.add_child(row)
	full_map = MapScript.new()
	full_map.custom_minimum_size = Vector2(398, 380)
	var map_column := VBoxContainer.new()
	row.add_child(map_column)
	map_column.add_child(full_map)
	var legend := Label.new()
	legend.text = "▲ Refuge / lift    ■ Gate / guardian    ◆ Mechanism    ● Find"
	legend.add_theme_font_size_override("font_size", 13)
	map_column.add_child(legend)
	inventory_scroll = ScrollContainer.new()
	inventory_scroll.custom_minimum_size = Vector2(370, 410)
	inventory_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(inventory_scroll)
	inventory = Label.new()
	inventory.custom_minimum_size = Vector2(330, 0)
	inventory.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inventory.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inventory.add_theme_font_size_override("font_size", 16)
	inventory_scroll.add_child(inventory)
	journal.visible = false
	menu = _panel(Vector2(-228,-239), Vector2(456,478))
	var column := VBoxContainer.new()
	menu.add_child(column)
	column.add_theme_constant_override("separation", 5)
	var heading := Label.new()
	heading.text = "THE ELEMENTAL TOWER"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 21)
	heading.add_theme_font_override("font", Trim.book())
	heading.add_theme_color_override("font_color",Trim.GOLD)
	column.add_child(heading)
	_button(column, "Continue exploring", _toggle_pause)
	_button(column, "Save journey", _save_journey)
	options.launcher = _button(column, "Camera & controls", options.open.bind(self))
	quality_button = _button(column, "Quality: balanced (75%, 60 FPS)", _cycle_quality)
	_button(column, "Show performance (F9)", func(): show_fps = not show_fps)
	_button(column, "Save and quit", _save_and_quit)
	for entry in column.get_children():
		if entry is Button:
			entry.custom_minimum_size.y = 36.0
	var hint := Label.new()
	controls_hint = hint
	hint.add_theme_font_size_override("font_size",14)
	hint.add_theme_color_override("font_color",Trim.PARCHMENT)
	_control_legend()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(hint)
	save_status = Label.new()
	save_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	save_status.add_theme_font_size_override("font_size",14)
	column.add_child(save_status)
	menu.visible = false
	shop = _panel(Vector2(-384, -231), Vector2(768, 462))
	var shop_row := HBoxContainer.new()
	shop_row.add_theme_constant_override("separation",18)
	shop.add_child(shop_row)
	portrait = TextureRect.new()
	portrait.texture = load("res:/" + "/assets/ui/smith_v1.png")
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.custom_minimum_size = Vector2(264,396)
	shop_row.add_child(portrait)
	var shop_column := VBoxContainer.new()
	shop_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_row.add_child(shop_column)
	shop_title = Label.new()
	shop_title.add_theme_font_size_override("font_size", 19)
	shop_title.add_theme_color_override("font_color", Trim.PEARL)
	shop_title.add_theme_font_override("font",Trim.book())
	shop_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shop_column.add_child(shop_title)
	smith_advice = Label.new()
	smith_advice.custom_minimum_size = Vector2(412,47)
	smith_advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	smith_advice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	smith_advice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	smith_advice.add_theme_font_size_override("font_size",14)
	smith_advice.add_theme_color_override("font_color",Color("ecd399"))
	shop_column.add_child(smith_advice)
	var shop_scroll := ScrollContainer.new()
	shop_scroll.custom_minimum_size = Vector2(436, 276)
	shop_scroll.follow_focus = true
	shop_column.add_child(shop_scroll)
	shop_list = VBoxContainer.new()
	shop_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_scroll.add_child(shop_list)
	_button(shop_column, "Return to the labyrinth", _close_shop)
	shop.visible = false
	hearth.build(self)
	_make_end()
	damage_flash = ColorRect.new()
	damage_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	damage_flash.color = Color(0.8, 0.05, 0.03, 0)
	damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(damage_flash)

func _place(control: Control, position_value: Vector2, dimensions: Vector2, preset: int) -> void:
	control.set_anchors_and_offsets_preset(preset)
	control.offset_left = position_value.x
	control.offset_top = position_value.y
	control.offset_right = position_value.x + dimensions.x
	control.offset_bottom = position_value.y + dimensions.y

func _label(position_value: Vector2, dimensions: Vector2, font: int, bottom: bool = false) -> Label:
	var label := Label.new()
	if bottom:
		label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	label.position = position_value
	label.size = dimensions
	label.add_theme_font_size_override("font_size", font)
	label.add_theme_color_override("font_color", Color(0.93, 0.94, 0.91))
	label.add_theme_color_override("font_shadow_color",Color("000000f0"))
	label.add_theme_constant_override("shadow_offset_x",1)
	label.add_theme_constant_override("shadow_offset_y",1)
	label.add_theme_constant_override("outline_size",3)
	label.add_theme_color_override("font_outline_color",Color("0c0b16c8"))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(label)
	return label

func _bar(position_value: Vector2, dimensions: Vector2, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	bar.position = position_value
	bar.size = dimensions
	bar.show_percentage = false
	bar.add_theme_font_size_override("font_size", 1)
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.06, 0.08, 0.11, 0.9)
	bar.add_theme_stylebox_override("background", background)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	bar.add_theme_stylebox_override("fill", fill)
	root.add_child(bar)
	_place(bar, position_value, dimensions, Control.PRESET_BOTTOM_LEFT)
	return bar

func _panel(position_value: Vector2, dimensions: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.position = position_value
	panel.size = dimensions
	var background := Trim.box(Color("110f1bf9"), Trim.BRASS, 16, 2)
	background.shadow_color = Color("060609b0")
	background.shadow_size = 10
	panel.add_theme_stylebox_override("panel", background)
	root.add_child(panel)
	return panel

func _button(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	Trim.button(button)
	button.custom_minimum_size = Vector2(300, 43)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _input(event: InputEvent) -> void:
	if state == null:
		return
	var key: int = KEY_NONE
	var button: int = -1
	if event is InputEventKey and event.pressed and not event.echo:
		key = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
		controller = false
	elif event is InputEventJoypadButton and event.pressed:
		button = event.button_index
		controller = true
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.36:
		controller = true
		return
	# Showing the Windows pointer can generate motion without the player moving it.
	elif controller and event is InputEventMouseButton and event.pressed:
		controller = false
		return
	else:
		return
	if options.shown():
		if options.handle(self,key,button):
			get_viewport().set_input_as_handled()
		return
	if end_screen.visible:
		if key == KEY_ESCAPE or button in [JOY_BUTTON_B, JOY_BUTTON_START]:
			_close_end()
		else:
			return
	elif key == KEY_ESCAPE or button == JOY_BUTTON_START or (button == JOY_BUTTON_B and get_tree().paused):
		_toggle_pause()
	elif key == KEY_TAB or button == JOY_BUTTON_BACK:
		refuge.hide()
		shop.hide()
		menu.hide()
		journal.visible = not journal.visible
		get_tree().paused = journal.visible
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if journal.visible else Input.MOUSE_MODE_CAPTURED
		if journal.visible:
			inventory_scroll.scroll_vertical = 0
			timer = 0.0
	elif key == KEY_G or button == JOY_BUTTON_DPAD_DOWN:
		if menu.visible or shop.visible or refuge.visible:
			return
		if not compass.lead.is_empty():
			compass.dismiss()
			show_message("Detour ended. The trail returns to your quest." if compass.enabled else "Detour ended.")
		else:
			compass.enabled = not compass.enabled
			compass.invalidate()
			show_message("A golden trail marks the next turns on your map." if compass.enabled else "Your footsteps are your own.")
		timer = 0.0
	elif key == KEY_F5:
		_save_journey()
	elif key == KEY_F9:
		show_fps = not show_fps
	elif journal.visible and (key in [KEY_UP,KEY_DOWN,KEY_PAGEUP,KEY_PAGEDOWN] or button in [JOY_BUTTON_RIGHT_SHOULDER,JOY_BUTTON_LEFT_SHOULDER]):
		var up := key in [KEY_UP,KEY_PAGEUP] or button == JOY_BUTTON_LEFT_SHOULDER
		inventory_scroll.scroll_vertical += -125 if up else 125
	else:
		return
	get_viewport().set_input_as_handled()

func _focus_in(container: Node) -> void:
	for child in container.find_children("*","Button",true,false):
		if not child.disabled and child.is_visible_in_tree():
			child.grab_focus()
			return

func _control_legend() -> void:
	if controller:
		controls_hint.text = "Sticks move / look    L3 run    R3 jump\nRB / Y strike    LB guard    B dodge\nA use    X heal    D-pad left / right equip\nD-pad up Sight    Down trail    Back map"
	else:
		controls_hint.text = "WASD move    Shift run    C jump    Space dodge\nLeft / right mouse for light / heavy attacks\nE interact    Q guard    F heal    1–5 weapons\nR Sight    G trail    Tab map & controls    F5 save"

func _toggle_pause() -> void:
	if refuge.visible:
		_close_refuge()
		return
	if shop.visible:
		_close_shop()
		return
	if journal.visible:
		journal.visible = false
		get_tree().paused = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	menu.visible = not menu.visible
	get_tree().paused = menu.visible
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if menu.visible else Input.MOUSE_MODE_CAPTURED
	if menu.visible:
		_control_legend()
		_focus_in(menu)

func _cycle_quality() -> void:
	_set_quality((quality_index + 1) % 3)

func _set_quality(index: int) -> void:
	quality_index = clampi(index, 0, 2)
	var scale: float = [0.6, 0.75, 1.0][quality_index]
	get_viewport().scaling_3d_scale = scale
	Engine.max_fps = 45 if quality_index == 0 else 60
	director.set_quality_budget([8, 10, 12][quality_index])
	quality_button.text = ["Quality: low power (60%, 45 FPS)", "Quality: balanced (75%, 60 FPS)", "Quality: native (100%, 60 FPS)"][quality_index]

func show_message(text: String) -> void:
	notice.text = text
	notice_time = 4.4

func refresh_floor() -> void:
	if world == null:
		return
	compass.invalidate()
	trim.hurt(Vector3.ZERO)
	last_cell = Vector2i(-99, -99)
	discoveries[state.current_floor] = state.map_seen_cells(state.current_floor)
	mapped_flags = state.floor_flags(state.current_floor)
	mapped_revision = world.get_navigation_revision()
	landmarks_dirty = false
	var data: Dictionary = world.get_map_data()
	mini.map_data = data
	full_map.map_data = data
	var spec: Dictionary = world.active_spec
	title.text = str(state.current_floor + 1) + " / 5  •  " + str(spec.get("name", "Labyrinth"))

func _process(delta: float) -> void:
	if show_fps:
		var clock := Time.get_ticks_usec()
		if _sample_start == 0:
			_sample_start = clock
		else:
			_delivery_frames += 1
			if clock - _sample_start >= 500000:
				_frame_ms = float(clock - _sample_start)/(1000.0*_delivery_frames)
				_sample_start = clock
				_delivery_frames = 0
	elif _sample_start != 0:
		_sample_start = 0
		_delivery_frames = 0
		_frame_ms = 0.0
	backdrop.visible = get_tree().paused
	notice_time = maxf(0, notice_time - delta)
	notice.visible = notice_time > 0 and not get_tree().paused
	notice.modulate.a = minf(1.0,notice_time*3.0)
	damage_flash.color.a = maxf(0, damage_flash.color.a - delta * 0.9)
	timer -= delta
	if timer > 0 or state == null or player == null or world == null:
		return
	# The state signal precedes the deferred scene rebuild. Never paint old tiles into a new chart.
	if world.current_floor != state.current_floor or world.active_spec.is_empty():
		return
	timer = 0.1
	health.max_value = player.max_hp
	health.value = player.hp
	stamina.max_value = player.max_stamina
	stamina.value = player.stamina
	if player.hp < last_hp:
		damage_flash.color.a = 0.19
	last_hp = player.hp
	status.text = "%d / %d" % [ceili(player.hp),int(player.max_hp)]
	var use_text: String = player.get_interaction_prompt()
	prompt.text = (("A    " if controller else "E    ") + use_text) if not use_text.is_empty() else ""
	prompt.visible = not use_text.is_empty() and not get_tree().paused
	_update_map()
	var goal: String = _objective()
	if compass.enabled and not compass.objective.is_empty():
		goal = (compass.bearing + "    •    " if not compass.bearing.is_empty() else "") + compass.objective
	if compass.lead.is_empty() and state.current_floor in [0,2] and state.has_flag(3,"boss_defeated"):
		var sun: bool = state.current_floor == 0
		var ward: Node3D = world.get_feature("sun_roots" if sun else "moon_grate")
		if ward and ward._done() and player.global_position.distance_squared_to(ward.global_position) < 14.0*14.0:
			goal = "Use the arch at the seal to return to the entrance fire." if state.seal_road_open(state.current_floor) else ("Sun Seal won" if sun else "Moon Seal won") + "   ·   Defeat the Warden for a shortcut home."
			if notice.text in ["Sun Seal recovered.","Moon Seal recovered."]:
				notice_time = 0.0
	objective.text = goal
	objective.visible = not get_tree().paused and not boss_health.visible
	_combat_readout()
	trim.sync(self)
	fps_label.visible = show_fps
	if show_fps:
		var count: int = director.active_enemy_count()
		fps_label.text = ("%.0f FPS  •  %.1f ms/frame\n" % [1000.0/_frame_ms,_frame_ms] if _frame_ms > 0.0 else "Measuring frames…\n") + str(count) + " active enemies  •  " + str(director.projectile_count()) + " projectiles"
	if journal.visible:
		var text := "HERO LEVEL " + str(state.hero_level) + "  •  " + _xp_progress() + "\nSTR " + str(state.attribute_value("strength")) + "  DEX " + str(state.attribute_value("dexterity")) + "  FOCUS " + str(state.attribute_value("focus")) + "\nRest at a refuge to raise one attribute.\n\nARSENAL & RELICS\n\n"
		for id in ["driftwood", "sword", "bow", "staff", "spear"]:
			if state.has_item(id):
				text += id.capitalize() + " • Tier " + str(state.tool_level(id)) + (" • Ready" if state.can_equip(id) else " • Stat locked") + "\n"
				text += _requirement_text(id) + "\n"
		text += "\nUTILITIES\n"
		for id in ["buckler", "tide_charm", "ember_sigil", "gale_mantle", "aether_sight", "sun_seal", "moon_seal"]:
			if state.has_item(id):
				var tier_text: String = " • Tier " + str(state.tool_level(id)) if id in ["buckler", "tide_charm", "ember_sigil", "gale_mantle", "aether_sight"] else ""
				text += id.replace("_", " ").capitalize() + tier_text + "\n"
		if state.has_item("buckler"):
			text += "\nRaise the buckler just before a bolt hits to return it. Hold guard to soften frontal blows.\n"
		var task: String = _objective()
		if not compass.lead.is_empty():
			task = compass.objective + "\n" + ("D-pad down" if controller else "G") + "   End detour\n\nMAIN QUEST\n" + task
		text += "\nFireside tales   •   %d / 5 caches\nRest with %d flasks. Find two caches for a fourth flask and all five for a fifth. Ask about Inga at a fire.\n" % [state.caches_found(),state.flask_capacity()]
		inventory.text = "CURRENT TASK\n" + task + "\n\n" + _return_notes() + text + "\nFIELD CONTROLS\nE / A   Use    F / X   Heal    Q / LB   Guard\nLeft / right mouse or RB / Y   Attack\nSpace / B   Dodge    C / R3   Jump\nShift / L3   Sprint    1–5 / left, right   Gear\nR / D-pad up   Sight    G / D-pad down   Trail\nPgUp / PgDn or LB / RB   Scroll this page"

func map_reveal_radius() -> int:
	if not state.has_item("aether_sight"):
		return 2
	return 2 + state.tool_level("aether_sight")

func on_chart_changed() -> void:
	_mark_landmarks_dirty()
	if world.archive != null and notice.text in [world.Archive.NEED_STONE, world.Archive.NEED_SIGHT]:
		notice_time = 0.0
		notice.hide()

func _mark_landmarks_dirty() -> void:
	landmarks_dirty = true
	timer = 0.0
	compass.invalidate()

func _update_map() -> void:
	var floor_index: int = state.current_floor
	var radius: int = map_reveal_radius()
	var cell: Vector2i = world.world_to_cell(player.global_position)
	var seen: Dictionary = discoveries.get(floor_index, {})
	var refresh_tiles := last_cell == Vector2i(-99, -99)
	var revision: int = world.get_navigation_revision()
	var chart_changed: bool = revision != mapped_revision
	if landmarks_dirty:
		var flags: Dictionary = state.floor_flags(floor_index)
		chart_changed = chart_changed or flags != mapped_flags
		mapped_flags = flags
		landmarks_dirty = false
	if chart_changed:
		mapped_revision = revision
		mini.map_data = world.get_map_data()
		full_map.map_data = mini.map_data
		refresh_tiles = true
	if cell != last_cell or radius != last_reveal_radius:
		if floor_index == 0 and not bellcourt_announced and cell.distance_squared_to(world.BELLCOURT_DAIS) <= 2:
			bellcourt_announced = true
			show_message("Warden’s Bellcourt")
		var extent: int = mini.map_data.get("size", 0)
		for y in range(maxi(0, cell.y - radius), clampi(cell.y + radius + 1, 0, extent)):
			for x in range(maxi(0, cell.x - radius), clampi(cell.x + radius + 1, 0, extent)):
				var tile := Vector2i(x, y)
				if not seen.has(tile):
					seen[tile] = true
					state.record_map_cell(floor_index, tile)
					refresh_tiles = true
		discoveries[floor_index] = seen
		last_cell = cell
		last_reveal_radius = radius
	var new_route: bool = compass.update(world,state,player,cell,chart_changed,controller)
	var offset: Vector3 = (player.global_position - world.cell_to_world(cell))/world.cell_size
	for chart in [mini, full_map]:
		if new_route:
			chart.trail = compass.trail
		if refresh_tiles or new_route:
			chart.seen = seen
			chart.queue_redraw()
		chart.place_hero(cell, player.rotation.y, Vector2(offset.x,offset.z))

func _return_notes() -> String:
	var notes := PackedStringArray()
	for marker: Dictionary in full_map.map_data.get("markers", []):
		if marker.get("done") or not full_map.seen.has(marker["cell"]):
			continue
		match marker["kind"]:
			"warden_bell":
				notes.append("Bellcourt • Climb the stones and ring the bell.")
			"secret_staff", "secret_spear":
				var weapon := "staff" if marker["kind"] == "secret_staff" else "spear"
				var clue := "Remember this seal."
				if state.has_item("aether_sight") and state.can_equip(weapon):
					clue = "Return with your " + weapon + "."
				notes.append(str(marker["name"]) + " • " + clue)
	return "" if notes.is_empty() else "PLACES TO REVISIT\n" + "\n".join(notes) + "\n\n"

func _objective() -> String:
	if player != null and player.is_riding_gust:
		return "Gale Mantle • Steer with A/D or the left stick. The current carries you forward."
	var floor: int = state.current_floor
	if state.has_item("tower_heart"):
		return "Dawn returns. Every refuge remains open." if state.has_flag(4, "dawn") else "Carry the Tower Heart to the northern crown of the Unwritten Labyrinth."
	if floor == 4:
		if world.archive != null and not world.archive.lit and not world.archive.bound and world.Archive.is_air(world.world_to_cell(player.global_position)):
			return "Open Sight with D-pad up to reveal the bridges." if controller else "Open Sight with R to reveal the bridges."
		if not state.has_flag(4, "key_collected"):
			if world.archive != null and world.archive.lit:
				return "Follow the silver path to the Witness Key." if state.has_flag(4,"lost_page") else "Follow the silver path to the Witness Key. Look for a lost page to the south."
			return ("D-pad up" if controller else "R") + "  ·  Use Aether Sight at the false walls and the starry abyss."
		if not state.has_flag(4, "archive_bound") and not state.has_flag(4, "gate_open"):
			return "Bind the golden shortcut at the eastern bank with the Witness Key."
		if not state.has_flag(4, "gate_open"):
			return "Follow the north stair to the Witness Gate."
		if not state.has_flag(4, "shortcut_open"):
			return "Pull the lever beyond the gate to open the refuge postern."
		return "Hunt the Magister of Glass in the court of the broken throne."
	if state.has_flag(3, "boss_defeated"):
		var seal: int = Guide.Destination.seal_floor(state, floor)
		if seal == 4:
			return "Both seals answer. Take the rising lifts to the Unwritten Labyrinth."
		if floor != seal:
			return "Return to Earth for the Sun Seal. The staff breaks the sealed roots." if seal == 0 else "Return to Fire for the Moon Seal. The spear reaches through the grate."
		var tool := "staff" if seal == 0 else "spear"
		if not state.can_equip(tool):
			return Guide.Destination.training(state, tool)
		if seal == 0:
			return "Rest at a fire to refill the staff." if state.staff_charges == 0 else "Fire the staff at the sealed roots to uncover the Sun Seal."
		return "Strike the sealed grate with the spear to uncover the Moon Seal."
	if state.has_flag(floor, "boss_defeated"):
		return "Guardian defeated. Explore sealed branches, visit the merchant, or use the lift to continue."
	if not state.has_flag(floor, "key_collected"):
		if floor == 3:
			return "Find the Storm Key to unlock the Windglass chasm."
		if floor == 2:
			return "Find the Ember Key. Its gate guards the south bank of the forge lake."
		if floor == 1:
			return "Find the underground lake. Dive at the east landing and swim down to the key."
		if not state.has_item("sword"):
			return "Find the knight’s chest beyond the shore.  A opens chests." if controller else "Find the knight’s chest beyond the shore.  E opens chests."
		return "Find the " + str(world.active_spec.get("key","key")) + " among the roots."
	if floor == 1 and not state.has_flag(1, "lake_shortcut_open") and not state.has_flag(1, "gate_open"):
		return "Surface at the west landing. The key turns its winch and also opens the guardian’s gate."
	if not state.has_flag(floor, "gate_open"):
		return "You hold the local key. Find its sealed gate and open the deeper maze."
	if floor == 2 and not state.has_flag(floor, "bridge_lowered"):
		if state.can_fit_forge_bow():
			return "Visit the south-bank arrow rack to fit a draw aid to your Tidewood Bow."
		if not state.can_equip("bow"):
			return "Train Dexterity to 6 at a refuge to draw the Tidewood Bow."
		if state.arrows == 0:
			return "Collect spare arrows at the south-bank rack, then shoot the chain lever."
		return "From the south bank, loose an arrow at the pale circle on the eastern chain lever."
	if floor == 2 and not state.has_flag(floor, "shortcut_open"):
		return "Cross the iron bridge and turn the north-bank winch to open the dry route back."
	if floor == 2:
		return "The return postern is open. Follow the forge maze to the Bellows Wyrm."
	if floor == 3:
		if not state.has_flag(3, "wind_open"):
			return "Use the blue wind vanes to ride four gusts across the chasm. Amber vanes lead back."
		if not state.has_flag(3, "shortcut_open"):
			return "Turn the winch on the west landing to lower the return bridge."
		return "The return bridge is down. Follow the windward maze to its guardian."
	return "The deeper maze is open. Locate the return lever and defeat its elemental guardian."

func _boss_status(name_value: String, hp: float, maximum: float) -> void:
	boss_name.text = name_value
	boss_health.max_value = maximum
	boss_health.value = hp
	var in_sight: bool = maximum > 0 and hp > 0 and is_instance_valid(director.boss)
	if in_sight:
		var target: Vector3 = director.boss.global_position + Vector3(0, 1.6, 0)
		in_sight = player.global_position.distance_to(director.boss.global_position) < 18.0 and director.has_cover_clear(player.camera.global_position, target)
	boss_health.visible = in_sight
	boss_name.visible = boss_health.visible

func _on_save_warning(detail: String) -> void:
	save_alert.visible = not detail.is_empty()
	save_alert.text = "READ ONLY  ·  Pause for details" if state.is_save_read_only() else "UNSAVED  ·  Pause for details"
	save_status.text = detail if save_alert.visible else state.startup_notice

func _save_journey() -> bool:
	_update_map()
	var saved: bool = state.save_game()
	var result: String = "Journey saved." if saved else state.save_warning
	save_status.text = result
	show_message(result)
	return saved

func _save_and_quit() -> void:
	if _quit_pending or not _save_journey():
		return
	_quit_pending = true
	await state.finish_audio_for_exit()
	get_tree().quit()

func show_merchant() -> void:
	refuge.visible = false
	menu.visible = false
	journal.visible = false
	shop.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_shop()
	_focus_in(shop)

func _close_shop() -> void:
	shop.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _refresh_shop(prefer := "") -> void:
	var pick: Button
	for child in shop_list.get_children():
		shop_list.remove_child(child)
		child.queue_free()
	smith_advice.text = preload("res:/" + "/scripts/inga_forge.gd").ADVICE[state.current_floor]
	shop_title.text = "Inga’s Forge    •    " + str(state.souls) + " Embers"
	for id: String in ["driftwood", "sword", "bow", "staff", "spear", "buckler", "tide_charm", "ember_sigil", "gale_mantle", "aether_sight"]:
		if not state.has_item(id):
			continue
		var cost: int = state.upgrade_cost(id)
		var caption: String = preload("res:/" + "/scripts/inga_forge.gd").offer(state,id)
		var button: Button = _button(shop_list, caption, _buy_upgrade.bind(id))
		button.add_theme_font_size_override("font_size",15)
		button.disabled = cost <= 0 or state.souls < cost
		if not button.disabled and (id == prefer or (pick == null and not prefer.is_empty())):
			pick = button
	if is_instance_valid(pick):
		pick.grab_focus()
	elif not prefer.is_empty():
		_focus_in(shop)

func _buy_upgrade(id: String) -> void:
	if state.upgrade_tool(id):
		show_message(id.replace("_", " ").capitalize() + " improved.")
	else:
		show_message("More Embers are needed, or this tool is fully improved.")
	_refresh_shop(id)
	smith_advice.text = "Hit shows light / heavy damage. Your current attributes count toward both."

func _requirement_text(id: String) -> String:
	var requirements: Dictionary = state.weapon_requirements(id)
	var parts: PackedStringArray = []
	for attribute: String in requirements:
		parts.append(attribute.capitalize() + " " + str(requirements[attribute]))
	return "Requires " + ", ".join(parts) if not parts.is_empty() else "No attribute requirement"

func show_refuge() -> void:
	menu.visible = false
	shop.visible = false
	journal.visible = false
	refuge.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_refuge()
	_focus_in(refuge)

func _close_refuge() -> void:
	refuge.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _xp_progress() -> String:
	var cost: int = state.level_up_cost()
	return "Maximum level" if cost == 0 else "XP %d/%d" % [state.experience, cost]

func _refresh_refuge() -> void:
	hearth.refresh(self)

func _buy_level(attribute: String) -> void:
	if state.level_up(attribute):
		player.heal_to_full()
		show_message("Level " + str(state.hero_level) + " • " + attribute.capitalize() + " increased.")
	_refresh_refuge()

func _make_end() -> void:
	end_screen = _panel(Vector2(-335,-253),Vector2(670,506))
	var stack := VBoxContainer.new()
	end_screen.add_child(stack)
	seal = TextureRect.new()
	seal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	seal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	seal.custom_minimum_size.y = 175
	stack.add_child(seal)
	var heading := Label.new()
	heading.text = "The Sea Remembers"
	heading.add_theme_font_override("font",Trim.book())
	heading.add_theme_font_size_override("font_size",30)
	heading.add_theme_color_override("font_color",Trim.PEARL)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(heading)
	ending = Label.new()
	ending.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ending.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ending.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ending.add_theme_font_size_override("font_size",15)
	ending.add_theme_color_override("font_color",Trim.PARCHMENT)
	ending.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(ending)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation",12)
	stack.add_child(actions)
	_button(actions,"Keep exploring",_close_end)
	_button(actions,"See the shore again",_return_home)
	end_screen.hide()

func show_end() -> void:
	if not state.has_item("tower_heart") or not state.has_flag(4,"dawn"):
		return
	if seal.texture == null:
		seal.texture = load("res:/" + "/assets/ui/dawn_v1.png")
	var roads := 0
	var freed := 0
	for n in range(5):
		roads += int(state.has_flag(n,"shortcut_open"))
		freed += int(state.has_flag(n,"merchant_free"))
	var memory := "Your piece of driftwood flowers. Somewhere far below, a fishing boat turns for home."
	if state.has_flag(4,"lost_page"):
		memory = "By first light the ink returns to the lost page. The promise to the sea is in your own hand. At the foot of the tower, a boat waits."
	ending.text = "The Heart settles into the crown. Glass gives way to morning, and the waves carry the sound of five bells.\n\n" + memory + "\n\nFive guardians fallen    •    %d of 5 return gates open\nLevel %d    •    %d forges restored" % [roads,state.hero_level,freed]
	end_screen.show()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_focus_in(end_screen)

func _close_end() -> void:
	end_screen.hide()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _return_home() -> void:
	_close_end()
	state.return_to_shore()

func _combat_readout() -> void:
	var hit: Dictionary = {}
	if player.camera and player.is_inside_tree():
		var eye: Vector3 = player.camera.global_position
		var ray := PhysicsRayQueryParameters3D.create(eye, eye-player.camera.global_basis.z*32.0,3)
		hit = player.get_world_3d().direct_space_state.intersect_ray(ray)
	trim.target = ""
	trim.danger = ""
	var enemy: Node = hit.get("collider")
	if boss_health.visible and is_instance_valid(director.boss):
		enemy = director.boss
	if not is_instance_valid(enemy) or not enemy.is_in_group("adventure_enemy") or enemy.hp <= 0:
		return
	if not enemy.is_boss:
		trim.target = enemy.profile.get("name","")
		trim.remaining = clampf(enemy.hp/enemy.max_hp,0.0,1.0)
	if enemy.phase == enemy.Phase.WINDUP:
		var pattern: String = enemy._attack.get("pattern","")
		trim.danger = {"slam":"Ground strike   •   Back away", "charge":"Charge   •   Sidestep", "dive":"Dive   •   Sidestep", "fan":"Volley   •   Watch the gaps", "ranged":"Missile   •   Take cover", "breath":"Fire breath   •   Keep moving", "blink":"Glass step   •   Follow the flash"}.get(pattern,"Strike   •   Guard or evade")
		if pattern == "blink" and enemy._attack.has("landing") and enemy.global_position.distance_squared_to(enemy._attack.landing)>1:
			trim.danger = "Strike the blue echo on arrival" if world.archive.lit else ("D-pad up   •   Reveal the landing" if controller else "R   •   Reveal the landing")
