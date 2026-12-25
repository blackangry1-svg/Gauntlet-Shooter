extends SceneTree

const StateScript = preload("res:/" + "/scripts/adventure_state.gd")
const PlayerScript = preload("res:/" + "/scripts/adventure_player.gd")
const FIXTURE_PATH: String = "res:/" + "/tests/fixtures/adventure_schema1_owned.json"
const FIXTURE_SHA: String = "7e50717de7925b16fcb562432939dd554de6c2436a4f6da4fb3b61893b89c94b"
var passed: int = 0
var failed: int = 0
var isolated_path: String

func _initialize() -> void:
	isolated_path = ProjectSettings.globalize_path("res:/" + "/../.codex-local/validation/earth-width/progression.json")
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--test-save="):
			isolated_path = argument.trim_prefix("--test-save=")
	call_deferred("_run")

func _check(label: String, condition: bool) -> void:
	if condition:
		passed += 1
		print("PASS: " + label)
	else:
		failed += 1
		push_error("FAIL: " + label)

func _new_state() -> Node:
	var state: Node = StateScript.new()
	state.auto_save_enabled = false
	state.new_game()
	return state

func _write_file(path: String, bytes: PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()

func _test_levels_and_equipment() -> void:
	var state: Node = _new_state()
	_check("new hero begins level one with no invented XP", state.hero_level == 1 and state.experience == 0 and state.hero_attributes == {"strength": 5, "dexterity": 5, "focus": 5})
	_check("base capacities and unrestricted driftwood survive progression introduction", state.get_character_stats()["max_hp"] == 120.0 and state.get_character_stats()["max_stamina"] == 100.0 and state.can_equip("driftwood"))
	for id: String in ["sword", "bow", "staff", "spear"]:
		state.acquire_item(id)
		_check("owned " + id + " is stat locked at level one", not state.can_equip(id) and not state.equip_weapon(id))
	state.cycle_weapon(1)
	state.cycle_weapon(-1)
	_check("both cycle directions skip locked owned equipment", state.equipped_weapon == "driftwood")
	var before: Dictionary = state.export_snapshot()
	_check("invalid allocation and negative combat reward are transactional", not state.level_up("luck") and not state.level_up("strength") and not state.award_combat_reward(-1, 40) and not state.award_combat_reward(1, -40) and state.export_snapshot() == before)
	_check("combat reward separates XP and Embers without automatic levels", state.award_combat_reward(12, 80) and state.experience == 80 and state.souls == 12 and state.hero_level == 1 and state.can_level_up())
	_check("first selected strength level consumes exact XP and unlocks sword only", state.level_up("strength") and state.hero_level == 2 and state.experience == 0 and state.attribute_value("strength") == 6 and state.can_equip("sword") and not state.can_equip("bow"))
	_check("next refuge price rises to140 without spending Embers", state.level_up_cost() == 140 and state.souls == 12)
	state.award_combat_reward(0, 140)
	_check("dexterity allocation unlocks owned bow and raises bounded capacities", state.level_up("dexterity") and state.can_equip("bow") and state.get_character_stats()["max_hp"] == 130.0 and state.get_character_stats()["max_stamina"] == 106.0)
	state.award_combat_reward(0, 230)
	_check("focus allocation opens staff while spear still needs strength", state.level_up("focus") and state.can_equip("staff") and not state.can_equip("spear") and state.level_up_cost() == 350)
	state.award_combat_reward(0, 350)
	_check("second strength point meets both spear requirements", state.level_up("strength") and state.can_equip("spear") and state.weapon_requirements("spear") == {"strength": 7, "dexterity": 6})
	state.equip_weapon("sword")
	_check("attribute damage grows modestly alongside unchanged reach", is_equal_approx(state.weapon_def("sword")["damage"], 32.1) and state.weapon_def("sword")["reach"] == 2.7)
	state.souls = 75
	state.upgrade_tool("sword")
	state.upgrade_tool("sword")
	_check("combat rating includes at most two equipped tier points", state.get_combat_rating() == state.hero_level + 2)
	state.equip_weapon("bow")
	_check("rating follows actual equipped weapon tier", state.get_combat_rating() == state.hero_level)
	var stats_copy: Dictionary = state.get_character_stats()
	stats_copy["attributes"]["strength"] = 999
	_check("public stat snapshots cannot mutate live attributes", state.attribute_value("strength") == 7)
	state.award_combat_reward(0, 1000000000)
	var allocations: int = 0
	while state.can_level_up():
		if not state.level_up("focus"):
			break
		allocations += 1
	var capped: Dictionary = state.export_snapshot()
	_check("level cap30 prevents further allocation despite stored XP", allocations == 25 and state.hero_level == 30 and state.level_up_cost() == 0 and not state.level_up("strength") and state.export_snapshot() == capped)
	state.free()

func _test_player_sync() -> void:
	var stage: Node3D = Node3D.new()
	root.add_child(stage)
	current_scene = stage
	var state: Node = _new_state()
	var actor: CharacterBody3D = PlayerScript.new()
	actor.configure(state)
	stage.add_child(actor)
	actor.set_physics_process(false)
	state.acquire_item("bow")
	state.equipped_weapon = "bow"
	actor.hp = 53.0
	actor.stamina = 47.0
	var arrows_before: int = state.arrows
	_check("actual attack rejects bypassed locked equip before ammo or stamina", not actor.attempt_attack() and state.arrows == arrows_before and actor.stamina == 47.0 and actor._pending_attack.is_empty())
	state.equipped_weapon = "driftwood"
	state.award_combat_reward(0, 80)
	state.level_up("strength")
	_check("stat signal raises capacity without healing current resources", actor.max_hp == 126.0 and actor.max_stamina == 102.0 and actor.hp == 53.0 and actor.stamina == 47.0)
	actor.sync_character_stats()
	_check("repeated stat synchronization cannot manufacture recovery", actor.hp == 53.0 and actor.stamina == 47.0)
	state.arrows = 0
	actor.flasks = 0
	actor.rest_at_checkpoint()
	_check("explicit refuge rest heals enlarged capacity and restocks only owned weapon", actor.hp == 126.0 and actor.stamina == 102.0 and actor.flasks == 3 and state.arrows == 10 and state.staff_charges == 0 and not state.has_item("staff"))
	actor.hp = 61.0
	actor.stamina = 31.0
	state.acquire_item("sword")
	state.equip_weapon("sword")
	state.souls = 25
	state.upgrade_tool("sword")
	_check("equip and tier upgrades preserve health and stamina after leveling", actor.hp == 61.0 and actor.stamina == 31.0)
	state.save_path = isolated_path + ".leveled"
	_check("leveled hero fixture explicitly saves", state.save_game())
	var restored: Node = _new_state()
	restored.save_path = state.save_path
	_check("leveled hero reload preserves attributes", restored.load_game() and restored.hero_level == 2 and restored.attribute_value("strength") == 6)
	var restarted: CharacterBody3D = PlayerScript.new()
	restarted.configure(restored)
	stage.add_child(restarted)
	restarted.set_physics_process(false)
	_check("fresh loaded hero starts at full enlarged health and stamina", restarted.hp == 126.0 and restarted.stamina == 102.0 and actor.hp == 61.0 and actor.stamina == 31.0)
	stage.queue_free()
	await physics_frame
	await physics_frame
	current_scene = null
	restored.free()
	state.free()

func _test_migration() -> void:
	var fixture_bytes: PackedByteArray = FileAccess.get_file_as_bytes(FIXTURE_PATH)
	var fixture_hash: String = FileAccess.get_sha256(FIXTURE_PATH)
	var fixture_text: String = fixture_bytes.get_string_from_utf8()
	_check("committed old save fixture matches frozen checksum", fixture_text.strip_edges().sha256_text() == FIXTURE_SHA)
	_write_file(isolated_path, fixture_bytes)
	for suffix: String in [".bak", ".tmp"]:
		if FileAccess.file_exists(isolated_path + suffix):
			DirAccess.remove_absolute(isolated_path + suffix)
	var old: Dictionary = JSON.parse_string(JSON.parse_string(fixture_text)["payload"])
	var state: Node = _new_state()
	state.save_path = isolated_path
	state.auto_save_enabled = true
	_check("schema1 checksum envelope loads successfully", state.load_game())
	_check("loading migration leaves both fixture and primary byte unchanged", FileAccess.get_sha256(FIXTURE_PATH) == fixture_hash and FileAccess.get_file_as_bytes(isolated_path) == fixture_bytes and not FileAccess.file_exists(isolated_path + ".bak"))
	_check("migration creates no XP or attribute levels", state.hero_level == 1 and state.experience == 0 and state.hero_attributes == {"strength": 5, "dexterity": 5, "focus": 5})
	var migrated: Dictionary = state.export_snapshot()
	for field: String in ["current_floor", "checkpoint_floor", "checkpoint_cell", "equipped_weapon", "arrows", "staff_charges", "souls", "items", "levels", "floors"]:
		var preserved: bool = migrated[field] == old[field]
		if field == "checkpoint_cell":
			preserved = state.checkpoint_cell == Vector2i(int(old[field][0]), int(old[field][1]))
		elif field == "levels":
			preserved = migrated[field].size() == old[field].size()
			for id: String in old[field]:
				preserved = preserved and state.tool_level(id) == int(old[field][id])
		_check("migration preserves " + field, preserved)
	for id: String in ["driftwood", "sword", "bow", "staff", "spear"]:
		_check("old owned " + id + " retains permanent explicit attunement", state.can_equip(id) and migrated["legacy_attunement"].get(id, false))
	_check("explicit save produces schema2 only after user milestone", state.save_game() and JSON.parse_string(FileAccess.get_file_as_string(isolated_path))["schema"] == 2 and FileAccess.get_file_as_bytes(isolated_path + ".bak") == fixture_bytes)
	var reloaded: Node = _new_state()
	reloaded.save_path = isolated_path
	_check("schema2 roundtrip retains migrated progress and attunement", reloaded.load_game() and reloaded.export_snapshot() == migrated and reloaded.can_equip("staff"))
	var invalid: Dictionary = migrated.duplicate(true)
	invalid["hero_level"] = 2
	var live: Dictionary = reloaded.export_snapshot()
	_check("inconsistent attribute allocation is rejected transactionally", not reloaded.restore_snapshot(invalid) and reloaded.export_snapshot() == live)
	invalid = migrated.duplicate(true)
	invalid["hero_attributes"]["luck"] = 5
	_check("unknown attribute is rejected", not reloaded.restore_snapshot(invalid))
	invalid = migrated.duplicate(true)
	invalid["legacy_attunement"]["tower_heart"] = true
	_check("nonweapon legacy exemption is rejected", not reloaded.restore_snapshot(invalid))
	invalid = migrated.duplicate(true)
	invalid["experience"] = 1.5
	_check("fractional XP is rejected", not reloaded.restore_snapshot(invalid))
	invalid = migrated.duplicate(true)
	invalid["legacy_attunement"] = {}
	_check("locked equipped weapon without attunement is rejected", not reloaded.restore_snapshot(invalid))
	_write_file(isolated_path, "damaged primary".to_utf8_buffer())
	_check("schema1 backup recovers with no automatic rewrite", reloaded.load_game() and reloaded.can_equip("staff") and FileAccess.get_file_as_string(isolated_path) == "damaged primary" and FileAccess.get_file_as_bytes(isolated_path + ".bak") == fixture_bytes)
	reloaded.record_map_cell(2, Vector2i(7, 3))
	_check("first save after fallback preserves last good backup bytes", reloaded.save_game() and FileAccess.get_file_as_bytes(isolated_path + ".bak") == fixture_bytes)
	_check("replacement primary reopens with new chart and migrated equipment", reloaded.load_game() and reloaded.map_seen_cells(2).has(Vector2i(7, 3)) and reloaded.can_equip("staff"))
	var interrupted_path: String = isolated_path + ".interrupted-" + str(Time.get_ticks_usec())
	_write_file(interrupted_path + ".bak", fixture_bytes)
	reloaded.save_path = interrupted_path
	_check("interruption between replacement writes still recovers a missing primary", reloaded.load_game() and reloaded.can_equip("staff") and not FileAccess.file_exists(interrupted_path))
	var seed: Node = _new_state()
	var old_fresh: Dictionary = seed.export_snapshot()
	seed.free()
	old_fresh["schema_version"] = 1
	for field: String in ["hero_level", "experience", "hero_attributes", "legacy_attunement"]:
		old_fresh.erase(field)
	var fresh: Node = _new_state()
	_check("minimal schema1 profile migrates", fresh.restore_snapshot(old_fresh))
	fresh.acquire_item("bow")
	_check("new acquisitions after migration still require attributes", not fresh.can_equip("bow"))
	_check("test never changes committed fixture bytes", FileAccess.get_sha256(FIXTURE_PATH) == fixture_hash)
	fresh.free()
	reloaded.free()
	state.free()

func _test_atomic_boss_rewards() -> void:
	var state: Node = _new_state()
	state.save_path = isolated_path + ".boss"
	state.auto_save_enabled = true
	state.save_game()
	var expected_xp: int = 0
	for floor: int in range(5):
		state.defeat_boss(floor)
		expected_xp += [120, 180, 240, 300, 360][floor]
		var checkpoint: Dictionary = state.export_snapshot()
		state.defeat_boss(floor)
		var restored: Node = _new_state()
		restored.save_path = state.save_path
		_check("boss" + str(floor) + " saves XP and reward atomically once", state.experience == expected_xp and state.export_snapshot() == checkpoint and restored.load_game() and restored.export_snapshot() == checkpoint and restored.has_flag(floor, "boss_defeated"))
		restored.free()
	_check("all boss XP remains separate from hero level and currency", state.experience == 1200 and state.hero_level == 1 and state.souls == 700)
	state.free()

func _test_unreadable_startup() -> void:
	var original_path: String = isolated_path + ".unreadable-" + str(Time.get_ticks_usec())
	var original: PackedByteArray = "unrecognized player data".to_utf8_buffer()
	var backup: PackedByteArray = "unrecognized backup".to_utf8_buffer()
	_write_file(original_path, original)
	_write_file(original_path + ".bak", backup)
	var state: Node = _new_state()
	state.auto_save_enabled = true
	state.save_path = original_path
	state._open_journey()
	var recovery: String = state.save_path
	_check("unreadable startup allocates independent recovery slot and explanation", recovery == original_path + ".recovery" and not state.startup_notice.is_empty())
	state.award_combat_reward(19, 47)
	var reopened: Node = _new_state()
	reopened.save_path = original_path
	reopened._open_journey()
	_check("next launch automatically resumes recovered journey", reopened.save_path == recovery and reopened.souls == 19 and reopened.experience == 47)
	_check("both unreadable originals survive all recovery saves byte for byte", FileAccess.get_file_as_bytes(original_path) == original and FileAccess.get_file_as_bytes(original_path + ".bak") == backup)
	var newer_path := original_path + ".future"
	_write_file(newer_path, JSON.stringify({"schema": 3, "payload": "future data"}).to_utf8_buffer())
	_write_file(newer_path + ".bak", FileAccess.get_file_as_bytes(FIXTURE_PATH))
	reopened.save_path = newer_path
	var future_hash: String = FileAccess.get_sha256(newer_path)
	_check("live save refuses an externally replaced newer primary", not reopened.save_game() and FileAccess.get_sha256(newer_path) == future_hash)
	reopened._open_journey()
	_check("newer primary is preserved with explicit notice instead of downgrading to older backup", reopened.startup_notice.contains("newer game version") and reopened.save_path == newer_path + ".recovery" and FileAccess.get_file_as_bytes(newer_path + ".bak") == FileAccess.get_file_as_bytes(FIXTURE_PATH))
	var inaccessible_path := original_path + ".directory"
	DirAccess.make_dir_recursive_absolute(inaccessible_path)
	reopened.save_path = inaccessible_path
	reopened._open_journey()
	_check("I/O failure preserves slot and tells player to restore access", reopened.save_path == inaccessible_path and reopened.startup_notice.contains("Restore file access") and not reopened.save_game())
	_check("a read-only session retains a clear explanation", reopened.save_warning == reopened.startup_notice and not reopened.save_warning.is_empty())
	for slot: int in range(1, 5):
		var sibling := original_path + ".recovery" + ("-" + str(slot) if slot > 1 else "")
		_write_file(sibling, original)
		_write_file(sibling + ".bak", backup)
	reopened.save_path = original_path
	reopened._open_journey()
	_check("startup bounds recovery scan and preserves final occupied slot", reopened.startup_notice.contains("All recovery slots") and not reopened.save_game() and FileAccess.get_file_as_bytes(reopened.save_path) == original)
	reopened.free()
	state.free()

func _test_mixed_versions() -> void:
	var base := isolated_path + ".mixed-" + str(Time.get_ticks_usec())
	var later := JSON.stringify({"schema": StateScript.SCHEMA_VERSION + 1, "payload": "other version"}).to_utf8_buffer()
	var damaged := "unreadable original".to_utf8_buffer()
	for kind: String in ["newer", "broken"]:
		var path := base + "-" + kind
		var foreign := later if kind == "newer" else damaged
		var backup := path + ".bak"
		var spare := backup + ".v2"
		var hero := _new_state()
		hero.save_path = path
		hero.souls = 11
		_check(kind + " backup fixture starts with a good primary", hero.save_game())
		var start := FileAccess.get_file_as_bytes(path)
		_write_file(backup, foreign)
		hero.souls = 22
		_check(kind + " backup survives a live save", hero.save_game() and FileAccess.get_file_as_bytes(backup) == foreign)
		_check(kind + " backup redirects rotation to the previous compatible primary", FileAccess.file_exists(spare) and FileAccess.get_file_as_bytes(spare) == start)
		var second := FileAccess.get_file_as_bytes(path)
		hero.souls = 33
		_check(kind + " backup allows another rotation and reload", hero.save_game() and FileAccess.file_exists(spare) and FileAccess.get_file_as_bytes(spare) == second and hero.load_game() and hero.souls == 33)
		var book := _new_state()
		book.save_path = path
		book.awaiting_book = true
		_check(kind + " primary still wins in preview", not book.preview_book(0).get("recovered",true))
		DirAccess.rename_absolute(path, path + ".interrupted")
		var view: Dictionary = book.preview_book(0)
		_check(kind + " compatible backup appears without a preview write", view.status == "continue" and view.get("recovered",false) and not FileAccess.file_exists(path))
		_check(kind + " missing primary restores the previous progress", book.select_book(0) and book.souls == 22 and book.save_path == path and not book.startup_notice.is_empty())
		_write_file(path, damaged)
		_check(kind + " broken primary recovers and can save again", hero.load_game() and hero.souls == 22 and hero.save_game() and FileAccess.get_file_as_bytes(backup) == foreign)
		var safe := FileAccess.get_file_as_bytes(path)
		_write_file(spare, later)
		hero.souls = 44
		_check(kind + " two protected copies block rotation before touching any file", not hero.save_game() and FileAccess.get_file_as_bytes(path) == safe and FileAccess.get_file_as_bytes(backup) == foreign and FileAccess.get_file_as_bytes(spare) == later and not FileAccess.file_exists(path + ".tmp"))
		_check(kind + " blocked rotation explains the problem", hero.save_warning.contains("protected"))
		_write_file(spare, second)
		_check(kind + " automatic retry also clears the warning", hero.save_game() and hero.save_warning.is_empty())
		_write_file(path, later)
		_check(kind + " newer primary still takes precedence over a compatible fallback", not hero.load_game() and hero.souls == 44)
		hero.free()
		book.free()
	var blocked := _new_state()
	blocked.save_path = base + "-blocked"
	_check("backup I/O fixture starts normally", blocked.save_game())
	var original := FileAccess.get_sha256(blocked.save_path)
	DirAccess.make_dir_recursive_absolute(blocked.save_path + ".bak")
	blocked.souls = 123
	_check("an inaccessible backup blocks replacement safely", not blocked.save_game() and FileAccess.get_sha256(blocked.save_path) == original and not FileAccess.file_exists(blocked.save_path + ".bak.v2"))
	_check("blocked backup distinguishes file access from two protected copies", blocked.save_warning.contains("access"))
	blocked.free()

func _test_map_persistence() -> void:
	var state: Node = _new_state()
	state.save_path = isolated_path + ".discovery"
	state.auto_save_enabled = true
	_check("empty chart saved for exploration transaction", state.save_game())
	var before: String = FileAccess.get_sha256(state.save_path)
	state.record_map_cell(0, Vector2i(30, 30))
	state.record_map_cell(0, Vector2i(0, 1))
	state.record_map_cell(0, Vector2i(31, 1))
	state.record_map_cell(1, Vector2i(5, 6))
	state.record_map_cell(-1, Vector2i.ZERO)
	var chart: Dictionary = state.map_seen_cells(0)
	_check("explored chart keeps high bits with bounded independent floors", chart.size() == 2 and chart.has(Vector2i(30, 30)) and state.map_seen_cells(1) == {Vector2i(5, 6): true})
	chart.clear()
	_check("reading and recording chart do not mutate save or expose live cells", state.map_seen_cells(0).size() == 2 and FileAccess.get_sha256(state.save_path) == before)
	var snapshot: Dictionary = state.export_snapshot()
	var invalid: Dictionary = snapshot.duplicate(true)
	invalid["map_rows"][0][0] = 2147483648
	_check("oversized row mask rejected atomically", not state.restore_snapshot(invalid) and state.export_snapshot() == snapshot)
	_check("charted route saved at next explicit milestone", state.save_game())
	var restored: Node = _new_state()
	restored.save_path = state.save_path
	_check("reopened chart matches both floor routes", restored.load_game() and restored.map_seen_cells(0) == state.map_seen_cells(0) and restored.map_seen_cells(1) == state.map_seen_cells(1) and restored.map_seen_cells(4).is_empty())
	snapshot.erase("map_rows")
	_check("older snapshots with no chart start with unseen floors", restored.restore_snapshot(snapshot) and restored.map_seen_cells(0).is_empty() and restored.map_seen_cells(1).is_empty())
	state.free()
	restored.free()

func _jump_platform(stage: Node, center: Vector3, size: Vector3) -> void:
	var ground := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collision.shape = box
	ground.position = center
	ground.add_child(collision)
	stage.add_child(ground)

func _test_jump_crossing() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	current_scene = stage
	_jump_platform(stage, Vector3(-3, -0.5, 0), Vector3(6, 1, 4))
	_jump_platform(stage, Vector3(4.6, 0.15, 0), Vector3(6, 1, 4))
	var state: Node = _new_state()
	var actor: CharacterBody3D = PlayerScript.new()
	actor.configure(state)
	actor.position = Vector3(-0.18, 0.05, 0)
	stage.add_child(actor)
	for _tick: int in range(8):
		await physics_frame
	_check("jump test hero grounded on departure ledge", actor.is_on_floor())
	Input.action_press("adventure_right")
	Input.action_press("adventure_jump")
	await physics_frame
	await physics_frame
	Input.action_release("adventure_jump")
	var apex: float = 0.0
	for tick: int in range(44):
		if tick == 10:
			Input.action_press("adventure_jump")
		if tick == 12:
			Input.action_release("adventure_jump")
		await physics_frame
		apex = maxf(apex, actor.position.y)
	Input.action_release("adventure_right")
	_check("walk-speed jump clears real 1.6m gap and lands on 0.65m raised ledge", actor.is_on_floor() and absf(actor.position.y - 0.65) < 0.05 and actor.position.x > 2.0)
	_check("midair jump input cannot double-jump or drain stamina", apex > 0.9 and apex < 1.15 and actor.stamina == actor.max_stamina)
	actor.set_diving(true)
	var depth: float = actor.position.y
	Input.action_press("adventure_jump")
	await physics_frame
	await physics_frame
	Input.action_release("adventure_jump")
	_check("jump cannot escape dive depth", absf(actor.position.y - depth) < 0.01 and actor.velocity.y == 0.0)
	actor.set_diving(false)
	stage.queue_free()
	await physics_frame
	await physics_frame
	current_scene = null
	state.free()

class RestSaveProbe extends StateScript:
	var writes := 0
	func save_game() -> bool:
		writes += 1
		return super.save_game()

func _test_refuge_write() -> void:
	var state := RestSaveProbe.new()
	state.auto_save_enabled = false
	state.save_path = isolated_path + ".rest"
	state.new_game()
	state.acquire_item("bow")
	state.arrows = 0
	state.auto_save_enabled = true
	_check("rest persists checkpoint and supplies in exactly one write", state.rest_at_refuge(0, Vector2i(1, 1)) and state.writes == 1 and state.arrows == 10)
	state.save_path = ""
	_check("rest reports persistence failure while retaining the live checkpoint", not state.rest_at_refuge(0, Vector2i(1, 1)) and not state.last_checkpoint_saved and state.checkpoint_cell == Vector2i(1, 1))
	state.free()

func _run() -> void:
	_test_refuge_write()
	_test_unreadable_startup()
	_test_mixed_versions()
	_test_map_persistence()
	await _test_jump_crossing()
	_test_levels_and_equipment()
	await _test_player_sync()
	_test_migration()
	_test_atomic_boss_rewards()
	print("ADVENTURE PROGRESSION: " + str(passed) + " passed, " + str(failed) + " failed")
	quit(1 if failed > 0 else 0)
