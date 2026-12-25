extends "res://scripts/story/story_director.gd"
## Chapter 1, mission 1: the letter (the old game's train scene, with J.R.'s
## letter fitted into it).
##   1. The train goes by outside, at first light, in the forest round the town
##      (scenes/cutscenes/train_passing.tscn).
##   2. Inside: Todd at a window seat with the letter in his hands. He can get up
##      and look round the carriage, or read it (letter_ui.gd).
##   3. Read to the end, the player marks the lines that aren't right. Three of
##      the five are enough: the letter can be folded up then, or gone on with.
##   4. "Old habits." His old thoughts, then he stares out: the camera goes into
##      the window and everything goes white.
##
## All the words come from data/dialogue/chapter_1_train.json.

const DIALOGUE := "res://data/dialogue/chapter_1_train.json"
const OUTSIDE := "res://scenes/cutscenes/train_passing.tscn"
const LetterUI := preload("res://scripts/ui/letter_ui.gd")
const Curtain := preload("res://scripts/ui/curtain.gd")
const ENOUGH := 3
## This many wrong ones, and the letter gives something away.
const WRONG_FOR_SMUDGE := 3
const WHITE := Color8(242, 240, 229)
## Look-ats, and how far along the carriage from the model's marker they go
## (the ticket's and the rack's are in the same place).
const LOOK_ATS := {"train_ticket": 0.0, "train_rack": 2.6, "train_seats": 0.0, "train_cord": 0.0}
const PASSENGER_FACES := Vector3(1, 0, 0)    # left, on screen
const TODD_FACES := Vector3(-1, 0, 0)        # right, the way it's going
## The window beside him.
const WINDOW := "Window_2"
## The slip that stands in for mission 2 goes by itself after this long, or with
## a press once it's been up for a moment.
const SLIP_SECONDS := 7.0
const SLIP_LEAST := 1.0

## train_carriage.gd: the carriage, with its camera.
@export var carriage: Node3D
@export var model: Node3D
@export var passenger: CharacterBody3D

var _seated := false
var _seat: Node3D            # "Sit down", while he's up
var _paper: Sprite3D         # the letter, in his hands
var _letter: CanvasLayer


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
	return [["", _outside], ["letter", _the_letter], ["lines", _what_is_wrong], ["old_habits", _old_habits]]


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


## What the model hasn't got: Todd's letter, the seat, and what to look at.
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

	var sheet := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("f2f0e5"))
	sheet.fill_rect(Rect2i(0, 3, 4, 1), Color("b8b5b9"))
	_paper = Sprite3D.new()
	_paper.texture = ImageTexture.create_from_image(sheet)
	_paper.pixel_size = 1.0 / 16.0
	_paper.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_paper.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_paper.render_priority = 2
	_paper.visible = false
	model.get_node("Todd_Seat").add_child(_paper)
	_paper.position = Vector3(-0.3, 0.72, -0.2)

	# (Glass that light comes through.)
	for pane: MeshInstance3D in model.find_children("Window_?", "MeshInstance3D"):
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Asleep, more or less.
	passenger.global_position = model.get_node("Passenger_Seat").global_position
	passenger.set_physics_process(false)
	passenger.facing = PASSENGER_FACES
	passenger.action = "sit"


func _the_letter() -> void:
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
	_ui.set_objective(_lines.objectives.read)
	while not flags.has("letter_read"):
		await _until_he_reads()
		_open_letter()
		await _letter_down()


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
	_paper.visible = true
	_seated = true


func _stand() -> void:
	_seated = false
	_paper.visible = false
	_ui.show_prompt("")
	player.action = ""
	player.global_position = model.get_node("Aisle_Start").global_position + Vector3(0, 0.02, 0)
	player.set_physics_process(true)
	_seat.enabled = true
	_lock(false)


## The player's own time: he sits with the letter until they press the key for
## it, or gets up when they push him anywhere.
func _until_he_reads() -> void:
	var let_go := false
	while true:
		await _tick()
		if not _seated:
			let_go = false
			continue
		if _ui.busy or _ui.recently_closed():
			continue
		if _ui.prompt == "":
			_ui.show_prompt("Read the letter", "look")
		var push := Input.get_vector("move_left", "move_right", "move_up", "move_down").length()
		let_go = let_go or push < 0.2
		if let_go and push > 0.4:
			_stand()
		elif Input.is_action_just_pressed("interact"):
			_ui.show_prompt("")
			return


# ---- 3. the letter --------------------------------------------------------------------

func _open_letter() -> void:
	_paper.visible = false
	_letter = LetterUI.new()
	_letter.letter = _lines.letter
	_letter.right = _found("letter_marks").duplicate()
	_letter.wrong = _found("letter_wrong").duplicate()
	_letter.smudged = _found("letter_wrong").size() >= WRONG_FOR_SMUDGE
	_letter.enough = _found("letter_marks").size() >= ENOUGH
	_letter.read_through.connect(func() -> void: set_flag("letter_read"))
	_letter.marked.connect(_on_marked)
	get_tree().root.add_child(_letter)


## Until it's put away, or (the first time) been read to the end.
func _letter_down() -> void:
	var reading := not flags.has("letter_read")
	while is_instance_valid(_letter) and not _letter.is_queued_for_deletion():
		if reading and flags.has("letter_read"):
			return   # still in his hands: the next beat goes on from here
		await _tick()
	_letter = null
	_paper.visible = true
	for i in 10:   # so the press that put it away doesn't pick it up again
		await _tick()


func _found(flag: String) -> Array:
	return flags.get(flag, [])


func _what_is_wrong() -> void:
	carriage.follows = true
	var carrying_on := is_instance_valid(_letter)
	if not carrying_on:   # from a save
		_sit()
		Sound.ambience("amb_train", 1.0)
		Sound.music("mus_train", 3.0)
		await _tick()
		carriage.camera.snap()
		_ui.fade(0.0, 1.0)
	_ui.set_objective(_lines.objectives.wrong)
	while _found("letter_marks").size() < ENOUGH:
		if not is_instance_valid(_letter):
			await _until_he_reads()
			_open_letter()
		if not flags.has("letter_taught"):
			set_flag("letter_taught")
			await _say(_lines.thought_letter_read)
			_ui.close()
		_letter.set_marking()
		await _letter_down()


## One line picked out: right or not, he has something to say about it.
func _on_marked(line: String) -> void:
	var is_right: bool = _lines.marks.has(line)
	var flag := "letter_marks" if is_right else "letter_wrong"
	set_flag(flag, _found(flag) + [line])
	_letter.show_mark(line, is_right)
	var so_far := _found(flag).size()
	await _say(_lines.marks[line] if is_right else _lines.thought_mark_wrong)
	if is_right and so_far == _lines.marks.size():
		await _say(_lines.thought_all_five)
	_ui.close()
	if not is_instance_valid(_letter):
		return
	if not is_right and so_far == WRONG_FOR_SMUDGE:
		_letter.smudge()
	elif is_right and so_far == ENOUGH:
		_letter.enough = true
		_ui.set_objective("[x] " + _lines.objectives.wrong)
	elif is_right and so_far == _lines.marks.size():
		await _wait(0.6)
		if is_instance_valid(_letter):
			_letter.finish()


# ---- 4. out of the window ---------------------------------------------------------------

func _old_habits() -> void:
	carriage.follows = true
	if not _seated:   # from a save
		_sit()
		Sound.ambience("amb_train", 1.0)
		Sound.music("mus_train", 3.0)
		for i in 3:
			await _tick()
		carriage.camera.snap()
		await _ui.fade(0.0, 1.0)
	_ui.set_objective("")
	_lock(true)
	_paper.visible = false   # folded, and away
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
	await _not_built_yet()


## Mission 2 opens on this white. Until it's there: a slip, and back to the
## opening screen. The save stays on this beat, so Continue has somewhere to go.
func _not_built_yet() -> void:
	await _wait(0.8)
	_ui.show_card(_lines.to_be_continued)
	var up := 0.0
	while up < SLIP_SECONDS:
		await _tick()
		up += get_physics_process_delta_time()
		if up > SLIP_LEAST and (StoryUI.next_pressed() or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
			break
	Curtain.to_title(get_tree())
