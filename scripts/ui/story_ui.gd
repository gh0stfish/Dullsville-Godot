extends CanvasLayer
## On-screen story UI: dialogue box, choices, the interact prompt, the
## current objective, and fades. Drawn at full window resolution (outside
## the low-res game view), so text stays sharp.
##
## Story scripts await it:
##   await ui.say("Rookie", "Morning!", false, portrait_texture)
##   var pick: int = await ui.choose(["Yes", "No"])
##   ui.close()
## The interact key moves dialogue on; up/down and interact pick a choice.

signal _advance
signal _picked(index: int)

const BG := Color(0.129, 0.129, 0.137, 0.94)
const EDGE := Color(0.898, 0.808, 0.706)
const TEXT := Color(0.949, 0.941, 0.898)
const NAME := Color(0.929, 0.882, 0.62)
const THOUGHT := Color(0.635, 0.863, 0.78)
const FONT_SIZE := 20

## True while dialogue is on screen.
var busy := false

var _mode := ""
var _closed_frame := -100
var _choice_index := 0
var _choice_labels: Array[Label] = []
var _box: PanelContainer
var _portrait: TextureRect
var _name: Label
var _text: Label
var _choices: VBoxContainer
var _prompt: Label
var _objective: Label
var _fade: ColorRect
var _card: Label


func _enter_tree() -> void:
	add_to_group("story_ui")
	layer = 10


func _ready() -> void:
	_build()


## Shows one line and waits for the interact key. `thought` shows it as
## Todd thinking: no name tab, in brackets, tinted. `portrait` is the
## speaker's close-up (64x64 pixel art), shown at the left; null = none.
func say(speaker: String, text: String, thought := false, portrait: Texture2D = null) -> void:
	busy = true
	_box.visible = true
	_portrait.texture = portrait
	_portrait.visible = portrait != null
	_choices.visible = false
	_text.visible = true
	_name.text = speaker
	_name.visible = speaker != "" and not thought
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
	_name.visible = false
	_text.visible = false
	for label in _choice_labels:
		label.queue_free()
	_choice_labels.clear()
	for option in options:
		var label := _label(str(option), FONT_SIZE, TEXT)
		_choices.add_child(label)
		_choice_labels.append(label)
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


## "" hides the prompt.
func show_prompt(text: String) -> void:
	_prompt.text = "[E]  %s" % text if text != "" else ""
	_prompt.visible = text != ""


func set_objective(text: String) -> void:
	_objective.text = text
	_objective.visible = text != ""


func fade(to_alpha: float, seconds := 0.6) -> void:
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", to_alpha, seconds)
	await tween.finished


## A centred line of text over the faded screen ("" hides it).
func show_card(text: String) -> void:
	_card.text = text
	_card.visible = text != ""


func _process(_delta: float) -> void:
	_box.visible = _box.visible and busy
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
		var label := _choice_labels[i]
		var plain := label.text.trim_prefix("> ").trim_prefix("   ")
		label.text = ("> " if i == _choice_index else "   ") + plain
		label.add_theme_color_override("font_color", NAME if i == _choice_index else TEXT)


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_fade)

	_card = _label("", 28, TEXT)
	_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	_card.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_card.visible = false
	root.add_child(_card)

	_objective = _label("", 18, NAME)
	_objective.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_objective.offset_left = -520
	_objective.offset_right = -16
	_objective.offset_top = 12
	_objective.visible = false
	root.add_child(_objective)

	_prompt = _label("", 18, TEXT)
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.offset_left = -200
	_prompt.offset_right = 200
	_prompt.offset_top = -230
	_prompt.offset_bottom = -200
	_prompt.visible = false
	root.add_child(_prompt)

	_box = PanelContainer.new()
	_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_box.offset_left = 40
	_box.offset_right = -40
	_box.offset_top = -200
	_box.offset_bottom = -24
	var style := StyleBoxFlat.new()
	style.bg_color = BG
	style.border_color = EDGE
	style.set_border_width_all(3)
	style.set_content_margin_all(18)
	_box.add_theme_stylebox_override("panel", style)
	_box.visible = false
	root.add_child(_box)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	_box.add_child(row)
	# Close-up portrait: 64x64 pixel art at 2x, kept crisp.
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(128, 128)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_portrait.visible = false
	row.add_child(_portrait)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(column)
	_name = _label("", FONT_SIZE, NAME)
	column.add_child(_name)
	_text = _label("", FONT_SIZE, TEXT)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_text)
	_choices = VBoxContainer.new()
	_choices.visible = false
	column.add_child(_choices)


func _label(text: String, size: int, colour: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", colour)
	label.add_theme_color_override("font_outline_color", Color(0.129, 0.129, 0.137))
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
