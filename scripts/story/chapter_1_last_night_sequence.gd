extends "res://scripts/story/story_director.gd"
## Chapter 1, mission 2: last night (the old game's flashback and dream).
##   1. Out of the train's white: the flat the night before, faded, the box still
##      open on the table with the ticket and the letter beside it. "Was that man
##      in the store J.R.?" He's there by the window, faint; Todd turns, and he's
##      gone.
##   2. The player walks him to bed. Only the bed can be used; he looks at
##      anything else and says nothing.
##   3. The lamp goes off, he lies down in his clothes, and the room goes quiet a
##      sound at a time.
##   4. The dream (scripts/cutscenes/dream.gd). His answer is cut off on the D:
##      black, and a full second of silence, however fast the lines were skipped.
##
## The flat is the prologue's (scenes/interiors/apartment.tscn). All the words
## come from data/dialogue/chapter_1_last_night.json.

const DIALOGUE := "res://data/dialogue/chapter_1_last_night.json"
const Dream := preload("res://scripts/cutscenes/dream.gd")
const MEMORY := preload("res://assets/materials/memory.gdshader")
const NPC := preload("res://scenes/npc/npc.tscn")
const Curtain := preload("res://scripts/ui/curtain.gd")
const ASLEEP := preload("res://assets/story/dream/asleep.png")
## The white mission 1 ends on.
const WHITE := Color8(242, 240, 229)
## How solid the man by the window gets, and where he is.
const FAINT := 0.7
const FADED := Color(0.72, 0.71, 0.73)
const BY_THE_WINDOW := Vector3(-0.75, 0.03, 2.3)
const STREET_LOUDNESS := 0.12
## Looking at this many things gets "Not tonight."
const TRIES := 3
## Where he lies: on top of the covers, his head on the pillow.
const LYING := Vector3(5.36, 0.66, 1.93)
const NIGHT_ON_HIM := Color(0.5, 0.53, 0.68)
## His last line is cut off after this long, or with a press.
const REPLY_SECONDS := 3.6
const SILENCE := 1.0
const SLIP_SECONDS := 7.0
const SLIP_LEAST := 1.0

@export var model: Node3D
@export var cereal_box: Node3D
@export var box_set_down: Node3D
@export var papers: Array[Node3D] = []
## The man from the shop, as he's dressed there (store.tscn).
@export var stranger_look := {}

var _bed: Node3D
var _street: AudioStreamPlayer
var _street_lamp: OmniLight3D
var _tries := 0


func _ready() -> void:
	Sound.surface = "wood"
	Sound.hush(1.0, 0.05)
	level_name = "last_night"
	dialogue_path = DIALOGUE
	await _setup_story()
	_ui.set_objective("")
	_memory_look()
	_furnish()
	for i in 3:
		await _tick()
	_play_beats()


func _beats() -> Array:
	return [["", _the_night_before], ["dream", _the_dream]]


## Faded, with soft dark edges.
func _memory_look() -> void:
	var over := CanvasLayer.new()
	add_child(over)
	var look := ColorRect.new()
	look.material = ShaderMaterial.new()
	look.material.shader = MEMORY
	look.mouse_filter = Control.MOUSE_FILTER_IGNORE
	look.set_anchors_preset(Control.PRESET_FULL_RECT)
	over.add_child(look)


## The flat as he left it, and what can be looked at.
func _furnish() -> void:
	cereal_box.global_position = box_set_down.global_position
	cereal_box.collect_hair()
	cereal_box.set_open(true, 0.0)
	for marker in model.get_children():
		if not marker.name.begins_with("apt_"):
			continue
		var look := Interactable.new()
		look.reach = 1.4
		if marker.name == "apt_bed":
			look.prompt = "Go to sleep"
			look.priority = 10
			look.reach = 1.7
			look.enabled = false
			_bed = look
		else:
			look.prompt = "Look"
			if _lines.has(String(marker.name)):
				look.lines_key = marker.name
			else:
				look.interacted.connect(_nothing_to_say.bind(marker))
		marker.add_child(look)

	# The streetlight outside, coming in at the window.
	_street_lamp = OmniLight3D.new()
	_street_lamp.light_color = Color(1.0, 0.72, 0.42)
	_street_lamp.light_energy = 0.9
	_street_lamp.omni_range = 3.2
	add_child(_street_lamp)
	_street_lamp.global_position = BY_THE_WINDOW + Vector3(0, 1.6, 0.45)

	# The street: a sound of its own, so it can go before the flat's does.
	_street = AudioStreamPlayer.new()
	_street.stream = load("res://assets/audio/amb_street.ogg")
	_street.stream.loop = true
	_street.volume_db = -60.0
	_street.bus = "Ambience"
	add_child(_street)


func _street_to(loudness: float, seconds: float) -> void:
	var from := db_to_linear(_street.volume_db)
	create_tween().tween_method(func(now: float) -> void:
		_street.volume_db = maxf(linear_to_db(now), -60.0), from, loudness, seconds)


# ---- the flat ---------------------------------------------------------------------------

func _the_night_before() -> void:
	_lock(true)
	_ui.fade(1.0, 0.0, WHITE)
	player.face(cereal_box.global_position - player.global_position)
	Sound.music("mus_apartment", 3.0)
	Sound.ambience("amb_apartment", 2.5)
	_street.play()
	_street_to(STREET_LOUDNESS, 2.5)
	_ui.show_card(_lines.caption)
	await _wait(2.4)
	_ui.show_card("")
	await _ui.fade(0.0, 1.8, WHITE)
	await _wait(0.9)
	await _say(_lines.thought_shop_man)
	_ui.close()
	await _wait(0.4)
	await _he_was_there()
	await _wait(0.7)
	await _talk(_lines.thought_sleep)

	_ui.set_objective(_lines.objectives.bed)
	_bed.enabled = true
	_mark([[_bed, 1.0]])
	_watch_the_window()
	await _bed.interacted
	_bed.enabled = false
	_mark([])
	_ui.set_objective("")
	await _to_sleep()


## The man from the shop, faint, by the window. Todd turns, and he's gone.
func _he_was_there() -> void:
	var man: CharacterBody3D = NPC.instantiate()
	man.role = "Idle"
	man.look_seed = 6060
	man.gender = 0
	man.build = 1
	man.outfit_overrides = stranger_look
	man.position = BY_THE_WINDOW
	add_child(man)
	man.set_physics_process(false)
	man.get_node("Collision").disabled = true
	var picture: Sprite3D = man.get_node("Sprite")
	picture.modulate.a = 0.0
	picture.set_sheet(_washed_out(picture.texture), null)
	Sound.play("low_tone", 0.8)
	var there := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	there.tween_property(picture, "modulate:a", FAINT, 0.9)
	await there.finished
	await _wait(0.7)
	player.face(BY_THE_WINDOW - player.global_position)
	await _wait(0.25)
	var gone := create_tween()
	for a: float in [0.0, FAINT, 0.0]:
		gone.tween_property(picture, "modulate:a", a, 0.1)
	await gone.finished
	man.queue_free()
	await _wait(0.6)


## Hardly more than a pale shape, like old footage.
func _washed_out(sheet: Texture2D) -> Texture2D:
	var image := sheet.get_image()
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if c.a > 0.0:
				image.set_pixel(x, y, Color(c.lerp(FADED, 0.42), c.a))
	return ImageTexture.create_from_image(image)


## If he goes over to look: nobody. The streetlight flickers, once.
func _watch_the_window() -> void:
	while is_inside_tree() and _bed.enabled:
		var away := player.global_position - BY_THE_WINDOW
		if Vector2(away.x, away.z).length() < 1.3:
			Sound.play("lamp_flicker", 0.7)
			var steady := _street_lamp.light_energy
			var flicker := create_tween()
			for share: float in [0.1, 0.8, 0.0, 1.0]:
				flicker.tween_property(_street_lamp, "light_energy", steady * share, 0.07)
				flicker.tween_interval(0.06)
			return
		await _tick()


## He looks at it, and that's all.
func _nothing_to_say(thing: Node3D) -> void:
	if _ui.busy:
		return
	_tries += 1
	_lock(true)
	player.velocity = Vector3.ZERO
	player.face(thing.global_position - player.global_position)
	await _wait(0.7)
	if _tries % TRIES == 0:
		await _say(_lines.not_tonight)
		_ui.close()
	_lock(false)


func _to_sleep() -> void:
	_lock(true)
	player.velocity = Vector3.ZERO
	player.face(LYING - player.global_position)
	await _wait(0.4)
	player.is_interacting = true
	await _wait(0.3)
	Sound.play("light_switch")
	_lights_out()
	player.is_interacting = false
	await _wait(0.9)

	# Down on top of the covers, coat and all.
	Sound.play("paper", 0.7)
	var asleep := Sprite3D.new()
	asleep.texture = ASLEEP
	asleep.pixel_size = 1.0 / 16.0
	asleep.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	asleep.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	asleep.no_depth_test = true   # (he's drawn upright: the bed would cut into him)
	asleep.modulate = Color(NIGHT_ON_HIM, 0.0)
	add_child(asleep)
	asleep.global_position = LYING
	var down := create_tween()
	down.tween_property(player.get_node("Sprite"), "modulate:a", 0.0, 0.45)
	down.tween_property(asleep, "modulate:a", 1.0, 0.45)
	await down.finished

	# The camera goes in on him, and the room goes quiet: the piano, the street,
	# then the flat itself.
	var camera := player.get_viewport().get_camera_3d()
	if "smoothing" in camera:
		camera.smoothing = 1.4
		camera.look_height = 0.0
		camera.target = asleep
	var game := get_tree().get_first_node_in_group("game")
	if game:
		create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT) \
				.tween_property(game, "zoom", 2.0, 5.5)
	Sound.music("", 2.0)
	await _wait(1.8)
	_street_to(0.0, 1.6)
	await _wait(2.0)
	Sound.ambience("", 1.6)
	await _wait(1.4)
	await _ui.fade(1.0, 2.2)
	if game:
		game.zoom = 1.0
	await _wait(0.6)


## Every lamp in the flat, with its shade.
func _lights_out() -> void:
	for marker in model.get_children():
		var glow := marker.get_node_or_null("Glow") as Light3D
		if glow:
			create_tween().tween_property(glow, "light_energy", 0.0, 0.12)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var shade := mesh.mesh.surface_get_material(i) as StandardMaterial3D
			if shade and shade.resource_name.contains("LampShade"):
				shade = shade.duplicate()
				shade.emission_enabled = false
				mesh.set_surface_override_material(i, shade)


# ---- the dream --------------------------------------------------------------------------

func _the_dream() -> void:
	_lock(true)
	_ui.set_objective("")
	_ui.fade(1.0, 0.0)
	_ui.dims_scene = false   # nothing in between them and the light
	var dream := Dream.new()
	add_child(dream)
	Sound.ambience("", 0.5)
	Sound.music("mus_dream", 3.5)
	await _ui.fade(0.0, 2.6)
	await _wait(1.8)
	await _say(_lines.dream_woman)
	_ui.close()
	await _wait(0.8)
	_cut_him_off()
	await _ui.say(_names.todd, _lines.dream_reply)

	# On the D.
	_ui.fade(1.0, 0.0)
	_ui.close()
	Sound.music("", 0.0)
	Sound.hush(0.0, 0.0)
	set_flag("mission_2_done")
	dream.queue_free()
	_ui.dims_scene = true
	await _wait(SILENCE)
	Sound.hush(1.0, 0.0)
	await _not_built_yet()


func _cut_him_off() -> void:
	await _wait(REPLY_SECONDS)
	if not flags.has("mission_2_done"):
		_ui.move_on()


## The chime is where mission 3 starts. Until that's there: a slip, and back to
## the opening screen. The save stays on the dream, so Continue has somewhere to go.
func _not_built_yet() -> void:
	Sound.play("pa_chime")
	await _wait(2.2)
	_ui.show_card(_lines.to_be_continued)
	var up := 0.0
	while up < SLIP_SECONDS:
		await _tick()
		up += get_physics_process_delta_time()
		if up > SLIP_LEAST and (StoryUI.next_pressed() or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
			break
	Curtain.to_title(get_tree())
