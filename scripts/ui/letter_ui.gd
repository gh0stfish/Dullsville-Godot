extends CanvasLayer
## A letter held up to be read, over the dimmed game. First it's only read, then
## the player picks the lines that aren't right, and each gets a pencil mark in
## the margin.
##
##   reading   up / down, wheel or drag moves the page; interact, a click or a
##             tap reads on, and at the end says it's been read
##   marking   up / down or the mouse lights a line; interact or a click marks
##             it (a tap lights it, a second tap marks it)
##   Esc, back put it away
##
## It knows nothing of the story: it says `read_through`, `marked(line)` and
## `closed`, and is told what to show with set_marking(), show_mark(), smudge()
## and `enough`. While a line of dialogue is up it waits.
##
## `letter` is paragraphs of [name, text] lines, as in chapter_1_last_night.json; a
## line with no name can't be marked.

signal read_through
signal marked(line: String)
signal closed

const UI := preload("res://scripts/ui/story_ui.gd")
const Sound := preload("res://scripts/systems/sound.gd")
const Keys := preload("res://scripts/ui/key_names.gd")
const PaperLabel := preload("res://scripts/ui/paper_label.gd")
# The page, in 1x pixels.
const WIDTH := 330.0
const LEFT := 40.0        # the margin the pencil marks go in
const RIGHT := 24.0
const TOP := 30.0
const ROW := 15.0
const PARAGRAPH := 9.0    # extra, between two of them
const ABOVE := 14.0       # from the window's top to the page
const HELP_ROOM := 48.0   # under the page, for the key hints
const CARD_ROOM := 104.0  # and for the dialogue card
const SCROLL_SPEED := 170.0
const WHEEL_STEP := 30.0
const DRAG_THRESHOLD := 3.0
const PENCIL := Color(0.33, 0.33, 0.38)
const LIT := Color(0.880, 0.774, 0.644)   # the picked answer's lamplight
const SMUDGE := Color(0.33, 0.33, 0.38, 0.3)

var letter: Array = []
## Marked already (reopening it): names of right lines, and of wrong ones.
var right: Array = []
var wrong: Array = []
var smudged := false
## The player may stop now: the hint for putting it away says so.
var enough := false:
	set(value):
		enough = value
		_write_help()

var _marking := false
var _words: Array[Dictionary] = []   # {text, at, width, line (index in _lines)}
var _lines: Array[String] = []       # their names, in order
var _picked := -1
var _length := 0.0
var _scroll := 0.0
var _goal := 0.0
var _scale := 2
var _finished := false
var _opened_frame := 0
var _on_pad := false
var _on_touch := false
var _dragging := false
var _drag_moved := 0.0
var _marks := {}   # name -> how much of its pencil mark is drawn (0-1)
var _root: Control
var _backdrop: ShaderMaterial
var _page: Control
var _paper_material: ShaderMaterial
var _ink: Control
var _help: PaperLabel
var _story_ui: Node


func _ready() -> void:
	layer = 6   # where the inspect view goes: over the game, under the dialogue
	add_to_group("inspect_view")
	_opened_frame = Engine.get_process_frames()
	_story_ui = get_tree().get_first_node_in_group("story_ui")
	_on_touch = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	for line in right + wrong:
		_marks[line] = 1.0
	_build()
	_write_letter()
	get_viewport().size_changed.connect(_layout)
	_layout()
	Sound.play("paper")


## Is Esc for putting this away right now? (pause_menu.gd asks.)
func takes_esc() -> bool:
	return _finished or not _busy()


## From reading to picking lines out.
func set_marking() -> void:
	_marking = true
	if _picked < 0:
		_pick(_first_on_show())
	_write_help()
	_layout()


## Draws the pencil mark beside a line. A wrong one is rubbed out again, nearly.
func show_mark(line: String, is_right: bool) -> void:
	(right if is_right else wrong).append(line)
	Sound.play("cctv_mark", 0.5)
	create_tween().tween_method(func(share: float) -> void:
		_marks[line] = share
		_ink.queue_redraw(), 0.0, 1.0, 0.3)


func smudge() -> void:
	smudged = true
	_ink.queue_redraw()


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
	_scroll = lerpf(_scroll, _goal, 1.0 - exp(-14.0 * delta))
	if absf(_scroll - _goal) < 0.5:
		_scroll = _goal
	_page.position.y = roundf(ABOVE - _scroll)
	if _on_pad != Keys.pad:
		_write_help()
	_help.visible = not (_story_ui != null and _story_ui.busy)
	if _finished or _busy() or Engine.get_process_frames() <= _opened_frame + 1:
		return
	if Input.is_action_just_pressed("ui_cancel") or Input.is_action_just_pressed("pause"):
		finish()
		return
	if _marking:
		if Input.is_action_just_pressed("move_up"):
			_step(-1)
		elif Input.is_action_just_pressed("move_down"):
			_step(1)
		elif UI.next_pressed():
			_mark(_picked)
		return
	var push := Input.get_axis("move_up", "move_down")
	if push != 0.0:
		_scroll_to(_goal + push * SCROLL_SPEED * delta)
	elif UI.next_pressed():
		_read_on()


func _input(event: InputEvent) -> void:
	var mouse := event as InputEventMouse
	if mouse == null:
		return   # (a finger comes as a mouse as well)
	if _finished or _busy():
		_dragging = false
		return
	var finger := mouse.device == InputEvent.DEVICE_ID_EMULATION
	var at := mouse.position / _scale
	var button := mouse as InputEventMouseButton
	if button and button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_UP:
		_scroll_to(_goal - WHEEL_STEP)
	elif button and button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_scroll_to(_goal + WHEEL_STEP)
	elif button and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_dragging = _on_page(at)
			_drag_moved = 0.0
		elif _dragging:
			_dragging = false
			if _drag_moved < DRAG_THRESHOLD:
				_click(at, finger)
	elif mouse is InputEventMouseMotion:
		if _dragging:
			_drag_moved += absf(mouse.relative.y) / _scale
			if _drag_moved >= DRAG_THRESHOLD:
				_scroll_to(_goal - mouse.relative.y / _scale)
		elif _marking and not finger and _line_at(at) >= 0:
			_pick(_line_at(at))
	else:
		return
	if button:
		get_viewport().set_input_as_handled()


func _click(at: Vector2, finger: bool) -> void:
	if not _marking:
		_read_on()
		return
	var line := _line_at(at)
	if line < 0:
		return
	if finger and line != _picked:
		_pick(line)
	else:
		_pick(line)
		_mark(line)


## Down a bit more of the page; at the bottom of it, that's the letter read.
func _read_on() -> void:
	if _goal >= _furthest() - 1.0:
		read_through.emit()
	else:
		Sound.play("advance")
		_scroll_to(_goal + 130.0)


func _scroll_to(where: float) -> void:
	var before := _at_end()
	_goal = clampf(where, 0.0, _furthest())
	if _at_end() != before:
		_write_help()


func _at_end() -> bool:
	return _goal >= _furthest() - 1.0


func _furthest() -> float:
	return maxf(0.0, ABOVE + _length + (CARD_ROOM if _marking else HELP_ROOM) - _root.size.y)


# ---- picking lines ------------------------------------------------------------------

func _step(by: int) -> void:
	var next := _picked + by
	while next >= 0 and next < _lines.size():
		if _lines[next] != "":
			_pick(next)
			return
		next += by


## Lights a line, and keeps it clear of the dialogue card.
func _pick(line: int) -> void:
	if line == _picked or line < 0:
		return
	if _picked >= 0:
		Sound.play("ui_move")
	_picked = line
	_ink.queue_redraw()
	var top := INF
	var bottom := 0.0
	for word in _words:
		if word.line == line:
			top = minf(top, word.at.y)
			bottom = maxf(bottom, word.at.y + ROW)
	if ABOVE + bottom - _goal > _root.size.y - CARD_ROOM:
		_scroll_to(ABOVE + bottom - _root.size.y + CARD_ROOM)
	elif ABOVE + top - _goal < 24.0:
		_scroll_to(ABOVE + top - 24.0)


func _mark(line: int) -> void:
	if line < 0 or _lines[line] in right or _lines[line] in wrong:
		return
	marked.emit(_lines[line])


func _first_on_show() -> int:
	for word in _words:
		if _lines[word.line] != "" and ABOVE + word.at.y - _goal >= 0.0:
			return word.line
	return _lines.size() - 2


func _on_page(at: Vector2) -> bool:
	return Rect2(_page.position, _page.size).has_point(at)


## Which line is at this point of the window (1x pixels), or -1.
func _line_at(at: Vector2) -> int:
	var on := at - _page.position
	for word in _words:
		if _lines[word.line] != "" and Rect2(word.at, Vector2(word.width + 6.0, ROW)).has_point(on):
			return word.line
	return -1


# ---- the page -------------------------------------------------------------------------

## Works out where every word goes.
func _write_letter() -> void:
	var y := TOP
	for paragraph in letter:
		var x := LEFT
		for line in paragraph:
			_lines.append(line[0])
			for text in String(line[1]).split(" "):
				var width := UI.text_width(text, UI.font_type_italic)
				if x + width > WIDTH - RIGHT:
					x = LEFT
					y += ROW
				_words.append({"text": text, "at": Vector2(x, y), "width": width, "line": _lines.size() - 1})
				x += width + 6.0
		y += ROW + PARAGRAPH
	_length = y + 12.0


func _draw_letter() -> void:
	# Folded in three to go in the box.
	for fold in [1, 2]:
		var y := roundf(_length * fold / 3.0)
		_ink.draw_rect(Rect2(1.0, y, WIDTH - 2.0, 1.0), Color(UI.INK_DONE, 0.35))
		_ink.draw_rect(Rect2(1.0, y + 1.0, WIDTH - 2.0, 1.0), Color(1, 1, 1, 0.4))
	var up := UI.font_type_italic.get_ascent(UI.FONT_SIZE)
	for word in _words:
		if _marking and word.line == _picked:
			_ink.draw_rect(Rect2(word.at + Vector2(-3.0, -2.0), Vector2(word.width + 6.0, ROW - 2.0)), LIT)
	for word in _words:
		_ink.draw_string(UI.font_type_italic, word.at + Vector2(0.0, up), word.text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FONT_SIZE, UI.INK_THOUGHT)
		if smudged and word.text.begins_with("Doug"):
			_draw_smudge(word.at + Vector2(word.width / 2.0, 6.0))
	for i in _lines.size():
		if _marks.has(_lines[i]):
			_draw_mark(i, _marks[_lines[i]], _lines[i] in right)


## A quick pencil line down the margin beside it, not quite straight.
func _draw_mark(line: int, share: float, is_right: bool) -> void:
	var top := INF
	var bottom := 0.0
	for word in _words:
		if word.line == line:
			top = minf(top, word.at.y - 1.0)
			bottom = maxf(bottom, word.at.y + 11.0)
	var ink := PENCIL if is_right else Color(PENCIL, 0.28)
	var tall := bottom - top
	for i in int(tall * share):
		var lean := roundf(sin(i * 0.23 + line) * 0.8 + i / tall * 2.0)
		_ink.draw_rect(Rect2(LEFT - 16.0 + lean, top + i, 2.0 if is_right else 1.0, 1.0), ink)
	if is_right:   # and a tick's worth of a hook at the end
		for i in int(5.0 * share):
			_ink.draw_rect(Rect2(LEFT - 14.0 + i, bottom - i, 2.0, 1.0), ink)


## As if a thumb had rested there.
func _draw_smudge(middle: Vector2) -> void:
	for y in range(-7, 8):
		for x in range(-15, 16):
			var out := Vector2(x / 15.0, y / 7.0).length()
			if out < 1.0 and (posmod(x + y, 2) == 0 or out < 0.5):
				_ink.draw_rect(Rect2((middle + Vector2(x, y)).round(), Vector2.ONE), SMUDGE)


func _write_help() -> void:
	if _help == null:
		return
	_on_pad = Keys.pad
	var away := "fold it up" if enough else "put it away"
	var put_down := [Keys.of("ui_cancel").to_upper(), away]
	var go_on := "done reading" if _at_end() else "read on"
	if _marking:
		var act: String = "TAP" if _on_touch else Keys.of("interact").to_upper() if _on_pad else "CLICK"
		_help.write([[act, "mark a line"], ["BACK", away] if _on_touch else put_down])
	elif _on_touch:
		_help.write([["DRAG", "move"], ["TAP", go_on]])
	else:
		_help.write([[Keys.of("interact").to_upper(), go_on], put_down])
	_place_help()


func _place_help() -> void:
	_help.position = Vector2(floorf(_page.position.x + (WIDTH - _help.size.x) / 2.0), _root.size.y - 32.0)


func _layout() -> void:
	if not is_inside_tree():
		return
	var window := get_viewport().get_visible_rect().size
	_scale = UI.ui_scale(window.y)
	_root.scale = Vector2(_scale, _scale)
	_root.size = (window / _scale).ceil()
	_backdrop.set_shader_parameter("size", _root.size)
	_page.size = Vector2(WIDTH, _length)
	_paper_material.set_shader_parameter("size", _page.size)
	_ink.size = _page.size
	# (Or the writing goes when the top of it is scrolled out of the window.)
	RenderingServer.canvas_item_set_custom_rect(_ink.get_canvas_item(), true, Rect2(Vector2.ZERO, _page.size))
	# Over to the left, so the to-do list can stay up beside it.
	var room := _root.size.x - 200.0
	var beside := room >= WIDTH + 12.0
	_page.position.x = floorf(((room if beside else _root.size.x) - WIDTH) / 2.0) + (4.0 if beside else 0.0)
	if _on_touch and beside:
		_page.position.x = 88.0   # clear of the stick
	if _story_ui:
		_story_ui.put_list_away(not beside)
	_goal = clampf(_goal, 0.0, _furthest())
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
	_page = UI.sheet(UI.paper_style("story/slip.png", 4, 8, 4, 8))
	_root.add_child(_page)
	_paper_material = ShaderMaterial.new()
	_paper_material.shader = load("res://assets/materials/ui_paper.gdshader")
	_paper_material.set_shader_parameter("ruled", false)
	_paper_material.set_shader_parameter("lamp_x", 0.45)
	_paper_material.set_shader_parameter("lamp_y", 150.0)
	_paper_material.set_shader_parameter("shadow", 0.2)
	_page.get_node("Paper").material = _paper_material
	_ink = Control.new()
	_ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ink.draw.connect(_draw_letter)
	_page.add_child(_ink)
	_help = PaperLabel.new(true)
	_root.add_child(_help)
