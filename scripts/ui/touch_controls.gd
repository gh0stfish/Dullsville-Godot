extends CanvasLayer
## On-screen controls for phones and tablets: a stick (bottom left) and typed
## notes that say what they do. The big note (bottom right) says what Todd can
## do where he's standing ("Talk", "Take the mop"); Inspect is above it, Pause
## and Back are in the top left corner. Pushing the stick well past its ring makes
## him run. They press the same input actions as the keyboard and gamepad (move_*,
## sprint, interact, inspect, pause, ui_cancel), so
## nothing else needs to know about touch.
##
## While someone's talking, the dialogue card is the button: tap it for the next
## line, tap an answer to light it and again to say it. The stick and the notes
## beside it are put away then, and while the CCTV is up (it has its own notes).
##
## Added by story_ui.gd on touch devices. Drawn at the UI's whole-number
## scale, like the rest of the 1x UI art.

const UI := preload("res://scripts/ui/story_ui.gd")
const Sound := preload("res://scripts/systems/sound.gd")
const TouchNote := preload("res://scripts/ui/touch_note.gd")
const DIR := "res://assets/ui/touch/"
## How far the knob can move from the centre (1x pixels).
const KNOB_RANGE := 15.0
const KNOB_RANGE_RUNNING := 21.0
## A finger this far from the centre makes him run, until it's back inside the
## second one (1x pixels; the ring's edge is at 30).
const RUN_FROM := 36.0
const RUN_UNTIL := 31.0
const EDGE := 16.0   # from the window's edges to the stick and the big note
const RING := Color(0.929, 0.922, 0.886, 0.85)
const WELL := Color(0.047, 0.047, 0.063, 0.42)

var _ui: UI
var _root: Control
var _hands: Control   # the stick, the big note and Inspect
var _base: Control
var _knob: Texture2D = load(DIR + "stick_knob.png")
var _knob_offset := Vector2.ZERO
var _action: TouchNote
var _inspect: TouchNote
var _map: TouchNote   # once he has one
var _pause: TouchNote
var _back: TouchNote
var _scale := 2.0
var _stick_finger := -1
var _running := false
var _button_fingers := {}   # finger index -> [action name, its note or null]


func _ready() -> void:
	layer = 9   # under the dialogue box, over the game
	# Works the pause screen too, and notices fingers lifted while paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ui = get_parent()
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_root)
	_hands = Control.new()
	_hands.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hands)
	_base = Control.new()
	_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_base.size = Vector2(60, 60)
	var well: Texture2D = load(DIR + "stick_well.png")
	var ring: Texture2D = load(DIR + "stick_ring.png")
	_base.draw.connect(func() -> void:
		_base.draw_texture(well, Vector2.ZERO, WELL)
		_base.draw_texture(ring, Vector2.ZERO, RING)
		var at := ((_base.size - _knob.get_size()) / 2.0 + _knob_offset).round()
		_base.draw_texture(_knob, at + Vector2(2.0, 3.0), Color(0, 0, 0, 0.6))
		_base.draw_texture(_knob, at))
	_hands.add_child(_base)
	_action = TouchNote.new("", Vector2(62, 36))
	_hands.add_child(_action)
	_inspect = TouchNote.new("Inspect", Vector2(56, 24))
	_hands.add_child(_inspect)
	_map = TouchNote.new("Map", Vector2(56, 24))
	_hands.add_child(_map)
	_pause = TouchNote.new("Pause", Vector2(42, 24))
	_root.add_child(_pause)
	_back = TouchNote.new("Back", Vector2(42, 24))
	_root.add_child(_back)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	if not is_inside_tree():
		return   # on its way out (quitting to the menu)
	var window := get_viewport().get_visible_rect().size
	_scale = UI.ui_scale(window.y)
	_root.scale = Vector2(_scale, _scale)
	_root.size = window / _scale
	_base.position = Vector2(EDGE, _root.size.y - EDGE - _base.size.y).floor()
	_place_action()
	_inspect.position = (_root.size - Vector2(EDGE, EDGE + _action.size.y + 6.0) - _inspect.size).floor()
	_map.position = _inspect.position - Vector2(0.0, _map.size.y + 6.0)
	_pause.position = Vector2(12, 10)
	_back.position = Vector2(62, 10)   # the to-do list sits top right


## The big note is as wide as what's written on it, and grows to the left.
func _place_action() -> void:
	_action.size.x = _action.width_for_word(62.0)
	_action.position = (_root.size - Vector2(EDGE, EDGE) - _action.size).floor()


## Gone with a finger still down (back to the opening screen): nothing stays
## pressed.
func _exit_tree() -> void:
	_let_go_of_stick()
	for held in _button_fingers.values():
		Input.action_release(held[0])


func _process(_delta: float) -> void:
	var out := not _ui.busy and get_tree().get_first_node_in_group("cctv") == null
	if _hands.visible and not out:
		_let_go_of_stick()
	_hands.visible = out
	# What the big note does here; "Use" in faded ink when there's nothing.
	var word := _ui.prompt
	var holding := get_tree().get_first_node_in_group("inspect_view") != null
	if holding:
		word = "Look"
	_inspect.visible = not holding   # he's already having a close look
	_map.visible = _ui.has_map and not holding
	_action.ink = UI.INK_RED if word != "" else UI.INK_FADED
	if word == "":
		word = "Use"
	if _action.word != word:
		_action.word = word
		_place_action()


func _input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	var drag := event as InputEventScreenDrag
	if touch:
		var at := touch.position / _scale
		if touch.pressed:
			if _hit(_pause, at, 4.0):
				_press(touch.index, "pause", _pause)
			elif _hit(_back, at, 4.0):
				_press(touch.index, "ui_cancel", _back)
			elif _ui.busy:
				if not get_tree().paused and _ui.tap(at):
					_press(touch.index, "interact")
			elif not _hands.visible:
				pass
			elif _hit(_base, at, 10.0) and _stick_finger < 0:
				_stick_finger = touch.index
				_move_stick(at)
			elif _inspect.visible and _hit(_inspect, at, 3.0):
				_press(touch.index, "inspect", _inspect)
			elif _map.visible and _hit(_map, at, 3.0):
				_press(touch.index, "map", _map)
			elif _hit(_action, at, 4.0):
				_press(touch.index, "interact", _action)
		else:
			if touch.index == _stick_finger:
				_let_go_of_stick()
			if _button_fingers.has(touch.index):
				var held: Array = _button_fingers[touch.index]
				Input.action_release(held[0])
				_button_fingers.erase(touch.index)
				if held[1]:
					held[1].pressed = false
	elif drag and drag.index == _stick_finger:
		_move_stick(drag.position / _scale)


func _hit(control: Control, at: Vector2, slack: float) -> bool:
	return Rect2(control.position, control.size).grow(slack).has_point(at)


func _press(finger: int, action: String, note: TouchNote = null) -> void:
	if InputMap.has_action(action):
		Input.action_press(action)
		_button_fingers[finger] = [action, note]
		if note:
			note.pressed = true
			Sound.play("ui_tap")


func _move_stick(at: Vector2) -> void:
	var pull := at - _base.position - _base.size / 2.0
	_set_running(pull.length() > (RUN_UNTIL if _running else RUN_FROM))
	_knob_offset = pull.limit_length(KNOB_RANGE_RUNNING if _running else KNOB_RANGE)
	_base.queue_redraw()
	_set_stick(pull.limit_length(KNOB_RANGE) / KNOB_RANGE)


func _let_go_of_stick() -> void:
	if _stick_finger < 0:
		return
	_stick_finger = -1
	_knob_offset = Vector2.ZERO
	_base.queue_redraw()
	_set_running(false)
	_set_stick(Vector2.ZERO)


func _set_running(on: bool) -> void:
	if on == _running:
		return
	_running = on
	if on:
		Input.action_press("sprint")
	else:
		Input.action_release("sprint")


## Presses the move actions by how far the stick is pushed (like a gamepad).
func _set_stick(v: Vector2) -> void:
	for pair in [["move_left", -v.x], ["move_right", v.x], ["move_up", -v.y], ["move_down", v.y]]:
		if pair[1] > 0.2:
			Input.action_press(pair[0], pair[1])
		else:
			Input.action_release(pair[0])
