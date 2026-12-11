extends CharacterBody3D
## Todd's movement: camera-relative, so "up" always means up the screen,
## whatever angle the isometric camera has. Walk, sprint, collide, fall.
##
## No animation here. When Todd gets his sprite, the sprite node can read
## `facing` and `is_moving` to pick a direction and walk cycle.
##
## Needs input actions move_left, move_right, move_up, move_down and sprint.
## If the project doesn't define them yet (Project Settings > Input Map),
## defaults are added at startup: WASD / arrow keys, Shift, left stick.

@export var walk_speed := 4.0        ## metres per second
@export var sprint_speed := 7.0
@export var acceleration := 30.0     ## how fast he gets up to speed (m/s²)
@export var friction := 40.0         ## how fast he stops when you let go
## Movement is relative to this camera. Empty = the viewport's active camera.
@export var camera: Camera3D

## The last direction he moved in (flat, length 1). For the sprite later.
var facing := Vector3.FORWARD
var is_moving := false

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

## Optional 3D body that turns to face where he walks (the old capsule).
## Sprites don't need it: they read `facing` instead.
@onready var _visual: Node3D = get_node_or_null("Visual")


func _ready() -> void:
	_add_default_input_actions()


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var direction := _camera_relative(input)
	var speed := sprint_speed if Input.is_action_pressed("sprint") else walk_speed

	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var rate := acceleration if direction != Vector3.ZERO else friction
	horizontal = horizontal.move_toward(direction * speed, rate * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if not is_on_floor():
		velocity.y -= _gravity * delta
	move_and_slide()

	is_moving = direction != Vector3.ZERO
	if is_moving:
		facing = direction.normalized()
		if _visual:
			_visual.look_at(_visual.global_position + facing, Vector3.UP)


## Turns stick/key input (x = right, y = down the screen) into a flat
## world direction, using the camera's view.
func _camera_relative(input: Vector2) -> Vector3:
	if input == Vector2.ZERO:
		return Vector3.ZERO
	var cam := camera if camera else get_viewport().get_camera_3d()
	if cam == null:
		return Vector3(input.x, 0.0, input.y)
	var right := cam.global_basis.x
	right.y = 0.0
	var forward := -cam.global_basis.z
	forward.y = 0.0
	return right.normalized() * input.x + forward.normalized() * -input.y


const _DEFAULT_KEYS := {
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"move_up": [KEY_W, KEY_UP],
	"move_down": [KEY_S, KEY_DOWN],
	"sprint": [KEY_SHIFT],
}
const _DEFAULT_STICK := {
	"move_left": [JOY_AXIS_LEFT_X, -1.0],
	"move_right": [JOY_AXIS_LEFT_X, 1.0],
	"move_up": [JOY_AXIS_LEFT_Y, -1.0],
	"move_down": [JOY_AXIS_LEFT_Y, 1.0],
}


## Adds any of the movement actions the project hasn't defined yet.
## Actions already set up in the Input Map are left alone.
static func _add_default_input_actions() -> void:
	for action: String in _DEFAULT_KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.2)
		for key: int in _DEFAULT_KEYS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key as Key
			InputMap.action_add_event(action, event)
		if _DEFAULT_STICK.has(action):
			var motion := InputEventJoypadMotion.new()
			motion.axis = _DEFAULT_STICK[action][0]
			motion.axis_value = _DEFAULT_STICK[action][1]
			InputMap.action_add_event(action, motion)
