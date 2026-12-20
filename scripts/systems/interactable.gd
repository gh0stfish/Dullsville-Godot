extends Node3D
## Something Todd can use with the interact key: a person, a shelf, a door.
## Put it where the thing is (as a child of an NPC, or on its own). When
## Todd is within `reach` and it's the closest, the prompt shows; pressing
## interact emits `interacted`. Story scripts switch it on and off with
## `enabled`.

signal interacted

## Shown next to the key, e.g. "Talk", "Tidy", "Check the cameras".
@export var prompt := "Use"
## How close Todd must be (metres, ignoring height).
@export var reach := 1.6
@export var enabled := true
## When several things are in reach, the highest priority wins (then the
## closest). Story-critical things should outrank small talk.
@export var priority := 0
## For simple look-at / small-talk things: the key of the lines in the
## level's dialogue file. The level's story script plays them; leave empty
## when a story script handles `interacted` itself.
@export var lines_key := ""
## The lines entry is a list of alternatives: play one at random.
@export var pick_one := false
## The lines entry is a list of alternatives: play them in order, one per
## visit, then keep repeating the last (e.g. a first look, then shorter ones).
@export var cycle := false
## Something that happens as well as (or instead of) the lines, handled by
## the level's story script, e.g. "blinds".
@export var action := ""

## How many times Todd has used this.
var uses := 0


func _enter_tree() -> void:
	add_to_group("interactables")


func flat_distance_to(point: Vector3) -> float:
	var d := global_position - point
	d.y = 0.0
	return d.length()
