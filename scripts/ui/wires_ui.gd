extends CanvasLayer
## A little job for Todd: four loose wires in a junction box, each to be joined
## to the one of its colour on the other side. It can't go wrong for long: a wire
## that isn't let go on its own terminal springs back.
##
##   drag                    a wire over to its terminal (mouse or finger)
##   up / down, interact     pick a wire, then up / down and interact again to
##                           join it (keys or a gamepad)
##   Esc, back               leave it for now
##
## Each colour has a shape of its own too, for people who can't tell the colours
## apart. Says `closed(done)`.

signal closed(done: bool)

const UI := preload("res://scripts/ui/story_ui.gd")
const Sound := preload("res://scripts/systems/sound.gd")
const Keys := preload("res://scripts/ui/key_names.gd")
const PaperLabel := preload("res://scripts/ui/paper_label.gd")
const BOX := Vector2(268.0, 160.0)
const INSIDE := Rect2(14.0, 14.0, 240.0, 132.0)
const ROWS := 4
const FIRST_ROW := 34.0
const ROW := 27.0
const STUB := 30.0         # how far a wire's end sticks out
const CATCH := 15.0        # how near is near enough
const WIRES := [
	{"colour": Color("c4574f"), "shape": "square"},
	{"colour": Color("e0b84c"), "shape": "round"},
	{"colour": Color("4a7fb5"), "shape": "cross"},
	{"colour": Color("5f9a5c"), "shape": "point"},
]
const METAL := Color("5d626b")
const METAL_LIT := Color("7f858e")
const METAL_DARK := Color("3b3f47")
const DEEP := Color("23252b")
const COPPER := Color("e08a4a")
const LIT := Color(0.949, 0.941, 0.898)

## Which wire's terminal is in each row on the right.
var order: Array = [2, 0, 3, 1]

var _joined := {}          # wire -> true
var _held := -1            # the wire on its way over
var _dragging := false     # by the mouse or a finger; else by the keys
var _end := Vector2.ZERO   # where its loose end is
var _row := 0              # the one the keys are on
var _pointing := true      # the keys' marker shows
var _springs := {}         # wire -> its end, on the way back
var _sparks := {}          # wire -> seconds left
var _finished := false
var _opened_frame := 0
var _on_pad := false
var _on_touch := false
var _scale := 2.0
var _root: Control
var _box: Control
var _backdrop: ShaderMaterial
var _help: PaperLabel
var _story_ui: Node


func _ready() -> void:
	layer = 6   # over the game, under the dialogue
	add_to_group("inspect_view")
	_opened_frame = Engine.get_process_frames()
	_story_ui = get_tree().get_first_node_in_group("story_ui")
	if _story_ui:
		_story_ui.put_list_away(true)
	_on_touch = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	_pointing = not _on_touch
	_root = Control.new()
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_backdrop = ShaderMaterial.new()
	_backdrop.shader = load("res://assets/materials/ui_lamp.gdshader")
	var dim := ColorRect.new()
	dim.material = _backdrop
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)
	_box = Control.new()
	_box.size = BOX
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.draw.connect(_draw_box)
	_root.add_child(_box)
	_help = PaperLabel.new(true)
	_root.add_child(_help)
	get_viewport().size_changed.connect(_layout)
	_layout()


## Is Esc for putting this away right now? (pause_menu.gd asks.)
func takes_esc() -> bool:
	return true


func _finish(done: bool) -> void:
	if _finished:
		return
	_finished = true
	if done:
		await get_tree().create_timer(0.7).timeout
	if is_instance_valid(_story_ui) and _story_ui.is_inside_tree():
		_story_ui.put_list_away(false)
	closed.emit(done)
	queue_free()


func _process(delta: float) -> void:
	for wire: int in _sparks.keys():
		_sparks[wire] -= delta
		if _sparks[wire] <= 0.0:
			_sparks.erase(wire)
	_box.queue_redraw()
	if _on_pad != Keys.pad:
		_write_help()
	if _finished or Engine.get_process_frames() <= _opened_frame + 1:
		return
	if Input.is_action_just_pressed("ui_cancel"):
		if _held >= 0 and not _dragging:
			_let_go(false)
		else:
			_finish(false)
		return
	if _dragging:
		return
	var step := int(Input.is_action_just_pressed("move_down")) - int(Input.is_action_just_pressed("move_up"))
	var use := Input.is_action_just_pressed("interact")
	if (step != 0 or use) and not _pointing:
		_pointing = true
		_write_help()
		return
	if step != 0:
		_next_row(step)
	elif use and _held < 0:
		if not _joined.has(_row):
			_held = _row
			_row = 0
			_next_row(0)
			Sound.play("wire_pick")
	elif use:
		_try(_row)


## Up or down, past the ones that are done.
func _next_row(step: int) -> void:
	for i in ROWS:
		_row = posmod(_row + step, ROWS)
		if not _joined.has(_row if _held < 0 else order[_row]):
			break
		step = step if step != 0 else 1
	if _held >= 0:
		_end = _right_end(_row) - Vector2(26.0, 0.0)
	Sound.play("ui_move")


func _input(event: InputEvent) -> void:
	var mouse := event as InputEventMouse
	if mouse == null or _finished:
		return   # (a finger comes as a mouse as well)
	var at := mouse.position / _scale - _box.position
	var button := mouse as InputEventMouseButton
	if button and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			if _pointing:
				_pointing = false
				if _held >= 0:
					_let_go(false)
				_write_help()
			for wire in ROWS:
				if not _joined.has(wire) and absf(at.y - _left_end(wire).y) < ROW / 2.0 and at.x < _left_end(wire).x + 22.0 and at.x > 0.0:
					_held = wire
					_dragging = true
					_end = at
					Sound.play("wire_pick")
		elif _dragging:
			_dragging = false
			var on := -1
			for row in ROWS:
				if at.distance_to(_right_end(row)) < CATCH or (at.x > _right_end(row).x and absf(at.y - _right_end(row).y) < ROW / 2.0):
					on = row
			_try(on)
		get_viewport().set_input_as_handled()
	elif mouse is InputEventMouseMotion and _dragging:
		_end = at.clamp(INSIDE.position, INSIDE.end)


## Lets the wire go on a row on the right (-1 = on nothing).
func _try(row: int) -> void:
	if row >= 0 and order[row] == _held:
		_joined[_held] = true
		_sparks[_held] = 0.35
		Sound.play("wire_join")
		_held = -1
		if _joined.size() == ROWS:
			_finish(true)
		else:
			_row = 0
			while _joined.has(_row):
				_row += 1
	else:
		_let_go(row >= 0)


## It springs back.
func _let_go(wrong: bool) -> void:
	var wire := _held
	_held = -1
	_row = wire
	if wrong:
		Sound.play("wire_wrong")
	var back := create_tween()
	back.tween_method(func(at: Vector2) -> void: _springs[wire] = at, _end, _left_end(wire), 0.22) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	back.tween_callback(func() -> void: _springs.erase(wire))


func _left_end(wire: int) -> Vector2:
	return Vector2(INSIDE.position.x + STUB + 14.0, FIRST_ROW + wire * ROW + 6.0)


func _right_end(row: int) -> Vector2:
	return Vector2(INSIDE.end.x - STUB - 14.0, FIRST_ROW + row * ROW + 6.0)


# ---- drawing --------------------------------------------------------------------------

func _draw_box() -> void:
	var all := Rect2(Vector2.ZERO, BOX)
	_box.draw_rect(Rect2(Vector2(4, 5), BOX), UI.SHADOW)
	_box.draw_rect(all.grow(1.0), UI.INK)
	_box.draw_rect(all, METAL)
	_box.draw_rect(Rect2(0, 0, BOX.x, 2), METAL_LIT)
	_box.draw_rect(Rect2(0, 0, 2, BOX.y), METAL_LIT)
	_box.draw_rect(Rect2(0, BOX.y - 2, BOX.x, 2), METAL_DARK)
	_box.draw_rect(Rect2(BOX.x - 2, 0, 2, BOX.y), METAL_DARK)
	for corner: Vector2 in [Vector2(7, 7), Vector2(BOX.x - 7, 7), Vector2(7, BOX.y - 7), BOX - Vector2(7, 7)]:
		_box.draw_circle(corner, 3.0, METAL_DARK)
		_box.draw_rect(Rect2(corner - Vector2(2, 0.5), Vector2(4, 1)), METAL_LIT)
	_box.draw_rect(INSIDE.grow(1.0), UI.INK)
	_box.draw_rect(INSIDE, DEEP)
	_box.draw_rect(Rect2(INSIDE.position, Vector2(INSIDE.size.x, 5)), Color(0, 0, 0, 0.35))
	# What it's for, on a bit of tape.
	_box.draw_rect(Rect2(BOX.x / 2.0 - 26.0, INSIDE.position.y + 5.0, 52.0, 13.0), LIT)
	_box.draw_string(UI.font_type, Vector2(BOX.x / 2.0 - UI.text_width("ROOM 3") / 2.0, INSIDE.position.y + 7.0
			+ UI.font_type.get_ascent(UI.FONT_SIZE)), "ROOM 3", HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FONT_SIZE, UI.INK)
	for row in ROWS:
		_draw_terminal(Rect2(INSIDE.position.x, _left_end(row).y - 8.0, 14.0, 16.0), WIRES[row], true)
		_draw_terminal(Rect2(INSIDE.end.x - 14.0, _right_end(row).y - 8.0, 14.0, 16.0), WIRES[order[row]], false)
		var to := _right_end(row)
		_draw_wire([Vector2(INSIDE.end.x - 14.0, to.y), to], WIRES[order[row]].colour)
		if not _joined.has(order[row]):
			_draw_copper(to, -1.0)
	for wire in ROWS:
		if wire != _held:
			_draw_left_wire(wire)
	if _held >= 0:
		_draw_left_wire(_held)
	if _pointing and not _finished:
		_draw_marker()


func _draw_left_wire(wire: int) -> void:
	var from := Vector2(INSIDE.position.x + 14.0, _left_end(wire).y)
	var to := _left_end(wire)
	if wire == _held:
		to = _end
	elif _joined.has(wire):
		to = _right_end(order.find(wire))
	elif _springs.has(wire):
		to = _springs[wire]
	var points: Array = []
	var pull := maxf(absf(to.x - from.x) * 0.45, 10.0)
	var steps := maxi(2, int(from.distance_to(to) / 5.0))
	for i in steps + 1:
		points.append(from.bezier_interpolate(from + Vector2(pull, 0), to - Vector2(pull, 0), to, float(i) / steps))
	_draw_wire(points, WIRES[wire].colour)
	if not _joined.has(wire):
		_draw_copper(to, 1.0)
	if _sparks.has(wire):
		for i in 7:
			var turn: float = i * TAU / 7.0 + _sparks[wire] * 5.0
			var out: float = 5.0 + (0.35 - _sparks[wire]) * 34.0
			_box.draw_rect(Rect2((to + Vector2.from_angle(turn) * out).round(), Vector2(2, 2)), LIT if i % 2 else WIRES[1].colour)


func _draw_wire(points: Array, colour: Color) -> void:
	var line := PackedVector2Array(points)
	_box.draw_polyline(line, UI.INK, 9.0)
	_box.draw_polyline(line, colour.darkened(0.25), 7.0)
	var lit := PackedVector2Array()
	for point in line:
		lit.append(point - Vector2(0, 1.5))
	_box.draw_polyline(lit, colour, 3.0)


## The bare end.
func _draw_copper(at: Vector2, way: float) -> void:
	for strand in [-2.0, 0.0, 2.0]:
		_box.draw_line(at + Vector2(0, strand), at + Vector2(way * 6.0, strand * 1.6), COPPER, 1.5)


## A little plate with the wire's shape on it.
func _draw_terminal(plate: Rect2, wire: Dictionary, _left: bool) -> void:
	_box.draw_rect(plate.grow(1.0), UI.INK)
	_box.draw_rect(plate, LIT)
	var c := plate.get_center().floor()
	var ink: Color = wire.colour.darkened(0.2)
	match wire.shape:
		"square": _box.draw_rect(Rect2(c - Vector2(3, 3), Vector2(7, 7)), ink)
		"round": _box.draw_circle(c + Vector2(0.5, 0.5), 4.0, ink)
		"cross":
			_box.draw_rect(Rect2(c - Vector2(1, 4), Vector2(3, 9)), ink)
			_box.draw_rect(Rect2(c - Vector2(4, 1), Vector2(9, 3)), ink)
		"point": _box.draw_colored_polygon(PackedVector2Array([c + Vector2(0.5, -4), c + Vector2(5, 4), c + Vector2(-4, 4)]), ink)


## Round the end the keys are on.
func _draw_marker() -> void:
	var at := _left_end(_row) if _held < 0 else _right_end(_row)
	var wide := 9.0 + roundf(sin(Time.get_ticks_msec() / 180.0))
	_box.draw_arc(at, wide, 0.0, TAU, 24, LIT, 2.0)


func _write_help() -> void:
	_on_pad = Keys.pad
	var out := "BACK" if _on_touch else Keys.of("ui_cancel").to_upper()
	var hints: Array = [["", "Join the wires by colour"]]
	if not _on_touch and (_pointing or _on_pad):
		hints = [["LEFT STICK" if _on_pad else "W S", "pick"], [Keys.of("interact").to_upper(), "take, join"]]
		if not _on_pad:
			hints.append(["", "or drag"])
	hints.append([out, "leave it"])
	_help.write(hints)
	_help.position = Vector2(floorf((_root.size.x - _help.size.x) / 2.0), _box.position.y + BOX.y + 14.0)


func _layout() -> void:
	if not is_inside_tree():
		return
	var window := get_viewport().get_visible_rect().size
	_scale = UI.ui_scale(window.y)
	_root.scale = Vector2(_scale, _scale)
	_root.size = (window / _scale).ceil()
	_backdrop.set_shader_parameter("size", _root.size)
	_box.position = ((_root.size - BOX) / 2.0 - Vector2(0, 14)).floor()
	_write_help()
