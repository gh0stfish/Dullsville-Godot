extends Node
## A pedestrian: walks from where it appeared to `npc.get_meta("destination")`
## (the other end of the street) and is gone there, or along the points of
## `npc.get_meta("route")` if it has one (round the corners). Stops while Todd talks
## to it (npc.held), then carries on. Now and then one stops on the way to
## sit on a free bench (an activity spot with pose "sit") for a while.

## How likely a passer-by is to stop and sit if there's a free seat on the way.
const SIT_CHANCE := 0.3

var npc: CharacterBody3D

var _route: Array = []
var _seat: Node3D
var _sitting := 0.0


func start(owner_npc: CharacterBody3D) -> void:
	npc = owner_npc
	if npc.has_meta("route"):
		_route = (npc.get_meta("route") as Array).duplicate()
	elif npc.has_meta("destination"):
		_route = [npc.get_meta("destination")]
	npc.arrived.connect(_on_arrived)
	npc.blocked.connect(_carry_on)
	if randf() < SIT_CHANCE and not npc.has_meta("jogger"):
		_seat = _free_seat_on_the_way()
		if _seat:
			_seat.occupied_by = npc
	_carry_on()


func tick(delta: float) -> void:
	if _sitting > 0.0:
		_sitting -= delta
		if _sitting <= 0.0:
			_stand_up()
		return
	if not npc.is_walking():
		_carry_on()


func _carry_on() -> void:
	if _sitting > 0.0:
		return
	if _seat:
		npc.walk_to(_seat.global_position)
	elif not _route.is_empty():
		npc.walk_to(_route[0])


func _on_arrived() -> void:
	if _seat and _sitting <= 0.0 and npc.flat_distance_to(_seat.global_position) < 0.3:
		npc.stop()
		npc.face(_seat.face)
		npc.action = "sit"
		_sitting = randf_range(_seat.min_time, _seat.max_time)
		return
	if _seat == null:
		_route.pop_front()
		if _route.is_empty():
			npc.queue_free()
		else:
			_carry_on()


func _stand_up() -> void:
	npc.action = ""
	if is_instance_valid(_seat) and _seat.occupied_by == npc:
		_seat.occupied_by = null
	_seat = null
	_carry_on()


## A free seat between here and where this passer-by is going.
func _free_seat_on_the_way() -> Node3D:
	if not npc.has_meta("destination"):
		return null
	var from := npc.global_position.x
	var to: float = (npc.get_meta("destination") as Vector3).x
	for spot in npc.get_tree().get_nodes_in_group("activity_spots"):
		var x: float = spot.global_position.x
		if spot.pose == "sit" and spot.is_free_for(npc) and x > minf(from, to) + 2.0 and x < maxf(from, to) - 2.0:
			return spot
	return null
