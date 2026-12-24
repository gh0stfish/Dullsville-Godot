extends Node
## One part of a level's story in a script of its own, so that no story script
## grows too long to find your way round in. The level's story script makes its
## parts in _ready with `_add_part(preload(...))`, before _setup_story(), and
## lists their beats in _beats().
##
## What story_director.gd has works here under the same names: _talk, _mark,
## _lines, flags... For what the level's own script has, write `story.`

## The level's story script.
var story: Node
## The level's scene, e.g. level.get_node("LookAt/Register").
var level: Node:
	get: return story.get_parent()

const Interactable := preload("res://scripts/systems/interactable.gd")
const Sound := preload("res://scripts/systems/sound.gd")

var player: CharacterBody3D:
	get: return story.player
var flags: Dictionary:
	get: return story.flags
var speakers: Dictionary:
	get: return story.speakers
var _ui: Node:
	get: return story._ui
var _lines: Dictionary:
	get: return story._lines
var _names: Dictionary:
	get: return story._names
## What was kept with the save this level was picked up from.
var _saved: Dictionary:
	get: return story._saved


func set_flag(flag: String, value: Variant = true) -> void:
	story.set_flag(flag, value)


func _talk(lines: Array) -> void:
	await story._talk(lines)


func _say(lines: Array) -> void:
	await story._say(lines)


func _bark(lines: Array, speaker: Node3D) -> void:
	await story._bark(lines, speaker)


func _tick() -> void:
	await story._tick()


func _wait(seconds: float) -> void:
	await story._wait(seconds)


func _wait_until_near(who: Node3D, distance: float) -> void:
	await story._wait_until_near(who, distance)


func _walk(npc: CharacterBody3D, point: Vector3, keep_going := Callable()) -> void:
	await story._walk(npc, point, keep_going)


func _go_to(where: Vector3, close_up := false) -> void:
	await story._go_to(where, close_up)


func _lock(on: bool) -> void:
	story._lock(on)


func _mark(targets: Array) -> void:
	story._mark(targets)


func _interactable(node: Node) -> Node3D:
	return story._interactable(node)
