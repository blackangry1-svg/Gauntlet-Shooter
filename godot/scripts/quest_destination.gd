extends RefCounted

static func objective_id(world: Node, state: Node, player: Node, here: Vector2i) -> String:
	var f: int = world.current_floor
	if state.has_item("tower_heart"):
		if state.has_flag(4, "dawn"):
			return "checkpoint"
		return "crown" if f == 4 else "lift_up"
	if state.has_flag(3, "boss_defeated"):
		var floor_goal := 4
		if not state.has_item("moon_seal"):
			floor_goal = 2
		if not state.has_item("sun_seal") and (f < 2 or floor_goal == 4):
			floor_goal = 0
		if floor_goal != f:
			return "lift_down" if floor_goal < f else "lift_up"
		if f != 4:
			var tool := "staff" if f == 0 else "spear"
			if not state.can_equip(tool) or (f == 0 and state.staff_charges == 0):
				return "checkpoint"
			return "sun_roots" if f == 0 else "moon_grate"
	if state.has_flag(f, "boss_defeated"):
		return "guardian_exit" if f < 4 else "crown"
	if f == 0 and not state.has_item("sword"):
		return "weapon_chest"
	if f == 1:
		if player.is_diving:
			return "far_return_bubble" if state.has_flag(1, "key_collected") else "floor_key"
		if not state.has_flag(1,"lake_shortcut_open") and not state.has_flag(1,"gate_open"):
			if here.x <= 25 and here.distance_squared_to(Vector2i(25,7)) < 9:
				return "lake_winch" if state.has_flag(1,"key_collected") else "far_bank_dive"
			return "dive_station"
	if f == 4:
		if not state.has_flag(4, "key_collected"):
			if not world.archive.lit and not world.archive.bound:
				return "arcane_barrier" if here.x < 9 else "archive_refuge"
			return "floor_key"
		if not world.archive.bound and not state.has_flag(4,"gate_open"):
			return "witness_lock"
	if not state.has_flag(f, "key_collected"):
		return "floor_key"
	if not state.has_flag(f, "gate_open"):
		return "key_gate"
	if f == 2 and not state.has_flag(f,"bridge_lowered"):
		return "fletcher_cache" if state.arrows == 0 or not state.can_equip("bow") else "bridge_lever"
	if f == 3 and not state.has_flag(f,"shortcut_open"):
		if here.x == 19 and here.y >= 4 and here.y <= 10:
			return "return_lever"
		for i in range(1,4):
			var id := "gust_vane_" + str(i+1)
			if world.get_feature(id).data.cell == here:
				return id
		return "wind_barrier"
	if not state.has_flag(f,"shortcut_open"):
		return "return_lever"
	return "guardian"
