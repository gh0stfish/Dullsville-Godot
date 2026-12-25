extends Node
## Everything you hear. Call it from anywhere, without setting anything up:
##
##   const Sound := preload("res://scripts/systems/sound.gd")
##   Sound.play("shelf")                 a sound effect, once
##   Sound.play_at("door_chime", point)  quieter the further it is from Todd
##   Sound.ambience("amb_street")        fades over to a new background ("" = none)
##   Sound.music("mus_apartment")        the same, for music
##   Sound.hush(0.2)                     turns both down for a moment; hush(1.0) is back to normal
##   Sound.step()                        a footstep on `surface`
##
## Music, and everything else, are each as loud as the Settings page says
## (settings.gd).
##
## It lives in the root, so a sound carries on from one level to the next. The
## files are in assets/audio: any of them can be swapped for a recording with
## the same name. How loud each one plays is in LOUDNESS (1 = as recorded), and
## TAKES lists the ones with several recordings (ui_select_0, _1...): ask for
## "ui_select" and you get one of them, never the same one twice running.

const Settings := preload("res://scripts/systems/settings.gd")
const DIR := "res://assets/audio/"
const LOUDNESS := {
	"amb_store": 0.25, "amb_street": 0.65, "amb_apartment": 0.22, "amb_fridges": 0.32,
	"mus_menu": 0.5, "mus_store_radio": 0.16, "mus_apartment": 0.55,
	"amb_train": 0.5, "mus_train": 0.5, "train_horn": 0.4, "train_brake": 0.5, "train_door": 0.5,
	"door_button": 0.5, "door_beeps": 0.3, "train_away": 0.55, "amb_station": 0.5,
	"pa_chime": 0.4, "mus_dream": 0.5,
	"phone_blip": 0.12, "phone_lose": 0.2, "breaker_on": 0.6, "breaker_trip": 0.6, "panel_open": 0.4,
	"toolbox": 0.5, "wire_pick": 0.35, "wire_join": 0.45, "wire_wrong": 0.4, "keys": 0.5,
	"tap_drip": 0.3, "screw_turn": 0.3, "screw_bite": 0.45, "knock": 0.6,
	"advance": 0.2, "blip": 0.2, "blip_thought": 0.16,
	"ui_move": 0.22, "ui_select": 0.65, "ui_back": 0.5, "ui_open": 0.5, "ui_tap": 0.55, "ui_stamp": 0.7,
	"toast": 0.4, "page_turn": 0.5,
	"door_chime": 0.35, "door_open": 0.5, "door_close": 0.5, "register": 0.4,
	"shelf": 0.55, "box_pickup": 0.65, "box_open": 0.7, "ticket": 0.6, "paper": 0.55,
	"coins": 0.5, "mop": 0.6, "blinds": 0.6, "coffee_off": 0.5, "light_switch": 0.75,
	"cctv_click": 0.5, "cctv_rewind": 0.35, "cctv_static": 0.28, "cctv_mark": 0.45,
	"car_pass": 0.45, "lamp_flicker": 0.5, "low_tone": 0.6,
	"step_tile": 0.2, "step_pavement": 0.26, "step_wood": 0.24,
	"pick_packet": 0.3, "pick_box": 0.3, "pick_tin": 0.3, "pick_bottle": 0.3,
	"pick_fridge": 0.3, "pick_freezer": 0.3, "pick_bag": 0.25,
}
const TAKES := {
	"phone_blip": 5, "tap_drip": 3, "screw_turn": 3,
	"ui_select": 3, "ui_tap": 2, "step_tile": 3, "step_pavement": 3, "step_wood": 3,
	"pick_packet": 2, "pick_box": 2, "pick_tin": 2, "pick_bottle": 2,
	"pick_fridge": 2, "pick_freezer": 2, "pick_bag": 2,
}
## Where a track goes back to when it gets to the end, in seconds (the rest go
## back to the start). See tools/audio/make_menu_theme.py.
const LOOP_FROM := {"mus_menu": 8.0}
## How far off (metres) play_at() can still be heard.
const EARSHOT := 45.0   # right across the shop
const SILENT := -60.0

## What Todd's walking on: "tile", "pavement" or "wood". Each level sets it.
static var surface := "tile"

static var _instance: Node

var _playing := {"Ambience": null, "Music": null}   # bus -> its AudioStreamPlayer
var _names := {"Ambience": "", "Music": ""}
var _hush_tween: Tween
var _last_take := {}   # sound -> which of its TAKES was played last


static func play(sound: String, loudness := 1.0, wobble := 0.0) -> void:
	_box()._play.call_deferred(sound, loudness, wobble)


static func play_at(sound: String, point: Vector3, loudness := 1.0) -> void:
	_box()._play_at.call_deferred(sound, point, loudness)


static func ambience(track: String, seconds := 1.5) -> void:
	_box()._change.call_deferred("Ambience", track, seconds)


static func music(track: String, seconds := 1.5) -> void:
	_box()._change.call_deferred("Music", track, seconds)


static func hush(level: float, seconds := 0.6) -> void:
	_box()._hush.call_deferred(level, seconds)


static func step() -> void:
	_box()._step.call_deferred()


## The one node that does it all, made the first time it's needed. (The root may
## be busy adding a level, so everything waits for the end of the frame.)
static func _box() -> Node:
	if not is_instance_valid(_instance):
		_instance = new()
		_instance.name = "Sound"
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_instance)
	return _instance


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # the pause menu clicks too
	# The player's volumes first: a bus can only play into one before it.
	for bus in [["MusicVolume", "Master"], ["SoundVolume", "Master"],
			["Ambience", "SoundVolume"], ["Music", "MusicVolume"], ["Effects", "SoundVolume"]]:
		if AudioServer.get_bus_index(bus[0]) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus[0])
			AudioServer.set_bus_send(AudioServer.bus_count - 1, bus[1])
	Settings.load_up()


func _play(sound: String, loudness: float, wobble: float) -> void:
	var stream := _load(_take(sound))
	if stream == null or loudness < 0.01:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = "Effects"
	player.volume_db = linear_to_db(LOUDNESS.get(sound, 0.5) * loudness)
	player.pitch_scale = 1.0 + randf_range(-wobble, wobble)
	player.finished.connect(player.queue_free)
	add_child(player)
	player.play()


func _play_at(sound: String, point: Vector3, loudness: float) -> void:
	var todd := get_tree().get_first_node_in_group("player") as Node3D
	var away := todd.global_position.distance_to(point) if todd else 0.0
	var near := clampf(1.0 - away / EARSHOT, 0.0, 1.0)
	_play(sound, loudness * near * near, 0.0)


func _step() -> void:
	_play("step_" + surface, randf_range(0.8, 1.0), 0.05)


## The file to play for a sound: itself, or one of its TAKES.
func _take(sound: String) -> String:
	if not TAKES.has(sound):
		return sound
	var pick: int = randi() % TAKES[sound]
	if pick == _last_take.get(sound, -1):
		pick = (pick + 1) % TAKES[sound]
	_last_take[sound] = pick
	return "%s_%d" % [sound, pick]


func _change(bus: String, track: String, seconds: float) -> void:
	if _names[bus] == track:
		return
	_names[bus] = track
	var old: AudioStreamPlayer = _playing[bus]
	_playing[bus] = null
	if old:
		if old.has_meta("fade"):
			old.get_meta("fade").kill()   # still coming up
		var out := create_tween()
		out.tween_method(_set_loudness.bind(old), db_to_linear(old.volume_db), 0.0, maxf(seconds, 0.05))
		out.tween_callback(old.queue_free)
	var stream := _load(track) if track != "" else null
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		stream.loop = true
		stream.loop_offset = LOOP_FROM.get(track, 0.0)
	elif stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = bus
	player.volume_db = SILENT
	add_child(player)
	player.play()
	_playing[bus] = player
	var up := create_tween()
	up.tween_method(_set_loudness.bind(player), 0.0, LOUDNESS.get(track, 0.5), maxf(seconds, 0.05))
	player.set_meta("fade", up)


func _set_loudness(loudness: float, player: AudioStreamPlayer) -> void:
	player.volume_db = maxf(linear_to_db(loudness), SILENT)


func _hush(level: float, seconds: float) -> void:
	if _hush_tween:
		_hush_tween.kill()
	_hush_tween = create_tween().set_parallel()
	for bus_name in ["Ambience", "Music"]:
		var bus := AudioServer.get_bus_index(bus_name)
		_hush_tween.tween_method(func(loudness: float) -> void:
			AudioServer.set_bus_volume_db(bus, maxf(linear_to_db(loudness), SILENT)),
			db_to_linear(AudioServer.get_bus_volume_db(bus)), level, maxf(seconds, 0.05))


func _load(sound: String) -> AudioStream:
	for ending in [".ogg", ".wav"]:
		if ResourceLoader.exists(DIR + sound + ending):
			return load(DIR + sound + ending)
	push_warning("No sound called " + sound)
	return null
