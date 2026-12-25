extends RefCounted

const Trim = preload("res:/" + "/scripts/atlas_trim.gd")
const Stories = preload("res:/" + "/scripts/fireside.gd")
var stories: Stories
var listen: Button
const PASSAGES := [
	"Salt still clings to your cloak. In the roots beyond the court, a golden seal waits for a wizard’s flame.",
	"A bell is tolling underwater. Dive from the eastern landing and follow the lights to the old sluice.",
	"An archer broke the chain once. Look for the pale brass plate high above the molten lake.",
	"Watch the blue vanes. Lean across the wind to choose where your boots will land.",
	"Light the silver script to cross the stars. A page of your own story lies south of the key."
]
const HINTS := {
	"strength":"Sword and spear",
	"dexterity":"Bow and spear",
	"focus":"Wizard’s staff"
}
var illustration: TextureRect
var heading: Label
var note: Label
var button_row: VBoxContainer
var study: Button
var travel: Button
var journey: VBoxContainer
var panel: VBoxContainer
var fire_list: VBoxContainer
var destination_count := 0

func build(hud: CanvasLayer) -> void:
	hud.refuge = hud._panel(Vector2(-388,-232), Vector2(776,464))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",18)
	hud.refuge.add_child(row)
	illustration = TextureRect.new()
	# The first rest is also a real checkpoint write. Decode the painting once
	# during scene setup, before the hero takes control.
	illustration.texture = load("res:/" + "/assets/ui/hearth_v1.png")
	illustration.custom_minimum_size = Vector2(267,401)
	illustration.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	illustration.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	row.add_child(illustration)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(right)
	heading = Label.new()
	heading.add_theme_font_override("font",Trim.book())
	heading.add_theme_font_size_override("font_size",25)
	heading.add_theme_color_override("font_color",Trim.PEARL)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right.add_child(heading)
	panel = VBoxContainer.new()
	panel.add_theme_constant_override("separation",6)
	right.add_child(panel)
	hud.refuge_summary = Label.new()
	hud.refuge_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.refuge_summary.custom_minimum_size = Vector2(432,50)
	hud.refuge_summary.add_theme_font_size_override("font_size",16)
	hud.refuge_summary.add_theme_color_override("font_color",Trim.GOLD)
	hud.refuge_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(hud.refuge_summary)
	note = Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size",15)
	note.add_theme_color_override("font_color",Trim.PARCHMENT)
	note.custom_minimum_size = Vector2(432,62)
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(note)
	button_row = VBoxContainer.new()
	panel.add_child(button_row)
	for attribute: String in ["strength","dexterity","focus"]:
		hud.refuge_buttons[attribute] = hud._button(button_row, attribute, hud._buy_level.bind(attribute))
	study = hud._button(panel,"Attune seal weapons",_study.bind(hud))
	travel = hud._button(panel,"Kindled fires",_switch_page.bind(hud,true))
	var choices := HBoxContainer.new()
	panel.add_child(choices)
	stories = Stories.new()
	listen = hud._button(choices,"Fireside tales",stories.open.bind(hud,self))
	var leave: Button = hud._button(choices,"Return to the maze",hud._close_refuge)
	for button: Button in [listen,leave]:
		button.custom_minimum_size = Vector2(200,43)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stories.hide()
	right.add_child(stories)
	journey = VBoxContainer.new()
	journey.hide()
	right.add_child(journey)
	var hint := Label.new()
	hint.text = "Travel to a fire on this floor and rest there."
	hint.add_theme_color_override("font_color",Trim.GOLD)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	journey.add_child(hint)
	fire_list = VBoxContainer.new()
	journey.add_child(fire_list)
	hud._button(journey,"Back to the fire",_switch_page.bind(hud,false))
	hud.refuge.hide()

func _switch_page(hud: CanvasLayer, show_travel: bool) -> void:
	stories.hide()
	panel.visible = not show_travel
	journey.visible = show_travel
	hud._focus_in(hud.refuge)

func refresh(hud: CanvasLayer) -> void:
	var state: Node = hud.state
	var index: int = state.current_floor
	heading.text = "The refuge"
	destination_count = 0
	for child in fire_list.get_children():
		fire_list.remove_child(child)
		child.queue_free()
	for fire in hud.world.local_fires():
		if fire.cell == state.checkpoint_cell and index == state.checkpoint_floor:
			heading.text = str(fire.label)
		elif state.fire_lit(index,fire.cell) and state.has_flag(index,"boss_defeated"):
			destination_count += 1
			hud._button(fire_list,str(fire.label),_travel.bind(hud,fire.id))
	travel.text = "Travel between kindled fires" if destination_count else ("Rest at another fire to connect it" if state.has_flag(index,"boss_defeated") else "Travel opens after the guardian falls")
	travel.disabled = destination_count == 0
	listen.text = "Tales & forge" if state.has_flag(index,"merchant_free") else "Fireside tales"
	var can_gain: bool = state.can_level_up()
	hud.refuge_summary.text = "LEVEL %d     •     %s\n%s" % [state.hero_level,hud._xp_progress(),"Rested and saved" if state.last_checkpoint_saved else "Save failed. Retry with F5."]
	note.text = PASSAGES[index]
	if can_gain:
		note.text = "Choose one attribute. All three raise your health and stamina. Each also strengthens its weapons."
	var missing: Array = state.missing_seal_training()
	study.visible = not missing.is_empty()
	button_row.visible = not study.visible
	if study.visible:
		note.text = "The tower recognizes your oath. Bind the seal weapons without changing your hard-earned attributes."
		study.text = "Attune   •   " + " and ".join(missing)
	for attribute in hud.refuge_buttons:
		var button: Button = hud.refuge_buttons[attribute]
		var value: int = state.attribute_value(attribute)
		button.text = "%s  %d%s    •    %s" % [attribute.capitalize(),value,"  →  %d" % (value+1) if can_gain else "",HINTS[attribute]]
		button.disabled = not can_gain
	_switch_page(hud,false)

func _study(hud: CanvasLayer) -> void:
	if hud.refuge.visible and hud.state.attune_seal_weapons():
		refresh(hud)
		note.text = "Your tools are ready. The staff opens the roots on Earth. The spear reaches through the Fire grate."

func _travel(hud: CanvasLayer, id: String) -> void:
	if hud.refuge.visible and hud.world.travel_by_fire(hud.player,id):
		hud._close_refuge()
		hud.refresh_floor()
		hud.timer = 0.0
