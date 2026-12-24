extends "res://scripts/story/story_director.gd"
## The walk home after the shift (from the Phaser version's street):
##   1. Todd steps out of the store. "Dark already."
##   2. He walks east along the shop-side pavement. People pass both ways,
##      cars go by; shop doors, the bus stop, the bench, the newspaper box
##      and a missing-cat poster can be looked at.
##   3. About halfway he feels watched: a figure in a coat and cap at the far
##      end, by the store. The camera looks back; the streetlight over him
##      flickers, and when it comes back he's gone.
##   4. Todd reaches his door at the end of the street and goes in
##      (scenes/interiors/apartment.tscn).
##
## All the words come from data/dialogue/prologue_street.json.

const DIALOGUE := "res://data/dialogue/prologue_street.json"
const APARTMENT := "res://scenes/interiors/apartment.tscn"

## Markers: Spawn, GlanceTrigger (crossing its x starts the glance back),
## FigureSpot (where the figure stands).
@export var points: Node3D
## street_setup.gd: the streetlights, to flicker one.
@export var setup: Node
@export var walkers: Node3D
@export var npc_scene: PackedScene
## Where story NPCs are added.
@export var container: Node3D
## Todd's front door: an Interactable child, used to go in.
@export var home_door: Node3D
## The figure: the same coat and cap as the man in the shop.
@export var stranger_look := {}


func _ready() -> void:
	Sound.surface = "pavement"
	Sound.hush(1.0, 0.05)
	Sound.music("")
	Sound.ambience("amb_street", 2.5)
	level_name = "street"
	dialogue_path = DIALOGUE
	await _setup_story()
	_interactable(home_door).enabled = false
	for i in 3:
		await _tick()
	_play_beats()


func _beats() -> Array:
	return [["", _out_of_the_store], ["watched", _home_from_there]]


## 1. Out of the store, into the dark.
## 2-3. Halfway along, someone's watching.
func _out_of_the_store() -> void:
	_lock(true)
	player.face(Vector3(1, 0, 0))
	await _ui.fade(0.0, 0.8)
	await _talk(_lines.thought_street_enter)
	_ui.set_objective(_lines.objectives.go_home)
	_mark([[home_door, 2.4]])
	var glance_x: float = points.get_node("GlanceTrigger").global_position.x
	while player.global_position.x < glance_x or _ui.busy or not player.controls_enabled:
		await _tick()
	await _glance_back()


## 4. Home.
func _home_from_there() -> void:
	_ui.set_objective(_lines.objectives.go_home)
	_mark([[home_door, 2.4]])
	var door_use := _interactable(home_door)
	door_use.enabled = true
	await door_use.interacted
	_mark([])
	_ui.set_objective("")
	player.face(home_door.global_position - player.global_position)
	set_flag("home")
	_lock(true)
	Sound.play("door_open")
	Sound.ambience("", 1.0)
	await _ui.fade(1.0, 1.0)
	_change_level(APARTMENT)


## "Is someone following me?"
func _glance_back() -> void:
	set_flag("street_glance")
	_lock(true)
	player.velocity = Vector3.ZERO
	var spot: Node3D = points.get_node("FigureSpot")
	var figure := _spawn_figure(spot)
	Sound.hush(0.2, 1.2)   # the street goes quiet
	await _wait(0.3)
	await _say(_lines.thought_glance_1)
	_ui.close()
	player.face(spot.global_position - player.global_position)
	await _wait(0.4)

	# The camera looks back down the street at him.
	var cam := player.get_viewport().get_camera_3d()
	Sound.play("low_tone")
	var look := Node3D.new()
	add_child(look)
	look.global_position = player.global_position
	cam.target = look
	var pan := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pan.tween_property(look, "global_position", spot.global_position, 1.6)
	await _wait(2.0)
	await _say(_lines.thought_glance_2)
	_ui.close()

	# The streetlight above him flickers... and when it comes back, he's gone.
	var lamp: OmniLight3D = setup.nearest_lamp(spot.global_position.x)
	Sound.play("lamp_flicker")
	for seconds in [0.12, 0.09, 0.16, 0.07]:
		lamp.visible = false
		await _wait(seconds)
		lamp.visible = true
		await _wait(seconds)
	lamp.visible = false
	figure.queue_free()
	await _wait(0.38)
	lamp.visible = true
	await _wait(0.9)

	pan = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pan.tween_property(look, "global_position", player.global_position, 1.1)
	await pan.finished
	cam.target = player
	look.queue_free()
	player.face(Vector3(1, 0, 0))
	Sound.hush(1.0, 2.5)
	await _talk(_lines.thought_glance_3)


## The man from the shop (or someone like him): standing still by the store,
## looking this way, a little darker than everyone else.
func _spawn_figure(spot: Node3D) -> CharacterBody3D:
	var figure: CharacterBody3D = npc_scene.instantiate()
	figure.role = "Idle"
	figure.look_seed = 6060
	figure.gender = 0
	figure.build = 1
	figure.outfit_overrides = stranger_look
	container.add_child(figure)
	figure.global_position = spot.global_position
	figure.face(player.global_position - spot.global_position)
	figure.get_node("Sprite").modulate = Color(0.62, 0.62, 0.74)
	if figure.has_node("SmallTalk"):
		figure.get_node("SmallTalk").queue_free()
	return figure
