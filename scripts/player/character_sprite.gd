extends Sprite3D
## Draws a character from a pixel-art sheet: real pixel art, not 3D made to
## look pixelated. In the low-res view, one sheet pixel is exactly one screen
## pixel (pixel_size = 1 / pixels per metre), and the sprite is snapped to the
## screen's pixel grid so it never blurs or wobbles between pixels.
##
## Sheet layout: 16x32 frames (frames twice as tall as wide),
##   columns: 0 idle | 1-4 walk | 5 interact
##   rows:    0 down | 1 left | 2 right | 3 up
##            4 down-left | 5 down-right | 6 up-left | 7 up-right (optional)
## A 4-row sheet (like the Phaser ones) still works: diagonals use the side view.
##
## Reads `facing` and `is_moving` from the body (player_controller.gd), so
## movement and animation stay separate.
##
## Running: with the body's `is_running` set, the run cycle from the moves
## sheet plays instead of the walk.
##
## Actions: a second sheet (`actions_sheet`, 21 columns x 4 rows: down, left,
## right, up; diagonals use left/right) holds talk, browse, pay, fidget, the
## box swap, sit and carry. The body picks one by setting `action` (see
## ACTIONS); it plays while set, looping or once. Optional `action_time` on
## the body (seconds into the action, -1 = not given) lets a replay, like the
## CCTV tape, show the right frame when scrubbing. After a few idle seconds
## with nothing to do, characters fidget on their own.

const COLUMNS := 6
## Columns on the extra sheets (4 rows each: down, left, right, up).
const SHEET_COLUMNS := {"actions": 21, "moves": 15}
## Each action: frames as [column, seconds], whether it loops, which sheet
## ("actions" unless it says), `walk`: columns to cycle while moving (else
## walking cancels it), `hold`: the column to stay on once a one-off is over
## (else idle).
##   actions sheet (<name>_actions.png, every character): talk, browse, pay,
##     fidget, the box swap, sit, carry.
##   moves sheet (<name>_moves.png, Todd so far): run (0-3), picking up the
##     mop (4-5), holding it (6), walking with it (7-10), mopping (11-14).
const ACTIONS := {
	"talk": {"frames": [[0, 0.25], [1, 0.25]], "loop": true},
	"browse": {"frames": [[2, 0.34], [3, 0.34], [4, 0.34], [3, 0.34]], "loop": true},
	"pay": {"frames": [[5, 0.34], [6, 0.34]], "loop": true},
	"fidget_a": {"frames": [[7, 0.9]], "loop": false},
	"fidget_b": {"frames": [[8, 0.45], [0, 0.1], [8, 0.45]], "loop": false},
	# The cereal-box swap: glance left, right, hand into coat, box out, onto
	# the shelf, a last glance, the real box tucked away.
	"swap": {"frames": [[9, 0.5], [10, 0.5], [11, 0.4], [12, 0.4], [13, 0.6], [9, 0.3], [14, 0.5]],
		"loop": false, "hold": 14},
	"sit": {"frames": [[15, 1.0]], "loop": true},
	"carry": {"frames": [[16, 1.0]], "loop": true, "walk": [17, 18, 19, 20], "walk_fps": 10.0},
	"mop_pickup": {"sheet": "moves", "frames": [[4, 0.35], [5, 0.3]], "loop": false, "hold": 6},
	"mop_hold": {"sheet": "moves", "frames": [[6, 1.0]], "loop": true, "walk": [7, 8, 9, 10]},
	"mop": {"sheet": "moves", "frames": [[11, 0.18], [12, 0.18], [13, 0.18], [14, 0.18]], "loop": true},
}
## The run cycle (moves sheet) and its speed, while the body's `is_running`.
const RUN := [0, 1, 2, 3]
@export var run_fps := 12.0
## Rows of the 4-row sheets, for the 8 walk-sheet rows.
const ACTION_ROW := [0, 1, 2, 3, 1, 2, 1, 2]
## Carrying shows his back on the diagonals away from the camera too, so the
## box he's holding never shows when he faces away.
const CARRY_ROW := [0, 1, 2, 3, 1, 2, 3, 3]
enum Row { DOWN, LEFT, RIGHT, UP, DOWN_LEFT, DOWN_RIGHT, UP_LEFT, UP_RIGHT }
## Screen direction in 45° steps (0 = right, counter-clockwise) -> sheet row.
const OCTANT_ROWS: Array[Row] = [Row.RIGHT, Row.UP_RIGHT, Row.UP, Row.UP_LEFT,
		Row.LEFT, Row.DOWN_LEFT, Row.DOWN, Row.DOWN_RIGHT]

var _rows := 4

## Low-res pixels per metre; must match the pixel renderer.
@export var pixels_per_metre := 16.0
@export var walk_fps := 8.0
## The body to follow. Empty = the parent node.
@export var body: Node3D

## The actions sheet. Empty = the walk sheet's "<name>_actions.png" if there
## is one (Todd's sheets), or none.
@export var actions_sheet: Texture2D
## The moves sheet (running, the mop). Empty = "<name>_moves.png" if there is one.
@export var moves_sheet: Texture2D
## Fidget after this many seconds standing idle (picked at random).
@export var fidget_after := Vector2(3.0, 6.0)

## The camera the sprite is being watched through, for picking which way it
## faces. Empty = the game camera. The CCTV tape sets this to the security
## camera, otherwise people would seem to walk backwards on the footage.
var view_camera: Camera3D

var _row := Row.DOWN
var _walk_time := 0.0
var _walk_sheet: Texture2D
var _action := ""
var _action_time := 0.0
var _idle_time := 0.0
var _fidget_at := 4.0
var _fidget := ""   # a one-off fidget playing on its own


func _ready() -> void:
	add_to_group("character_sprites")   # people_shadows.gd looks for them
	if body == null:
		body = get_parent() as Node3D
	# Positioned by hand each frame, so the body's sub-pixel movement never
	# drags it off the pixel grid in between.
	top_level = true
	pixel_size = 1.0 / pixels_per_metre
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	# Stands upright and turns to face the camera.
	billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	centered = true
	_walk_sheet = texture
	if actions_sheet == null and texture and texture.resource_path != "":
		var path := texture.resource_path.get_basename() + "_actions.png"
		if ResourceLoader.exists(path):
			actions_sheet = load(path)
	if moves_sheet == null and texture and texture.resource_path != "":
		var moves := texture.resource_path.get_basename() + "_moves.png"
		if ResourceLoader.exists(moves):
			moves_sheet = load(moves)
	_fidget_at = randf_range(fidget_after.x, fidget_after.y)
	_fit_sheet()


## Swaps in a new sheet (e.g. one built for an NPC) and lays its frames out.
## `actions` is its actions sheet, if it has one.
func set_sheet(sheet: Texture2D, actions: Texture2D = null) -> void:
	texture = sheet
	_walk_sheet = sheet
	actions_sheet = actions
	_fit_sheet()


## Shows the walk sheet ("walk") or one of the 4-row sheets, with its frame grid.
func _use_sheet(which: String) -> void:
	var want: Texture2D = _walk_sheet
	if which == "actions":
		want = actions_sheet
	elif which == "moves":
		want = moves_sheet
	if texture == want:
		return
	texture = want
	if which == "walk":
		_fit_sheet()
	else:
		hframes = SHEET_COLUMNS[which]
		vframes = 4


func _sheet(which: String) -> Texture2D:
	return moves_sheet if which == "moves" else actions_sheet


func _fit_sheet() -> void:
	hframes = COLUMNS
	if texture:
		var frame_height := texture.get_width() / float(COLUMNS) * 2.0
		_rows = maxi(1, roundi(texture.get_height() / frame_height))
	vframes = _rows
	frame = _row * COLUMNS if _row < _rows else 0
	# Feet at the node's origin.
	offset = Vector2(0, texture.get_height() / _rows / 2.0) if texture else Vector2.ZERO


func _process(delta: float) -> void:
	var cam := view_camera if is_instance_valid(view_camera) else get_viewport().get_camera_3d()
	if cam == null or body == null:
		return
	_pick_frame(cam, delta)
	_stand_upright(cam)
	_snap_to_pixels(cam)


## Chooses the row from the facing direction as seen on screen, standing
## still too (so an NPC can turn to a shelf), and the column from what the
## body is doing: walking, interacting (`is_interacting`, if it has one) or idle.
func _pick_frame(cam: Camera3D, delta: float) -> void:
	var moving: bool = body.get("is_moving")
	var facing: Vector3 = body.get("facing")
	if facing.length() > 0.01:
		var screen_right := cam.global_basis.x
		screen_right.y = 0.0
		var screen_up := -cam.global_basis.z
		screen_up.y = 0.0
		var x := facing.dot(screen_right.normalized())
		var y := facing.dot(screen_up.normalized())
		if _rows >= 8:
			var octant := wrapi(roundi(atan2(y, x) / (PI / 4.0)), 0, 8)
			_row = OCTANT_ROWS[octant]
		# 4-row sheets: diagonals show the side view.
		elif absf(x) >= absf(y) - 0.01:
			_row = Row.RIGHT if x > 0.0 else Row.LEFT
		else:
			_row = Row.UP if y > 0.0 else Row.DOWN
	if _row >= _rows:
		_row = Row.DOWN

	# What should play: the body's action, else a fidget when idle long enough.
	var wanted: String = body.get("action") if body.get("action") != null else ""
	if wanted != "" and (not ACTIONS.has(wanted) or _sheet(ACTIONS[wanted].get("sheet", "actions")) == null):
		wanted = ""
	var interacting: bool = body.get("is_interacting") == true
	if wanted == "" and not moving and not interacting and actions_sheet:
		_idle_time += delta
		if _fidget == "" and _idle_time >= _fidget_at:
			_fidget = "fidget_a" if randf() < 0.5 else "fidget_b"
			_action_time = 0.0
		if _fidget != "":
			wanted = _fidget
	else:
		_idle_time = 0.0
		_fidget = ""
	if wanted != _action:
		_action = wanted
		_action_time = 0.0
	else:
		_action_time += delta
	var given = body.get("action_time")
	if given != null and given >= 0.0 and wanted != "" and wanted == body.get("action"):
		_action_time = given

	# Walking cancels an action unless it has its own walk (carrying).
	var info: Dictionary = ACTIONS.get(wanted, {})
	if wanted != "" and (not moving or info.has("walk")):
		var which: String = info.get("sheet", "actions")
		_use_sheet(which)
		var row: int = (CARRY_ROW if wanted == "carry" else ACTION_ROW)[_row]
		var columns: int = SHEET_COLUMNS[which]
		if moving:
			_walk_time += delta
			var steps: Array = info.walk
			frame = row * columns + steps[int(_walk_time * info.get("walk_fps", walk_fps)) % steps.size()]
			return
		var column := _action_column(wanted, _action_time)
		if column < 0:   # a one-off that has finished
			if wanted == _fidget:
				_fidget = ""
				_idle_time = 0.0
				_fidget_at = randf_range(fidget_after.x, fidget_after.y)
			column = info.get("hold", 0)
		frame = row * columns + column
		return

	if moving and moves_sheet and body.get("is_running") == true:
		_use_sheet("moves")
		_walk_time += delta
		frame = ACTION_ROW[_row] * SHEET_COLUMNS.moves + RUN[int(_walk_time * run_fps) % RUN.size()]
		return

	_use_sheet("walk")
	if moving:
		_walk_time += delta
		frame = _row * COLUMNS + 1 + int(_walk_time * walk_fps) % 4
	else:
		_walk_time = 0.0
		frame = _row * COLUMNS + (5 if interacting else 0)


## The actions-sheet column for an action `time` seconds in, or -1 when a
## one-off action is over.
static func _action_column(action: String, time: float) -> int:
	var info: Dictionary = ACTIONS[action]
	var total := 0.0
	for f in info.frames:
		total += f[1]
	if info.loop:
		time = fmod(time, total)
	elif time >= total:
		return -1
	for f in info.frames:
		if time < f[1]:
			return f[0]
		time -= f[1]
	return info.frames[-1][0]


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
