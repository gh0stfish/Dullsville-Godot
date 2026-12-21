extends CanvasLayer
## On-screen controls for phones and tablets: a joystick (bottom left), the
## action button (bottom right) with the inspect button (a magnifier) above
## it, pause and back (top corners). They press
## the same input actions as the keyboard and gamepad (move_*, interact,
## inspect, pause, ui_cancel), so nothing else needs to know about touch.
##
## Added by story_ui.gd on touch devices. Drawn at the UI's whole-number
## scale, like the rest of the 1x UI art.

const UI := preload("res://scripts/ui/story_ui.gd")
const DIR := "res://assets/ui/touch/"
## How far the knob can move from the centre (1x pixels).
const KNOB_RANGE := 14.0

var _root: Control
var _base: TextureRect
var _knob: TextureRect
var _action: TextureRect
var _inspect: TextureRect
var _pause: TextureRect
var _back: TextureRect
var _action_up: Texture2D
var _action_down: Texture2D
var _scale := 2.0
var _stick_finger := -1
var _button_fingers := {}   # finger index -> action name


func _ready() -> void:
	layer = 9   # under the dialogue box, over the game
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_root)
	_base = _rect("joystick_base.png")
	_knob = _rect("joystick_knob.png")
	_action_up = load(DIR + "button_action.png")
	_action_down = load(DIR + "button_action_pressed.png")
	_action = _rect("button_action.png")
	# Inspect: a smaller action button with the "look" icon on it.
	_inspect = _rect("button_action.png")
	_inspect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_inspect.size = Vector2(24, 24)
	var glass := TextureRect.new()
	glass.texture = load("res://assets/ui/prompts/icon_look.png")
	glass.position = Vector2(8, 7)
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect.add_child(glass)
	_pause = _rect("button_pause.png")
	_back = _rect("button_back.png")
	get_viewport().size_changed.connect(_layout)
	_layout()


func _rect(file: String) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = load(DIR + file)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(rect)
	return rect


func _layout() -> void:
	var window := get_viewport().get_visible_rect().size
	_scale = UI.ui_scale(window.y)
	_root.scale = Vector2(_scale, _scale)
	var size := window / _scale
	_root.size = size
	_base.position = Vector2(10, size.y - 58)
	_centre_knob()
	_action.position = Vector2(size.x - 44, size.y - 50)
	_inspect.position = Vector2(size.x - 72, size.y - 74)
	_pause.position = Vector2(6, 6)
	_back.position = Vector2(32, 6)   # the objective sits top right


func _centre_knob() -> void:
	_knob.position = _base.position + (_base.size - _knob.size) / 2.0


func _input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	var drag := event as InputEventScreenDrag
	if touch:
		var at := touch.position / _scale
		if touch.pressed:
			if _hit(_base, at, 10.0) and _stick_finger < 0:
				_stick_finger = touch.index
				_move_stick(at)
			elif _hit(_inspect, at, 3.0):
				_press(touch.index, "inspect")
			elif _hit(_action, at, 4.0):
				_press(touch.index, "interact")
				_action.texture = _action_down
			elif _hit(_pause, at, 4.0):
				_press(touch.index, "pause")
			elif _hit(_back, at, 4.0):
				_press(touch.index, "ui_cancel")
		else:
			if touch.index == _stick_finger:
				_stick_finger = -1
				_centre_knob()
				_set_stick(Vector2.ZERO)
			if _button_fingers.has(touch.index):
				var action: String = _button_fingers[touch.index]
				Input.action_release(action)
				_button_fingers.erase(touch.index)
				if action == "interact":
					_action.texture = _action_up
	elif drag and drag.index == _stick_finger:
		_move_stick(drag.position / _scale)


func _hit(rect: TextureRect, at: Vector2, slack: float) -> bool:
	return Rect2(rect.position, rect.size).grow(slack).has_point(at)


func _press(finger: int, action: String) -> void:
	if InputMap.has_action(action):
		Input.action_press(action)
		_button_fingers[finger] = action


func _move_stick(at: Vector2) -> void:
	var centre := _base.position + _base.size / 2.0
	var offset := (at - centre).limit_length(KNOB_RANGE)
	_knob.position = centre + offset - _knob.size / 2.0
	_set_stick(offset / KNOB_RANGE)


## Presses the move actions by how far the stick is pushed (like a gamepad).
func _set_stick(v: Vector2) -> void:
	for pair in [["move_left", -v.x], ["move_right", v.x], ["move_up", -v.y], ["move_down", v.y]]:
		if pair[1] > 0.2:
			Input.action_press(pair[0], pair[1])
		else:
			Input.action_release(pair[0])
