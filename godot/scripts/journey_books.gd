extends CanvasLayer

signal chosen(index: int)

const Trim = preload("res:/" + "/scripts/atlas_trim.gd")
const PLACES := ["Rootbound Crown","Drowned Bellways","Ember Oathforge","Windglass Warrens","Unwritten Labyrinth"]
const ROMAN := ["I","II","III"]
const INKS := [Color("75d9c7"),Color("96bbf3"),Color("e9a369")]
var page: Control
var slots: Array[Button] = []
var leave: Button
var note: Label
var _turning := false

func _label(parent: Control, pos: Vector2, area: Vector2, line: String, px: int, ink: Color, serif := false) -> Label:
	var copy := Label.new()
	copy.text = line
	copy.position = pos
	copy.size = area
	copy.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	copy.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.add_theme_font_size_override("font_size",px)
	copy.add_theme_color_override("font_color",ink)
	copy.add_theme_color_override("font_shadow_color", Color("050311c0"))
	copy.add_theme_constant_override("shadow_offset_y",2)
	if serif:
		copy.add_theme_font_override("font",Trim.book())
	parent.add_child(copy)
	return copy

func _foil(parent: Control, x: float, y: float, width: float, height: float, ink: Color, turned := false) -> void:
	var mark := ColorRect.new()
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.color = ink
	mark.size = Vector2(width,height)
	mark.pivot_offset = mark.size*0.5
	mark.position = Vector2(x,y)-mark.pivot_offset
	if turned:
		mark.rotation = PI*0.25
	parent.add_child(mark)

func _button(pos: Vector2, area: Vector2) -> Button:
	var btn := Button.new()
	btn.position = pos
	btn.size = area
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_stylebox_override("normal",Trim.box(Color("0e0d20e6"),Color("92704b")))
	btn.add_theme_stylebox_override("hover",Trim.box(Color("30203bef"),Trim.GOLD))
	btn.add_theme_stylebox_override("focus",Trim.box(Color("efa74b22"),Color("ffdb85"),0,2))
	btn.add_theme_stylebox_override("pressed",Trim.box(Color("4f3147"),Trim.PEARL))
	btn.mouse_entered.connect(func():
		if not btn.disabled:
			btn.grab_focus()
	)
	page.add_child(btn)
	return btn

func _slot(i: int, data: Dictionary) -> Button:
	var btn := _button(Vector2(12,160+i*68),Vector2(318,59))
	var caption := "Begin a journey"
	var detail := "Saltwatch shore"
	match data.status:
		"continue":
			caption = "Continue  ·  Level " + str(data.level)
			detail = PLACES[int(data.floor)]
			if data.heart:
				detail = "Bearer of the Tower Heart"
			if data.recovered:
				detail = "Recovered  ·  " + detail
		"recovery":
			caption = "Begin a recovery book"
			detail = "Original pages preserved"
		"unavailable":
			caption = "Book unavailable"
			detail = "Check your save folder"
			btn.disabled = true
	_foil(btn,57,30,1,38,Color("795b43"))
	_foil(btn,29,9,4,4,INKS[i],true)
	_foil(btn,29,50,4,4,INKS[i],true)
	_label(btn,Vector2(4,13),Vector2(50,30),ROMAN[i],21,Trim.GOLD,true)
	var title := _label(btn,Vector2(75,5),Vector2(238,25),caption,17,Trim.PEARL,true)
	var subtitle := _label(btn,Vector2(75,29),Vector2(238,21),detail,13,Color("c7c9e5"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.accessibility_name = "Book " + ROMAN[i] + ", " + caption + ", " + detail
	btn.pressed.connect(_choose.bind(i))
	return btn

func open(state: Node) -> void:
	layer = 10
	name = "JourneyBooks"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var painting := TextureRect.new()
	painting.texture = load("res:/" + "/assets/ui/crown_v1.png")
	painting.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	painting.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	painting.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(painting)
	page = Control.new()
	add_child(page)
	page.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	page.size = Vector2(342,462)
	page.position = Vector2(39,(get_viewport().get_visible_rect().size.y-page.size.y)*0.5)
	_foil(page,93,14,112,1,Trim.GOLD)
	_foil(page,249,14,112,1,Trim.GOLD)
	for x in [157,171,185]:
		var span := 9.0 if x == 171 else 4.0
		_foil(page,x,14,span,span,Trim.GOLD,true)
	_label(page,Vector2(0,22),Vector2(342,67),"GAUNTLET",54,Trim.PEARL,true)
	_label(page,Vector2(0,83),Vector2(342,27),"E L E M E N T A L   T O W E R",16,Trim.GOLD,true)
	_label(page,Vector2(0,124),Vector2(342,25),"Choose a book",16,Color("eee4df"))
	var focusable: Array[Button] = []
	for i in 3:
		var slot := _slot(i,state.preview_book(i))
		slots.append(slot)
		if not slot.disabled:
			focusable.append(slot)
	leave = _button(Vector2(92,375),Vector2(158,36))
	leave.text = "Leave the tower"
	leave.add_theme_font_size_override("font_size",14)
	leave.add_theme_color_override("font_color",Trim.PARCHMENT)
	leave.pressed.connect(func():
		if not _turning:
			get_tree().quit()
	)
	focusable.append(leave)
	for i in focusable.size():
		var btn := focusable[i]
		btn.focus_neighbor_top = btn.get_path_to(focusable[i-1])
		btn.focus_neighbor_bottom = btn.get_path_to(focusable[(i+1)%focusable.size()])
	note = _label(page,Vector2(-10,422),Vector2(362,24),"Each book keeps a separate save.",13,Trim.PARCHMENT)
	focusable[0].grab_focus()

func _choose(index: int) -> void:
	if _turning:
		return
	_turning = true
	note.text = "Opening the book…"
	get_viewport().set_input_as_handled()
	chosen.emit(index)

func retry() -> void:
	_turning = false
	note.text = "The book could not be opened. Try another."

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not _turning:
		leave.grab_focus()
		get_viewport().set_input_as_handled()
