extends Node3D
## Sends pedestrians along the shop-side pavement, both ways, a few at a time.
## Each one comes round the corner at one end of the street, walks to the
## other, turns that corner and is gone, so nobody appears or vanishes in view.
## Now and then it's someone you can tell apart (LOOK_CHANCES): someone in
## headphones, a jogger, a courier. They have lines of their own.

const Palette := preload("res://scripts/characters/character_palette.gd")

## How often a walker is one of character_palette.gd's LOOKS.
const LOOK_CHANCES := {"headphones": 0.16, "jogger": 0.1, "delivery": 0.1}
const JOG_SPEED := 2.8

@export var npc_scene: PackedScene
## Where pedestrians are added. Empty = this node's parent.
@export var container: Node3D
@export var max_walkers := 4
@export var min_gap := 3.0
@export var max_gap := 8.0
## The two ends of the pavement (x) and the lanes people walk in (z).
@export var west_x := -41.0
@export var east_x := 41.0
@export var lanes: PackedFloat32Array = PackedFloat32Array([5.3, 5.9, 6.5])
## How far up the side street (z) people come from and go to.
@export var west_corner_z := 34.0
@export var east_corner_z := 20.0
@export var enabled := true

var _timer := 1.0


func _physics_process(delta: float) -> void:
	if not enabled or npc_scene == null:
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = randf_range(min_gap, max_gap)
	if get_tree().get_nodes_in_group("passersby").size() >= max_walkers:
		return
	spawn()


## Sends one person along the street. `look`: one of character_palette.gd's
## LOOKS, "" for nobody in particular, or "random".
func spawn(look := "random") -> Node3D:
	var eastbound := randf() < 0.5
	var lane: float = lanes[randi() % lanes.size()]
	var west := [Vector3(west_x, 0.2, west_corner_z), Vector3(west_x, 0.2, lane)]
	var east := [Vector3(east_x, 0.2, east_corner_z), Vector3(east_x, 0.2, lane)]
	var from: Array = west if eastbound else east
	var to: Array = east if eastbound else west
	var npc: CharacterBody3D = npc_scene.instantiate()
	npc.role = "Passerby"
	npc.walk_speed = randf_range(1.1, 1.7)
	_dress(npc, _random_look() if look == "random" else look)
	npc.set_meta("destination", global_transform * (to[1] as Vector3))
	npc.set_meta("route", [global_transform * (from[1] as Vector3), global_transform * (to[1] as Vector3),
			global_transform * (to[0] as Vector3)])
	npc.add_to_group("passersby")
	var parent: Node3D = container if container else get_parent()
	# Straight onto the corner if that's out of shot, else from round it.
	var start: Vector3 = global_transform * (from[1] as Vector3)
	if _in_shot(start):
		start = global_transform * (from[0] as Vector3)
	npc.position = parent.to_local(start)
	parent.add_child(npc)
	if npc.has_meta("jogger"):
		npc.get_node("Sprite").walk_fps = 15.0
	return npc


func _random_look() -> String:
	var roll := randf()
	for kind in LOOK_CHANCES:
		roll -= LOOK_CHANCES[kind]
		if roll < 0.0:
			return kind
	return ""


func _dress(npc: CharacterBody3D, look: String) -> void:
	if look == "":
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	npc.set_meta(look, true)
	npc.outfit_overrides = Palette.look(look, rng)
	if look == "jogger":
		npc.walk_speed = JOG_SPEED
		npc.gender = 0   # the drawn shorts are the men's
	elif look == "delivery":
		npc.walk_speed = 1.7


## Would someone standing here be on screen?
func _in_shot(point: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var at := cam.unproject_position(point + Vector3.UP * 0.9)
	return get_viewport().get_visible_rect().grow(32.0).has_point(at)
