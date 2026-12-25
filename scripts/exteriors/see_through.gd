extends Node
## Trees that stand between the camera and Todd go see-through while he's behind
## them. (Todd's a flat picture and the camera sees along one line, so "behind"
## is his outline inside theirs, on the screen, and further off.)

@export var trees: Node3D
@export var player: Node3D
## How see-through, 0 to 1.
@export var clear := 0.72

const NEARBY := 24.0     # metres: further off than this none can cover him
const EVERY := 5         # physics frames between looks
const SECONDS := 0.25
## Him: his middle's height, and half his width and height on the screen.
const MIDDLE := 0.95
const HALF := Vector2(0.45, 0.8)

var _boxes := {}   # tree -> its middle and half size, in the world
var _clear := {}   # tree -> true, the ones that are see-through now
var _count := 0


func _ready() -> void:
	for tree: MeshInstance3D in trees.find_children("*", "MeshInstance3D", true, false):
		var box := tree.global_transform * tree.get_aabb()
		_boxes[tree] = [box.get_center(), box.size / 2.0]


func _physics_process(_delta: float) -> void:
	_count += 1
	if _count % EVERY != 0:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var seen := camera.global_basis
	var him := player.global_position + Vector3.UP * MIDDLE
	for tree: MeshInstance3D in _boxes:
		var middle: Vector3 = _boxes[tree][0]
		var over := false
		if absf(middle.x - him.x) < NEARBY and absf(middle.z - him.z) < NEARBY:
			var half: Vector3 = _boxes[tree][1]
			var away := middle - him
			# Its crown is round, so its box's corners don't count.
			var wide := half.x * 0.5 + half.z * 0.5
			var tall := absf(seen.y.y) * half.y + absf(seen.y.x) * half.x * 0.7 + absf(seen.y.z) * half.z * 0.7
			over = away.dot(seen.z) > 0.0 and absf(away.dot(seen.x)) < wide + HALF.x \
					and absf(away.dot(seen.y)) < tall + HALF.y
		if over != _clear.has(tree):
			if over:
				_clear[tree] = true
			else:
				_clear.erase(tree)
			create_tween().tween_property(tree, "transparency", clear if over else 0.0, SECONDS)
