extends CanvasLayer
## The town map, unfolded over the dimmed game: the painted map on a sheet of
## paper, bigger than the window, and a pencil to point with.
##
##   move keys, stick   move the pencil; the map comes along
##   drag               moves the map
##   interact, click, tap   on a place: says which one
##   Esc, back, or the map key again   fold it away (once `may_close`)
##
## It knows nothing of the story: it says `picked(place)` and `closed`, and is
## told what to circle with circle(). While a line of dialogue is up it waits.

signal picked(place: String)
signal closed

const UI := preload("res://scripts/ui/story_ui.gd")
const Sound := preload("res://scripts/systems/sound.gd")
const Keys := preload("res://scripts/ui/key_names.gd")
const PaperLabel := preload("res://scripts/ui/paper_label.gd")
const PICTURE := preload("res://assets/ui/map/town_map.png")
## Every place with a name on it: its label, and the building, on the picture.
const PLACES := {
	"motel": [Rect2(309, 124, 41, 20), Rect2(289, 122, 125, 42)],
	"sheriff": [Rect2(502, 109, 42, 25), Rect2(495, 128, 80, 42)],
	"town_hall": [Rect2(330, 213, 50, 20), Rect2(317, 198, 78, 64)],
	"clock_tower": [Rect2(508, 217, 36, 26), Rect2(482, 200, 26, 52)],
	"cafe": [Rect2(176, 253, 43, 19), Rect2(155, 260, 86, 38)],
	"station": [Rect2(415, 40, 40, 25), Rect2(400, 58, 70, 28)],
	"farms": [Rect2(110, 116, 53, 25), Rect2(12, 98, 172, 48)],
}
## The pencil goes round this much of it.
const RINGS := {"motel": Rect2(281, 112, 98, 60)}
const BORDER := 14.0      # of white paper round the picture
const PENCIL_SPEED := 190.0
const DRAG_THRESHOLD := 3.0
const HELP_ROOM := 40.0
const CARD_ROOM := 96.0   # for the dialogue card, under the map
const LIT := Color(0.949, 0.941, 0.898)
const RED := Color(0.78, 0.2, 0.17)

## Marked already.
var circled := ""
## Where he's looking when it opens.
var start_at := "station"
## Off while there's still something to find on it.
var may_close := true:
	set(value):
		may_close = value
		_write_help()

var _pencil := Vector2.ZERO   # on the picture
var _look := Vector2.ZERO     # the point of the picture in the middle of the window
var _goal := Vector2.ZERO
var _over := ""               # the place under the pencil
var _pointing := true         # the pencil shows (keys or a gamepad, not a mouse)
var _ring := 0.0              # how much of the circle is drawn
var _scale := 2
var _finished := false
var _opened_frame := 0
var _on_pad := false
var _on_touch := false
var _dragging := false
var _drag_moved := 0.0
var _root: Control
var _backdrop: ShaderMaterial
var _sheet: Control
var _marks: Control
var _help: PaperLabel
var _story_ui: Node


func _ready() -> void:
	layer = 6   # over the game, under the dialogue
	add_to_group("inspect_view")
	_opened_frame = Engine.get_process_frames()
	_story_ui = get_tree().get_first_node_in_group("story_ui")
	_on_touch = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	_ring = 1.0 if circled != "" else 0.0
	_pencil = PLACES[start_at][0].get_center()
	_goal = _pencil
	_look = _goal
	_build()
	get_viewport().size_changed.connect(_layout)
	_layout()
	_look = _goal
	Sound.play("page_turn")


## Is Esc for putting this away right now? (pause_menu.gd asks.)
func takes_esc() -> bool:
	return _finished or (may_close and not _busy())


## The pencil goes round a place.
func circle(place: String) -> void:
	circled = place
	_ring = 0.0
	Sound.play("cctv_mark", 0.8)
	var draw := create_tween()
	draw.tween_method(func(share: float) -> void:
		_ring = share
		_marks.queue_redraw(), 0.0, 1.0, 0.7)
	await draw.finished


func finish() -> void:
	if _finished:
		return
	_finished = true
	Sound.play("paper")
	if is_instance_valid(_story_ui) and _story_ui.is_inside_tree():
		_story_ui.put_list_away(false)
	closed.emit()
	queue_free()


func _busy() -> bool:
	return _story_ui != null and (_story_ui.busy or _story_ui.recently_closed())


func _process(delta: float) -> void:
	_look = _look.lerp(_goal, 1.0 - exp(-12.0 * delta))
	if _look.distance_to(_goal) < 0.4:
		_look = _goal
	_place_sheet()
	if _on_pad != Keys.pad:
		_write_help()
	_help.visible = not (_story_ui != null and _story_ui.busy)
	if _finished or _busy() or Engine.get_process_frames() <= _opened_frame + 1:
		return
	if may_close and (Input.is_action_just_pressed("ui_cancel") or Input.is_action_just_pressed("map")):
		finish()
		return
	var push := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if push != Vector2.ZERO:
		if not _pointing:
			_pencil = _look   # it comes back in the middle of what's showing
			_pointing = true
			_write_help()
		_pencil = (_pencil + push * PENCIL_SPEED * delta).clamp(Vector2.ZERO, PICTURE.get_size())
		_look_at(_pencil)
		_touch_place(_place_at(_pencil))
	elif Input.is_action_just_pressed("interact") and _pointing:
		_pick(_over)


func _input(event: InputEvent) -> void:
	var mouse := event as InputEventMouse
	if mouse == null:
		return   # (a finger comes as a mouse as well)
	if _finished or _busy():
		_dragging = false
		return
	var on := (mouse.position / _scale - _sheet.position) - Vector2(BORDER, BORDER)
	var button := mouse as InputEventMouseButton
	if button and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_dragging = true
			_drag_moved = 0.0
		elif _dragging:
			_dragging = false
			if _drag_moved < DRAG_THRESHOLD:
				_point_with_mouse(on)
				_pick(_over)
		get_viewport().set_input_as_handled()
	elif mouse is InputEventMouseMotion and mouse.relative != Vector2.ZERO:
		if _dragging:
			_drag_moved += mouse.relative.length() / _scale
			if _drag_moved >= DRAG_THRESHOLD:
				_look_at(_goal - mouse.relative / _scale)
				_look = _goal   # it stays under the finger
		_point_with_mouse(on)


func _point_with_mouse(on: Vector2) -> void:
	if _pointing:
		_pointing = false
		_write_help()
	_touch_place(_place_at(on))
	_marks.queue_redraw()


func _touch_place(place: String) -> void:
	if place != _over and place != "":
		Sound.play("ui_move")
	_over = place
	_marks.queue_redraw()


func _pick(place: String) -> void:
	if place != "" and place != circled:
		picked.emit(place)


func _place_at(point: Vector2) -> String:
	for place: String in PLACES:   # the labels first: they stick out over the neighbours
		if PLACES[place][0].grow(3.0).has_point(point):
			return place
	for place: String in PLACES:
		if PLACES[place][1].has_point(point):
			return place
	return ""


## Moves the map so that this point of it is in the middle, as far as its edges allow.
func _look_at(point: Vector2) -> void:
	var half := _root.size / 2.0
	var low := half - Vector2(BORDER + 8.0, BORDER + 8.0)
	var high := PICTURE.get_size() - half + Vector2(BORDER + 8.0, BORDER + CARD_ROOM)
	_goal.x = PICTURE.get_width() / 2.0 if low.x > high.x else clampf(point.x, low.x, high.x)
	_goal.y = PICTURE.get_height() / 2.0 if low.y > high.y else clampf(point.y, low.y, high.y)


func _place_sheet() -> void:
	_sheet.position = (_root.size / 2.0 - _look - Vector2(BORDER, BORDER)).round()


# ---- drawing --------------------------------------------------------------------------

func _draw_marks() -> void:
	var size := PICTURE.get_size()
	_marks.draw_texture(PICTURE, Vector2.ZERO)
	# The folds: it was in a rack, folded in eight.
	for i in [1, 2, 3]:
		var x := roundf(size.x * i / 4.0)
		_marks.draw_rect(Rect2(x, 0, 1, size.y), Color(0, 0, 0, 0.28))
		_marks.draw_rect(Rect2(x + 1.0, 0, 1, size.y), Color(1, 1, 1, 0.16))
	var middle := roundf(size.y / 2.0)
	_marks.draw_rect(Rect2(0, middle, size.x, 1), Color(0, 0, 0, 0.28))
	_marks.draw_rect(Rect2(0, middle + 1.0, size.x, 1), Color(1, 1, 1, 0.16))
	if _over != "":
		_marks.draw_rect(PLACES[_over][0].grow(2.0), LIT, false, 2.0)
	if circled != "":
		_draw_ring(RINGS.get(circled, PLACES[circled][0].grow(10.0)))
	if _pointing and not _on_touch:
		_draw_pencil(_pencil.round())


## Round once and a bit more, by hand.
func _draw_ring(around: Rect2) -> void:
	var half := around.size / 2.0
	var steps := 300
	for i in int(steps * _ring):
		var turn := -2.1 + TAU * 1.12 * i / steps
		var wobble := 1.0 + 0.035 * sin(turn * 2.0 + 0.6) + 0.05 * i / steps
		var at := (around.get_center() + Vector2(cos(turn) * half.x, sin(turn) * half.y) * wobble).round()
		_marks.draw_rect(Rect2(at, Vector2(2, 2)), RED)


func _draw_pencil(tip: Vector2) -> void:
	for outline in [true, false]:
		for i in 18:   # leaning up to the right from its tip
			var thick := minf(1.0 + floorf(i / 2.0), 4.0)
			var at := tip + Vector2(i, -i - thick + 1.0)
			var paint := Color("212123") if i < 2 else Color("e0c69a") if i < 6 else Color("d8a83c") if i < 15 else Color("c4574f")
			if outline:
				_marks.draw_rect(Rect2(at, Vector2(thick, thick)).grow(1.0), Color("212123"))
			else:
				_marks.draw_rect(Rect2(at, Vector2(thick, thick)), paint)


func _write_help() -> void:
	if _help == null:
		return
	_on_pad = Keys.pad
	var hints: Array = []
	if _on_touch:
		hints = [["DRAG", "move"], ["TAP", "read"]]
	elif _on_pad:
		hints = [["LEFT STICK", "move"], [Keys.of("interact").to_upper(), "read"]]
	elif _pointing:
		hints = [["WASD", "move"], [Keys.of("interact").to_upper(), "read"]]
	else:
		hints = [["DRAG", "move"], ["CLICK", "read"]]
	if may_close:
		hints.append(["BACK" if _on_touch else Keys.of("ui_cancel").to_upper(), "fold it up"])
	_help.write(hints)
	_help.position = Vector2(floorf((_root.size.x - _help.size.x) / 2.0), _root.size.y - 32.0)


func _layout() -> void:
	if not is_inside_tree():
		return
	var window := get_viewport().get_visible_rect().size
	_scale = UI.ui_scale(window.y)
	_root.scale = Vector2(_scale, _scale)
	_root.size = (window / _scale).ceil()
	_backdrop.set_shader_parameter("size", _root.size)
	_look_at(_goal)
	_place_sheet()
	_write_help()


func _build() -> void:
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
	_sheet = UI.sheet(UI.paper_style("story/slip.png", 4, 8, 4, 8))
	_sheet.size = PICTURE.get_size() + Vector2(BORDER, BORDER) * 2.0
	_root.add_child(_sheet)
	_marks = Control.new()
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.position = Vector2(BORDER, BORDER)
	_marks.size = PICTURE.get_size()
	_marks.draw.connect(_draw_marks)
	_sheet.add_child(_marks)
	_help = PaperLabel.new(true)
	_root.add_child(_help)
