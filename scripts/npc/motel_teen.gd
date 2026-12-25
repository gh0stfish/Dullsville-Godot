extends Sprite3D
## The teenager at the motel's desk, sitting, with her phone. The picture is
## made by tools/draw_motel_teen.gd. Her game is only ever heard: the phone's
## back is towards everyone else, and its light is on her face.
##
##   pose     "play" (she doesn't look up), "lost" (that went badly) or "look"
##   action   "talk" while she has a line up (story_director.gd sets it)

const Sound := preload("res://scripts/systems/sound.gd")
const FRAMES := {
	"play": [0, 1, 0, 2], "play_talk": [3, 0], "lost": [6, 7], "lost_talk": [6, 7],
	"look": [4], "look_talk": [5, 4],
}
const SECONDS := {"play": 0.28, "lost": 0.12}
const PIXEL := 1.0 / 16.0
const GLOW := Color("8fe6ec")

var pose := "play"
var action := ""

var _time := 0.0
var _blip_in := 1.0
var _glow := OmniLight3D.new()
@onready var _at := global_position


func _ready() -> void:
	hframes = 8
	pixel_size = PIXEL
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	offset = Vector2(0, 16)
	top_level = true
	global_position = _at
	_glow.light_color = GLOW
	_glow.omni_range = 1.7
	_glow.shadow_enabled = false
	_glow.position = Vector3(0, 0.75, -0.45)
	add_child(_glow)


func _process(delta: float) -> void:
	_time += delta
	var now := pose + ("_talk" if action == "talk" else "")
	var frames: Array = FRAMES[now]
	frame = frames[int(_time / SECONDS.get(pose, 0.22)) % frames.size()]
	# The light changes with what's going on in there.
	_glow.light_energy = 0.55 + 0.25 * sin(_time * 7.3) * sin(_time * 2.9) if pose != "look" else 0.15
	_stand_in_place()
	if pose == "play" and action == "" and visible:
		_blip_in -= delta
		if _blip_in <= 0.0:
			_blip_in = randf_range(0.35, 1.5)
			Sound.play_at("phone_blip", _at)


## On whole pixels, and as tall as it's drawn (character_sprite.gd does the same).
func _stand_in_place() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var b := camera.global_basis
	scale.y = 1.0 / sqrt(maxf(1.0 - b.z.y * b.z.y, 0.01))
	global_position = b.x * snappedf(_at.dot(b.x), PIXEL) + b.y * snappedf(_at.dot(b.y), PIXEL) + b.z * _at.dot(b.z)
