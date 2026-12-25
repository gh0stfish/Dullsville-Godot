extends Node3D
## Dullsville: the whole town, with the forest all round it, as in the Chapter 1
## trailer. Every model goes at 0, 0, 0. North is +Z and east is -X; the camera
## looks north-west.
##
## The models are only to look at. The ones in `solid` get collision when the
## level starts, and so does what stands near `near` in the ones in
## `solid_near` (making it for the whole town at once would take seconds).

## Windows, signs and bulbs shine this much of their full strength by day.
@export var glow := 0.35
@export var solid: Array[Node3D] = []
@export var solid_near: Array[Node3D] = []
@export var near := Vector3.ZERO
@export var near_reach := 60.0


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
	mesh.create_trimesh_collision()
	for shape: CollisionShape3D in mesh.find_children("*", "CollisionShape3D", true, false):
		if shape.shape is ConcavePolygonShape3D:
			shape.shape.backface_collision = true   # some faces are wound the other way
