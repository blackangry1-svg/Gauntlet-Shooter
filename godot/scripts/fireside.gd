extends VBoxContainer

const Guide = preload("res:/" + "/scripts/adventure_route.gd")
const Trim = preload("res:/" + "/scripts/atlas_trim.gd")
const TALES := [
	"Someone carved a smith’s mark in the oak. Below it, in a child’s hand, one word. Inga.",
	"The ferryman’s last passenger left a satchel behind. No one saw him go ashore.",
	"“I made a hammer for the Wyrm,” the smith wrote. “Should have made a longer handle.”",
	"A climber’s pack turned up without its owner. The buckles are still warm.",
	"One leaf is missing from the book of your life. The Magister keeps it by the silver road."
]
const TITLES := {
	"merchant":"Free Inga   ·   Unlock the forge",
	"supply_cache":"The missing satchel",
	"warden_bell":"Ring the Warden’s bell",
	"lost_page":"Recover the lost page"
}
var choices := {}

func _note(line: String, ink: Color) -> void:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 420
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color",ink)
	label.add_theme_font_size_override("font_size",15)
	label.text = line
	add_child(label)

func open(hud: CanvasLayer, book: RefCounted) -> void:
	if not hud.refuge.visible:
		return
	for control in get_children():
		remove_child(control)
		control.queue_free()
	choices.clear()
	book.panel.hide()
	book.journey.hide()
	show()
	var f: int = hud.world.current_floor
	var state: Node = hud.state
	var home: Vector2i = hud.world.world_to_cell(hud.player.global_position)
	var survey := Guide.new()
	# Do one flood while the game is paused, with the ordinary land permissions.
	survey._solve(hud.world,false,[home])
	add_theme_constant_override("separation",9)
	_note(TALES[f],Trim.PARCHMENT)
	var count: int = state.caches_found()
	var next := "All five found. Five flasks at every rest." if count == 5 else ("Two caches unlock a fourth flask." if count < 2 else "All five unlock a fifth flask.")
	_note("Caches  %d / 5    •    %s" % [count,next],Trim.GOLD)
	if state.has_flag(f,"merchant_free"):
		choices["forge"] = hud._button(self,"Visit Inga’s forge   ·   %d Embers" % state.souls,_trade.bind(hud))
	for id: String in Guide.LEADS:
		var place: Node = hud.world.get_feature(id)
		if not is_instance_valid(place) or place._done():
			continue
		var cost := int(survey._distance.get(Guide.destination_cell(place),-1))
		var suffix := "   ·   %d m" % int(cost*float(hud.world.cell_size)) if cost >= 0 else "   ·   Path sealed"
		if cost < 0 and f == 4 and not hud.world.archive.lit:
			suffix = "   ·   Open Sight"
		var choice: Button = hud._button(self,TITLES[id]+suffix,_follow.bind(hud,id))
		choice.add_theme_font_size_override("font_size",15)
		choice.disabled = cost < 0
		choices[id] = choice
	if choices.is_empty():
		_note("No new tales at this fire.",Trim.PEARL)
	else:
		var cancel := "D-pad down" if hud.controller else "G"
		_note("Choose a tale to mark its turns on the map.\n"+cancel+" ends a detour. The main quest waits.",Trim.PARCHMENT)
	hud._button(self,"Back to the fire",book._switch_page.bind(hud,false))
	hud._focus_in(hud.refuge)

func _follow(hud: CanvasLayer, id: String) -> void:
	if not hud.refuge.visible or not visible or not hud.compass.follow(hud.world,id):
		return
	hud._close_refuge()
	hud.show_message("Follow the gold trail. " + ("D-pad down" if hud.controller else "G") + " ends the detour.")
	hud.timer = 0.0

func _trade(hud: CanvasLayer) -> void:
	if hud.refuge.visible and visible and hud.state.has_flag(hud.world.current_floor,"merchant_free"):
		hud.show_merchant()
