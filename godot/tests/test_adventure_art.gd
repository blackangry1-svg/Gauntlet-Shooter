extends SceneTree

const Main = preload("res:/" + "/scripts/adventure_main.gd")
const Foe = preload("res:/" + "/scripts/animated_foe.gd")
var checks := 0
var failures := 0
var actors := {}
var game: Node
var state: Node

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("Adventure art · " + what)

func _run() -> void:
	state = root.get_node("Adventure")
	if not state.save_path.contains(".codex-local"):
		quit(2)
		return
	state._begin_elemental_trial(4)
	game = Main.new()
	root.add_child(game)
	current_scene = game
	await physics_frame
	var inventory: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res:/" + "/ADVENTURE_ATLASES_V1.json"))
	var cells := 0
	for entry in inventory.assets:
		var folder := "res:/" + "/assets/"
		expect(FileAccess.get_sha256(folder + entry.source) == entry.source_sha256, entry.asset + " source preserved")
		expect(FileAccess.get_sha256(folder + entry.atlas) == entry.atlas_sha256, entry.asset + " reviewed output")
		var picture := Image.new()
		expect(picture.load_png_from_buffer(FileAccess.get_file_as_bytes(folder + entry.atlas)) == OK, "decode " + entry.asset)
		var fighter: bool = entry.idle_height != null
		var columns := 6 if fighter else (3 if entry.asset == "shield" else 4)
		var rows := 6 if fighter else 1
		expect(picture.get_size() == Vector2i(columns, rows)*256 and picture.get_format() == Image.FORMAT_RGBA8, entry.asset + " RGBA dimensions")
		for y in range(rows):
			for x in range(columns):
				var rect := picture.get_region(Rect2i(256*x,256*y,256,256)).get_used_rect()
				var valid := rect.position.x > 0 and rect.position.y > 0 and rect.end.x < 256 and rect.get_area() > 240
				expect(valid and (rect.end.y < 256 if fighter else rect.end.y >= 250), entry.asset + " safe bounds " + str(Vector2i(x,y)))
				cells += 1
	for id in ["driftwood","sword","bow","staff","spear"]:
		state.equip_weapon(id)
		var hands: CanvasLayer = game.player.hands
		expect(hands.has_weapon and hands.has_shield and hands.weapon.texture.get_size() == Vector2(1024,256) and hands.shield.texture.get_size() == Vector2(768,256), id + " live arms")
		game.player.stamina = game.player.max_stamina
		game.player.cancel_combat()
		expect(game.player.attempt_attack(false), id + " can begin")
		var frames := {}
		for frame in range(46):
			await physics_frame
			frames[hands.weapon.frame] = true
		expect(frames.size() == 4, id + " uses all temporal frames")
	state.auto_save_enabled = false
	for index in range(5):
		state.set_flag(index,"boss_defeated",false)
	var counts: Array[int] = []
	for index in range(5):
		state.current_floor = index
		game.world.load_floor(index)
		game.director.set_physics_process(false)
		await physics_frame
		var unique := {}
		for actor in game.director.enemies + [game.director.boss]:
			if actor == null:
				continue
			var sprite: Sprite3D = actor.animation
			expect(sprite != null, "live art for " + str(actor.profile.id))
			if sprite == null:
				continue
			var key: String = sprite.actor_id
			actors[key] = true
			if unique.has(key):
				expect(unique[key] == sprite.texture, "shared texture " + key)
			unique[key] = sprite.texture
			var safe := true
			for row in range(6):
				sprite.pose(row, 0.0, 0.6)
				var seen := {}
				for tick in range(1,73):
					sprite.pose(row, 1.0/60.0, 0.6-tick/60.0)
					seen[sprite.frame] = true
					safe = safe and sprite.frame >= row*6 and sprite.frame < row*6+6
				safe = safe and seen.size() == 6 and (row < 2 or sprite.frame == row*6+5)
			expect(safe, "six bounded action strips " + key)
		counts.append(unique.size())
	for name in Foe.IDLE_PIXELS:
		expect(actors.has(name), "roster instantiates " + str(name))
	expect(cells == 635, "all character and arm frames checked")
	print("ATLAS_RESULT checks=", checks, " failures=", failures, " cells=", cells, " distinct_foes=", actors.size(), " live_sheets_per_floor=",counts)
	await state.finish_audio_for_exit()
	quit(1 if failures else 0)
