extends Node3D
## Dullsville: the whole town, with the forest all round it, as in the Chapter 1
## trailer. Every model goes at 0, 0, 0. North is +Z and east is -X; the camera
## looks north-west.
##
## The models are only to look at. The ones in `solid` get collision when the
## level starts, and so does what stands near `near` in the ones in
## `solid_near` (making it for the whole town at once would take seconds).
##
## open_up() makes the rest of it somewhere to walk: ground, kerbs, an edge all
## round, and everything else gets solid as Todd comes near it.

## Windows, signs and bulbs shine this much of their full strength by day.
@export var glow := 0.35
@export var solid: Array[Node3D] = []
@export var solid_near: Array[Node3D] = []
@export var near := Vector3.ZERO
@export var near_reach := 60.0

## As far as he can go, once the town is open: x and z.
const EDGE := Rect2(-240.0, -136.0, 480.0, 244.5)
## The platform reaches past it to the north.
const PLATFORM := Rect2(-65.2, 106.0, 89.6, 4.3)
const POND := Rect2(176.0, -137.0, 58.0, 39.0)
const KERB := 0.16
## What there is to bump into. The rest is grass, paths and forest.
const THINGS := ["furniture", "motel", "sheriff", "townhall", "clocktower", "cafe", "church", "shops", "houses",
		"parked", "depot", "farms", "trees3d"]
## Nobody bumps into these.
const SOFT := ["Path", "Paving", "Water", "Lawn", "Flower", "Grass"]
## Townspeople keep to the middle of the pavement and take no notice of what's
## at its edge; only Todd does (his collision mask has this layer).
const FOR_TODD := 4
const SQUARE := 16.0      # metres: things are looked up by the square they're in
const COMES_NEAR := 26.0
const BUDGET := 1500      # microseconds a frame

var _todd: Node3D
var _squares := {}        # Vector2i -> what stands there and isn't solid yet
var _waiting: Array[MeshInstance3D] = []


func _ready() -> void:
	_dim_the_lights()
	for part in solid:
		for mesh: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
			_make_solid(mesh)
	for part in solid_near:
		for mesh: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
			var box := mesh.global_transform * mesh.get_aabb()
			if box.grow(near_reach).has_point(near) and box.size.length() < near_reach * 3.0:
				_make_solid(mesh)


## Todd has a map, and the whole town to himself.
func open_up(todd: Node3D) -> void:
	_todd = todd
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	add_child(ground)
	_box(ground, Vector3(EDGE.get_center().x, -0.5, EDGE.get_center().y), Vector3(EDGE.size.x + 40.0, 1.0, EDGE.size.y + 40.0))
	for mesh: MeshInstance3D in $town_roads.find_children("Pavement_*", "MeshInstance3D", true, false):
		var box := mesh.global_transform * mesh.get_aabb()
		_box(ground, Vector3(box.get_center().x, KERB - 0.25, box.get_center().z), Vector3(box.size.x, 0.5, box.size.z))
	# Round the outside, and the pond.
	var walls := StaticBody3D.new()
	walls.name = "Edge"
	walls.collision_layer = FOR_TODD
	add_child(walls)
	var middle := EDGE.get_center()
	_box(walls, Vector3(EDGE.position.x, 2, middle.y), Vector3(1, 6, EDGE.size.y))
	_box(walls, Vector3(EDGE.end.x, 2, middle.y), Vector3(1, 6, EDGE.size.y))
	_box(walls, Vector3(middle.x, 2, EDGE.position.y), Vector3(EDGE.size.x, 6, 1))
	for part: Vector2 in [Vector2(EDGE.position.x, PLATFORM.position.x), Vector2(PLATFORM.end.x, EDGE.end.x)]:
		_box(walls, Vector3((part.x + part.y) / 2.0, 2, EDGE.end.y + 0.5), Vector3(part.y - part.x, 6, 1))
	_box(walls, Vector3(PLATFORM.get_center().x, 2, PLATFORM.end.y), Vector3(PLATFORM.size.x, 6, 0.4))
	_box(walls, Vector3(POND.get_center().x, 0, POND.get_center().y), Vector3(POND.size.x, 3, POND.size.y))
	for part: String in THINGS:
		for mesh: MeshInstance3D in get_node("town_" + part).find_children("*", "MeshInstance3D", true, false):
			var box := mesh.global_transform * mesh.get_aabb()
			if box.end.y < 0.3 or box.position.y > 1.6 or mesh.has_meta("solid") \
					or SOFT.any(func(word: String) -> bool: return mesh.name.contains(word)):
				continue
			var from := _square(box.position)
			var to := _square(box.end)
			for x in range(from.x, to.x + 1):
				for z in range(from.y, to.y + 1):
					_squares.get_or_add(Vector2i(x, z), []).append(mesh)
	_come_near()
	_harden(1000000)


func _physics_process(_delta: float) -> void:
	if _todd == null:
		return
	_come_near()
	_harden(BUDGET)


func _square(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / SQUARE), floori(at.z / SQUARE))


func _come_near() -> void:
	var from := _square(_todd.global_position - Vector3(COMES_NEAR, 0, COMES_NEAR))
	var to := _square(_todd.global_position + Vector3(COMES_NEAR, 0, COMES_NEAR))
	for x in range(from.x, to.x + 1):
		for z in range(from.y, to.y + 1):
			var here := Vector2i(x, z)
			if _squares.has(here):
				_waiting.append_array(_squares[here])
				_squares.erase(here)


## Makes what's waiting solid, as much as fits in this many microseconds.
func _harden(most: int) -> void:
	var started := Time.get_ticks_usec()
	while not _waiting.is_empty() and Time.get_ticks_usec() - started < most:
		var mesh: MeshInstance3D = _waiting.pop_back()
		if mesh.has_meta("solid"):
			continue
		if mesh.get_parent().name == "town_trees3d":
			var box := mesh.global_transform * mesh.get_aabb()
			mesh.set_meta("solid", true)
			var trunk := StaticBody3D.new()
			trunk.collision_layer = FOR_TODD
			add_child(trunk)
			_box(trunk, Vector3(box.get_center().x, 1.0, box.get_center().z), Vector3(0.5, 2.0, 0.5))
			continue
		_make_solid(mesh)
		for body in mesh.get_children():
			if body is StaticBody3D:
				body.collision_layer = FOR_TODD


func _box(body: StaticBody3D, at: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position = at
	body.add_child(shape)


func _dim_the_lights() -> void:
	var done := {}
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		for i in mesh.mesh.get_surface_count():
			var paint := mesh.mesh.surface_get_material(i) as BaseMaterial3D
			if paint == null or not paint.emission_enabled or done.has(paint):
				continue
			done[paint] = true
			# (The material outlives the level, so go by its own strength.)
			var full: float = paint.get_meta("own_glow", paint.emission_energy_multiplier)
			paint.set_meta("own_glow", full)
			paint.emission_energy_multiplier = full * glow


func _make_solid(mesh: MeshInstance3D) -> void:
	if mesh.mesh == null:
		return
	mesh.set_meta("solid", true)
	mesh.create_trimesh_collision()
	for shape: CollisionShape3D in mesh.find_children("*", "CollisionShape3D", true, false):
		if shape.shape is ConcavePolygonShape3D:
			shape.shape.backface_collision = true   # some faces are wound the other way
