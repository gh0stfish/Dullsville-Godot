extends Node3D
## The train from outside, at first light: it comes through the forest and the
## fields along the top of the town, on the town's own railway. The camera
## doesn't move. Nothing here is played: chapter_1_train_sequence.gd shows it
## first and takes it away once it's gone inside.
##
## The town's models all go at 0, 0, 0; only the ones this shot can see are here.

const Bars := preload("res://scripts/cutscenes/letterbox.gd")
## Metres a second, and where the front of the train is at the start.
const SPEED := 15.0

@export var train: Node3D


func _ready() -> void:
	add_child(Bars.new())


func _process(delta: float) -> void:
	train.position.x -= SPEED * delta   # east, to the right of the picture
