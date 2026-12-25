extends RefCounted

# Keep comfort choices independent of campaign progress and all three save books.
const Trim = preload("res:/" + "/scripts/atlas_trim.gd")
const DEFAULTS := {"mouse":100, "stick":100, "zone":18, "vertical":0, "view":80, "steady":0, "run":0}
const SPEEDS := [35,50,65,75,85,100,115,125,150,175,200]
const STEPS := {"mouse":SPEEDS, "stick":SPEEDS, "zone":[8,12,15,18,22,26,30,35],
	"vertical":[0,1], "view":[65,70,75,80,85,90,95,100], "steady":[0,1], "run":[0,1]}
const TITLES := {"mouse":"Mouse speed", "stick":"Stick speed", "zone":"Stick dead zone",
	"vertical":"Vertical look", "view":"Field of view", "steady":"Weapon sway", "run":"Sprint"}
const HELP := {
	"mouse":"Fine-tune mouse aim without changing stick speed.",
	"stick":"Set your turn speed. A light touch still gives precise aim.",
	"zone":"Raise this if the hero moves or turns on a resting stick.",
	"vertical":"Reverse up and down for both mouse and stick.",
	"view":"A wider view shows more of the room at the edges.",
	"steady":"Turn off walking sway while keeping attack animations.",
	"run":"Tap while moving to run. Stop moving or tap again to walk."
}

var values: Dictionary = DEFAULTS.duplicate()
var path := ""
var _original := ""
var _protected := false
var _dirty := false
var launcher: Button
var page: VBoxContainer
var rows := {}
var labels := {}
var tip: Label
var reset: Button
var back: Button

func configure(hud: CanvasLayer) -> void:
	path = ProjectSettings.globalize_path(hud.state.save_path).get_base_dir().path_join("tower_controls_v1.json")
	if FileAccess.file_exists(path):
		_protected = true
		var file := FileAccess.open(path,FileAccess.READ)
		if file != null:
			var size := file.get_length()
			if size > 0 and size <= 4096:
				var raw := file.get_buffer(size)
				if raw.size() == size and _decode(raw):
					_original = FileAccess.get_sha256(path)
					_protected = _original.is_empty()
			file.close()
	_apply(hud.player)

func _decode(raw: PackedByteArray) -> bool:
	var json := JSON.new()
	if json.parse(raw.get_string_from_utf8()) != OK:
		return false
	var data: Variant = json.data
	if not data is Dictionary or data.get("version") != 1 or not data.get("controls") is Dictionary:
		return false
	for id: String in DEFAULTS:
		var n: Variant = data.controls.get(id)
		if (n is int or n is float) and n >= 0 and n <= 200 and n == int(n) and int(n) in STEPS[id]:
			values[id] = int(n)
	return true

func _commit() -> bool:
	if _protected or path.is_empty():
		return false
	# A second game may have updated this file while the menu was open.
	if FileAccess.file_exists(path):
		if _original.is_empty() or FileAccess.get_sha256(path) != _original:
			return false
	elif not _original.is_empty():
		return false
	var parent := path.get_base_dir()
	if not DirAccess.dir_exists_absolute(parent) and DirAccess.make_dir_recursive_absolute(parent) != OK:
		return false
	var temp := path + "." + str(OS.get_process_id()) + ".tmp"
	var bytes := JSON.stringify({"version":1,"controls":values}).to_utf8_buffer()
	var output := FileAccess.open(temp, FileAccess.WRITE_READ)
	if output == null:
		return false
	output.store_buffer(bytes)
	output.flush()
	var ok := output.get_error() == OK and output.get_length() == bytes.size()
	if ok:
		output.seek(0)
		ok = output.get_buffer(bytes.size()) == bytes
	output.close()
	if not ok or DirAccess.rename_absolute(temp,path) != OK:
		DirAccess.remove_absolute(temp)
		return false
	_original = FileAccess.get_sha256(path)
	return not _original.is_empty()

func _apply(hero: CharacterBody3D) -> void:
	hero.mouse_sensitivity = 0.002 * float(values.mouse) / 100.0
	hero.controller_sensitivity = 2.5 * float(values.stick) / 100.0
	hero.stick_deadzone = float(values.zone) / 100.0
	hero.vertical_sign = -1.0 if values.vertical else 1.0
	hero.camera.fov = float(values.view)
	hero.steady_hands = bool(values.steady)
	hero.tap_sprint = bool(values.run)

func _caption(id: String) -> String:
	match id:
		"view": return str(values.view) + "°"
		"vertical": return "Inverted" if values.vertical else "Normal"
		"steady": return "Off" if values.steady else "On"
		"run": return "Tap" if values.run else "Hold"
	return str(values[id]) + "%"

func _paint() -> void:
	for id: String in labels:
		labels[id].text = _caption(id)

func _button(hud: CanvasLayer, title: String, action: Callable) -> Button:
	var result: Button = hud._button(page,title,action)
	result.custom_minimum_size = Vector2(282,34)
	return result

func _hint(text: String) -> void:
	tip.text = text

func _arrow(hud: CanvasLayer, row: Button, id: String, direction: int, offset: int) -> void:
	var arrow := Button.new()
	row.add_child(arrow)
	arrow.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	arrow.offset_left = offset
	arrow.offset_right = offset + 32
	arrow.offset_top = 2
	arrow.offset_bottom = -2
	arrow.flat = true
	arrow.focus_mode = Control.FOCUS_NONE
	arrow.mouse_filter = Control.MOUSE_FILTER_STOP
	arrow.text = "‹" if direction < 0 else "›"
	arrow.add_theme_font_size_override("font_size",18)
	arrow.add_theme_color_override("font_color",Trim.GOLD)
	arrow.add_theme_color_override("font_hover_color",Trim.PEARL)
	arrow.pressed.connect(_change.bind(hud,id,direction))

func _build(hud: CanvasLayer) -> void:
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation",5)
	hud.menu.add_child(page)
	var title := Label.new()
	title.text = "Camera & controls"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font",Trim.book())
	title.add_theme_font_size_override("font_size",22)
	title.add_theme_color_override("font_color",Trim.PEARL)
	page.add_child(title)
	tip = Label.new()
	for id: String in DEFAULTS:
		var row := _button(hud,"   " + TITLES[id],_change.bind(hud,id,1))
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.focus_entered.connect(_hint.bind(HELP[id]))
		rows[id] = row
		var value := Label.new()
		row.add_child(value)
		value.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
		value.offset_left = -128
		value.offset_right = -36
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		value.mouse_filter = Control.MOUSE_FILTER_IGNORE
		value.add_theme_color_override("font_color",Trim.GOLD)
		labels[id] = value
		_arrow(hud,row,id,-1,-162)
		_arrow(hud,row,id,1,-35)
	reset = _button(hud,"Restore defaults",_defaults.bind(hud))
	reset.focus_entered.connect(_hint.bind("Restore the original view, controls and sprint settings."))
	back = _button(hud,"Back to pause",close.bind(hud))
	back.focus_entered.connect(_hint.bind("Changes apply to every journey on this device."))
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size.y = 42.0
	tip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.add_theme_font_size_override("font_size",14)
	tip.add_theme_color_override("font_color",Trim.PARCHMENT)
	page.add_child(tip)

func shown() -> bool:
	return is_instance_valid(page) and page.is_visible_in_tree()

func open(hud: CanvasLayer) -> void:
	launcher.get_parent().hide()
	if not is_instance_valid(page):
		_build(hud)
	_paint()
	page.show()
	rows.mouse.grab_focus()

func _defaults(hud: CanvasLayer) -> void:
	values = DEFAULTS.duplicate()
	_dirty = true
	_apply(hud.player)
	_paint()
	_hint("Defaults restored. Choose Back to pause to save them.")

func _change(hud: CanvasLayer, id: String, delta: int) -> void:
	rows[id].grab_focus()
	var list: Array = STEPS[id]
	values[id] = list[posmod(list.find(values[id]) + delta, list.size())]
	_dirty = true
	_apply(hud.player)
	_paint()
	_hint(HELP[id])

func close(hud: CanvasLayer) -> void:
	page.hide()
	launcher.get_parent().show()
	launcher.grab_focus()
	if _dirty:
		if _commit():
			_dirty = false
			if hud.save_status.text.is_empty() or hud.save_status.text.begins_with("Controls changed"):
				hud.save_status.text = "Controls saved." if hud.state.startup_notice.is_empty() else hud.state.startup_notice
		else:
			hud.save_status.text = "Controls changed for this session only. Existing files kept."

func handle(hud: CanvasLayer, key: int, button: int) -> bool:
	if key == KEY_ESCAPE or button in [JOY_BUTTON_B,JOY_BUTTON_START,JOY_BUTTON_BACK]:
		close(hud)
		return true
	var left := key == KEY_LEFT or button == JOY_BUTTON_DPAD_LEFT
	if left or key == KEY_RIGHT or button == JOY_BUTTON_DPAD_RIGHT:
		var focus: Control = hud.get_viewport().gui_get_focus_owner()
		for id: String in rows:
			if rows[id] == focus:
				_change(hud,id,-1 if left else 1)
				return true
	return false
