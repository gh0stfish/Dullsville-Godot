extends Camera3D
## Keeps the isometric camera on a target (Todd), sliding smoothly after him.
## The view angle stays as set in the scene; only the position moves.
## Mouse wheel zooms in and out (orthographic size), for testing the feel.

@export var target: Node3D
## How far back along the view direction the camera sits. With an orthographic
## camera this doesn't change the zoom, it only needs to clear the walls.
@export var distance := 60.0
## Higher = snappier follow, 0 = locked on.
@export_range(0.0, 30.0) var smoothing := 8.0
## Aim at his middle rather than his feet.
@export var look_height := 0.9
@export var zoom_min := 8.0
@export var zoom_max := 40.0
@export var zoom_step := 2.0


func _ready() -> void:
	# Move after the player each physics step, not before.
	process_physics_priority = 10
	if target:
		global_position = _goal()


func _physics_process(delta: float) -> void:
	if target == null:
		return
	var goal := _goal()
	if smoothing <= 0.0:
		global_position = goal
	else:
		global_position = global_position.lerp(goal, 1.0 - exp(-smoothing * delta))


func _goal() -> Vector3:
	return target.global_position + Vector3.UP * look_height + global_basis.z * distance


func _unhandled_input(event: InputEvent) -> void:
	var wheel := event as InputEventMouseButton
	if wheel == null or not wheel.pressed:
		return
	if wheel.button_index == MOUSE_BUTTON_WHEEL_UP:
		size = maxf(size - zoom_step, zoom_min)
	elif wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		size = minf(size + zoom_step, zoom_max)
