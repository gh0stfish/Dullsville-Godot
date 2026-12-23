extends Node
## A shopper: walks in, browses one to three spots (shelves, fridges,
## freezer...), queues at the till, pays and walks out.
##
## People already in the shop when the scene starts carry on browsing and
## then pay; nobody just walks out. `straight_to_counter` skips the browsing.
##
## The "Browsing" role only looks round, spot after spot, and never queues:
## someone the story will want later. They keep out of the cereal aisle,
## where Todd is tidying.

const Sound := preload("res://scripts/systems/sound.gd")
## What it sounds like to pick something up at each kind of spot (their labels).
const PICK_UP := {
	"snacks": "pick_packet", "cereal": "pick_box", "offer": "pick_box", "cans": "pick_tin",
	"bottles": "pick_bottle", "fridge": "pick_fridge", "dairy": "pick_fridge",
	"freezer": "pick_freezer", "produce": "pick_bag",
}

enum State { ENTERING, BROWSING, LINGERING, QUEUEING, LEAVING, GONE }

var npc: CharacterBody3D
var state := State.BROWSING

var _visits_left := 0
var _spot: Node3D
var _last_spot: Node3D
var _linger := 0.0
var _pick_up_at := -1.0
var _till: Node3D
var _door: Node3D
var _exit_stage := 0


func start(owner_npc: CharacterBody3D) -> void:
	npc = owner_npc
	_till = npc.get_tree().get_first_node_in_group("shop_till")
	_door = npc.get_tree().get_first_node_in_group("shop_door")
	npc.arrived.connect(_on_arrived)
	npc.blocked.connect(_on_blocked)
	if npc.role == "Browsing":
		_visits_left = 1000
	elif npc.straight_to_counter:
		_visits_left = 0
	elif npc.came_from_outside:
		_visits_left = randi_range(1, 3)
	else:
		_visits_left = randi_range(0, 2)   # already part-way round the shop
	if npc.came_from_outside and _door:
		state = State.ENTERING
		npc.walk_to(_door.inside_point())
	else:
		_next()


func tick(delta: float) -> void:
	match state:
		State.LINGERING:
			_linger -= delta
			# Pick something up partway through.
			var picking := _pick_up_at >= 0.0 and _linger <= _pick_up_at and _linger > _pick_up_at - 0.6
			if picking and not npc.is_interacting:
				_pick_up_sound()
			npc.is_interacting = picking
			npc.action = "" if npc.is_interacting else _spot_pose()
			if _linger <= 0.0:
				npc.is_interacting = false
				npc.action = ""
				_release_spot()
				_visits_left -= 1
				_next()
		State.QUEUEING:
			# The line moves up: keep walking to our current place in it.
			var place: Vector3 = _till.place_for(npc)
			if npc.flat_distance_to(place) > 0.25:
				if _place_changed(place) or not npc.is_walking():
					npc.walk_to(place)
			else:
				npc.stop()
				npc.face(_till.facing_for(npc))
			# Paying: at the front of the queue, being served.
			var paying: bool = _till._queue.size() > 0 and _till._queue[0] == npc 					and npc.flat_distance_to(_till.serve_spot.global_position) < 0.45 					and (_till.is_staffed() or npc.held)
			npc.action = "pay" if paying else ""


## (Not while they're out of the way for the CCTV.)
func _pick_up_sound() -> void:
	if npc.visible and _spot and is_instance_valid(_spot) and PICK_UP.has(_spot.label):
		Sound.play_at(PICK_UP[_spot.label], npc.global_position)


## Called by the till once this customer has paid.
func on_served() -> void:
	npc.action = ""
	_leave()


## What the shopper does at the current spot ("browse" unless the spot says).
func _spot_pose() -> String:
	if _spot and is_instance_valid(_spot) and "pose" in _spot:
		return _spot.pose
	return "browse"


func _next() -> void:
	if _visits_left > 0 and _go_browse():
		return
	if npc.role == "Browsing":
		state = State.LINGERING   # nowhere free: stand about and try again
		_linger = 3.0
		_pick_up_at = -1.0
	elif _till:
		state = State.QUEUEING
		_till.join(npc)
		npc.walk_to(_till.place_for(npc))
	else:
		_leave()


func _go_browse() -> bool:
	var spot := _pick_spot()
	if spot == null:
		return false
	_spot = spot
	_spot.occupied_by = npc
	state = State.BROWSING
	npc.walk_to(_spot.global_position)
	return true


func _pick_spot() -> Node3D:
	var options: Array = []
	var total := 0.0
	for s in npc.get_tree().get_nodes_in_group("activity_spots"):
		if s != _last_spot and s.is_free_for(npc) and not (npc.role == "Browsing" and s.label == "cereal"):
			options.append(s)
			total += s.weight
	if options.is_empty():
		return null
	var roll := randf() * total
	for s in options:
		roll -= s.weight
		if roll <= 0.0:
			return s
	return options[-1]


func _on_arrived() -> void:
	match state:
		State.ENTERING:
			_next()
		State.BROWSING:
			state = State.LINGERING
			npc.face(_spot.face)
			_linger = randf_range(_spot.min_time, _spot.max_time)
			_pick_up_at = _linger * randf_range(0.3, 0.7) if randf() < 0.7 else -1.0
		State.LEAVING:
			if _exit_stage == 0 and _door:
				_exit_stage = 1
				npc.walk_to(_door.door_point())
			else:
				state = State.GONE
				npc.fade_away()


func _on_blocked() -> void:
	match state:
		State.BROWSING:
			# Someone's in the way: try somewhere else.
			_release_spot()
			if not _go_browse():
				_next()
		State.ENTERING, State.LEAVING:
			npc.walk_to(npc._destination)


## What this shopper is up to, for lines that only suit some moments
## (npc.gd `traits`).
func traits() -> Array[String]:
	var list: Array[String] = []
	match state:
		State.LINGERING:
			list.append("browsing")
		State.QUEUEING:
			list.append("queueing")
		State.LEAVING:
			list.append("leaving")
	if _spot and is_instance_valid(_spot) and npc.flat_distance_to(_spot.global_position) < 3.0:
		list.append("at_" + String(_spot.label))
	return list


func _leave() -> void:
	_release_spot()
	if _till:
		_till.leave(npc)
	state = State.LEAVING
	_exit_stage = 0
	if _door:
		npc.walk_to(_door.inside_point())
	else:
		npc.queue_free()


func _exit_tree() -> void:
	_release_spot()


func _release_spot() -> void:
	if _spot and is_instance_valid(_spot) and _spot.occupied_by == npc:
		_spot.occupied_by = null
	_last_spot = _spot
	_spot = null


var _last_place := Vector3.INF


func _place_changed(place: Vector3) -> bool:
	var changed := place.distance_to(_last_place) > 0.1
	_last_place = place
	return changed
