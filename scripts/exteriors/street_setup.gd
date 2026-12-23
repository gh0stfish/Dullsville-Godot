extends Node
## Turns the Blender street (street.glb, buildings.glb, cars.glb) into a
## playable night street when the level starts:
##   - collision for the road, pavements, buildings and street furniture
##     (the .glb files have meshes only);
##   - a streetlight glow at the head of every Streetlight_* lamp;
##   - a pixel-art tree (scenes/props/street_tree.tscn) on every Tree_Spot_*;
##   - the Moving_* cars drive up and down their lane.
## Put it before the navigation region in the scene tree, so the collision
## exists when the walkable area is baked.

const Sound := preload("res://scripts/systems/sound.gd")
## How far off (metres along the street) a car's sound starts: it takes three
## seconds, and is loudest halfway, as the car goes by.
const CAR_HEARD := 13.5
const TREE := preload("res://scenes/props/street_tree.tscn")

## The instanced .glb scenes.
@export var street: Node3D
@export var buildings: Node3D
@export var cars: Node3D
## Streetlight look.
@export var lamp_colour := Color(1.0, 0.82, 0.55)
@export var lamp_energy := 2.4
@export var lamp_range := 10.0
## Sprites (trees, people) take the street's lighting instead of being drawn
## at full brightness, which makes them glow in the dark.
@export var light_sprites := true
## Darkens the trees for the night. Their art is a bright daytime green, and
## a canopy right beside a streetlight's head (the first tree outside the
## shop) would otherwise glow.
@export var tree_tint := Color(0.5, 0.54, 0.66)
## Car speed (m/s) and how far past the street's ends they turn round.
@export var car_speed := 9.0
@export var street_half_length := 40.0

## The lights, by lamp name, so the story can flicker one.
var lamps := {}

var _moving: Array = []   # [car, direction, pause]


func _ready() -> void:
	for scene in [street, buildings]:
		_add_collision(scene)
	_add_lamps()
	_add_trees()
	if light_sprites:
		for sprite in get_parent().find_children("*", "Sprite3D", true, false):
			_light(sprite)
		get_tree().node_added.connect(_light)
	for car in cars.get_children():
		if car.name.begins_with("Moving_"):
			# Traffic keeps left: the shop-side lane (z > 0) drives towards -x.
			_moving.append([car, -1.0 if car.position.z > 0.0 else 1.0, randf_range(0.0, 3.0)])
		elif car is MeshInstance3D:
			(car as MeshInstance3D).create_trimesh_collision()


func _physics_process(delta: float) -> void:
	for entry in _moving:
		var car: Node3D = entry[0]
		if entry[2] > 0.0:
			entry[2] -= delta
			continue
		var before := _still_to_come(car, entry[1])
		car.position.x += entry[1] * car_speed * delta
		if before > CAR_HEARD and _still_to_come(car, entry[1]) <= CAR_HEARD:
			Sound.play("car_pass", 1.0, 0.08)
		if absf(car.position.x) > street_half_length + 8.0:
			# Off the end of the street: come back the other way after a while.
			entry[1] = -entry[1]
			car.position.x = signf(car.position.x) * (street_half_length + 8.0)
			car.position.z = -car.position.z
			car.rotate_y(PI)
			entry[2] = randf_range(2.0, 7.0)


## How far a car still has to go before it's level with Todd (less than 0 once
## it's gone by).
func _still_to_come(car: Node3D, direction: float) -> float:
	var todd := get_tree().get_first_node_in_group("player") as Node3D
	return (todd.global_position.x - car.global_position.x) * direction if todd else 0.0


func _light(node: Node) -> void:
	if node is Sprite3D and get_parent().is_ancestor_of(node) and not node.has_meta("unlit"):
		(node as Sprite3D).shaded = true


## The lamp nearest a point along the street.
func nearest_lamp(x: float) -> OmniLight3D:
	var best: OmniLight3D = null
	for light in lamps.values():
		if best == null or absf(light.global_position.x - x) < absf(best.global_position.x - x):
			best = light
	return best


func _add_collision(node: Node) -> void:
	for child in node.get_children():
		if child is MeshInstance3D:
			(child as MeshInstance3D).create_trimesh_collision()
			# Some of the Blender faces are wound the other way (they draw
			# double-sided), so collide with both sides or rays and walkers
			# pass through them.
			for shape in child.find_children("*", "CollisionShape3D", true, false):
				if shape.shape is ConcavePolygonShape3D:
					shape.shape.backface_collision = true
		_add_collision(child)


func _add_lamps() -> void:
	for lamp in street.get_children():
		if not lamp.name.begins_with("Streetlight_") or not lamp is MeshInstance3D:
			continue
		var box: AABB = (lamp as MeshInstance3D).get_aabb()
		# The head hangs at the top of the lamp, at the end of its arm.
		var head_z := box.position.z if absf(box.position.z) > absf(box.end.z) else box.end.z
		var light := OmniLight3D.new()
		light.name = "Glow"
		light.light_color = lamp_colour
		light.light_energy = lamp_energy
		light.omni_range = lamp_range
		light.omni_attenuation = 1.4
		light.shadow_enabled = false   # six shadowed lamps is too much for phones
		lamp.add_child(light)
		light.position = Vector3(box.get_center().x, box.end.y - 0.5, head_z * 0.85)
		lamps[lamp.name] = light


func _add_trees() -> void:
	var kinds := [1, 2, 0, 3]
	var i := 0
	for spot in street.get_children():
		if not spot.name.begins_with("Tree_Spot_"):
			continue
		var tree: Node3D = TREE.instantiate()
		tree.get_node("Sprite").modulate = tree_tint
		tree.kind = kinds[i % kinds.size()]
		tree.flip = i % 2 == 1
		tree.pit_turns = i % 4
		spot.add_child(tree)
		i += 1
