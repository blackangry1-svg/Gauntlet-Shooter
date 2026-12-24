extends Node3D

const Studio = preload("res:/" + "/scripts/stonework.gd")
const ADVICE := [
	"“Three stones behind the warden. Climb them, and give that brass bell a good hard knock.”",
	"“Swim down for the Tide Key. On the way up, look for bubbles under the west landing.”",
	"“Shoot the brass ring from the south shore. If your quiver’s empty, try the old arrow rack.”",
	"“The blue vanes fly west. If you miss a landing, the amber ones will carry you back.”",
	"“The Magister tore out a page and hid it south of the key. I think it has your name on it.”"
]
var fetters: Node3D

func build() -> void:
	name = "Inga"
	var smith := Sprite3D.new()
	smith.name = "ForgeStand"
	smith.texture = load("res:/" + "/assets/ui/inga_forge_v1.png")
	smith.pixel_size = 2.04/1536.0
	smith.position.y = 1.022
	smith.shaded = false
	smith.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	smith.alpha_scissor_threshold = 0.4
	smith.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	smith.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	smith.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smith.visibility_range_end = 48.0
	add_child(smith)
	fetters = Node3D.new()
	fetters.name = "Binding"
	add_child(fetters)
	var ward := Studio.new()
	for i in 24:
		var a := Vector3.FORWARD.rotated(Vector3.UP,float(i)*TAU/24.0)*0.77
		var b := a.rotated(Vector3.UP,TAU/24.0)
		ward.beam(a+Vector3.UP*0.05,b+Vector3.UP*0.05,0.068,Color("684688"))
		var rise := Vector3.UP * (0.86 if i%6 == 0 else 0.71)
		var fall := Vector3.UP * (0.86 if (i+1)%6 == 0 else 0.71)
		ward.beam(a+rise,b+fall,0.039,Color("d8a7fd") if i%2 == 0 else Color("965bdd"))
		if i%6 == 0:
			ward.gem(a+rise,0.105,Color("ffcd76"),1.38)
			ward.beam(a+Vector3.UP*0.06,a+rise,0.034,Color("83509e"))
	ward.bake(fetters,"Fetters",35.0)
