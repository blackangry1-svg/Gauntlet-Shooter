extends Sprite3D

# Fixed-Y sprites retain the same capsule, physics and cue ring as the original enemy.
const GUARDIANS := ["stonehart_regent", "abbess_of_the_tide", "bellows_wyrm", "roc_of_the_broken_sky", "magister_of_glass"]
const HEIGHTS := [4.35, 3.75, 3.96, 4.45, 4.18]
const IDLE_PIXELS := {"magister_of_glass": 186, "stonehart_regent": 174, "abbess_of_the_tide": 176, "bellows_wyrm": 157, "roc_of_the_broken_sky": 184, "thornbound_revenant": 186, "cave_spider": 134, "moss_troll": 188, "barrow_knight": 187, "mire_hag": 197, "frost_wraith": 192, "ember_imp": 169, "ash_zealot": 184, "storm_gargoyle": 189, "tempest_harpy": 188, "rune_sentinel": 181, "mirror_duelist": 117}
const ROOT := "res:/" + "/assets/atlas/"
var _row := -1
var _time := 0.0
var _span := 0.0
var _flash := 0.0
var actor_id := ""
var _tint := Color.WHITE

func fit(enemy: CharacterBody3D) -> bool:
	var boss: bool = enemy.is_boss
	actor_id = GUARDIANS[enemy.floor_index] if boss else str(enemy.profile.get("portrait",enemy.profile.get("id","")))
	if enemy.profile.get("keeper",false):
		_tint = Color(1.32,1.14,0.70) if enemy.floor_index == 0 else Color(0.72,1.15,1.48)
		modulate = _tint
	var path := ROOT + actor_id + ".png"
	if not ResourceLoader.exists(path):
		return false
	var sheet := load(path) as Texture2D
	if sheet == null or sheet.get_size() != Vector2(1536, 1536):
		return false
	texture = sheet
	visibility_range_end = 92.0 if boss else 68.0
	hframes = 6
	vframes = 6
	billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	alpha_scissor_threshold = 0.32
	shaded = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tall: float = HEIGHTS[enemy.floor_index] if boss else float(enemy.profile.get("height", 1.8))
	if actor_id == "cave_spider":
		tall = 1.17
	elif actor_id == "ember_imp":
		tall = 1.45
	pixel_size = tall / float(IDLE_PIXELS.get(actor_id, 180))
	position.y = 96.0 * pixel_size + 0.025
	return true

func flinch() -> void:
	_flash = 0.115

func pose(row: int, delta: float, remaining: float) -> void:
	if _row != row:
		_time = 0.0
		_row = row
		_span = maxf(0.10, remaining)
	else:
		_time += delta
	var column: int
	match row:
		0: column = int(_time * 6.0) % 6
		1: column = int(_time * 10.0) % 6
		_: column = mini(5, int(_time * 6.0 / _span))
	var next := row * 6 + column
	if next != frame:
		frame = next
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
		modulate = _tint.lerp(Color(1.85, 0.54, 0.48), _flash / 0.115)
