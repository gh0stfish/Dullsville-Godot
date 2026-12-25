extends "res://scripts/story/story_director.gd"
## Chapter 1, mission 3, first half: Dullsville station, from inside the train.
## The chime wakes him and the train comes in while the player walks him to the
## door. The door's button only lights once the train has stopped; before that it
## just clicks. If he stays on, the loudspeaker says it again, a little louder,
## and the train waits for ever. Through the door is the station (station.tscn).
##
## All the words come from data/dialogue/chapter_1_arrival.json.

const DIALOGUE := "res://data/dialogue/chapter_1_arrival.json"
const STATION := "res://scenes/exteriors/station.tscn"
## Look-ats, and how far along from the model's marker each one goes.
const LOOK_ATS := {"train_ticket": 0.0, "train_rack": 2.6, "train_seats": 0.0, "train_cord": 0.0}
const PASSENGER_FACES := Vector3(1, 0, 0)
const TODD_FACES := Vector3(-1, 0, 0)
## The button, beside the door.
const BUTTON_AT := Vector3(-6.62, 1.25, 1.28)
const BUTTON_OFF := Color("4a4a50")
const BUTTON_ON := Color("8fd15a")
const SAY_IT_AGAIN := 20.0   # seconds
const LOUDER := 0.3

## train_carriage.gd: the carriage, with its camera.
@export var carriage: Node3D
@export var model: Node3D
@export var passenger: CharacterBody3D

var _letter: Sprite3D
var _door: Node3D          # the interactable
var _lamp: StandardMaterial3D
var _stopped := false
var _leaving := false
var _station: PackedScene  # kept, so it's only loaded once


func _ready() -> void:
	Sound.surface = "tile"
	level_name = "arrival"
	dialogue_path = DIALOGUE
	await _setup_story()
	_ui.fade(1.0, 0.0)
	_ui.set_objective("")
	_furnish()
	# The town is big: it's fetched while he's still on the train.
	ResourceLoader.load_threaded_request(STATION)
	for i in 3:
		await _tick()
	_play_beats()


func _beats() -> Array:
	return [["", _wake_up]]


func _furnish() -> void:
	for key: String in LOOK_ATS:
		var look := Interactable.new()
		look.prompt = "Look"
		look.lines_key = key
		look.reach = 0.9
		model.get_node(key).add_child(look)
		look.position.x = LOOK_ATS[key]
	_door = Interactable.new()
	_door.prompt = "Press the button"
	_door.kind = "door"
	_door.reach = 1.0
	_door.priority = 2
	_door.interacted.connect(_press_button)
	model.get_node("train_door").add_child(_door)
	_door.position.z = -0.4

	var button := MeshInstance3D.new()
	button.mesh = BoxMesh.new()
	button.mesh.size = Vector3(0.19, 0.25, 0.1)
	_lamp = StandardMaterial3D.new()
	_lamp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lamp.albedo_color = BUTTON_OFF
	button.material_override = _lamp
	model.add_child(button)
	button.position = BUTTON_AT

	# The letter, still in his hands.
	var sheet := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("f2f0e5"))
	sheet.fill_rect(Rect2i(0, 3, 4, 1), Color("b8b5b9"))
	_letter = Sprite3D.new()
	_letter.texture = ImageTexture.create_from_image(sheet)
	_letter.pixel_size = 1.0 / 16.0
	_letter.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_letter.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_letter.render_priority = 2
	model.get_node("Todd_Seat").add_child(_letter)
	_letter.position = Vector3(-0.3, 0.72, -0.2)

	for pane: MeshInstance3D in model.find_children("Window_?", "MeshInstance3D"):
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	passenger.global_position = model.get_node("Passenger_Seat").global_position
	passenger.set_physics_process(false)
	passenger.facing = PASSENGER_FACES
	passenger.action = "sit"


func _wake_up() -> void:
	_lock(true)
	await _tick()   # (lets go of the prompt where he started)
	await _tick()
	player.set_physics_process(false)
	player.global_position = model.get_node("Todd_Seat").global_position
	player.face(TODD_FACES)
	player.action = "sit"
	await _tick()
	carriage.camera.snap()

	Sound.hush(1.0, 0.0)
	Sound.play("pa_chime")
	await _wait(0.7)
	Sound.ambience("amb_train", 1.2)
	_ui.fade(0.0, 0.6)
	await _wait(1.6)
	await _say(_lines.announcement)
	_ui.close()
	_ui.set_objective(_lines.objectives.get_off)
	_pull_in()
	await _until_he_gets_up()
	_letter.visible = false
	Sound.play("paper")
	player.action = ""
	player.global_position = model.get_node("Aisle_Start").global_position + Vector3(0, 0.02, 0)
	player.set_physics_process(true)
	_lock(false)
	await _until_he_leaves()


## He gets up when the player pushes him anywhere, or presses the key.
func _until_he_gets_up() -> void:
	var let_go := false
	while true:
		await _tick()
		if _ui.busy or _ui.recently_closed():
			continue
		if _ui.prompt == "":
			_ui.show_prompt("Get up", "use")
		var push := Input.get_vector("move_left", "move_right", "move_up", "move_down").length()
		let_go = let_go or push < 0.2
		if (let_go and push > 0.4) or Input.is_action_just_pressed("interact"):
			_ui.show_prompt("")
			await _tick()
			return


## The train slows into the station, whatever he's doing.
func _pull_in() -> void:
	await _wait(1.2)
	carriage.arrive()
	await carriage.braking
	Sound.play("train_brake")
	Sound.ambience("", 5.0)
	await carriage.stopped
	await _wait(0.7)
	Sound.play("door_button", 0.6)
	_lamp.albedo_color = BUTTON_ON
	_stopped = true


func _press_button() -> void:
	Sound.play("door_button")
	if not _stopped or _leaving:
		return
	_leaving = true


func _until_he_leaves() -> void:
	var waited := 0.0
	var loud := 1.0
	while not _leaving:
		await _tick()
		if _stopped and player.controls_enabled:
			waited += get_physics_process_delta_time()
		if waited > SAY_IT_AGAIN:
			waited = 0.0
			loud = minf(loud + LOUDER, 2.2)
			Sound.play("pa_chime", loud)
			await _talk(_lines.announcement)
	await _get_off()


func _get_off() -> void:
	_lock(true)
	_door.enabled = false
	carriage.follows = false
	Sound.play("train_door")
	var door: Node3D = model.get_node("Door_End")
	var slide := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	slide.tween_property(door, "position:x", door.position.x + float(door.get_meta("extras", {}).get("slides", 1.0)), 1.1)
	await slide.finished
	_ui.set_objective("[x] " + _lines.objectives.get_off)

	# Out through it.
	player.set_physics_process(false)
	player.is_moving = true
	var at: Vector3 = model.get_node("train_door").global_position
	player.face(Vector3(at.x - player.global_position.x, 0.0, at.z - player.global_position.z))
	var out := create_tween()
	out.tween_property(player, "global_position", Vector3(at.x, player.global_position.y, at.z), 0.35)
	out.tween_callback(player.face.bind(Vector3(0, 0, 1)))
	out.tween_property(player, "global_position", Vector3(at.x, player.global_position.y, at.z + 1.5), 0.7)
	await _wait(0.6)
	await _ui.fade(1.0, 0.6)
	player.is_moving = false
	_station = ResourceLoader.load_threaded_get(STATION)
	_change_level(STATION)
