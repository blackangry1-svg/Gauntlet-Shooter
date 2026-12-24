class_name AdventureFeature
extends StaticBody3D

const Flame = preload("res:/" + "/scripts/ritual_flame.gd")
const Relics = preload("res:/" + "/scripts/relic_fittings.gd")
const LakeFittings = preload("res:/" + "/scripts/lake_fittings.gd")

const FireBridge = preload("res:/" + "/scripts/fire_bridge.gd")
const FireFittings = preload("res:/" + "/scripts/fire_fittings.gd")
const WindFittings = preload("res:/" + "/scripts/wind_fittings.gd")
const WindBridge = preload("res:/" + "/scripts/wind_bridge.gd")

const Forge = preload("res:/" + "/scripts/inga_forge.gd")
var smith: Forge
var fire_bridge: FireBridge
var world: Node
var data: Dictionary = {}
var visual: MeshInstance3D
var collider: CollisionShape3D
var label: Label3D

func configure(owner_world: Node, definition: Dictionary) -> void:
	world = owner_world
	data = definition.duplicate(true)
	position = data["position"]
	name = str(data["id"])
	rotation.y = float(data.get("rotation_y", 0.0))
	collision_layer = 8
	collision_mask = 0
	add_to_group("adventure_features")
	var kind: String = str(data["kind"])
	var size: Vector3 = Vector3(0.65, 0.8, 0.65)
	if kind in ["gate", "shortcut", "wind_gate", "arcane_gate", "dive_hatch"]:
		size = Vector3(2.9, 2.7, 0.36)
	elif kind in ["chest", "loot"]:
		size = Vector3(1.22,1.0,0.86)
	elif kind == "key":
		size = Vector3(0.8,1.24,0.8)
	elif kind == "merchant":
		size = Vector3(1.12,2.05,1.12)
	elif kind in ["checkpoint","lever","lift_down","lift_up","exit"]:
		size = Vector3(0.86,1.44,0.86)
	elif kind in ["secret_staff","secret_spear"]:
		size = Vector3(1.2,1.75,0.65)
	elif kind == "bridge":
		size = Vector3(2.9, 1.8, 0.32)
	elif kind == "dive_station":
		size = Vector3(1.06, 1.20, 1.06)
	elif kind == "lake_winch":
		size = Vector3(0.96, 1.5, 1.02)
	elif kind == "bridge_lever":
		size = Vector3(1.9, 1.9, 0.5)
	elif kind == "gust_vane":
		size = Vector3(1.24, 1.72, 1.16)
	elif kind in ["fire_winch", "wind_winch"]:
		size = Vector3(1.26, 1.7, 1.36)
	elif kind == "fire_quiver":
		size = Vector3(1.02, 1.48, 0.54)
	elif kind == "water_key":
		size = Vector3(0.58, 0.93, 0.58)
	elif kind == "return_bubble":
		size = Vector3(0.42, 0.68, 0.42)
	size = data.get("size", size)
	collider = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	if kind == "merchant":
		collider.position.y = 1.025-position.y
	add_child(collider)
	visual = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	if kind == "return_bubble":
		var bubble: SphereMesh = SphereMesh.new()
		bubble.radius = 0.13
		bubble.height = 0.26
		bubble.radial_segments = 8
		bubble.rings = 4
		visual.mesh = bubble
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = data.get("color", Color(0.8, 0.55, 0.16))
	material.roughness = 1.0
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	visual.material_override = material
	visual.visibility_range_end = 38.0
	add_child(visual)
	if kind == "merchant":
		smith = Forge.new()
		smith.position.y = -position.y
		smith.build()
		add_child(smith)
		visual.hide()
	elif kind in Relics.TYPES:
		visual.mesh = Relics.model(kind)
		visual.material_override = null
		visual.visibility_range_end = 0.0 if kind in ["gate","shortcut","arcane_gate"] else (85.0 if kind in ["key","witness_lock","lost_page"] else 50.0)
		if kind == "key":
			visual.position.y = 0.33
			visual.scale = Vector3.ONE * 1.29
	if kind == "checkpoint":
		Flame.kindle(visual)
	set_process(kind in ["key", "lost_page"])
	if kind in ["dive_station", "lake_winch", "water_key"]:
		visual.mesh = LakeFittings.model(kind)
		visual.material_override = null
	if kind in ["bridge_lever", "fire_winch", "fire_quiver"]:
		visual.mesh = FireFittings.model(kind)
		visual.material_override = null
		visual.visibility_range_end = 75.0
	if kind == "gust_vane":
		visual.mesh = WindFittings.vane(str(data["id"]).begins_with("gust_return_"))
		visual.material_override = null
		visual.visibility_range_end = 100.0
	elif kind == "wind_winch":
		visual.mesh = FireFittings.model("fire_winch")
		visual.material_override = null
		visual.visibility_range_end = 100.0
	if kind in ["bridge", "wind_bridge"] and data.has("span"):
		fire_bridge = WindBridge.new() if kind == "wind_bridge" else FireBridge.new()
		add_child(fire_bridge)
		fire_bridge.configure(world, float(data["width"]), float(data["span"]))
	if kind == "return_bubble":
		for i in range(2):
			var small_bubble: MeshInstance3D = MeshInstance3D.new()
			small_bubble.mesh = visual.mesh
			small_bubble.material_override = material
			small_bubble.position = Vector3(-0.10 if i == 0 else 0.10, 0.20 + float(i) * 0.16, 0.03)
			small_bubble.scale = Vector3.ONE * (0.7 if i == 0 else 0.5)
			visual.add_child(small_bubble)
	label = Label3D.new()
	label.text = str(data.get("label", kind.replace("_", " ").capitalize()))
	label.position.y = size.y * 0.5 + 0.2
	label.font_size = 28
	label.pixel_size = 0.0022
	label.modulate = Color("fff1c4")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = false
	label.visibility_range_begin = 3.2
	label.visibility_range_end = 10.5
	add_child(label)
	refresh()

func _process(delta: float) -> void:
	if visual.visible:
		visual.rotate_y(delta * 1.14)

func _within_reach(player: Node) -> bool:
	var eye: Vector3 = player.global_position + Vector3.UP * 1.52
	if "camera" in player and is_instance_valid(player.camera):
		eye = player.camera.global_position
	return eye.distance_squared_to(global_position) <= 3.85 * 3.85

func _state() -> Node:
	return world.state if is_instance_valid(world) else null

func _done() -> bool:
	var state: Node = _state()
	return state != null and state.has_flag(world.current_floor, str(data.get("flag", data["id"])))

func refresh() -> void:
	if not is_instance_valid(visual):
		return
	var kind: String = str(data["kind"])
	var done: bool = _done()
	var blocking: bool = kind in ["gate", "shortcut", "bridge", "wind_gate", "arcane_gate", "dive_hatch"]
	if kind == "arcane_gate":
		done = world.archive.lit or world.archive.bound
	if kind == "dive_hatch":
		done = false
	if fire_bridge != null:
		visual.hide()
		label.hide()
		collision_layer = 0
		fire_bridge.refresh(done)
		return
	if kind in ["gate", "shortcut", "bridge", "wind_gate", "arcane_gate"]:
		visual.visible = not done
		label.visible = not done
		collision_layer = 9 if not done else 0
	elif kind in ["secret_staff","secret_spear"]:
		var open: bool = done and _state().seal_road_open(world.current_floor)
		Flame.road(visual,kind,open)
		visual.visible = not done or open
		label.visible = visual.visible
		label.text = "Arch to the entrance" if open else str(data.label)
		label.position.y = 2.10 if open else 1.65
		collision_layer = 8 if visual.visible else 0
	elif kind in ["key", "water_key", "chest", "loot"]:
		visual.visible = not done
		label.visible = not done
		collision_layer = 8 if not done else 0
	else:
		collision_layer = 9 if blocking else 8
	if kind == "merchant":
		smith.fetters.visible = not done
		label.position.y = 2.27-position.y
		label.text = "Inga’s Forge" if done else "Inga  •  Bound in iron"
	if kind == "lost_page":
		visual.visible = world.archive.lit and not done
		collision_layer = 8 if visual.visible else 0
	if kind == "bridge_lever":
		visual.rotation.z = -0.62 if done else 0.0
	visual.visible = visual.visible and kind != "dive_hatch"
	label.visible = label.visible and kind not in ["dive_hatch", "dive_station", "return_bubble", "lake_winch", "water_key", "bridge_lever", "fire_winch", "fire_quiver", "gust_vane", "wind_winch", "arcane_gate", "lost_page", "witness_lock", "crown"]

func prompt() -> String:
	var kind: String = str(data["kind"])
	var state: Node = _state()
	if state == null:
		return ""
	if _done() and kind in ["key", "water_key", "chest", "loot", "gate", "shortcut", "bridge", "wind_gate", "lost_page"]:
		return ""
	match kind:
		"checkpoint": return str(data.label) + "   •   Heal, train and save"
		"lift_up", "lift_down", "exit": return str(data.get("label", "Use tower lift"))
		"gate": return "Open key gate" if state.has_flag(world.current_floor, "key_collected") else "Find this floor's key"
		"shortcut": return str(data.get("hint", "Return passage: find its far-side lever"))
		"warden_bell": return "The postern stands open" if _done() else "Climb the court stones and ring the bell"
		"lever": return "Pull lever: open permanent return shortcut"
		"bridge_lever": return "The chain lever is released" if _done() else "Shoot the brass-faced lever with your bow"
		"fire_winch": return "The return postern stands open" if _done() else "Turn the winch to open the dry return passage"
		"fire_quiver":
			if state.has_flag(2, "bridge_lowered"):
				return "The bridge is down"
			if state.can_fit_forge_bow():
				return "Fit a draw aid to your Tidewood Bow"
			return "Take three spare arrows" if state.arrows == 0 else "Spare arrows for an empty quiver"
		"bridge": return "Raised lava bridge: shoot its chain ring"
		"dive_station": return "Enter the lake with the Tide Charm" if state.has_item("tide_charm") else "Diving requires the Tide Charm"
		"return_bubble": return str(data.get("label", "Ride the current to shore"))
		"lake_winch":
			if _done():
				return "The west sluice stands open"
			return "Turn the Tide Key to open the return sluice" if state.has_flag(world.current_floor, "key_collected") else "The sluice winch needs the submerged Tide Key"
		"gust_vane":
			if not state.has_item("gale_mantle"):
				return "The Gale Mantle catches this current"
			return "Ride the amber return gust" if str(data["id"]).begins_with("gust_return_") else "Ride the blue gust to the next landing"
		"wind_winch": return "The return bridge is down" if _done() else "Lower the bridge back to the east bank"
		"wind_gate": return "Use Gale Mantle to still the wind" if state.has_item("gale_mantle") else "The Gale Mantle is required"
		"arcane_gate": return "Part the stacks with Aether Sight" if state.has_item("aether_sight") else "Aether Sight is required"
		"lost_page": return "Read the page the Magister tore out"
		"witness_lock":
			if _done():
				return "The King's Road is bound"
			return "Anchor the return bridge" if state.has_flag(4, "key_collected") else "Find the Witness Key on the silver path"
		"crown": return "Return the Tower Heart" if state.has_item("tower_heart") else "The Magister still holds the Heart"
		"secret_staff","secret_spear":
			if _done():
				return "Return to the entrance fire" if state.seal_road_open(world.current_floor) else ""
			if kind == "secret_spear":
				return "Strike the grate mechanism with the spear" if state.has_item("aether_sight") else "Ancient grate ward: Aether Sight reveals its seal"
			return "Burn the sealed roots with a staff shot" if state.has_item("aether_sight") else "Ancient root ward: Aether Sight reveals its seal"
		"merchant": return "Break Inga’s binding" if not state.has_flag(world.current_floor, "merchant_free") else "Visit Inga’s forge"
		"water_key": return "Recover the submerged Tide Key"
		"key": return "Take the " + str(data.label)
		"chest": return "Claim the sword and buckler"
		"loot": return "Collect supplies and Embers"
	return ""

func interact(player: Node) -> void:
	var state: Node = _state()
	if state == null:
		return
	var kind: String = str(data["kind"])
	if kind in ["secret_staff","secret_spear"] and _done():
		world.take_seal_road(player,self)
		return
	if _done() and kind in ["key", "water_key", "chest", "loot"]:
		return
	match kind:
		"warden_bell":
			if _done():
				world.notify("The Bellcourt postern stands open.")
				return
			var offset: Vector3 = player.global_position - global_position
			if offset.y < -1.24 or Vector2(offset.x, offset.z).length() > 1.7 or not player.is_on_floor():
				world.notify("Climb the three stones to reach the bell rope.")
				return
			state.souls = mini(1000000000, state.souls + 25)
			state.set_flag(world.current_floor, str(data["flag"]))
			state.play_cue("bell")
			world.notify("The Warden's bell rings. The northern postern opens. +25 Embers.")
		"checkpoint":
			var saved: bool = state.rest_at_refuge(world.current_floor, data["cell"])
			if player.has_method("heal_to_full"):
				player.heal_to_full()
			world.notify("Rested. Checkpoint saved." if saved else "Rested. Save failed. Keep this journey open and retry.")
			world.refuge_requested.emit()
		"key", "water_key":
			if kind == "water_key" and (not state.has_item("tide_charm") or not player.is_diving or player.global_position.y > global_position.y + 0.9 or not _within_reach(player)):
				world.notify("Dive with the Tide Charm and swim down to the key.")
				return
			state.set_flag(world.current_floor, "key_collected")
			if kind == "water_key":
				state.play_cue("pickup")
				world.notify("Tide Key recovered. Ride the west-bank current to the sluice winch.")
			else:
				state.play_cue("pickup")
				world.notify("Witness Key claimed. Bind the road on the eastern bank." if world.current_floor == 4 else str(data.label) + " recovered.")
		"gate":
			if state.has_flag(world.current_floor, "key_collected"):
				state.set_flag(world.current_floor, "gate_open")
			else:
				world.notify("This floor's key is still missing.")
		"lever":
			state.set_flag(world.current_floor, "shortcut_open")
			world.notify("The return shortcut remains open.")
		"fire_winch":
			if _done() or not _within_reach(player):
				return
			if not state.has_flag(2, "bridge_lowered") or not state.has_flag(2, "gate_open"):
				world.notify("Release the chain bridge from the south bank first.")
				return
			state.set_flag(2, str(data["flag"]))
			state.play_cue("bell")
			world.notify("Return postern open. The dry passage leads back to the entrance.")
		"fire_quiver":
			if not _within_reach(player) or state.has_flag(2, "bridge_lowered"):
				return
			if state.fit_forge_bow():
				world.notify("Draw aid fitted. Equip your Tidewood Bow and aim for the pale lever.")
			elif state.arrows == 0 and state.has_item("bow"):
				state.add_ammo("bow", 3)
				world.notify("Three forge arrows. Aim for the pale circle on the chain lever.")
			elif not state.can_equip("bow"):
				world.notify("The Tidewood Bow needs Dexterity 6. Train at a refuge.")
			else:
				world.notify("You have arrows. The cache supplies an empty quiver.")
		"bridge_lever", "bridge":
			world.notify("Shoot the raised chain lever with the bow. The south-bank rack holds spare arrows.")
		"dive_station":
			if not player.is_diving and _within_reach(player):
				world.begin_dive(player, data)
		"return_bubble":
			if player.is_diving and _within_reach(player):
				world.end_dive(player, data)
		"lake_winch":
			if _done() or player.is_diving or not _within_reach(player):
				return
			if not state.has_flag(world.current_floor, "key_collected"):
				world.notify("The winch needs the Tide Key from the lake bed.")
				return
			state.set_flag(world.current_floor, str(data["flag"]))
			state.play_cue("bell")
			world.notify("The west sluice opens. Follow the dry passage back to the entrance.")
		"lift_up", "lift_down", "exit":
			var target: int = int(data.get("target_floor", world.current_floor))
			if state.can_travel_to(target):
				world.travel_requested.emit(target)
			else:
				if target == 4 and state.has_flag(3,"boss_defeated"):
					if state.has_item("moon_seal"):
						world.notify("The final lift needs the Sun Seal. Burn the roots on Earth with the staff.")
					elif state.has_item("sun_seal"):
						world.notify("The final lift needs the Moon Seal. Reach through the grate on Fire with the spear.")
					else:
						world.notify("Find the Sun Seal on Earth and the Moon Seal on Fire. The lower lift is by the shrine.")
				else:
					world.notify("The guardian of this floor still holds the lift.")
		"gust_vane":
			if not _within_reach(player) or not player.has_method("start_gust_ride"):
				return
			if not state.has_item("gale_mantle"):
				world.notify("The Gale Mantle is needed to catch this gust.")
			elif not state.has_flag(3, "gate_open"):
				world.notify("Unlock the Storm Gate to reach the windways.")
			else:
				player.start_gust_ride(data["landing"], bool(data.get("opens_wind", false)))
		"wind_winch":
			if _done() or not _within_reach(player) or not player.is_on_floor() or player.is_riding_gust:
				return
			if not state.has_flag(3, "wind_open") or not state.has_flag(3, "gate_open"):
				world.notify("Ride the currents to the west landing first.")
				return
			state.set_flag(3, "shortcut_open")
			state.play_cue("bell")
			world.notify("The bridge lowers. The dry return to the east bank is open.")
		"arcane_gate":
			if not world.archive.lit and not world.archive.bound:
				world.toggle_sight(player)
		"lost_page":
			if world.archive.lit and not _done() and _within_reach(player):
				state.souls = mini(1000000000, state.souls + 120)
				state.set_flag(4, "lost_page")
				state.play_cue("pickup")
				world.notify("The lost page  ·  ‘I promised the sea I would bring you home.’  +120 Embers")
		"witness_lock":
			if _done():
				return
			if not state.has_flag(4, "key_collected") or not state.has_flag(4, "arcane_open"):
				world.notify("Walk the silver path and bring the Witness Key.")
				return
			if not _within_reach(player) or world.world_to_cell(player.global_position) != data.cell or not player.is_on_floor():
				world.notify("Stand on the eastern bank to anchor the road.")
				return
			state.set_flag(4, "archive_bound")
			state.play_cue("bell")
			world.notify("The King's Road holds. Gold leads home, the north stair leads to the gate.")
		"crown":
			if _within_reach(player) and state.has_flag(4, "boss_defeated") and state.has_item("tower_heart"):
				state.set_flag(4, "dawn")
				world.ending_requested.emit()
			else:
				world.notify("Only the Tower Heart can break the glass.")
		"wind_gate":
			var item: String = "gale_mantle"
			if state.has_item(item):
				state.set_flag(world.current_floor, str(data["flag"]))
			else:
				world.notify("You need " + item.replace("_", " ").capitalize() + ".")
		"chest":
			if state.has_method("claim_treasure"):
				state.claim_treasure(str(data.flag), data.items, 16, 0, false, false)
			else:
				for item in data.items:
					state.acquire_item(str(item))
				state.set_flag(world.current_floor, str(data.flag))
			world.notify("Sword and buckler  •  Train Strength to 6. Tap Q or LB as a bolt strikes to send it back.")
		"loot":
			if state.has_method("claim_treasure"):
				state.claim_treasure(str(data.flag), [], 0, 20, true, true)
			else:
				state.souls = mini(1000000000, state.souls + 20)
				if state.has_item("bow"):
					state.add_ammo("bow", 8)
				if state.has_item("staff"):
					state.add_ammo("staff", 3)
				state.set_flag(world.current_floor, str(data.flag))
				state.set_flag(world.current_floor, "hidden_guardian_awake")
			var caches: int = state.caches_found() if state.has_method("caches_found") else 1
			if caches == 2 or caches == 5:
				world.notify("Supplies and 20 Embers. An extra flask awaits at the next fire.")
			else:
				world.notify("20 Embers and supplies. Caches found  %d / 5" % caches)
		"merchant":
			if not state.has_flag(world.current_floor, "merchant_free"):
				state.set_flag(world.current_floor, "merchant_free")
				world.notify("Inga is free. Trade here or visit her forge at any fire on this floor.")
			elif not world.merchant_requested.get_connections().is_empty():
				world.merchant_requested.emit()
			else:
				var upgraded: bool = state.upgrade_tool(str(state.equipped_weapon))
				world.notify("Tool improved." if upgraded else "More Embers are needed, or this tool is fully improved.")
		"secret_staff", "secret_spear":
			world.notify(prompt())
	world.refresh_features()

func _release_seal(state: Node, item: String) -> void:
	if state.has_method("claim_treasure"):
		state.claim_treasure(str(data.flag), [item], 0, 0, false, true)
	else:
		state.acquire_item(item)
		state.set_flag(world.current_floor, str(data.flag))
		state.set_flag(world.current_floor, "hidden_guardian_awake")

func hit_weapon(weapon_id: String) -> void:
	var state: Node = _state()
	if state == null:
		return
	var kind: String = str(data["kind"])
	if kind == "bridge_lever":
		if _done() or weapon_id != "bow" or not state.has_item("bow") or not state.has_flag(2, "gate_open"):
			return
		state.set_flag(2, "bridge_lowered")
		world.notify("The chain gives way. Cross to the north bank and turn the return winch.")
	elif kind == "secret_staff" and weapon_id == "staff" and state.has_item("staff") and state.has_item("aether_sight") and not _done():
		_release_seal(state, "sun_seal")
		world.notify("Sun Seal recovered.")
	elif kind == "secret_spear" and weapon_id == "spear" and state.has_item("spear") and state.has_item("aether_sight") and not _done():
		_release_seal(state, "moon_seal")
		world.notify("Moon Seal recovered.")
	world.refresh_features()
