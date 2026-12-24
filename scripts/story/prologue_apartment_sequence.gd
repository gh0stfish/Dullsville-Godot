extends "res://scripts/story/story_director.gd"
## Todd's flat, the end of the prologue:
##   1. He comes in from the street. The player walks him to the kitchen
##      table; he takes the cereal box out of his coat and puts it down.
##      "Home." ... "Lighter than it should be."
##   2. The inspect view opens on the box. In any order: the ginger hair
##      caught under the flap ("Hair strand collected", and Todd: "A strand
##      of hair? Ginger, could mean something."), and the flap, which
##      opens; looking inside: "No cereal. Just... paper."
##   3. The box is tipped up over the table: the papers fall out, the train
##      ticket with a letter folded behind it. In the inspect view: read the
##      ticket, then slide the letter out in front and unfold it.
##   4. "A letter from J.R. It's been a while." The prologue ends on that
##      line, by itself: a pause on the letter, a slow fade, to be continued,
##      and back to the opening screen.
## Around the flat Todd can look at things (the old game's apt_* lines, at
## the Blender model's apt_* markers).
##
## All the words come from data/dialogue/prologue_apartment.json.

const DIALOGUE := "res://data/dialogue/prologue_apartment.json"
const Curtain := preload("res://scripts/ui/curtain.gd")

## The instanced apartment.glb (its apt_* markers get look-at lines).
@export var model: Node3D
## The swapped cereal box (scenes/props/cereal_box.tscn), with an Inspectable
## child; hidden until Todd puts it down.
@export var cereal_box: Node3D
## On the table where the box goes, with an Interactable child ("Put down").
@export var table_spot: Node3D
## Where the box ends up once it's been emptied.
@export var box_set_down: Node3D
## What's in the box (scenes/props/paper_stack.tscn: the ticket and the
## folded letter), with an Inspectable child, placed where it lands on the
## table; hidden until it falls out.
@export var papers: Array[Node3D] = []

## The last line moves on by itself after this long (or with the interact
## key), then the letter stays up for a moment before the fade.
const LAST_LINE_SECONDS := 4.0
const ENDING_PAUSE := 1.2
## The "to be continued" slip goes by itself after this long, or with a press
## once it's been up for a moment.
const SLIP_SECONDS := 7.0
const SLIP_LEAST := 1.0

var _closeup: Camera3D
var _closeup_from: Camera3D


func _ready() -> void:
	Sound.surface = "wood"
	Sound.hush(1.0, 0.05)
	Sound.music("")
	Sound.ambience("amb_apartment", 2.0)   # hardly anything
	Sound.play("door_close")
	level_name = "apartment"
	dialogue_path = DIALOGUE
	await _setup_story()
	_add_look_ats()
	cereal_box.visible = false
	for paper in papers:
		paper.visible = false
	_inspect(cereal_box).found.connect(_on_box_clue)
	for paper in papers:
		_inspect(paper).found.connect(_on_paper_clue)
	if _from == "papers":
		_already_emptied()
	for i in 3:
		await _tick()
	_play_beats()


func _beats() -> Array:
	return [["", _home_with_the_box], ["papers", _the_papers]]


## Continuing from the papers: they're on the table, and the empty box is out
## of the way.
func _already_emptied() -> void:
	cereal_box.global_position = box_set_down.global_position
	cereal_box.visible = true
	cereal_box.collect_hair()
	cereal_box.set_open(true, 0.0)
	for paper in papers:
		paper.visible = true


## 1. Home, and to the table.
## 2. A closer look at the box, until it's been emptied.
func _home_with_the_box() -> void:
	_lock(true)
	player.face(table_spot.global_position - player.global_position)
	await _ui.fade(0.0, 0.8)
	_ui.set_objective(_lines.objectives.table)
	var put_down := _interactable(table_spot)
	put_down.enabled = true
	_mark([[table_spot, 0.45]])
	_lock(false)
	await put_down.interacted
	put_down.enabled = false
	_mark([])
	_ui.set_objective("")
	await _put_box_down()
	await _talk(_lines.thought_home_arrive)
	await _talk(_lines.thought_box_m9)

	# Straight into the inspect view. It can be picked up
	# again from the table until the box is emptied.
	_ui.set_objective(_lines.objectives.box)
	var box_look := _inspect(cereal_box)
	box_look.enabled = true
	box_look.open_view()
	while not flags.has("box_emptied"):
		await _tick()
	box_look.enabled = false


## 3. The papers on the table.
## 4. The end of the prologue: fades out on the letter.
func _the_papers() -> void:
	_ui.set_objective(_lines.objectives.papers)
	for paper in papers:
		_inspect(paper).enabled = true
	_mark([[papers[0], 0.35]])
	while not flags.has("read_letter"):
		await _tick()

	_mark([])
	set_flag("prologue_done")
	await _wait(ENDING_PAUSE)
	await _ui.fade(1.0, 2.0)
	for paper in papers:
		_inspect(paper).close_view()
	_lock(true)
	if get_tree().get_first_node_in_group("game"):
		Save.finish()   # nothing to continue until there's a Chapter 1
	_ui.show_card(_lines.to_be_continued)
	await _slip_read()
	Sound.music("", 1.5)
	Sound.ambience("", 1.5)
	Curtain.to_title(get_tree())


## (Everything's black but the slip, so a click or tap anywhere counts.)
func _slip_read() -> void:
	var up := 0.0
	while up < SLIP_SECONDS:
		await _tick()
		up += get_physics_process_delta_time()
		if up > SLIP_LEAST and (StoryUI.next_pressed()
				or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
			return


## Todd takes the box out of his coat and sets it down on the table.
func _put_box_down() -> void:
	_lock(true)
	player.velocity = Vector3.ZERO
	player.face(table_spot.global_position - player.global_position)
	player.is_interacting = true
	var rest := cereal_box.global_transform
	var hand: Vector3 = player.global_position + player.facing * 0.3 + Vector3.UP * 1.0
	cereal_box.global_position = hand
	cereal_box.visible = true
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(cereal_box, "global_transform", rest, 0.55)
	await tween.finished
	Sound.play("box_pickup")
	player.is_interacting = false
	set_flag("box_on_table")


func _on_box_clue(clue: String) -> void:
	match clue:
		"hair":
			_ui.notify(_lines.hair_collected)
			set_flag("hair_strand")
			await _say(_lines.thought_hair)
			_ui.close()
		"contents":
			await _say(_lines.thought_box_open)
			_ui.close()
			set_flag("box_opened")
			_inspect(cereal_box).close_view()
			await get_tree().process_frame
			await _empty_box()
			set_flag("box_emptied")


func _on_paper_clue(clue: String) -> void:
	match clue:
		"ticket":
			await _say(_lines.thought_ticket)
			_ui.close()
			set_flag("read_ticket")
		"letter":
			Sound.music("mus_apartment", 2.5)   # the first music since the shop
			for paper in papers:
				_inspect(paper).hold_view()   # nothing to put down: it ends here
			_ui.set_objective("")
			_move_on_after(LAST_LINE_SECONDS)
			await _say(_lines.thought_letter)
			_ui.close()
			set_flag("read_letter")


func _move_on_after(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout
	if not flags.has("read_letter"):
		_ui.move_on()


## The box tipped up over the table, close up: the papers fall out.
func _empty_box() -> void:
	_lock(true)
	var spot := table_spot.global_position
	var toward := player.get_viewport().get_camera_3d().global_basis.z
	toward.y = 0.0
	_closeup_from = player.get_viewport().get_camera_3d()
	_closeup = Camera3D.new()
	_closeup.fov = 40.0
	_closeup.near = 0.02
	add_child(_closeup)
	_closeup.global_position = spot + toward.normalized() * 1.0 + Vector3.UP * 0.85
	_closeup.look_at(spot + Vector3.UP * 0.12, Vector3.UP)
	_closeup.current = true
	var landing: Array = []
	for paper in papers:
		landing.append(paper.global_position)
	Sound.play("box_open")
	await cereal_box.flip_and_empty(papers, landing, box_set_down.global_position)
	await get_tree().create_timer(0.5, false).timeout
	if is_instance_valid(_closeup_from):
		_closeup_from.current = true
		if _closeup_from.has_method("snap"):
			_closeup_from.snap()
	_closeup.queue_free()
	_closeup = null
	_lock(false)


## Look-at lines for the flat: an Interactable at each apt_* marker that has
## lines in the dialogue file.
func _add_look_ats() -> void:
	for marker in model.get_children():
		if not marker.name.begins_with("apt_") or not _lines.has(String(marker.name)):
			continue
		var look := Interactable.new()
		look.prompt = "Look"
		look.lines_key = marker.name
		look.reach = 1.4
		marker.add_child(look)


func _inspect(thing: Node3D) -> Node3D:
	return thing.get_node("Inspect")

