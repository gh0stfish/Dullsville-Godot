extends Node3D
## The shop door: shoppers come in here, and leave through it.
##
## Children (Marker3D): Inside (just inside the door) and Doorway (between the
## door posts, where people appear and disappear, and where Todd goes home).
## Keeps between `min_shoppers` and `max_shoppers` customers in the shop,
## counting everyone with the Shopper role (including those placed by hand).

const Sound := preload("res://scripts/systems/sound.gd")

@export var npc_scene: PackedScene
## Where new shoppers are added in the scene tree. Empty = this node's parent.
@export var container: Node
@export var min_shoppers := 3
@export var max_shoppers := 6
## Seconds between arrivals (random in this range); faster below the minimum.
@export var min_gap := 6.0
@export var max_gap := 14.0
@export var enabled := true

var _timer := 0.0

@onready var _inside: Marker3D = $Inside
@onready var _doorway: Marker3D = $Doorway

## How far to either side of the doorway's middle people can step through.
const DOOR_HALF_WIDTH := 0.95
## Nobody comes in on top of Todd.
const KEEP_CLEAR := 1.3


func _enter_tree() -> void:
	add_to_group("shop_door")


func _ready() -> void:
	_timer = randf_range(min_gap, max_gap)


func inside_point() -> Vector3:
	return _inside.global_position


## The middle of the doorway.
func doorway() -> Node3D:
	return _doorway


## Where to come in or go out: the doorway, on the side Todd isn't standing.
func door_point() -> Vector3:
	var middle := _doorway.global_position
	var todd := get_tree().get_first_node_in_group("player") as Node3D
	if todd == null or _clear_of(todd, middle):
		return middle
	var left := middle + _doorway.global_basis.x * DOOR_HALF_WIDTH
	var right := middle - _doorway.global_basis.x * DOOR_HALF_WIDTH
	return left if left.distance_to(todd.global_position) > right.distance_to(todd.global_position) else right


func _clear_of(todd: Node3D, point: Vector3) -> bool:
	return point.distance_to(todd.global_position) > KEEP_CLEAR


func shopper_count() -> int:
	var count := 0
	for npc in get_tree().get_nodes_in_group("shoppers"):
		if not npc.is_queued_for_deletion():
			count += 1
	return count


func _physics_process(delta: float) -> void:
	if not enabled or npc_scene == null:
		return
	var count := shopper_count()
	_timer -= delta * (2.0 if count < min_shoppers else 1.0)
	if _timer <= 0.0 and count < max_shoppers and not _todd_in_the_way():
		_timer = randf_range(min_gap, max_gap)
		spawn()


## Todd filling the doorway: the next customer waits for him to move.
func _todd_in_the_way() -> bool:
	var todd := get_tree().get_first_node_in_group("player") as Node3D
	return todd != null and not _clear_of(todd, door_point())


## Brings in one random shopper through the door.
func spawn(straight_to_counter := false) -> Node3D:
	var npc := npc_scene.instantiate()
	npc.role = "Shopper"
	npc.came_from_outside = true
	npc.straight_to_counter = straight_to_counter
	var parent: Node3D = container if container else get_parent()
	npc.position = parent.to_local(door_point())
	parent.add_child(npc)
	Sound.play_at("door_chime", npc.global_position)
	npc.fade_in()
	return npc
