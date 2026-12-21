extends Node3D
## Sends pedestrians along the shop-side pavement, both ways, a few at a time.
## Each one walks from one end of the street to the other and is gone.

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


func spawn() -> Node3D:
	var eastbound := randf() < 0.5
	var lane: float = lanes[randi() % lanes.size()]
	var from := Vector3(west_x if eastbound else east_x, 0.2, lane)
	var to := Vector3(east_x if eastbound else west_x, 0.2, lane)
	var npc: CharacterBody3D = npc_scene.instantiate()
	npc.role = "Passerby"
	npc.walk_speed = randf_range(1.1, 1.7)
	npc.set_meta("destination", global_transform * to)
	npc.add_to_group("passersby")
	var parent: Node3D = container if container else get_parent()
	npc.position = parent.to_local(global_transform * from)
	parent.add_child(npc)
	return npc
