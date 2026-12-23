extends Node
## Turns the Blender flat (assets/environment/apartment/apartment.glb) into a
## playable room when the level starts: collision for the floor, walls and
## furniture (the .glb has meshes only), and a warm lamp at each of its
## light_* markers (cupboards, the living-room lamp, the nightstand).

## The instanced apartment.glb.
@export var model: Node3D
@export var lamp_colour := Color(1.0, 0.8, 0.55)
@export var lamp_energy := 1.6
@export var lamp_range := 4.5


func _ready() -> void:
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).create_trimesh_collision()
		# Some Blender faces are wound the other way (they draw double-sided):
		# collide with both sides so nothing walks through them.
		for shape in mesh.find_children("*", "CollisionShape3D", true, false):
			if shape.shape is ConcavePolygonShape3D:
				shape.shape.backface_collision = true
	for marker in model.get_children():
		if marker.name.begins_with("light_"):
			var light := OmniLight3D.new()
			light.name = "Glow"
			light.light_color = lamp_colour
			light.light_energy = lamp_energy
			light.omni_range = lamp_range
			light.omni_attenuation = 1.3
			light.shadow_enabled = marker.name == "light_lamp"   # one shadow is plenty
			marker.add_child(light)
