extends Marker3D
## A place where an NPC stops to do something: browse a shelf, look in a
## fridge, read the magazines. NPCs stand on the marker and face `face`.
## One NPC per spot at a time.

## What's here, for readability and for future dialogue ("cereal", "fridge"...).
@export var label := ""
## The flat direction to face while here (world space).
@export var face := Vector3(0, 0, 1)
## How long to stay, in seconds (picked at random in this range).
@export var min_time := 4.0
@export var max_time := 9.0
## What the NPC does here (an action from character_sprite.gd): "browse" at a
## shelf, "sit" on a bench, "stand" to just stand.
@export_enum("browse", "sit", "stand") var pose := "browse"
## How likely this spot is picked compared to others (1 = normal).
@export var weight := 1.0

var occupied_by: Node = null


func _enter_tree() -> void:
	add_to_group("activity_spots")


func is_free_for(npc: Node) -> bool:
	return occupied_by == null or occupied_by == npc or not is_instance_valid(occupied_by)
