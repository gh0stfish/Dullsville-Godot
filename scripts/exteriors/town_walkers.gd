extends "res://scripts/exteriors/street_walkers.gd"
## People out and about in Dullsville. They walk round the blocks, along the
## pavements, and cross to the next block at the corners. There are always a few
## near Todd, wherever he goes: they come from outside the picture, and are taken
## away once they're well out of it again.
##
## start() when the town opens up (town.gd). What they say is in the level's
## dialogue file, "passerby_chatter".

## They keep this far from the kerb.
const INSET := 1.9
## Blocks where hedges and garden fences come right up to the kerb.
const NOT_THESE := ["StationVerge", "HousesFarEast", "HousesNE_N", "ChurchHouses", "EastEnd", "EastCorner", "FarmHouses",
		"SouthMidLowW", "SouthWestLow", "SouthWestTop"]
const ROAD := 14.5        # from one block's corner to the next one's, at most
const CROSSES := 0.35     # how often someone does
const CORNERS := 16       # how far each one goes
const NEAREST := 14.0     # metres from Todd
const FURTHEST := 44.0
const GONE := 62.0

@export var town: Node3D

var _corners: Array[Vector3] = []   # four for each block, going round it
var _over_road := {}                # corner -> the corners across the road
var _todd: Node3D
var _started := false


func start(todd: Node3D) -> void:
	_todd = todd
	for mesh: MeshInstance3D in town.get_node("town_roads").find_children("Pavement_*", "MeshInstance3D", true, false):
		var box := (mesh.global_transform * mesh.get_aabb()).grow(-INSET)
		if minf(box.size.x, box.size.z) < 8.0 or String(mesh.name).trim_prefix("Pavement_") in NOT_THESE:
			continue
		for at in [[0, 0], [1, 0], [1, 1], [0, 1]]:
			_corners.append(Vector3(box.position.x + box.size.x * at[0], 0.2, box.position.z + box.size.z * at[1]))
	for i in _corners.size():
		_over_road[i] = range(_corners.size()).filter(func(j: int) -> bool:
			var way := _corners[j] - _corners[i]
			return i / 4 != j / 4 and way.length() < ROAD and minf(absf(way.x), absf(way.z)) < 3.0)
	_started = true
	for i in int(max_walkers * 0.8):   # the picture's still dark: they can be anywhere
		_send_someone(true)


func _physics_process(delta: float) -> void:
	if not _started or not enabled:
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = randf_range(min_gap, max_gap)
	var about := get_tree().get_nodes_in_group("passersby")
	for npc in about:
		if npc.global_position.distance_to(_todd.global_position) > GONE:
			npc.queue_free()
	if about.size() < max_walkers:
		_send_someone(false)


func _send_someone(anywhere: bool) -> void:
	for attempt in 30:
		var from := randi() % _corners.size()
		var to := _along(from, randf() < 0.5)
		var at := Geometry3D.get_closest_point_to_segment(_todd.global_position, _corners[from], _corners[to])
		at += (_corners[to] - _corners[from]).normalized() * randf_range(-FURTHEST, FURTHEST)
		at = Geometry3D.get_closest_point_to_segment(at, _corners[from], _corners[to])
		var away := at.distance_to(_todd.global_position)
		if away < (4.0 if anywhere else NEAREST) or away > FURTHEST or (not anywhere and _in_shot(at)):
			continue
		var npc: CharacterBody3D = npc_scene.instantiate()
		npc.role = "Passerby"
		npc.walk_speed = randf_range(1.1, 1.7)
		npc.floor_max_angle = deg_to_rad(70.0)   # kerbs
		npc.floor_snap_length = 0.25
		_dress(npc, _random_look())
		npc.set_meta("route", _route(from, to))
		npc.add_to_group("passersby")
		npc.position = at
		var parent: Node3D = container if container else get_parent()
		parent.add_child(npc)
		if npc.has_meta("jogger"):
			npc.get_node("Sprite").walk_fps = 15.0
		return


## The next corner round the same block.
func _along(from: int, clockwise: bool) -> int:
	return from / 4 * 4 + posmod(from + (1 if clockwise else -1), 4)


## Round the block, sometimes over the road, never straight back.
func _route(before: int, first: int) -> Array:
	var route: Array = []
	var here := first
	for i in CORNERS:
		# Not all in one line down the middle.
		route.append(_corners[here] + Vector3(randf_range(-0.35, 0.35), 0, randf_range(-0.35, 0.35)))
		var next := -1
		var over: Array = _over_road[here].filter(func(j: int) -> bool: return j != before)
		if not over.is_empty() and randf() < CROSSES:
			next = over.pick_random()
		else:
			var ways := [_along(here, true), _along(here, false)]
			ways.erase(before)
			next = ways.pick_random()
		before = here
		here = next
	return route
