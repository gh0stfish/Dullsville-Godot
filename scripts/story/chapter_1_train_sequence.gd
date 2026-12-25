extends "res://scripts/story/story_director.gd"
## Chapter 1, mission 1: the train (the old game's train scene).
##   1. The train goes by outside, at first light, in the forest round the town
##      (scenes/cutscenes/train_passing.tscn).
##   2. Inside: Todd at a window seat. He can get up and look round the carriage,
##      or look out of the window.
##   3. His old thoughts, then he stares out: the camera goes into the window and
##      everything goes white: the night before (mission 2), when he read J.R.'s
##      letter.
##
## All the words come from data/dialogue/chapter_1_train.json.

const DIALOGUE := "res://data/dialogue/chapter_1_train.json"
const LAST_NIGHT := "res://scenes/interiors/last_night.tscn"
const OUTSIDE := "res://scenes/cutscenes/train_passing.tscn"
const WHITE := Color8(242, 240, 229)
## Look-ats, and how far along the carriage from the model's marker they go
## (the ticket's and the rack's are in the same place).
const LOOK_ATS := {"train_ticket": 0.0, "train_rack": 2.6, "train_seats": 0.0, "train_cord": 0.0}
const PASSENGER_FACES := Vector3(1, 0, 0)    # left, on screen
const TODD_FACES := Vector3(-1, 0, 0)        # right, the way it's going
## The window beside him.
const WINDOW := "Window_2"

## train_carriage.gd: the carriage, with its camera.
@export var carriage: Node3D
@export var model: Node3D
@export var passenger: CharacterBody3D

var _seated := false
var _seat: Node3D            # "Sit down", while he's up


func _ready() -> void:
	Sound.surface = "tile"
	Sound.hush(1.0, 0.05)
	level_name = "train"
	dialogue_path = DIALOGUE
	carriage.visible = false
	await _setup_story()
	_ui.fade(1.0, 0.0)
	_ui.set_objective("")
	_furnish()
	if _from != "":
		_go_inside()
	for i in 3:
		await _tick()
	_play_beats()


func _beats() -> Array:
	return [["", _outside], ["window", _by_the_window]]


## (The letter used to be read here.)
func _renamed_beats() -> Dictionary:
	return {"letter": "window", "lines": "window", "old_habits": "window"}


# ---- 1. outside -----------------------------------------------------------------------

func _outside() -> void:
	_lock(true)
	var shot: Node3D = (load(OUTSIDE) as PackedScene).instantiate()
	add_child(shot)
	shot.get_node("Camera3D").make_current()
	_camera_changed()
	Sound.ambience("amb_train", 2.0)
	Sound.hush(0.9, 0.05)   # further off than it will be inside
	Sound.music("mus_train", 3.0)
	for i in 4:
		await _tick()   # the first frames of the town are slow ones
	await _ui.fade(0.0, 1.5)
	await _wait(1.1)
	Sound.play("train_horn", 0.8)
	await _wait(5.0)
	await _ui.fade(1.0, 1.0)
	remove_child(shot)
	shot.queue_free()
	Sound.hush(1.0, 0.8)
	_go_inside()


func _camera_changed() -> void:
	var game := get_tree().get_first_node_in_group("game")
	if game:
		game.camera_changed()


# ---- 2. inside ------------------------------------------------------------------------

func _go_inside() -> void:
	carriage.visible = true
	carriage.camera.make_current()
	_camera_changed()


## What the model hasn't got: the seat, and what to look at.
func _furnish() -> void:
	for key: String in LOOK_ATS:
		var look := Interactable.new()
		look.prompt = "Look"
		look.lines_key = key
		look.reach = 0.9
		model.get_node(key).add_child(look)
		look.position.x = LOOK_ATS[key]
	_seat = Interactable.new()
	_seat.prompt = "Sit down"
	_seat.kind = "sit"
	_seat.reach = 1.45
	_seat.priority = 1
	_seat.enabled = false
	model.get_node("Todd_Seat").add_child(_seat)
	_seat.interacted.connect(_sit)

	# (Glass that light comes through.)
	for pane: MeshInstance3D in model.find_children("Window_?", "MeshInstance3D"):
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Asleep, more or less.
	passenger.global_position = model.get_node("Passenger_Seat").global_position
	passenger.set_physics_process(false)
	passenger.facing = PASSENGER_FACES
	passenger.action = "sit"


func _by_the_window() -> void:
	_sit()
	Sound.ambience("amb_train", 1.0)
	Sound.music("mus_train", 3.0)
	_ui.set_objective("")
	# In from the window to him.
	carriage.follows = false
	var spot: Node3D = carriage.camera_spot
	spot.position.x = carriage.keep_inside(-1.0)
	carriage.camera.snap()
	_ui.fade(0.0, 1.4)
	var ease_in := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	ease_in.tween_property(spot, "position:x", carriage.keep_inside(player.global_position.x - 0.9), 3.2)
	await ease_in.finished
	carriage.follows = true
	_ui.set_objective(_lines.objectives.window)
	await _until_he_looks_out()
	_ui.set_objective("")
	await _drifts_off()


## Seated he's part of the furniture: no walking, no bumping into the table.
func _sit() -> void:
	_lock(true)
	_seat.enabled = false
	await _tick()   # (lets go of the prompt for the seat)
	await _tick()
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	player.is_moving = false
	player.is_running = false
	player.global_position = model.get_node("Todd_Seat").global_position
	player.face(TODD_FACES)
	player.action = "sit"
	_seated = true


func _stand() -> void:
	_seated = false
	_ui.show_prompt("")
	player.action = ""
	player.global_position = model.get_node("Aisle_Start").global_position + Vector3(0, 0.02, 0)
	player.set_physics_process(true)
	_seat.enabled = true
	_lock(false)


## The player's own time: he sits there until they press the key to look out, or
## gets up when they push him anywhere.
func _until_he_looks_out() -> void:
	var let_go := false
	while true:
		await _tick()
		if not _seated:
			let_go = false
			continue
		if _ui.busy or _ui.recently_closed():
			continue
		if _ui.prompt == "":
			_ui.show_prompt("Look out of the window", "look")
		var push := Input.get_vector("move_left", "move_right", "move_up", "move_down").length()
		let_go = let_go or push < 0.2
		if let_go and push > 0.4:
			_stand()
		elif Input.is_action_just_pressed("interact"):
			_ui.show_prompt("")
			return


# ---- 3. out of the window ---------------------------------------------------------------

func _drifts_off() -> void:
	_lock(true)
	await _wait(0.5)
	await _say(_lines.thought_train)
	_ui.close()
	await _wait(1.6)

	# He stares out. Into the window, and it all goes white.
	carriage.follows = false
	var spot: Node3D = carriage.camera_spot
	var window: Vector3 = model.get_node(WINDOW).global_position + Vector3(0, 0.45, 0)
	var game := get_tree().get_first_node_in_group("game")
	var go := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	go.tween_property(spot, "global_position", window, 2.6).set_ease(Tween.EASE_IN_OUT)
	if game:
		go.tween_property(game, "zoom", 4.0, 2.6)
	Sound.music("", 2.6)
	Sound.ambience("", 2.6)
	await _wait(1.5)
	await _ui.fade(1.0, 1.5, WHITE)
	set_flag("mission_1_done")
	await _wait(0.8)
	_change_level(LAST_NIGHT)   # which opens on this white
