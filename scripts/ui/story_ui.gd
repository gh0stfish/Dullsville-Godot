extends CanvasLayer
## On-screen story UI: dialogue box, choices, the interact prompt, the
## to-do list, the evidence tag, and fades. Drawn outside the low-res game view.
##
## The art (assets/ui/) is 1x pixel art and the fonts are bitmap fonts, so
## the whole UI is laid out at 1x and blown up by a whole number
## (`ui_scale()`: window height / 324, at least 2). Every UI pixel is then the
## same size and nothing blurs.
##
## Dialogue is paper: people speak on an index card, Todd thinks on a torn
## scrap in slanted type, and close-ups are photos in album corners. While he
## thinks, and only then, the game behind goes dim and pale (see `dims_scene` and
## `close_up`): people talking never darkens it.
## The to-do list is a torn-off page, prompts are small paper labels, and a clue
## gets a brown evidence tag.
##
## Story scripts await it:
##   await ui.say("Rookie", "Morning!", false, portrait_texture)
##   var pick: int = await ui.choose(["Yes", "No"], "Todd", portrait_texture)
##   ui.close()
## Interact, Space, Enter or a click moves dialogue on. Answers are picked with
## up / down and any of those keys, or by clicking one.

signal _advance
signal _picked(index: int)

const Sound := preload("res://scripts/systems/sound.gd")
const Keys := preload("res://scripts/ui/key_names.gd")
const TEXT := Color(0.949, 0.941, 0.898)
# Ink on paper.
const INK := Color(0.129, 0.129, 0.137)
const INK_FADED := Color(0.361, 0.357, 0.365)     # answers that aren't picked
const INK_PICKED := Color(0.047, 0.047, 0.063)
const INK_RED := Color(0.592, 0.283, 0.285)       # names and marks
const INK_THOUGHT := Color(0.193, 0.188, 0.272)
const INK_DONE := Color(0.525, 0.506, 0.533)      # jobs crossed off
const INK_TAG := Color(0.223, 0.17, 0.161)        # the small print on the evidence tag
const SHADOW := Color(0.05, 0.05, 0.07, 0.6)
const CUP_RING := Color(0.502, 0.286, 0.227, 0.4)
const UI_DIR := "res://assets/ui/"
## Font sizes at 1x (bitmap fonts: whole multiples only).
const FONT_SIZE := 9
const SMALL_SIZE := 5
# The dialogue card, in 1x pixels. Text rows sit on the ruled lines.
const CARD_SIDE := 14.0
const CARD_BOTTOM := 8.0
const CARD_HEIGHT := 78.0   # four rows; it grows upwards for more
const TEXT_LEFT := 88.0     # beside the photo
const TEXT_LEFT_PLAIN := 14.0   # no photo
const TEXT_RIGHT := 20.0
const FIRST_ROW := 21.0
const ROW := 13.0
const ANSWER_INDENT := 10.0
# The to-do list, top right.
const LIST_EDGE := 8.0      # from the window's edges
const LIST_WIDTH := 192.0   # at most; longer jobs go onto a second line
const LIST_LINE := 11.0
const LIST_TEXT := 21.0     # past the tick boxes
# The slip between scenes: the paper either side of its words, its height with
# one line on it, and how long it takes to come up and go.
const SLIP_SIDE := 24.0
const SLIP_HEIGHT := 34.0
const SLIP_IN := 0.4
const SLIP_OUT := 0.3
## Seconds to cross a finished job off.
const STRIKE_SECONDS := 0.35
## Seconds for the game behind to dim, and to come back.
const DIM_SECONDS := 0.35
## Prompt icon for each kind of interaction (see interactable.gd `kind`).
const KINDS := ["talk", "look", "use", "take", "door", "sit", "shelf"]

static var font_regular: FontFile = load(UI_DIR + "fonts/dullsville_regular.fnt")
static var font_regular_outline: FontFile = load(UI_DIR + "fonts/dullsville_regular_outline.fnt")
static var font_type: FontFile = load(UI_DIR + "fonts/dullsville_type.fnt")
static var font_type_italic: FontFile = load(UI_DIR + "fonts/dullsville_type_italic.fnt")
static var font_small: FontFile = load(UI_DIR + "fonts/dullsville_small.fnt")

## True while dialogue is on screen.
var busy := false
## Dim the game behind while Todd's thinking. It's a full-screen effect: turn it
## off if a phone struggles with it.
var dims_scene := true
## Set while a line shows a close-up of something in the game: the light stays
## on, so it can be seen.
var close_up := false:
	set(value):
		close_up = value
		if value:
			_dim = 0.0

## What's on the to-do list, as set_objective() was given it.
var objective := ""
## Hints for it, for the pause menu's Objective page, and how many have been asked for.
var hints: Array = []
var hints_shown := 0
## The job is only on that page, not up in the corner of the screen as well.
var list_in_pause := false:
	set(value):
		list_in_pause = value
		put_list_away(_list_away)

## What the interact prompt says ("" = nothing in reach).
var prompt := ""
## Todd has a town map to look at (touch screens get a note for it).
var has_map := false
## The to-do list goes this far down: his money and the time are over it in
## Dullsville (town_hud.gd).
var list_top := LIST_EDGE:
	set(value):
		if value != list_top:
			list_top = value
			if objective != "":
				_fit_list()
## "Saved" goes this far to the right, past the little map on touch screens.
var note_left := 0.0
var _prompt_kind := "use"
var _on_pad := false   # the key names showing are a gamepad's

var _mode := ""
var _mode_frame := -1   # the frame a line or a choice came up in
var _closed_frame := -100
var _choice_index := 0
var _choice_labels: Array[Label] = []
var _root: Control
var _box: Control
var _paper: Panel
var _paper_material: ShaderMaterial
var _card_style: StyleBoxTexture
var _scrap_style: StyleBoxTexture
var _cup_ring: TextureRect
var _photo: TextureRect
var _portrait: TextureRect
var _name: Label
var _text: Label
var _choices: Control
var _pick_mark: TextureRect
var _next_mark: TextureRect
var _dim_rect: ColorRect
var _dim_material: ShaderMaterial
var _dim := 0.0        # 0 = the game as it is, 1 = dimmed
var _is_thought := false
var _prompt: Control      # a paper_label.gd
var _saved_note: Control  # another: "Saved"
var _saved_tween: Tween
var _on_touch := false
var _list: Control
var _list_away := false   # while something's being looked at close up
var _list_material: ShaderMaterial
var _list_writing: Control
## What's written on the list: {text, heading, done, fresh (just ticked), lines, y}.
var _list_rows: Array[Dictionary] = []
var _strike := 1.0   # how far the line through a freshly ticked job has got
var _strike_tween: Tween
var _tick_box: Texture2D = load(UI_DIR + "objective/tick_box.png")
var _tick: Texture2D = load(UI_DIR + "objective/tick.png")
var _fade: ColorRect
var _tag: Control
var _tag_text: Label
var _tag_tween: Tween
var _slip: Control      # between scenes: "That evening. Closing time."
var _slip_text: Label
var _slip_material: ShaderMaterial
var _slip_tween: Tween
var _time := 0.0
var _icons := {}


## The whole-number scale UI art is drawn at for a window this tall.
static func ui_scale(window_height: float) -> int:
	return maxi(2, floori(window_height / 324.0))


## A nine-slice style from a 1x UI texture.
static func nine_slice(path: String, margin: int, padding := -1) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = load(UI_DIR + path)
	style.set_texture_margin_all(margin)
	style.set_content_margin_all(margin if padding < 0 else padding)
	return style


## Paper: a nine-slice whose middle repeats instead of stretching, so its
## fibres and torn edge keep their shape.
static func paper_style(path: String, left: int, top: int, right: int, bottom: int) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = load(UI_DIR + path)
	style.texture_margin_left = left
	style.texture_margin_top = top
	style.texture_margin_right = right
	style.texture_margin_bottom = bottom
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	return style


## One frame of a strip of equal frames, laid side by side.
static func frame_of(texture: Texture2D, frames: int, index: int) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = texture
	var w := texture.get_width() / frames
	atlas.region = Rect2(w * index, 0, w, texture.get_height())
	return atlas


## A label in one of the bitmap fonts.
static func make_label(text: String, font: Font, size: int, colour: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", colour)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


static func text_width(text: String, font: Font = font_type, size := FONT_SIZE) -> float:
	return ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)


## A piece of paper and its shadow, to put things on. Set its size.
static func sheet(style: StyleBoxTexture, shadow := Vector2(2.0, 3.0)) -> Control:
	var whole := Control.new()
	whole.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part in ["Shadow", "Paper"]:
		var panel := Panel.new()
		panel.name = part
		panel.add_theme_stylebox_override("panel", style)
		panel.set_anchors_preset(Control.PRESET_FULL_RECT)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if part == "Shadow":
			panel.offset_left = shadow.x
			panel.offset_top = shadow.y
			panel.offset_right = shadow.x
			panel.offset_bottom = shadow.y
			panel.modulate = SHADOW
		whole.add_child(panel)
	return whole


func _enter_tree() -> void:
	add_to_group("story_ui")
	layer = 10


func _ready() -> void:
	_build()
	get_viewport().size_changed.connect(_layout)
	_layout()
	var pause := CanvasLayer.new()
	pause.name = "PauseMenu"
	pause.set_script(load("res://scripts/ui/pause_menu.gd"))
	add_child(pause)
	if DisplayServer.is_touchscreen_available() or OS.has_feature("mobile"):
		var touch := CanvasLayer.new()
		touch.set_script(load("res://scripts/ui/touch_controls.gd"))
		add_child(touch)
		_on_touch = true


## Shows one line and waits for a key or a click. `thought` shows it as
## Todd thinking: on the torn scrap, slanted, with no name. `portrait` is the
## speaker's close-up (64x64 pixel art), shown as a photo; null = none.
## The text can name a key as {interact}, {inspect} and so on (key_names.gd).
func say(speaker: String, text: String, thought := false, portrait: Texture2D = null) -> void:
	busy = true
	_box.visible = true
	_choices.visible = false
	_text.visible = true
	_text.text = Keys.fill(text)
	_text.add_theme_font_override("font", font_type_italic if thought else font_type)
	_text.add_theme_color_override("font_color", INK_THOUGHT if thought else INK)
	_show_paper(thought)
	_show_speaker("" if thought else speaker, portrait)
	_fit_card()
	Sound.play("blip_thought" if thought else "blip", 1.0, 0.04)
	await get_tree().process_frame   # so the key that started this doesn't skip it
	_mode = "line"
	_mode_frame = Engine.get_process_frames()
	await _advance
	_mode = ""


## Moves a waiting line on without a key press (the ending plays by itself).
func move_on() -> void:
	if _mode == "line":
		_advance.emit()


## Shows options and returns the index picked. `speaker` and `portrait` are
## whoever is answering; leave them out to keep the last line's photo.
func choose(options: Array, speaker := "", portrait: Texture2D = null) -> int:
	busy = true
	_box.visible = true
	_text.visible = false
	for label in _choice_labels:
		label.queue_free()
	_choice_labels.clear()
	for option in options:
		var label := make_label(str(option), font_type, FONT_SIZE, INK_FADED)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_constant_override("line_spacing", int(ROW) - 11)
		_choices.add_child(label)
		_choice_labels.append(label)
	_choices.visible = true
	_choice_index = 0
	_show_paper(false)
	_show_speaker(speaker, portrait if speaker != "" else _portrait.texture)
	_fit_card()
	await get_tree().process_frame
	_mode = "choice"
	_mode_frame = Engine.get_process_frames()
	var index: int = await _picked
	Sound.play("ui_select")
	_mode = ""
	return index


## Hides the dialogue box.
func close() -> void:
	_box.visible = false
	busy = false
	_closed_frame = Engine.get_process_frames()


## True just after dialogue closed, so the key press that dismissed the last
## line doesn't also start talking to someone again.
func recently_closed() -> bool:
	return Engine.get_process_frames() - _closed_frame < 15


## The interact prompt: a paper label with the key and what it does. "" hides
## it. On touch there's no key, and `kind` picks an icon for the cap instead
## (talk, look, use, take, door, sit, shelf).
func show_prompt(text: String, kind := "use") -> void:
	prompt = text
	_prompt_kind = kind
	_prompt.visible = text != ""
	if text == "":
		return
	_prompt.write([[_icons.get(kind, _icons.use) if _on_touch else Keys.of("interact").to_upper(), text]])
	_fit_prompt()


## Writes the to-do list; "" puts it away. One job is just its text. For more,
## give each a row: "[ ] Count the till" is still to do, "[x] Count the till" is
## ticked and crossed off, and a row with no box is a heading. Keys can be named as
## in say().
func set_objective(text: String) -> void:
	var to_do := {}
	for row in _list_rows:
		if not row.heading and not row.done:
			to_do[row.text] = true
	if text != objective:
		hints = []
		hints_shown = 0
	objective = text
	text = Keys.fill(text)
	_list_rows.clear()
	_list.visible = text != "" and not _list_away and not list_in_pause
	if text == "":
		return
	var several := text.contains("[ ] ") or text.contains("[x] ")
	var ticked := false
	var lines := text.split("\n") if several else PackedStringArray(["To do", "[ ] " + text])
	for line in lines:
		var heading := not (line.begins_with("[ ] ") or line.begins_with("[x] "))
		var done := line.begins_with("[x] ")
		var words := line.trim_suffix(":").to_upper() if heading else line.substr(4)
		var fresh: bool = done and to_do.has(words)
		ticked = ticked or fresh
		_list_rows.append({"text": words, "heading": heading, "done": done, "fresh": fresh})
	_fit_list()
	if ticked:
		if _strike_tween:
			_strike_tween.kill()
		_strike_tween = create_tween()
		_strike_tween.tween_method(func(share: float) -> void:
			_strike = share
			_list_writing.queue_redraw(), 0.0, 1.0, STRIKE_SECONDS)


## Puts the to-do list away while Todd looks at something close up (it would
## cover a corner of it), and back again after.
func put_list_away(away: bool) -> void:
	_list_away = away
	_list.visible = not away and not list_in_pause and objective != ""


## `colour` only for something other than black (a dream coming on).
func fade(to_alpha: float, seconds := 0.6, colour := Color.BLACK) -> void:
	_fade.color = Color(colour, _fade.color.a)
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", to_alpha, seconds)
	await tween.finished


## Tags a clue Todd has just collected, near the top of the screen, for a while:
## e.g. "Hair strand collected". Shows over the inspect view too.
func notify(text: String, seconds := 2.6) -> void:
	Sound.play("toast")
	_tag_text.text = text
	_tag.visible = true
	_tag.modulate.a = 1.0
	_fit_tag()
	if _tag_tween:
		_tag_tween.kill()
	_tag_tween = create_tween()
	_tag_tween.tween_interval(seconds)
	_tag_tween.tween_property(_tag, "modulate:a", 0.0, 0.5)
	_tag_tween.tween_callback(func() -> void: _tag.visible = false)


func on_touch() -> bool:
	return _on_touch


## A small note in the corner: the game has been saved.
func show_saved(seconds := 1.6) -> void:
	show_note([["", "Saved"]], seconds)


## The same small note for something else: key hints, as paper_label.gd has them.
func show_note(hints: Array, seconds := 6.0) -> void:
	_saved_note.write(hints)
	# (Under the Pause note on touch screens.)
	_saved_note.position = Vector2(12.0 + note_left, 40.0) if _on_touch else Vector2(LIST_EDGE, LIST_EDGE)
	_saved_note.visible = true
	_saved_note.modulate.a = 0.0
	if _saved_tween:
		_saved_tween.kill()
	_saved_tween = create_tween()
	_saved_tween.tween_property(_saved_note, "modulate:a", 1.0, 0.25)
	_saved_tween.tween_interval(seconds)
	_saved_tween.tween_property(_saved_note, "modulate:a", 0.0, 0.5)
	_saved_tween.tween_callback(func() -> void: _saved_note.visible = false)


## A slip of paper in the middle of the faded screen, saying where the story
## goes next. It comes up out of the dark and goes back into it ("" hides it).
func show_card(text: String) -> void:
	if _slip_tween:
		_slip_tween.kill()
	_slip_tween = create_tween()
	if text == "":
		_slip_tween.tween_property(_slip, "modulate:a", 0.0, SLIP_OUT)
		_slip_tween.tween_callback(func() -> void: _slip.visible = false)
		return
	_slip_text.text = text
	_fit_slip()
	_slip.modulate.a = 0.0
	_slip.visible = true
	_slip_tween.tween_property(_slip, "modulate:a", 1.0, SLIP_IN)


func _process(delta: float) -> void:
	_time += delta
	_box.visible = _box.visible and busy
	_update_dim(delta)
	if _on_pad != Keys.pad:   # picked up a gamepad, or put it down
		_on_pad = Keys.pad
		show_prompt(prompt, _prompt_kind)
		set_objective(objective)
	# The "press to continue" mark bobs while a line waits, and the pointer
	# beside the picked answer nudges right.
	var beat := int(_time * 2.5) % 2
	_next_mark.visible = _mode == "line"
	_next_mark.position = _box.size + Vector2(-16.0, -11.0 + beat)
	if _choices.visible:
		_pick_mark.position.x = beat
	if _mode_frame == Engine.get_process_frames():
		return   # the press that brought it up can still count as new this frame
	if _mode == "line":
		if next_pressed():
			_advance.emit()
	elif _mode == "choice":
		if Input.is_action_just_pressed("move_up"):
			_choice_index = posmod(_choice_index - 1, _choice_labels.size())
			_refresh_choices()
		elif Input.is_action_just_pressed("move_down"):
			_choice_index = posmod(_choice_index + 1, _choice_labels.size())
			_refresh_choices()
		elif next_pressed():
			_picked.emit(_choice_index)


## Has a key that moves dialogue on just gone down? (Clicks come in _input.)
static func next_pressed() -> bool:
	return Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("ui_accept")


## The mouse: a click anywhere moves a line on. An answer lights up under the
## pointer, and a click on it says it.
func _input(event: InputEvent) -> void:
	var mouse := event as InputEventMouse
	if mouse == null or mouse.device == InputEvent.DEVICE_ID_EMULATION:
		return   # (a finger: touch_controls.gd passes those to tap())
	if _mode == "" or _mode_frame == Engine.get_process_frames():
		return
	var button := mouse as InputEventMouseButton
	var click := button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT
	if _mode == "line":
		if click:
			get_viewport().set_input_as_handled()
			_advance.emit()
	elif click or mouse is InputEventMouseMotion:
		var answer := _answer_at(mouse.position / _root.scale)
		if answer < 0:
			return
		if answer != _choice_index:
			_choice_index = answer
			_refresh_choices()
		if click:
			get_viewport().set_input_as_handled()
			_picked.emit(answer)


## Touch screens: a tap while someone's talking, in 1x pixels. Returns true if it
## should count as pressing interact: anywhere on the card moves a line on, and
## the lit answer gets said. A tap on any other answer only lights it.
func tap(at: Vector2) -> bool:
	if not Rect2(_box.position, _box.size).has_point(at):
		return false
	if _mode != "choice":
		return true
	var answer := _answer_at(at)
	if answer >= 0 and answer != _choice_index:
		_choice_index = answer
		_refresh_choices()
		return false
	return answer >= 0


## Which answer is at this point (1x pixels), or -1.
func _answer_at(at: Vector2) -> int:
	if not Rect2(_box.position, _box.size).has_point(at):
		return -1
	var y := at.y - _box.position.y - _choices.position.y
	for i in _choice_labels.size():
		var label := _choice_labels[i]
		if y >= label.position.y - 3.0 and y < label.position.y + label.size.y - 3.0:
			return i
	return -1


## Lights the picked answer and points at it.
func _refresh_choices() -> void:
	if _mode == "choice":
		Sound.play("ui_move")
	for i in _choice_labels.size():
		var label := _choice_labels[i]
		label.add_theme_color_override("font_color", INK_PICKED if i == _choice_index else INK_FADED)
		if i == _choice_index:
			_pick_mark.position.y = label.position.y
			var at := _choices.position + Vector2(-5.0, label.position.y - 3.0)
			_paper_material.set_shader_parameter("picked", Vector4(at.x, at.y, _choices.size.x, label.size.y - 1.0))


## Speech and answers go on the index card, thoughts on the torn scrap.
func _show_paper(thought: bool) -> void:
	_is_thought = thought
	_paper.add_theme_stylebox_override("panel", _scrap_style if thought else _card_style)
	_paper_material.set_shader_parameter("ruled", not thought)
	_paper_material.set_shader_parameter("shadow", 0.36 if thought else 0.34)
	_cup_ring.visible = not thought
	_next_mark.modulate = INK_THOUGHT if thought else INK_RED


func _show_speaker(speaker: String, portrait: Texture2D) -> void:
	_name.text = speaker.to_upper()
	_portrait.texture = portrait
	_photo.visible = portrait != null


## Sizes the card to the window and to what's written on it. The text moves
## over to the left when there's no photo.
func _fit_card() -> void:
	var width := _root.size.x - CARD_SIDE * 2.0
	var left := TEXT_LEFT if _photo.visible else TEXT_LEFT_PLAIN
	var room := width - left - TEXT_RIGHT
	var rows := 0
	if _choices.visible:
		_choices.position = Vector2(left, FIRST_ROW)
		_choices.size.x = room
		for label in _choice_labels:
			label.position = Vector2(ANSWER_INDENT, rows * ROW)
			rows += _fit_label(label, room - ANSWER_INDENT)
	else:
		_text.position = Vector2(left, FIRST_ROW)
		rows = _fit_label(_text, room)
	_name.position = Vector2(left, 5.0)
	var height := maxf(CARD_HEIGHT, FIRST_ROW + rows * ROW + 5.0)
	_box.size = Vector2(width, height)
	_box.position = Vector2(CARD_SIDE, _root.size.y - CARD_BOTTOM - height)
	_cup_ring.position = _box.size - Vector2(73.0, 40.0)
	_paper_material.set_shader_parameter("size", _box.size)
	_paper_material.set_shader_parameter("picked", Vector4.ZERO)
	# The dark behind the scrap starts a little above it. (Speech has none: it
	# stays where it was while it goes.)
	if _is_thought:
		_dim_material.set_shader_parameter("desk", Vector2(_box.position.y - 42.0, _box.position.y + 14.0) / _root.size.y)
	if _choices.visible:
		_refresh_choices()


## Wraps a label to a width and makes it as tall as its rows. Returns the rows.
func _fit_label(label: Label, width: float) -> int:
	label.size = Vector2(width, 0.0)
	var rows := label.get_line_count()
	label.size = Vector2(width, rows * ROW)
	return rows


## Sizes the to-do list to what's written on it and pins it top right.
func _fit_list() -> void:
	var width := 0.0
	var y := 6.0
	for row in _list_rows:
		var margins := 16.0 if row.heading else LIST_TEXT + 7.0
		row.lines = _wrap(row.text, LIST_WIDTH - margins)
		if row.heading and y > 6.0:
			y += 3.0   # a little air above the next heading
		row.y = y
		for line in row.lines:
			width = maxf(width, text_width(line) + margins)
		y += row.lines.size() * LIST_LINE + 3.0
	_list.size = Vector2(width, y + 5.0)
	_list.position = Vector2(_root.size.x - LIST_EDGE - width, list_top)
	_list_material.set_shader_parameter("size", _list.size)
	_list_writing.queue_redraw()
	_fit_tag()


func _write_list() -> void:
	for row in _list_rows:
		var ink := INK_RED if row.heading else INK_DONE if row.done else INK
		if not row.heading:
			_list_writing.draw_texture(_tick_box, Vector2(8.0, row.y), INK_DONE if row.done else INK_FADED)
			if row.done:
				_list_writing.draw_texture(_tick, Vector2(9.0, row.y - 1.0), INK_RED)
		for i in row.lines.size():
			var at := Vector2(8.0 if row.heading else LIST_TEXT, row.y + i * LIST_LINE)
			_list_writing.draw_string(font_type, at + Vector2(0.0, font_type.get_ascent(FONT_SIZE)), row.lines[i],
					HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, ink)
			if row.done:
				var length := text_width(row.lines[i]) + 2.0
				_list_writing.draw_rect(Rect2(at + Vector2(-1.0, 4.0),
						Vector2(roundf(length * (_strike if row.fresh else 1.0)), 1.0)), INK_DONE)


## Centres the prompt's label above where the dialogue box goes.
func _fit_prompt() -> void:
	_prompt.position = Vector2(floorf((_root.size.x - _prompt.size.x) / 2.0), _root.size.y - 118.0)


## Centres the evidence tag (not counting its string) near the top. On a narrow
## window it goes below the to-do list.
func _fit_tag() -> void:
	var width := text_width(_tag_text.text) + 44.0
	_tag.size = Vector2(width + 17.0, 24.0)
	_tag.position = Vector2(floorf((_root.size.x - width) / 2.0) - 17.0, 10.0)
	if _list.visible and _tag.position.x + _tag.size.x + 4.0 > _list.position.x:
		_tag.position.y = _list.position.y + _list.size.y + 6.0


## Sizes the slip to what's written on it, in the middle of the window.
func _fit_slip() -> void:
	var room := 0.0
	for line in _slip_text.text.split("\n"):
		room = maxf(room, text_width(line))
	room = minf(room, _root.size.x - (CARD_SIDE + SLIP_SIDE) * 2.0)
	var rows := _fit_label(_slip_text, room)
	_slip.size = Vector2(room + SLIP_SIDE * 2.0, SLIP_HEIGHT + (rows - 1) * ROW)
	_slip.position = ((_root.size - _slip.size) / 2.0).floor()
	_slip_material.set_shader_parameter("size", _slip.size)
	_slip_material.set_shader_parameter("lamp_y", _slip.size.y / 2.0)


## Splits text into lines no wider than `width`, at the spaces.
func _wrap(text: String, width: float) -> PackedStringArray:
	var lines := PackedStringArray([""])
	for word in text.split(" "):
		var longer := word if lines[-1] == "" else lines[-1] + " " + word
		if lines[-1] == "" or text_width(longer) <= width:
			lines[-1] = longer
		else:
			lines.append(word)
	return lines


## Dims the game behind while Todd's thinking. It goes again as soon as somebody
## speaks, or he does, or there's something to answer.
func _update_dim(delta: float) -> void:
	var on := busy and _box.visible and _is_thought and dims_scene and not close_up
	_dim = move_toward(_dim, 1.0 if on else 0.0, delta / DIM_SECONDS)
	_dim_rect.visible = _dim > 0.0
	if _dim_rect.visible:
		_dim_material.set_shader_parameter("amount", smoothstep(0.0, 1.0, _dim))


## Lays the 1x UI out over the window at the whole-number scale.
func _layout() -> void:
	if not is_inside_tree():
		return   # on its way out (quitting to the menu)
	var window := get_viewport().get_visible_rect().size
	var s := ui_scale(window.y)
	_root.scale = Vector2(s, s)
	_root.size = (window / s).ceil()
	_root.position = Vector2.ZERO
	_fit_card()
	_fit_slip()
	_fit_list()
	_fit_prompt()


func _build() -> void:
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_root)

	for kind in KINDS:
		_icons[kind] = load(UI_DIR + "prompts/icon_%s.png" % kind)

	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_fade)

	_slip = sheet(paper_style("story/slip.png", 4, 8, 4, 8))
	_slip.visible = false
	_root.add_child(_slip)
	_slip_material = ShaderMaterial.new()
	_slip_material.shader = load("res://assets/materials/ui_paper.gdshader")
	_slip_material.set_shader_parameter("ruled", false)
	_slip_material.set_shader_parameter("lamp_x", 0.5)
	_slip_material.set_shader_parameter("lamp_reach", 0.0)
	_slip_material.set_shader_parameter("shadow", 0.4)
	_slip.get_node("Paper").material = _slip_material
	_slip_text = make_label("", font_type, FONT_SIZE, INK)
	_slip_text.position = Vector2(SLIP_SIDE, 13.0)
	_slip_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_slip_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_slip_text.add_theme_constant_override("line_spacing", int(ROW) - 11)
	_slip.add_child(_slip_text)

	_build_list()
	_build_tag()
	_prompt = load("res://scripts/ui/paper_label.gd").new()
	_prompt.visible = false
	_root.add_child(_prompt)
	_saved_note = load("res://scripts/ui/paper_label.gd").new()
	_saved_note.visible = false
	_root.add_child(_saved_note)
	_build_dim()
	_build_dialogue()


## The to-do list: a torn-off page. _fit_list() sizes it, _write_list() draws on it.
func _build_list() -> void:
	_list = sheet(paper_style("objective/list.png", 4, 4, 4, 8))
	_list.visible = false
	_root.add_child(_list)
	_list_material = ShaderMaterial.new()
	_list_material.shader = load("res://assets/materials/ui_paper.gdshader")
	_list_material.set_shader_parameter("ruled", false)
	_list_material.set_shader_parameter("lamp_x", 0.4)
	_list_material.set_shader_parameter("shadow", 0.2)
	_list.get_node("Paper").material = _list_material
	_list_writing = Control.new()
	_list_writing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list_writing.draw.connect(_write_list)
	_list.add_child(_list_writing)


## The evidence tag: EVIDENCE in small print, and the clue under it.
func _build_tag() -> void:
	_tag = sheet(paper_style("objective/evidence_tag.png", 37, 4, 4, 4))
	_tag.visible = false
	_root.add_child(_tag)
	var small_print := make_label("EVIDENCE", font_small, SMALL_SIZE, INK_TAG)
	small_print.position = Vector2(41.0, 4.0)
	_tag.add_child(small_print)
	_tag_text = make_label("", font_type, FONT_SIZE, INK)
	_tag_text.position = Vector2(41.0, 12.0)
	_tag.add_child(_tag_text)


## The dimmer: a screen-covering rectangle over the game and under the inspect
## view, the CCTV and the UI, so a clue on show is never dimmed.
func _build_dim() -> void:
	var under := CanvasLayer.new()
	under.name = "Dim"
	under.layer = 3
	add_child(under)
	_dim_material = ShaderMaterial.new()
	_dim_material.shader = load("res://assets/materials/ui_dim.gdshader")
	_dim_material.set_shader_parameter("colour", 0.42)
	_dim_rect = ColorRect.new()
	_dim_rect.material = _dim_material
	_dim_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim_rect.visible = false
	under.add_child(_dim_rect)


## The dialogue card along the bottom. _fit_card() places everything on it.
func _build_dialogue() -> void:
	_card_style = paper_style("dialogue/card.png", 4, 16, 16, 4)
	_scrap_style = paper_style("dialogue/scrap.png", 4, 8, 4, 4)
	_box = Control.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.visible = false
	_root.add_child(_box)

	_paper_material = ShaderMaterial.new()
	_paper_material.shader = load("res://assets/materials/ui_paper.gdshader")
	_paper = Panel.new()
	_paper.material = _paper_material
	_paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_paper)
	_cup_ring = _picture("dialogue/cup_ring.png", CUP_RING)
	_box.add_child(_cup_ring)

	_name = make_label("", font_type, FONT_SIZE, INK_RED)
	_box.add_child(_name)
	_text = make_label("", font_type, FONT_SIZE, INK)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_constant_override("line_spacing", int(ROW) - 11)   # the font's lines are 11 tall
	_box.add_child(_text)
	_choices = Control.new()
	_choices.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_choices.visible = false
	_box.add_child(_choices)
	_pick_mark = _picture("dialogue/pick_mark.png", INK_RED)
	_choices.add_child(_pick_mark)

	# The photo hangs over the top edge: the print, the 64x64 close-up on it,
	# and the album corners over both.
	_photo = _picture("dialogue/photo.png")
	_photo.position = Vector2(6.0, -9.0)
	_photo.visible = false
	_box.add_child(_photo)
	_portrait = _picture("")
	_portrait.position = Vector2(4.0, 4.0)
	_portrait.size = Vector2(64.0, 64.0)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var faded := ShaderMaterial.new()
	faded.shader = load("res://assets/materials/ui_photo.gdshader")
	_portrait.material = faded
	_photo.add_child(_portrait)
	var corners := _picture("dialogue/photo_corners.png")
	corners.position = Vector2(-2.0, -2.0)
	_photo.add_child(corners)

	_next_mark = _picture("dialogue/next_mark.png", INK_RED)
	_next_mark.visible = false
	_box.add_child(_next_mark)


## A picture from assets/ui/ ("" = none yet), tinted.
func _picture(path: String, tinted := Color.WHITE) -> TextureRect:
	var picture := TextureRect.new()
	if path != "":
		picture.texture = load(UI_DIR + path)
	picture.modulate = tinted
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture
