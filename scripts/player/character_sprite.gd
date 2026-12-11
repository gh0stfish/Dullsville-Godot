extends Sprite3D
## Draws a character from a pixel-art sheet: real pixel art, not 3D made to
## look pixelated. In the low-res view, one sheet pixel is exactly one screen
## pixel (pixel_size = 1 / pixels per metre), and the sprite is snapped to the
## screen's pixel grid so it never blurs or wobbles between pixels.
##
## Sheet layout (same as the Phaser version): 16x32 frames,
##   columns: 0 idle | 1-4 walk | 5 interact
##   rows:    0 down | 1 left | 2 right | 3 up
##
## Reads `facing` and `is_moving` from the body (player_controller.gd), so
## movement and animation stay separate.

const COLUMNS := 6
const ROWS := 4
enum Row { DOWN, LEFT, RIGHT, UP }

## Low-res pixels per metre; must match the pixel renderer.
@export var pixels_per_metre := 16.0
@export var walk_fps := 8.0
## The body to follow. Empty = the parent node.
@export var body: Node3D

var _row := Row.DOWN
var _walk_time := 0.0


func _ready() -> void:
	if body == null:
		body = get_parent() as Node3D
	# Positioned by hand each frame, so the body's sub-pixel movement never
	# drags it off the pixel grid in between.
	top_level = true
	hframes = COLUMNS
	vframes = ROWS
	pixel_size = 1.0 / pixels_per_metre
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	# Stands upright and turns to face the camera.
	billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	# Feet at the node's origin.
	centered = true
	offset = Vector2(0, texture.get_height() / ROWS / 2.0) if texture else Vector2.ZERO


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or body == null:
		return
	_pick_frame(cam, delta)
	_stand_upright(cam)
	_snap_to_pixels(cam)


## Chooses the row from the facing direction as seen on screen.
func _pick_frame(cam: Camera3D, delta: float) -> void:
	var moving: bool = body.get("is_moving")
	if moving:
		var facing: Vector3 = body.get("facing")
		var screen_right := cam.global_basis.x
		screen_right.y = 0.0
		var screen_up := -cam.global_basis.z
		screen_up.y = 0.0
		var x := facing.dot(screen_right.normalized())
		var y := facing.dot(screen_up.normalized())
		# Diagonals show the side view.
		if absf(x) >= absf(y) - 0.01:
			_row = Row.RIGHT if x > 0.0 else Row.LEFT
		else:
			_row = Row.UP if y > 0.0 else Row.DOWN
		_walk_time += delta
		frame = _row * COLUMNS + 1 + int(_walk_time * walk_fps) % 4
	else:
		_walk_time = 0.0
		frame = _row * COLUMNS


## An upright sprite seen from above looks squashed (the camera looks down at
## it). Stretching it by the same amount keeps each sheet pixel one screen
## pixel tall.
func _stand_upright(cam: Camera3D) -> void:
	var down := cam.global_basis.z.y
	scale = Vector3(1.0, 1.0 / sqrt(maxf(1.0 - down * down, 0.01)), 1.0)


## Puts the sprite on a whole screen pixel, on the same grid the camera snaps to.
func _snap_to_pixels(cam: Camera3D) -> void:
	var feet := body.global_position
	var ppm: float = cam.get("pixels_per_metre") if "pixels_per_metre" in cam else 0.0
	if ppm <= 0.0:
		global_position = feet
		return
	var pixel := 1.0 / ppm
	var b := cam.global_basis
	global_position = (b.x * snappedf(feet.dot(b.x), pixel)
			+ b.y * snappedf(feet.dot(b.y), pixel)
			+ b.z * feet.dot(b.z))
