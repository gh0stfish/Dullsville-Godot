extends "res://scripts/systems/interactable.gd"
## Something worth a closer look. It stays hidden until the player switches
## inspect mode on (inspect_mode.gd, the inspect button): then it glows, gets
## a blue marker, and in reach shows "Inspect". Using it opens the inspect
## view (inspect_ui.gd) with `inspect_scene`, where the player turns it over
## and clicks its parts.
##
## Put it as a child of the thing (the glow goes on the parent's meshes, or on
## `highlight` if set). The story script listens to `found` (each time a clue
## is looked at, to play its line) and `inspected` for when the view is put down.

signal found(clue: String)
signal inspected(clues: Array)

const InspectUI := preload("res://scripts/ui/inspect_ui.gd")

## What floats in the inspect view (its root has make_inspectable() etc.).
@export var inspect_scene: PackedScene
## What glows in inspect mode. Empty = the parent.
@export var highlight: Node3D
## Marker height above this node.
@export var marker_height := 0.6
## Hidden until inspect mode is on (things to spot). Off: an ordinary
## "Inspect" anyone can use, like papers on a table.
@export var needs_inspect_mode := true

## The view's Done button. Off when the story ends the view itself.
@export var show_done := true

## Every clue found in it so far (over all looks).
var clues: Array[String] = []
var _view: CanvasLayer


func _init() -> void:
	prompt = "Inspect"
	kind = "look"
	priority = 8   # over small talk and look-at lines


func _enter_tree() -> void:
	super()
	add_to_group("inspectables")


func _ready() -> void:
	if needs_inspect_mode:
		enabled = false   # inspect mode turns it on
	interacted.connect(open_view)


## What glows: `highlight`, or the parent.
func highlight_root() -> Node3D:
	return highlight if highlight else get_parent() as Node3D


## Opens the inspect view. Todd stands still while it's up.
func open_view() -> void:
	if _view != null or inspect_scene == null:
		return
	var player := get_tree().get_first_node_in_group("player")
	if player:
		player.controls_enabled = false
	_view = InspectUI.new()
	_view.object_scene = inspect_scene
	_view.source = get_parent()
	_view.clues = clues.duplicate()
	_view.show_done = show_done
	_view.found.connect(func(clue: String) -> void:
		if clue not in clues:
			clues.append(clue)
		found.emit(clue))
	_view.closed.connect(func() -> void:
		# What was done to the copy shows on the real thing (a lid left open).
		var real := get_parent()
		if real and real.has_method("copy_state_from") and is_instance_valid(_view.object):
			real.copy_state_from(_view.object)
		_view = null
		if player:
			player.controls_enabled = true
		inspected.emit(clues))
	get_tree().root.add_child(_view)
	var mode := get_tree().get_first_node_in_group("inspect_mode")
	if mode:
		mode.set_active(false)


## Puts the inspect view down from the story (e.g. once the last clue is found).
func close_view() -> void:
	if _view:
		_view.finish()


## Keeps the view on the clue it's showing, until close_view().
func hold_view() -> void:
	if _view:
		_view.hold_on_clue = true


func is_open() -> bool:
	return _view != null
