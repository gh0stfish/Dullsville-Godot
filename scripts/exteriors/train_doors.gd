class_name TrainDoors
extends Node
## Sliding doors for Train.glb. Add it as a child of the train.
##   $TrainDoors.open("S")        the platform side; "N" for the other one, "" for both
##   $TrainDoors.close()

@export var seconds := 1.4

var _doors := {}  # door: where it stands when shut


func _ready() -> void:
	for door: Node3D in get_parent().find_children("*_Door_*", "Node3D", true, false):
		_doors[door] = door.position.x


func open(side := "") -> void:
	_slide(1.0, side)


func close(side := "") -> void:
	_slide(0.0, side)


func _slide(how_far: float, side: String) -> void:
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for door: Node3D in _doors:
		if ("_Door_" + side) in door.name:
			tween.tween_property(door, "position:x", _doors[door] + door.get_meta("extras", {}).get("slides", 0.0) * how_far, seconds)
