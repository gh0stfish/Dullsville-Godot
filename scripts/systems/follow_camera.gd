extends Camera3D
## Keeps the isometric camera on a target (Todd), sliding smoothly after him.
## The view angle stays as set in the scene; only the position moves.
## Mouse wheel zooms in and out (not in pixel mode), for testing the feel.
##
## Pixel mode (pixels_per_metre above 0, set by pixel_renderer.gd): the zoom
## comes from the viewport height so one metre is always the same number of
## pixels, and the camera moves in whole-pixel steps. Without the snapping,
## every edge in the world shimmers as the camera scrolls.

@export var target: Node3D
## How far back along the view direction the camera sits. With an orthographic
## camera this doesn't change the zoom, it only needs to clear the walls.
@export var distance := 60.0
## Higher = snappier follow, 0 = locked on.
@export_range(0.0, 30.0) var smoothing := 8.0
## Aim at his middle rather than his feet.
@export var look_height := 0.9
## Without pixel mode: zoom limits for the orthographic size, in metres.
@export var zoom_min := 8.0
@export var zoom_max := 40.0
@export var zoom_step := 2.0
## Pixel mode: 0 = off. Fixed while playing: character sprites are drawn at
## this density, so changing it would stretch them. Zoom the pixel view with
## the renderer's target height instead (F9).
@export var pixels_per_metre := 0.0
## Pixel mode: look at this level from closer up. For small rooms, which would
## otherwise fill only a third of the screen.
@export var close_up := false
## Pixel mode: how many pixels tall the picture should be, for somewhere that
## suits neither of the two usual sizes. 0 = the usual ones.
@export var picture_height := 0
## Pixel mode: how many pixels a metre covers, for looking at something huge (the
## whole town). 0 = the usual. People are too small to see in it.
@export var far_view := 0.0

## Where the camera would be without pixel snapping.
var _smooth_position := Vector3.ZERO


func _ready() -> void:
	# Move after the player each physics step, not before.
	process_physics_priority = 10
	_smooth_position = _goal() if target else global_position
	_place()


func _physics_process(delta: float) -> void:
	if target == null:
		return
	var goal := _goal()
	if smoothing <= 0.0:
		_smooth_position = goal
	else:
		_smooth_position = _smooth_position.lerp(goal, 1.0 - exp(-smoothing * delta))
	_place()


## Jumps straight to the target (after a teleport, e.g. through a door)
## instead of sliding there.
func snap() -> void:
	if target:
		_smooth_position = _goal()
		_place()


func _goal() -> Vector3:
	return target.global_position + Vector3.UP * look_height + global_basis.z * distance


## Moves the camera to _smooth_position, snapped to the pixel grid in pixel mode.
func _place() -> void:
	if pixels_per_metre <= 0.0:
		global_position = _smooth_position
		return
	size = get_viewport().get_visible_rect().size.y / pixels_per_metre
	var pixel := 1.0 / pixels_per_metre
	var b := global_basis
	var right := snappedf(_smooth_position.dot(b.x), pixel)
	var up := snappedf(_smooth_position.dot(b.y), pixel)
	var back := _smooth_position.dot(b.z)
	global_position = b.x * right + b.y * up + b.z * back


func _unhandled_input(event: InputEvent) -> void:
	var wheel := event as InputEventMouseButton
	if wheel == null or not wheel.pressed or pixels_per_metre > 0.0:
		return
	if wheel.button_index == MOUSE_BUTTON_WHEEL_UP:
		size = maxf(size - zoom_step, zoom_min)
	elif wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		size = minf(size + zoom_step, zoom_max)
