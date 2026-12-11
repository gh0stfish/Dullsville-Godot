extends Node3D
## The shop door: shoppers come in from outside here, and leave through it.
##
## Children (Marker3D): Inside (just inside the door), Outside (on the
## pavement, where people appear and disappear).
## Keeps between `min_shoppers` and `max_shoppers` customers in the shop,
## counting everyone with the Shopper role (including those placed by hand).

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
@onready var _outside: Marker3D = $Outside


func _enter_tree() -> void:
	add_to_group("shop_door")


func _ready() -> void:
	_timer = randf_range(min_gap, max_gap)


func inside_point() -> Vector3:
	return _inside.global_position


func outside_point() -> Vector3:
	return _outside.global_position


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
	if _timer <= 0.0 and count < max_shoppers:
		_timer = randf_range(min_gap, max_gap)
		spawn()


## Brings in one random shopper from outside.
func spawn(straight_to_counter := false) -> Node3D:
	var npc := npc_scene.instantiate()
	npc.role = "Shopper"
	npc.came_from_outside = true
	npc.straight_to_counter = straight_to_counter
	var parent: Node3D = container if container else get_parent()
	npc.position = parent.to_local(_outside.global_position)
	parent.add_child(npc)
	return npc
