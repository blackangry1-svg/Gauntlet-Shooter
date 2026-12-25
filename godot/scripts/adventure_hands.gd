extends CanvasLayer

# Hands render behind every HUD panel and independent of the 3D resolution scale.
const ROOT := "res:/" + "/assets/atlas/"
var weapon := Sprite2D.new()
var shield := Sprite2D.new()
var has_weapon := false
var has_shield := false
var _cache := {}
var _phase := 0.0
var _moving := 0.0
var _raise := 0.0
var _parry := 0.0
var _swing := 0.0
var _follow := 0.0
var _drop := 0.0

func _ready() -> void:
	layer = 0
	for art in [weapon,shield]:
		art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		art.visible = false
		add_child(art)
	# Keep only the six small first-person sheets, ready to switch in combat.
	for id in ["driftwood","broadsword","shield","bow","staff","spear"]:
		_sheet(id)
	weapon.hframes = 4
	shield.hframes = 3

func _sheet(id: String) -> Texture2D:
	if not _cache.has(id):
		var path := ROOT + id + ".png"
		_cache[id] = load(path) if ResourceLoader.exists(path) else null
	return _cache[id]

func equip(id: String, buckler: bool) -> void:
	var next := _sheet("broadsword" if id == "sword" else id)
	if next != weapon.texture:
		_drop = 0.25
		weapon.texture = next
	shield.texture = _sheet("shield") if buckler else null
	has_shield = shield.texture != null
	has_weapon = weapon.texture != null
	weapon.visible = has_weapon
	shield.visible = has_shield

func parry() -> void:
	_parry = 0.165
	if has_shield:
		shield.frame = 2

func swing() -> void:
	_swing = 0.145

func tick(hero: CharacterBody3D, delta: float) -> void:
	visible = not hero.is_riding_gust and not hero._dead
	if not visible or (not has_weapon and not has_shield):
		return
	_parry = maxf(0.0, _parry - delta)
	_swing = maxf(0.0, _swing - delta)
	_drop = maxf(0.0, _drop - delta)
	_raise = move_toward(_raise, 1.0 if hero.is_blocking else 0.0, delta * 7.5)
	_follow = move_toward(_follow, 1.0 if _swing > 0 else 0.0, delta * (15.0 if _swing > 0 else 5.0))
	var speed := Vector2(hero.velocity.x,hero.velocity.z).length()
	_moving = move_toward(_moving, clampf(speed/5.0,0,1), delta*6.0)
	_phase = fmod(_phase + (2.3 + _moving*6.2) * delta, TAU)
	var size := get_viewport().get_visible_rect().size
	var h := minf(size.y, size.x * 0.72)
	var bob := (sin(_phase*2.0) * _moving * 0.009 + sin(_phase)*0.003) * h
	var sway := h * cos(_phase) * 0.011 * _moving
	if hero.steady_hands:
		bob = 0.0
		sway = 0.0
	var down := 0.02 + _drop + (0.11 if hero.is_dodging else 0.0) + (0.14 if hero.is_diving else 0.0)
	if has_weapon:
		var ready: bool = not hero._pending_attack.is_empty()
		weapon.frame = 1 if ready else (2 if _swing > 0.0 else (3 if hero.is_attacking else 0))
		var extent := h * (0.67 + _follow*0.15)
		weapon.scale = Vector2.ONE * (extent/256.0)
		var x := size.x - h * 0.34 - _follow * size.x * 0.265
		var y := size.y - extent*0.5 + h * (down + 0.29 * _raise)
		weapon.position = Vector2(x + sway, y + bob).round()
	if has_shield:
		shield.frame = 2 if _parry > 0.0 else (1 if _raise > 0.18 else 0)
		var extent := h * (0.56 + _raise*0.13)
		shield.scale = Vector2.ONE * (extent/256.0)
		var x := h * (0.03 + _raise*0.45)
		var y := size.y - extent*0.5 + h * (down + 0.125 * (1.0 - _raise))
		shield.position = Vector2(x + sway, y - bob).round()
