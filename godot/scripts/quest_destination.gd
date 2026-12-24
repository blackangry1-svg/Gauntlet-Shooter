extends RefCounted

static func seal_floor(state: Node, floor: int) -> int:
	if not state.has_item("sun_seal") and (floor < 2 or state.has_item("moon_seal")):
		return 0
	return 2 if not state.has_item("moon_seal") else 4

static func training(state: Node, weapon: String) -> String:
	if weapon in state.missing_seal_training():
		return "Attune the " + weapon + " at a fire."
	if weapon == "staff":
		return "Train Focus to 6 at a fire for the staff."
	if weapon == "spear":
		return "Train Strength to 7 and Dexterity to 6 at a fire for the spear."
	return "Train Dexterity to 6 at a fire for the bow."

static func objective_id(world: Node, state: Node, player: Node, here: Vector2i) -> String:
	var f: int = world.current_floor
	if state.has_item("tower_heart"):
		if state.has_flag(4, "dawn"):
			return "checkpoint"
		return "crown" if f == 4 else "lift_up"
	if state.has_flag(3, "boss_defeated"):
		var floor_goal := seal_floor(state,f)
		if floor_goal != f:
			return "lift_down" if floor_goal < f else "lift_up"
		if f != 4:
			var tool := "staff" if f == 0 else "spear"
			if not state.can_equip(tool) or (f == 0 and state.staff_charges == 0):
				return "nearest_fire"
			return "sun_roots" if f == 0 else "moon_grate"
	if state.has_flag(f, "boss_defeated"):
		return "ascend" if f < 4 else "crown"
	if f == 0 and not state.has_item("sword"):
		return "weapon_chest"
	if f == 1:
		if player.is_diving:
			return "far_return_bubble" if state.has_flag(1, "key_collected") else "floor_key"
		if not state.has_flag(1,"lake_shortcut_open") and not state.has_flag(1,"gate_open"):
			if here.x == 25 and here.y >= 5 and here.y <= 11:
				return "lake_winch" if state.has_flag(1,"key_collected") else "far_bank_dive"
			return "dive_station"
	if f == 4:
		if not state.has_flag(4, "key_collected"):
			if not world.archive.lit and not world.archive.bound:
				if here.x == 7 and here.y == 23:
					return "archive_screen"
				if world.Archive.ROOM.has_point(here) or state.has_flag(4,"arcane_open"):
					return "floor_key"
				return "arcane_barrier"
			return "floor_key"
		if not world.archive.bound and not state.has_flag(4,"gate_open"):
			return "witness_lock"
	if not state.has_flag(f, "key_collected"):
		return "floor_key"
	if not state.has_flag(f, "gate_open"):
		return "key_gate"
	if f == 2 and not state.has_flag(f,"bridge_lowered"):
		if not state.can_equip("bow") and not state.can_fit_forge_bow():
			return "nearest_fire"
		return "fletcher_cache" if state.arrows == 0 or state.can_fit_forge_bow() else "bridge_lever"
	if f == 3 and not state.has_flag(f,"shortcut_open"):
		if (here.x == 19 and here.y >= 4 and here.y <= 10) or (state.has_flag(3,"wind_open") and here.x < 19):
			return "return_lever"
		for i in range(1,4):
			var id := "gust_vane_" + str(i+1)
			if world.get_feature(id).data.cell == here:
				return id
		return "wind_barrier"
	if not state.has_flag(f,"shortcut_open"):
		return "return_lever"
	return "guardian"
