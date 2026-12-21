extends CanvasLayer
## On-screen story UI: dialogue box, choices, the interact prompt, the
## current objective, and fades. Drawn outside the low-res game view.
##
## The art (assets/ui/) is 1x pixel art and the fonts are bitmap fonts, so
## the whole UI is laid out at 1x and blown up by a whole number
## (`ui_scale()`: window height / 324, at least 2). Every UI pixel is then the
## same size and nothing blurs.
##
## Story scripts await it:
##   await ui.say("Rookie", "Morning!", false, portrait_texture)
##   var pick: int = await ui.choose(["Yes", "No"])
##   ui.close()
## The interact key moves dialogue on; up/down and interact pick a choice.

signal _advance
signal _picked(index: int)

const TEXT := Color(0.949, 0.941, 0.898)
const NAME := Color(0.929, 0.882, 0.62)
const THOUGHT := Color(0.635, 0.863, 0.78)
const UI_DIR := "res://assets/ui/"
## Font sizes at 1x (bitmap fonts: whole multiples only).
const FONT_SIZE := 9
const SMALL_SIZE := 5
## Prompt icon for each kind of interaction (see interactable.gd `kind`).
const KINDS := ["talk", "look", "use", "take", "door", "sit", "shelf"]

static var font_regular: FontFile = load(UI_DIR + "fonts/dullsville_regular.fnt")
static var font_regular_outline: FontFile = load(UI_DIR + "fonts/dullsville_regular_outline.fnt")
static var font_small: FontFile = load(UI_DIR + "fonts/dullsville_small.fnt")
static var font_small_outline: FontFile = load(UI_DIR + "fonts/dullsville_small_outline.fnt")

## True while dialogue is on screen.
var busy := false

var _mode := ""
var _closed_frame := -100
var _choice_index := 0
var _choice_labels: Array[Label] = []
var _choice_rows: Array[PanelContainer] = []
var _choice_cursors: Array[TextureRect] = []
var _root: Control
var _box: PanelContainer
var _box_style: StyleBoxTexture
var _thought_style: StyleBoxTexture
var _portrait_frame: TextureRect
var _portrait: TextureRect
var _name_tab: PanelContainer
var _name: Label
var _text: Label
var _choices: VBoxContainer
var _next_arrow: TextureRect
var _prompt_panel: PanelContainer
var _prompt_key: TextureRect
var _prompt_icon: TextureRect
var _prompt: Label
var _objective_panel: PanelContainer
var _objective: Label
var _fade: ColorRect
var _card: Label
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


func _enter_tree() -> void:
	add_to_group("story_ui")
	layer = 10


func _ready() -> void:
	_build()
	get_viewport().size_changed.connect(_layout)
	_layout()
	if DisplayServer.is_touchscreen_available() or OS.has_feature("mobile"):
		var touch := CanvasLayer.new()
		touch.set_script(load("res://scripts/ui/touch_controls.gd"))
		add_child(touch)
		_prompt_key.visible = false   # the action button stands in for the key


## Shows one line and waits for the interact key. `thought` shows it as
## Todd thinking: no name tab, the thought panel, tinted. `portrait` is the
## speaker's close-up (64x64 pixel art), shown at the left; null = none.
func say(speaker: String, text: String, thought := false, portrait: Texture2D = null) -> void:
	busy = true
	_box.visible = true
	_box.add_theme_stylebox_override("panel", _thought_style if thought else _box_style)
	_portrait.texture = portrait
	_portrait_frame.visible = portrait != null
	_choices.visible = false
	_text.visible = true
	_name.text = speaker
	_name_tab.visible = speaker != "" and not thought
	_text.text = "(%s)" % text if thought else text
	_text.add_theme_color_override("font_color", THOUGHT if thought else TEXT)
	await get_tree().process_frame   # so the key that started this doesn't skip it
	_mode = "line"
	await _advance
	_mode = ""


## Shows options and returns the index picked.
func choose(options: Array) -> int:
	busy = true
	_box.visible = true
	_name_tab.visible = false
	_text.visible = false
	for row in _choice_rows:
		row.queue_free()
	_choice_rows.clear()
	_choice_labels.clear()
	_choice_cursors.clear()
	var cursor_tex: Texture2D = load(UI_DIR + "dialogue/choice_cursor.png")
	for option in options:
		var row := PanelContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 3)
		row.add_child(line)
		var cursor := TextureRect.new()
		cursor.texture = frame_of(cursor_tex, 2, 0)
		cursor.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		cursor.custom_minimum_size = Vector2(8, 7)
		line.add_child(cursor)
		var label := make_label(str(option), font_regular, FONT_SIZE, TEXT)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(label)
		_choices.add_child(row)
		_choice_rows.append(row)
		_choice_labels.append(label)
		_choice_cursors.append(cursor)
	_choices.visible = true
	_choice_index = 0
	_refresh_choices()
	await get_tree().process_frame
	_mode = "choice"
	var index: int = await _picked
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


## The interact prompt: key cap + icon + text. "" hides it. `kind` picks the
## icon (talk, look, use, take, door, sit, shelf).
func show_prompt(text: String, kind := "use") -> void:
	_prompt_panel.visible = text != ""
	if text == "":
		return
	_prompt.text = text
	_prompt_icon.texture = _icons.get(kind, _icons.use)


func set_objective(text: String) -> void:
	_objective.text = text
	_objective_panel.visible = text != ""


func fade(to_alpha: float, seconds := 0.6) -> void:
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", to_alpha, seconds)
	await tween.finished


## A centred line of text over the faded screen ("" hides it).
func show_card(text: String) -> void:
	_card.text = text
	_card.visible = text != ""


func _process(delta: float) -> void:
	_time += delta
	_box.visible = _box.visible and busy
	# The "press to continue" arrow bobs while a line waits.
	_next_arrow.visible = _box.visible and _mode == "line"
	if _next_arrow.visible:
		var up := int(_time * 2.5) % 2
		_next_arrow.texture = _arrow_frames[up]
		_next_arrow.position.y = _box.position.y + _box.size.y - 11 + up
		_next_arrow.position.x = _box.position.x + _box.size.x - 13
	# The choice pointer nudges right.
	var nudge := int(_time * 2.5) % 2
	for i in _choice_cursors.size():
		_choice_cursors[i].texture = _cursor_frames[nudge] if i == _choice_index else null
	if _mode == "line":
		if Input.is_action_just_pressed("interact"):
			_advance.emit()
	elif _mode == "choice":
		if Input.is_action_just_pressed("move_up"):
			_choice_index = posmod(_choice_index - 1, _choice_labels.size())
			_refresh_choices()
		elif Input.is_action_just_pressed("move_down"):
			_choice_index = posmod(_choice_index + 1, _choice_labels.size())
			_refresh_choices()
		elif Input.is_action_just_pressed("interact"):
			_picked.emit(_choice_index)


func _refresh_choices() -> void:
	for i in _choice_labels.size():
		var picked := i == _choice_index
		_choice_labels[i].add_theme_color_override("font_color", NAME if picked else TEXT)
		_choice_rows[i].add_theme_stylebox_override("panel", _highlight_style if picked else _plain_style)


var _arrow_frames: Array[Texture2D] = []
var _cursor_frames: Array[Texture2D] = []
var _highlight_style: StyleBoxTexture
var _plain_style: StyleBoxEmpty


## Lays the 1x UI out over the window at the whole-number scale.
func _layout() -> void:
	var window := get_viewport().get_visible_rect().size
	var s := ui_scale(window.y)
	_root.scale = Vector2(s, s)
	_root.size = (window / s).ceil()
	_root.position = Vector2.ZERO


func _build() -> void:
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_root)

	for kind in KINDS:
		_icons[kind] = load(UI_DIR + "prompts/icon_%s.png" % kind)
	var arrow: Texture2D = load(UI_DIR + "dialogue/next_arrow.png")
	_arrow_frames = [frame_of(arrow, 2, 0), frame_of(arrow, 2, 1)]
	var cursor: Texture2D = load(UI_DIR + "dialogue/choice_cursor.png")
	_cursor_frames = [frame_of(cursor, 2, 0), frame_of(cursor, 2, 1)]
	_highlight_style = nine_slice("dialogue/choice_highlight.png", 2, 1)
	_plain_style = StyleBoxEmpty.new()
	_plain_style.set_content_margin_all(1)

	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_fade)

	_card = make_label("", font_regular_outline, FONT_SIZE * 2, TEXT)
	_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	_card.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card.visible = false
	_root.add_child(_card)

	# Objective: top right, on its panel with the objective icon.
	_objective_panel = PanelContainer.new()
	_objective_panel.add_theme_stylebox_override("panel", nine_slice("objective/panel.png", 4))
	_objective_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_objective_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_objective_panel.offset_top = 6
	_objective_panel.offset_right = -6
	_objective_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_panel.visible = false
	_root.add_child(_objective_panel)
	var objective_row := HBoxContainer.new()
	objective_row.add_theme_constant_override("separation", 4)
	_objective_panel.add_child(objective_row)
	var objective_icon := TextureRect.new()
	objective_icon.texture = load(UI_DIR + "objective/icon.png")
	objective_icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	objective_row.add_child(objective_icon)
	_objective = make_label("", font_regular_outline, FONT_SIZE, NAME)
	objective_row.add_child(_objective)

	# Prompt: [key] icon text, on its panel, above the dialogue box.
	_prompt_panel = PanelContainer.new()
	_prompt_panel.add_theme_stylebox_override("panel", nine_slice("prompts/prompt_panel.png", 4, 3))
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_prompt_panel.offset_bottom = -100
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.visible = false
	_root.add_child(_prompt_panel)
	var prompt_row := HBoxContainer.new()
	prompt_row.add_theme_constant_override("separation", 3)
	_prompt_panel.add_child(prompt_row)
	_prompt_key = TextureRect.new()
	_prompt_key.texture = load(UI_DIR + "prompts/key_e.png")
	_prompt_key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prompt_row.add_child(_prompt_key)
	_prompt_icon = TextureRect.new()
	_prompt_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prompt_row.add_child(_prompt_icon)
	_prompt = make_label("", font_regular_outline, FONT_SIZE, TEXT)
	prompt_row.add_child(_prompt)

	# The dialogue box along the bottom.
	_box_style = nine_slice("dialogue/panel.png", 4, 6)
	_thought_style = nine_slice("dialogue/panel_thought.png", 4, 6)
	_box = PanelContainer.new()
	_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_box.offset_left = 12
	_box.offset_right = -12
	_box.offset_top = -94
	_box.offset_bottom = -8
	_box.add_theme_stylebox_override("panel", _box_style)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.visible = false
	_root.add_child(_box)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	_box.add_child(row)
	# Close-up portrait: 64x64, inside its 70x70 frame at (3, 3).
	_portrait_frame = TextureRect.new()
	_portrait_frame.texture = load(UI_DIR + "dialogue/portrait_frame.png")
	_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_portrait_frame.visible = false
	row.add_child(_portrait_frame)
	_portrait = TextureRect.new()
	_portrait.position = Vector2(3, 3)
	_portrait.size = Vector2(64, 64)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.show_behind_parent = true
	_portrait_frame.add_child(_portrait)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(column)
	_name_tab = PanelContainer.new()
	_name_tab.add_theme_stylebox_override("panel", nine_slice("dialogue/name_tab.png", 4, 3))
	_name_tab.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_name_tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_name_tab)
	_name = make_label("", font_regular, FONT_SIZE, NAME)
	_name_tab.add_child(_name)
	_text = make_label("", font_regular, FONT_SIZE, TEXT)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_text)
	_choices = VBoxContainer.new()
	_choices.add_theme_constant_override("separation", 1)
	_choices.visible = false
	column.add_child(_choices)

	_next_arrow = TextureRect.new()
	_next_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_next_arrow.visible = false
	_root.add_child(_next_arrow)
