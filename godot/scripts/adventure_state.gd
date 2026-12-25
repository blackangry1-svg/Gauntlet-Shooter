extends Node

signal inventory_changed
signal progression_changed
signal floor_changed(index: int)
signal ammunition_changed
signal message(text: String)
signal save_warning_changed(detail: String)

const AudioSynthScript = preload("res:/" + "/scripts/audio_synth.gd")
const SCHEMA_VERSION: int = 2
const MAX_HERO_LEVEL: int = 30
const ATTRIBUTES: Array[String] = ["strength", "dexterity", "focus"]
const WEAPON_REQUIREMENTS: Dictionary = {"driftwood": {}, "sword": {"strength": 6}, "bow": {"dexterity": 6}, "staff": {"focus": 6}, "spear": {"strength": 7, "dexterity": 6}}
const BOSS_XP: Array[int] = [120, 180, 240, 300, 360]
const WEAPONS: Array[String] = ["driftwood", "sword", "bow", "staff", "spear"]
const ITEM_IDS: Array[String] = ["driftwood", "sword", "bow", "staff", "spear", "buckler", "tide_charm", "ember_sigil", "gale_mantle", "aether_sight", "sun_seal", "moon_seal", "tower_heart"]
const UPGRADEABLE: Array[String] = ["driftwood", "sword", "bow", "staff", "spear", "buckler", "tide_charm", "ember_sigil", "gale_mantle", "aether_sight"]
const MAX_ARROWS: int = 60
const MAX_CHARGES: int = 20
const WEAPON_DATA: Dictionary = {
	"driftwood": {"name": "Shore Driftwood", "damage": 18.0, "heavy_damage": 34.0, "reach": 2.25, "stamina": 10.0, "heavy_stamina": 22.0, "windup": 0.10, "heavy_windup": 0.28, "cooldown": 0.42, "heavy_cooldown": 0.78},
	"sword": {"name": "Stranded Knight's Sword", "damage": 30.0, "heavy_damage": 54.0, "reach": 2.7, "stamina": 14.0, "heavy_stamina": 30.0, "windup": 0.12, "heavy_windup": 0.32, "cooldown": 0.48, "heavy_cooldown": 0.88},
	"bow": {"name": "Tidewood Bow", "damage": 28.0, "heavy_damage": 42.0, "reach": 55.0, "stamina": 9.0, "heavy_stamina": 16.0, "speed": 32.0, "windup": 0.16, "heavy_windup": 0.36, "cooldown": 0.58, "heavy_cooldown": 0.92},
	"staff": {"name": "Ember Wizard's Staff", "damage": 42.0, "heavy_damage": 66.0, "reach": 45.0, "stamina": 12.0, "heavy_stamina": 24.0, "speed": 22.0, "windup": 0.18, "heavy_windup": 0.40, "cooldown": 0.68, "heavy_cooldown": 1.10},
	"spear": {"name": "Valkyrie's Spear", "damage": 32.0, "heavy_damage": 52.0, "reach": 4.0, "stamina": 14.0, "heavy_stamina": 26.0, "windup": 0.14, "heavy_windup": 0.34, "cooldown": 0.56, "heavy_cooldown": 0.94}
}

var current_floor: int = 0
var checkpoint_floor: int = 0
var checkpoint_cell: Vector2i = Vector2i(1, 1)
var equipped_weapon: String = "driftwood"
var arrows: int = 0
var staff_charges: int = 0
var souls: int = 0
var hero_level: int = 1
var experience: int = 0
var hero_attributes: Dictionary = {"strength": 5, "dexterity": 5, "focus": 5}
var _legacy_attunement: Dictionary = {}
var save_path: String = "user:/" + "/adventure_v1.json"
const MAX_RECOVERY_SLOTS: int = 4
const COMPATIBLE_BACKUP := ".bak.v2"
const TRIAL_PROFILES: Array[String] = ["", "water_lake_trial", "fire_lake_trial", "wind_chasm_trial", "aether_trial"]
var trial_floor: int = 0
var awaiting_book := false
var startup_notice: String = ""
var last_checkpoint_saved := true
var _save_read_only: bool = false
var save_warning := ""
var _write_problem := ""
var _ammo_clock: Timer
var _pending_ammo_path := ""
const AMMO_WINDOW := 1.5
var auto_save_enabled: bool = true
var _items: Dictionary = {"driftwood": true}
var _levels: Dictionary = {"driftwood": 1}
var _floors: Array = [{}, {}, {}, {}, {}]
var _map_rows: Array = [[], [], [], [], []]
var _cues: Dictionary = {}
var _cue_player: AudioStreamPlayer

func _ready() -> void:
	_setup_audio()
	var explicit_save := false
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--adventure-save="):
			explicit_save = true
			save_path = argument.trim_prefix("--adventure-save=")
	var arguments := OS.get_cmdline_user_args()
	for index: int in range(TRIAL_PROFILES.size() - 1, 0, -1):
		var profile_id := TRIAL_PROFILES[index]
		if "--" + profile_id.replace("_", "-") in arguments:
			trial_floor = index
			var trial_name := profile_id + "_v1.json"
			if not (save_path.contains(".codex-local") and save_path.get_file() == trial_name):
				save_path = "user:/" + "/" + trial_name
			break
	if trial_floor == 0 and get_parent() == get_tree().root and name == "Adventure":
		if "--choose-journey" in arguments or (not explicit_save and DisplayServer.get_name() != "headless"):
			awaiting_book = true
			return
	_open_journey()

# A preview uses the same schema, checksum and backup rules as play. Looking
# through the books must not create a save or apply a snapshot to the hero.
func _book_path(index: int) -> String:
	if index == 0:
		return save_path
	return save_path.get_basename() + "_book" + str(index+1) + ".json"

func _recovery_path(original: String, number: int) -> String:
	if number == 0:
		return original
	return original + ".recovery" + ("-" + str(number) if number > 1 else "")

func preview_book(index: int) -> Dictionary:
	if not awaiting_book or index < 0 or index >= 3:
		return {}
	var original := _book_path(index)
	for slot in range(MAX_RECOVERY_SLOTS + 1):
		var path := _recovery_path(original,slot)
		var diagnostic := {}
		var data := _read_profile(path, diagnostic)
		if diagnostic.has("io_error"):
			return {"status":"unavailable"}
		if not data.is_empty():
			return {"status":"continue", "level":data.hero_level, "floor":data.current_floor, "heart":data.items.has("tower_heart"), "recovered":slot>0 or diagnostic.has("backup")}
		if _empty_slot(path):
			return {"status":"new" if slot == 0 else "recovery"}
	return {"status":"unavailable"}

func select_book(index: int) -> bool:
	if not awaiting_book or preview_book(index).get("status","unavailable") == "unavailable":
		return false
	save_path = _book_path(index)
	awaiting_book = false
	_open_journey()
	return true

func _open_journey() -> void:
	var original_path: String = save_path
	var reason: String = "The previous save could not be read."
	startup_notice = ""
	_save_read_only = false
	_set_save_warning("")
	for recovery_index: int in range(MAX_RECOVERY_SLOTS + 1):
		if recovery_index > 0:
			save_path = _recovery_path(original_path,recovery_index)
			startup_notice = reason + " Original files preserved. Using " + save_path.get_file() + "."
		var diagnostic: Dictionary = {}
		if load_game(diagnostic):
			if diagnostic.has("backup") and startup_notice.is_empty():
				startup_notice = "Recovered progress from " + save_path.get_file() + str(diagnostic.backup) + "."
			return
		if diagnostic.has("io_error"):
			_save_read_only = true
			startup_notice = "Cannot access " + save_path.get_file() + ". Restore file access and relaunch to save."
			_set_save_warning(startup_notice)
			return
		if diagnostic.has("newer_schema"):
			reason = "Your save belongs to a newer game version."
		elif _empty_slot(save_path):
			if trial_floor > 0:
				_begin_elemental_trial(trial_floor)
			else:
				new_game()
			return
	_save_read_only = true
	startup_notice = "All recovery slots contain unreadable saves. Your original files are preserved. Restore a valid save and relaunch."
	_set_save_warning(startup_notice)

func _begin_elemental_trial(floor_index: int) -> void:
	var resume_autosave: bool = auto_save_enabled
	auto_save_enabled = false
	new_game()
	acquire_item("sword")
	acquire_item("buckler")
	defeat_boss(0)
	level_up("strength")
	equip_weapon("sword")
	if floor_index >= 2:
		defeat_boss(1)
		level_up("dexterity")
		equip_weapon("bow")
	if floor_index >= 3:
		defeat_boss(2)
		level_up("strength")
		equip_weapon("spear")
	if floor_index == 4:
		defeat_boss(3)
		level_up("focus")
		acquire_item("sun_seal")
		acquire_item("moon_seal")
		set_flag(0, "sun_secret")
		set_flag(2, "moon_secret")
		equip_weapon("staff")
	change_floor(floor_index)
	set_checkpoint(floor_index, Vector2i(5, 23) if floor_index == 4 else Vector2i(1, 1))
	auto_save_enabled = resume_autosave
	_changed(true)

func new_game() -> void:
	_clear_ammo_clock()
	current_floor = 0
	checkpoint_floor = 0
	checkpoint_cell = Vector2i(1, 1)
	equipped_weapon = "driftwood"
	arrows = 0
	staff_charges = 0
	souls = 0
	hero_level = 1
	experience = 0
	hero_attributes = {"strength": 5, "dexterity": 5, "focus": 5}
	_legacy_attunement = {}
	_items = {"driftwood": true}
	_levels = {"driftwood": 1}
	_floors = [{}, {}, {}, {}, {}]
	_map_rows = [[], [], [], [], []]
	_changed(true)
	floor_changed.emit(current_floor)

func has_item(id: String) -> bool:
	return bool(_items.get(id, false))

func acquire_item(id: String) -> void:
	if not id in ITEM_IDS or has_item(id):
		return
	_items[id] = true
	if id in UPGRADEABLE:
		_levels[id] = 1
	if id == "bow":
		arrows = mini(MAX_ARROWS, arrows + 18)
	elif id == "staff":
		staff_charges = mini(MAX_CHARGES, staff_charges + 6)
	_changed(true)
	play_cue("pickup")
	message.emit("Acquired " + str(weapon_def(id).get("name", id.replace("_", " ").capitalize())))

# A treasure and its one-time claim must survive or roll back together.
func claim_treasure(flag: String, items: Array, xp: int, embers: int, supplies: bool, awaken: bool) -> bool:
	if has_flag(current_floor, flag) or flag.is_empty():
		return false
	var resume := auto_save_enabled
	auto_save_enabled = false
	_floors[current_floor][flag] = true
	if awaken:
		_floors[current_floor]["hidden_guardian_awake"] = true
	experience = mini(1000000000, experience + maxi(0, xp))
	souls = mini(1000000000, souls + maxi(0, embers))
	if supplies:
		if has_item("bow"):
			arrows = mini(MAX_ARROWS, arrows + 8)
		if has_item("staff"):
			staff_charges = mini(MAX_CHARGES, staff_charges + 3)
	for id: String in items:
		acquire_item(id)
	auto_save_enabled = resume
	_changed(true)
	return true

func equip_weapon(id: String) -> bool:
	if not can_equip(id):
		return false
	if equipped_weapon != id:
		equipped_weapon = id
		_changed(true)
	return true

func cycle_weapon(direction: int) -> void:
	if direction == 0:
		return
	var start: int = WEAPONS.find(equipped_weapon)
	var step: int = 1 if direction > 0 else -1
	for offset: int in range(1, WEAPONS.size() + 1):
		var index: int = posmod(start + offset * step, WEAPONS.size())
		if can_equip(WEAPONS[index]):
			equip_weapon(WEAPONS[index])
			return

func consume_ammo(weapon: String) -> bool:
	if not has_item(weapon):
		return false
	if weapon == "bow":
		if arrows <= 0:
			return false
		arrows -= 1
	elif weapon == "staff":
		if staff_charges <= 0:
			return false
		staff_charges -= 1
	else:
		return weapon in WEAPONS
	ammunition_changed.emit()
	_queue_ammo_save()
	return true

# Do not rebuild every floor feature or rotate two files for each shot.
# The first shot starts a fixed window. Later shots do not extend it.
func _queue_ammo_save() -> void:
	if not auto_save_enabled or _pending_ammo_path == save_path:
		return
	if not is_inside_tree():
		if not save_game():
			message.emit("Ammunition could not be saved. Retry with F5.")
		return
	if _ammo_clock == null:
		_ammo_clock = Timer.new()
		_ammo_clock.one_shot = true
		_ammo_clock.process_mode = Node.PROCESS_MODE_ALWAYS
		_ammo_clock.timeout.connect(_flush_ammo)
		add_child(_ammo_clock)
	_pending_ammo_path = save_path
	_ammo_clock.start(AMMO_WINDOW)

func _clear_ammo_clock() -> void:
	_pending_ammo_path = ""
	if is_instance_valid(_ammo_clock):
		_ammo_clock.stop()

func _flush_ammo() -> void:
	var requested := _pending_ammo_path
	_clear_ammo_clock()
	if requested != "" and requested == save_path and auto_save_enabled and not save_game():
		message.emit("Ammunition could not be saved. Retry with F5.")

func _exit_tree() -> void:
	_flush_ammo()

func add_ammo(weapon: String, amount: int) -> void:
	if amount <= 0 or not has_item(weapon):
		return
	if weapon == "bow":
		arrows = mini(MAX_ARROWS, arrows + amount)
	elif weapon == "staff":
		staff_charges = mini(MAX_CHARGES, staff_charges + amount)
	else:
		return
	_changed(true)

func restock_at_checkpoint() -> void:
	_refill_ammo()
	_changed(true)

func _refill_ammo() -> void:
	if has_item("bow"):
		arrows = maxi(arrows, 10)
	if has_item("staff"):
		staff_charges = maxi(staff_charges, 4)

func tool_level(id: String) -> int:
	if not has_item(id):
		return 0
	return int(_levels.get(id, 1))

func upgrade_cost(id: String) -> int:
	if not id in UPGRADEABLE or not has_item(id) or tool_level(id) >= 3:
		return 0
	return 25 * tool_level(id)

func upgrade_tool(id: String) -> bool:
	var cost: int = upgrade_cost(id)
	if cost <= 0 or souls < cost:
		return false
	souls -= cost
	_levels[id] = tool_level(id) + 1
	_changed(true)
	message.emit(id.replace("_", " ").capitalize() + " upgraded to " + str(tool_level(id)))
	return true

func attribute_value(id: String) -> int:
	return int(hero_attributes.get(id, 0))

func level_up_cost() -> int:
	if hero_level >= MAX_HERO_LEVEL:
		return 0
	var n: int = hero_level - 1
	return 80 + 45 * n + 15 * n * n

func can_level_up() -> bool:
	return hero_level < MAX_HERO_LEVEL and experience >= level_up_cost()

func level_up(attribute: String) -> bool:
	if not attribute in ATTRIBUTES or not can_level_up():
		return false
	experience -= level_up_cost()
	hero_level += 1
	hero_attributes[attribute] = attribute_value(attribute) + 1
	_changed(true)
	return true

func weapon_requirements(id: String) -> Dictionary:
	return WEAPON_REQUIREMENTS.get(id, {}).duplicate(true)

func can_fit_forge_bow() -> bool:
	return current_floor == 2 and hero_level == MAX_HERO_LEVEL and has_flag(2, "gate_open") and not has_flag(2, "bridge_lowered") and has_item("bow") and not can_equip("bow")

func fit_forge_bow() -> bool:
	if not can_fit_forge_bow():
		return false
	# The save format stores individual weapon attunements under this historical name.
	_legacy_attunement["bow"] = true
	_changed(true)
	return true

func missing_seal_training() -> Array[String]:
	var missing: Array[String] = []
	if hero_level != MAX_HERO_LEVEL or not has_item("aether_sight") or not has_flag(3, "boss_defeated"):
		return missing
	if has_item("staff") and not has_item("sun_seal") and not can_equip("staff"):
		missing.append("staff")
	if has_item("spear") and not has_item("moon_seal") and not can_equip("spear"):
		missing.append("spear")
	return missing

func attune_seal_weapons() -> bool:
	var missing := missing_seal_training()
	if missing.is_empty():
		return false
	for id: String in missing:
		_legacy_attunement[id] = true
	_changed(true)
	return true

func can_equip(id: String) -> bool:
	if not id in WEAPONS or not has_item(id):
		return false
	if bool(_legacy_attunement.get(id, false)):
		return true
	for attribute: String in weapon_requirements(id):
		if attribute_value(attribute) < int(WEAPON_REQUIREMENTS[id][attribute]):
			return false
	return true

func get_combat_rating() -> int:
	return hero_level + clampi(tool_level(equipped_weapon) - 1, 0, 2)

func get_character_stats() -> Dictionary:
	return {"hero_level": hero_level, "experience": experience, "attributes": hero_attributes.duplicate(true), "max_hp": 120.0 + 4.0 * (hero_level - 1) + 2.0 * (attribute_value("strength") - 5), "max_stamina": 100.0 + 2.0 * (hero_level - 1) + 2.0 * (attribute_value("dexterity") - 5), "combat_rating": get_combat_rating()}

func seal_road_open(floor: int) -> bool:
	if floor not in [0,2] or not has_flag(floor,"boss_defeated") or not has_flag(floor,"keeper_fallen"):
		return false
	return has_item("sun_seal") and has_flag(0,"sun_secret") if floor == 0 else has_item("moon_seal") and has_flag(2,"moon_secret")

func caches_found() -> int:
	var total := 0
	for floor in 5:
		total += int(has_flag(floor,"supply_cache"))
	return total

func flask_capacity() -> int:
	var count := caches_found()
	return 5 if count == 5 else (4 if count >= 2 else 3)

func award_combat_reward(embers: int, xp: int, ammo_rewards: Dictionary = {}, keeper := false) -> bool:
	if keeper and (current_floor not in [0,2] or has_flag(current_floor,"keeper_fallen")):
		return false
	if embers < 0 or xp < 0:
		return false
	var previous_arrows: int = arrows
	var previous_charges: int = staff_charges
	if has_item("bow"):
		arrows = mini(MAX_ARROWS, arrows + maxi(0, int(ammo_rewards.get("bow", 0))))
	if has_item("staff"):
		staff_charges = mini(MAX_CHARGES, staff_charges + maxi(0, int(ammo_rewards.get("staff", 0))))
	var ammo_changed: bool = previous_arrows != arrows or previous_charges != staff_charges
	if embers == 0 and xp == 0 and not ammo_changed:
		return false
	souls = mini(1000000000, souls + embers)
	experience = mini(1000000000, experience + xp)
	if keeper:
		_floors[current_floor]["keeper_fallen"] = true
	_changed(ammo_changed)
	return true

func _attribute_damage_multiplier(id: String) -> float:
	var governing: float = float(attribute_value("strength"))
	if id == "bow":
		governing = float(attribute_value("dexterity"))
	elif id == "staff":
		governing = float(attribute_value("focus"))
	elif id == "spear":
		governing = 0.5 * (attribute_value("strength") + attribute_value("dexterity"))
	return 1.0 + 0.035 * maxf(0.0, governing - 5.0)

func weapon_def(id: String) -> Dictionary:
	return weapon_at_tier(id,tool_level(id))

func weapon_at_tier(id: String, tier: int) -> Dictionary:
	if not WEAPON_DATA.has(id):
		return {}
	var definition: Dictionary = WEAPON_DATA[id].duplicate(true)
	var multiplier: float = (1.0 + 0.25 * maxi(0, tier - 1)) * _attribute_damage_multiplier(id)
	definition["damage"] = float(definition["damage"]) * multiplier
	definition["heavy_damage"] = float(definition["heavy_damage"]) * multiplier
	definition["level"] = tier
	return definition

func has_flag(floor: int, id: String) -> bool:
	return floor >= 0 and floor < 5 and bool(_floors[floor].get(id, false))

func set_flag(floor: int, id: String, value: bool = true) -> void:
	if floor < 0 or floor >= 5 or id.is_empty() or has_flag(floor, id) == value:
		return
	_floors[floor][id] = value
	_changed(false)

func floor_flags(floor: int) -> Dictionary:
	if floor < 0 or floor >= 5:
		return {}
	return _floors[floor].duplicate(true)

func can_travel_to(floor: int) -> bool:
	if floor < 0 or floor >= 5:
		return false
	if floor == 0:
		return true
	if not has_flag(floor - 1, "boss_defeated"):
		return false
	return floor != 4 or (has_item("sun_seal") and has_item("moon_seal"))

func change_floor(floor: int) -> bool:
	if not can_travel_to(floor):
		message.emit("The tower's next passage remains sealed.")
		return false
	if current_floor != floor:
		current_floor = floor
		_changed(false)
		floor_changed.emit(floor)
	return true

func set_checkpoint(floor: int, cell: Vector2i) -> void:
	if _place_checkpoint(floor, cell):
		_changed(false)

func _place_checkpoint(floor: int, cell: Vector2i) -> bool:
	if not can_travel_to(floor) or cell.x < 0 or cell.y < 0 or cell.x >= 31 or cell.y >= 31:
		return false
	checkpoint_floor = floor
	checkpoint_cell = cell
	return true

func fire_lit(floor: int, cell: Vector2i) -> bool:
	return (floor == checkpoint_floor and cell == checkpoint_cell) or has_flag(floor, "hearth_%d_%d" % [cell.x, cell.y])

func rest_at_refuge(floor: int, cell: Vector2i) -> bool:
	last_checkpoint_saved = false
	if _place_checkpoint(floor, cell):
		_floors[floor]["hearth_%d_%d" % [cell.x, cell.y]] = true
		_refill_ammo()
		last_checkpoint_saved = save_game()
		inventory_changed.emit()
		progression_changed.emit()
	return last_checkpoint_saved

func return_to_shore() -> bool:
	if not has_item("tower_heart") or not has_flag(4,"dawn") or current_floor != 4:
		return false
	_place_checkpoint(0, Vector2i(1,1))
	_refill_ammo()
	return change_floor(0)

func defeat_boss(floor: int) -> void:
	if floor < 0 or floor >= 5 or has_flag(floor, "boss_defeated"):
		return
	_floors[floor]["boss_defeated"] = true
	var rewards: Array = [["bow", "tide_charm"], ["staff", "ember_sigil"], ["spear", "gale_mantle"], ["aether_sight"], ["tower_heart"]]
	var resume_autosave: bool = auto_save_enabled
	auto_save_enabled = false
	for id: String in rewards[floor]:
		acquire_item(id)
	auto_save_enabled = resume_autosave
	souls = mini(1000000000, souls + 80 + floor * 30)
	experience = mini(1000000000, experience + BOSS_XP[floor])
	_changed(true)
	message.emit("Guardian defeated. The tower remembers your victory.")

func record_map_cell(floor_index: int, cell: Vector2i) -> void:
	if floor_index < 0 or floor_index >= _map_rows.size() or not Rect2i(0, 0, 31, 31).has_point(cell):
		return
	var rows: Array = _map_rows[floor_index]
	if rows.is_empty():
		rows.resize(31)
		rows.fill(0)
	rows[cell.y] = int(rows[cell.y]) | (1 << cell.x)

func map_seen_cells(floor_index: int) -> Dictionary:
	var cells: Dictionary = {}
	if floor_index < 0 or floor_index >= _map_rows.size():
		return cells
	var rows: Array = _map_rows[floor_index]
	for y: int in range(rows.size()):
		var bits: int = int(rows[y])
		if bits == 0:
			continue
		for x: int in range(31):
			if bits & (1 << x):
				cells[Vector2i(x, y)] = true
	return cells

func export_snapshot() -> Dictionary:
	return {"schema_version": SCHEMA_VERSION, "current_floor": current_floor, "checkpoint_floor": checkpoint_floor, "checkpoint_cell": [checkpoint_cell.x, checkpoint_cell.y], "equipped_weapon": equipped_weapon, "arrows": arrows, "staff_charges": staff_charges, "souls": souls, "hero_level": hero_level, "experience": experience, "hero_attributes": hero_attributes.duplicate(true), "legacy_attunement": _legacy_attunement.duplicate(true), "items": _items.duplicate(true), "levels": _levels.duplicate(true), "floors": _floors.duplicate(true), "map_rows": _map_rows.duplicate(true)}

func _valid_integer(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) == float(int(value)) and int(value) >= low and int(value) <= high

func _normalize_snapshot(data: Dictionary) -> Dictionary:
	if not _valid_integer(data.get("schema_version"), 1, SCHEMA_VERSION):
		return {}
	for field: String in ["current_floor", "checkpoint_floor"]:
		if not _valid_integer(data.get(field), 0, 4):
			return {}
	if not _valid_integer(data.get("arrows"), 0, MAX_ARROWS) or not _valid_integer(data.get("staff_charges"), 0, MAX_CHARGES) or not _valid_integer(data.get("souls"), 0, 1000000000):
		return {}
	if not data.get("items") is Dictionary or not data.get("levels") is Dictionary or not data.get("floors") is Array or not data.get("checkpoint_cell") is Array:
		return {}
	var items: Dictionary = data["items"]
	var levels: Dictionary = data["levels"]
	var floors: Array = data["floors"]
	var cell: Array = data["checkpoint_cell"]
	if floors.size() != 5 or cell.size() != 2 or not _valid_integer(cell[0], 0, 30) or not _valid_integer(cell[1], 0, 30):
		return {}
	if not bool(items.get("driftwood", false)) or not data.get("equipped_weapon") is String:
		return {}
	var weapon: String = data["equipped_weapon"]
	if not weapon in WEAPONS or not bool(items.get(weapon, false)):
		return {}
	for id: Variant in items:
		if not id is String or not id in ITEM_IDS or not items[id] is bool or not items[id]:
			return {}
	for id: Variant in levels:
		if not id is String or not id in UPGRADEABLE or not bool(items.get(id, false)) or not _valid_integer(levels[id], 1, 3):
			return {}
	for floor: Variant in floors:
		if not floor is Dictionary:
			return {}
		for flag: Variant in floor:
			if not flag is String or not floor[flag] is bool:
				return {}
	for field: String in ["current_floor", "checkpoint_floor"]:
		var index: int = int(data[field])
		if index > 0 and not bool(floors[index - 1].get("boss_defeated", false)):
			return {}
		if index == 4 and not (bool(items.get("sun_seal", false)) and bool(items.get("moon_seal", false))):
			return {}
	if (int(data["arrows"]) > 0 and not bool(items.get("bow", false))) or (int(data["staff_charges"]) > 0 and not bool(items.get("staff", false))):
		return {}
	var normalized: Dictionary = data.duplicate(true)
	var map_rows: Variant = data.get("map_rows", [[], [], [], [], []])
	if not map_rows is Array or map_rows.size() != 5:
		return {}
	normalized["map_rows"] = [[], [], [], [], []]
	for floor_index: int in range(5):
		var rows: Variant = map_rows[floor_index]
		if not rows is Array or (not rows.is_empty() and rows.size() != 31):
			return {}
		for mask: Variant in rows:
			if not _valid_integer(mask, 0, 2147483647):
				return {}
			normalized["map_rows"][floor_index].append(int(mask))
	normalized["schema_version"] = SCHEMA_VERSION
	for field: String in ["current_floor", "checkpoint_floor", "arrows", "staff_charges", "souls"]:
		normalized[field] = int(data[field])
	normalized["checkpoint_cell"] = [int(cell[0]), int(cell[1])]
	normalized["levels"] = {}
	for id: String in levels:
		normalized["levels"][id] = int(levels[id])
	if int(data["schema_version"]) == 1:
		normalized["hero_level"] = 1
		normalized["experience"] = 0
		normalized["hero_attributes"] = {"strength": 5, "dexterity": 5, "focus": 5}
		var attunement: Dictionary = {}
		for id: String in WEAPONS:
			if bool(items.get(id, false)):
				attunement[id] = true
		normalized["legacy_attunement"] = attunement
	else:
		if not _valid_integer(data.get("hero_level"), 1, MAX_HERO_LEVEL) or not _valid_integer(data.get("experience"), 0, 1000000000):
			return {}
		if not data.get("hero_attributes") is Dictionary or not data.get("legacy_attunement") is Dictionary:
			return {}
		normalized["hero_level"] = int(data["hero_level"])
		normalized["experience"] = int(data["experience"])
		normalized["hero_attributes"] = {}
		var attributes: Dictionary = data["hero_attributes"]
		if attributes.size() != ATTRIBUTES.size():
			return {}
		var points: int = 0
		for attribute: String in ATTRIBUTES:
			if not _valid_integer(attributes.get(attribute), 5, 5 + MAX_HERO_LEVEL - 1):
				return {}
			points += int(attributes[attribute]) - 5
			normalized["hero_attributes"][attribute] = int(attributes[attribute])
		if points != int(data["hero_level"]) - 1:
			return {}
		var attunement: Dictionary = data["legacy_attunement"]
		for id: Variant in attunement:
			if not id is String or not id in WEAPONS or not bool(items.get(id, false)) or not attunement[id] is bool or not attunement[id]:
				return {}
		if not bool(attunement.get(weapon, false)):
			for attribute: String in WEAPON_REQUIREMENTS[weapon]:
				if int(attributes[attribute]) < int(WEAPON_REQUIREMENTS[weapon][attribute]):
					return {}
	return normalized

func restore_snapshot(data: Dictionary) -> bool:
	var valid: Dictionary = _normalize_snapshot(data)
	if valid.is_empty():
		return false
	_apply_normalized_snapshot(valid)
	return true

func _apply_normalized_snapshot(valid: Dictionary) -> void:
	_clear_ammo_clock()
	current_floor = int(valid["current_floor"])
	checkpoint_floor = int(valid["checkpoint_floor"])
	var cell: Array = valid["checkpoint_cell"]
	checkpoint_cell = Vector2i(int(cell[0]), int(cell[1]))
	equipped_weapon = str(valid["equipped_weapon"])
	arrows = int(valid["arrows"])
	staff_charges = int(valid["staff_charges"])
	souls = int(valid["souls"])
	hero_level = int(valid["hero_level"])
	experience = int(valid["experience"])
	hero_attributes = valid["hero_attributes"].duplicate(true)
	_legacy_attunement = valid["legacy_attunement"].duplicate(true)
	_items = valid["items"].duplicate(true)
	_levels = valid["levels"].duplicate(true)
	_floors = valid["floors"]
	_map_rows = valid["map_rows"]
	inventory_changed.emit()
	progression_changed.emit()

func _decode_save(path: String, diagnostic: Dictionary = {}) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		var open_error := FileAccess.get_open_error()
		if open_error != ERR_FILE_NOT_FOUND or DirAccess.dir_exists_absolute(path):
			diagnostic["io_error"] = open_error
		return {}
	var size: int = file.get_length()
	var bytes := file.get_buffer(size)
	var read_error := file.get_error()
	file.close()
	if bytes.size() != size or (read_error != OK and read_error != ERR_FILE_EOF):
		diagnostic["io_error"] = read_error
		return {}
	return _decode_envelope(bytes, diagnostic)

func _decode_envelope(bytes: PackedByteArray, diagnostic: Dictionary = {}) -> Dictionary:
	var decoder: JSON = JSON.new()
	if decoder.parse(bytes.get_string_from_utf8()) != OK:
		return {}
	var parsed: Variant = decoder.data
	if parsed is Dictionary and _valid_integer(parsed.get("schema"), SCHEMA_VERSION + 1, 2147483647):
		diagnostic["newer_schema"] = int(parsed["schema"])
		return {}
	if not parsed is Dictionary or not _valid_integer(parsed.get("schema"), 1, SCHEMA_VERSION) or not parsed.get("payload") is String:
		return {}
	var payload: String = parsed["payload"]
	if payload.sha256_text() != str(parsed.get("sha256", "")):
		return {}
	if decoder.parse(payload) != OK:
		return {}
	var data: Variant = decoder.data
	if not data is Dictionary or data.get("schema_version") != parsed["schema"]:
		return {}
	return _normalize_snapshot(data)

func is_save_read_only() -> bool:
	return _save_read_only

func _set_save_warning(detail: String) -> void:
	if detail == save_warning:
		return
	save_warning = detail
	save_warning_changed.emit(detail)

func save_game() -> bool:
	if awaiting_book or _save_read_only:
		return false
	_write_problem = ""
	var saved := _write_snapshot()
	if not saved and _write_problem.is_empty():
		_write_problem = "Save failed. Check space and file access, then retry."
	_set_save_warning(_write_problem)
	return saved

func _write_snapshot() -> bool:
	if save_path.is_empty():
		return false
	var absolute_path: String = ProjectSettings.globalize_path(save_path)
	var parent := absolute_path.get_base_dir()
	if not DirAccess.dir_exists_absolute(parent) and DirAccess.make_dir_recursive_absolute(parent) != OK:
		return false
	var temporary: String = absolute_path + ".tmp"
	var backup := ""
	var payload: String = JSON.stringify(export_snapshot(), "", true)
	var file: FileAccess = FileAccess.open(temporary, FileAccess.WRITE_READ)
	if file == null:
		message.emit("Unable to save adventure progress.")
		return false
	var expected := JSON.stringify({"schema": SCHEMA_VERSION, "payload": payload, "sha256": payload.sha256_text()}).to_utf8_buffer()
	file.store_buffer(expected)
	file.flush()
	# Check the flushed bytes before touching either recoverable file.
	var verified := file.get_error() == OK and file.get_position() == expected.size() and file.get_length() == expected.size()
	if verified:
		file.seek(0)
		var stored := file.get_buffer(expected.size())
		var status := file.get_error()
		verified = (status == OK or status == ERR_FILE_EOF) and stored == expected and not _decode_envelope(stored).is_empty()
	file.close()
	if not verified:
		DirAccess.remove_absolute(temporary)
		return false
	var rotated: bool = false
	if FileAccess.file_exists(absolute_path):
		var diagnostic: Dictionary = {}
		var previous: Dictionary = _decode_save(absolute_path, diagnostic)
		if not diagnostic.is_empty():
			if diagnostic.has("newer_schema"):
				_write_problem = "Save failed. A newer version owns this book. Its files are safe."
			DirAccess.remove_absolute(temporary)
			return false
		if not previous.is_empty():
			backup = _rotation_target(absolute_path)
			if backup.is_empty():
				DirAccess.remove_absolute(temporary)
				return false
			if FileAccess.file_exists(backup) and DirAccess.remove_absolute(backup) != OK:
				DirAccess.remove_absolute(temporary)
				return false
			if DirAccess.rename_absolute(absolute_path, backup) != OK:
				DirAccess.remove_absolute(temporary)
				return false
			rotated = true
		elif DirAccess.remove_absolute(absolute_path) != OK:
			DirAccess.remove_absolute(temporary)
			return false
	if DirAccess.rename_absolute(temporary, absolute_path) != OK:
		if rotated:
			DirAccess.rename_absolute(backup, absolute_path)
		DirAccess.remove_absolute(temporary)
		return false
	_clear_ammo_clock()
	return true

# A preview and the live game must recover exactly the same hero.
func _read_profile(path: String, diagnostic: Dictionary) -> Dictionary:
	diagnostic.clear()
	var primary := _decode_save(path, diagnostic)
	# Never downgrade a newer primary or bypass an access failure.
	if not primary.is_empty() or not diagnostic.is_empty():
		return primary
	for suffix: String in [".bak", COMPATIBLE_BACKUP]:
		var problem := {}
		var backup := _decode_save(path + suffix, problem)
		if problem.has("io_error"):
			diagnostic.merge(problem, true)
			return {}
		if not backup.is_empty():
			diagnostic.clear()
			diagnostic["backup"] = suffix
			return backup
		diagnostic.merge(problem, true)
	return {}

func _empty_slot(path: String) -> bool:
	return not FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".bak") and not FileAccess.file_exists(path + COMPATIBLE_BACKUP)

# A backup can be newer than the primary after a manual restore or cloud sync.
# Rotate only into a vacant or recognized slot. Never remove an unknown backup.
func _rotation_target(path: String) -> String:
	for suffix: String in [".bak", COMPATIBLE_BACKUP]:
		var target := path + suffix
		var diagnostic := {}
		var data := _decode_save(target, diagnostic)
		if diagnostic.has("io_error"):
			_write_problem = "Save failed. Restore backup file access, then retry."
			return ""
		if not data.is_empty() or not FileAccess.file_exists(target):
			return target
	_write_problem = "Save failed. The backups are protected. Keep this session open."
	return ""

func load_game(diagnostic: Dictionary = {}) -> bool:
	var data := _read_profile(save_path, diagnostic)
	if data.is_empty():
		return false
	_apply_normalized_snapshot(data)
	if diagnostic.has("backup"):
		message.emit("Recovered adventure progress from the backup save.")
	return true

func _changed(inventory: bool) -> void:
	if inventory:
		inventory_changed.emit()
	progression_changed.emit()
	if auto_save_enabled and not save_game():
		message.emit("Progress could not be saved. Keep this session open until saving is restored.")

func _setup_audio() -> void:
	if _cue_player != null:
		return
	var synth: Node = AudioSynthScript.new()
	_cues = {"swing": synth._build_swing_wav(), "hurt": synth._build_impact_wav(), "guard": synth._build_block_wav(), "spell": synth._build_spell_wav()}
	_cues["pickup"] = _cues["spell"]
	synth.free()
	_cue_player = AudioStreamPlayer.new()
	_cue_player.max_polyphony = 3
	add_child(_cue_player)

func play_cue(id: String) -> void:
	if _cue_player == null or not is_inside_tree():
		return
	if id == "bell":
		_ring_bell()
		return
	if not _cues.has(id):
		return
	_cue_player.stream = _cues[id]
	_cue_player.volume_db = -15.0 if id in ["pickup", "spell"] else -12.0
	_cue_player.pitch_scale = 1.45 if id == "pickup" else 1.0
	_cue_player.play()

func _ring_bell() -> void:
	if not _cues.has("bell"):
		var synth: Node = AudioSynthScript.new()
		_cues["bell"] = synth._build_bell_wav()
		synth.free()
	var resonance := AudioStreamPlayer.new()
	resonance.name = "BellcourtResonance"
	resonance.stream = _cues["bell"]
	resonance.volume_db = -10.0
	add_child(resonance)
	resonance.finished.connect(resonance.queue_free, CONNECT_ONE_SHOT)
	resonance.play()

func finish_audio_for_exit() -> void:
	var voices: Array[AudioStreamPlayer] = []
	for child in get_children():
		if child is AudioStreamPlayer and child.has_stream_playback():
			var voice: AudioStreamPlayer = child
			# The pause menu suspends these voices. Finish the tail so the mixer releases playback.
			voice.process_mode = Node.PROCESS_MODE_ALWAYS
			voice.stream_paused = false
			voice.seek(maxf(0.0, voice.stream.get_length() - 0.03))
			voices.append(voice)
	var deadline: int = Time.get_ticks_msec() + 350
	while not voices.is_empty() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		for i in range(voices.size() - 1, -1, -1):
			if not is_instance_valid(voices[i]) or not voices[i].playing:
				voices.remove_at(i)
