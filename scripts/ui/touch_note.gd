extends Control
## A touch button: a torn-off note with a typed word on it, saying what it does
## ("Talk", "Pause"), or a small picture. Pressed, it goes down onto the table
## and catches the lamplight. Drawn in the UI's 1x pixels.

const UI := preload("res://scripts/ui/story_ui.gd")
const PRESSED := Color(0.946, 0.841, 0.724)   # turns the paper to paper in lamplight

var word := "":
	set(value):
		if word != value:
			word = value
			queue_redraw()
var ink := UI.INK:
	set(value):
		if ink != value:
			ink = value
			queue_redraw()
var pressed := false:
	set(value):
		if pressed != value:
			pressed = value
			queue_redraw()
## Shown instead of the word, tinted with the ink.
var picture: Texture2D
var flip_picture := false

var _paper := UI.paper_style("objective/list.png", 4, 4, 4, 8)
var _shadow := UI.paper_style("objective/list.png", 4, 4, 4, 8)


func _init(new_word: String, new_size: Vector2, new_ink := UI.INK) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	word = new_word
	ink = new_ink
	_shadow.modulate_color = UI.SHADOW
	var light := ShaderMaterial.new()
	light.shader = load("res://assets/materials/ui_paper.gdshader")
	light.set_shader_parameter("ruled", false)
	light.set_shader_parameter("lamp_x", 0.3)
	light.set_shader_parameter("lamp_y", 4.0)
	light.set_shader_parameter("lamp_reach", 0.0)
	light.set_shader_parameter("shadow", 0.24)
	material = light
	resized.connect(func() -> void: light.set_shader_parameter("size", size))
	custom_minimum_size = new_size
	size = new_size


## Room for the word, with paper either side; never narrower than `least`.
func width_for_word(least: float) -> float:
	return maxf(least, UI.text_width(word) + 20.0)


func _draw() -> void:
	var at := Vector2(1.0, 2.0) if pressed else Vector2.ZERO
	if not pressed:
		draw_style_box(_shadow, Rect2(Vector2(2.0, 3.0), size))
	_paper.modulate_color = PRESSED if pressed else Color.WHITE
	draw_style_box(_paper, Rect2(at, size))
	# In the middle of the paper that's left above the tear.
	if picture:
		var spot := (at + (size - Vector2(0.0, 2.0) - picture.get_size()) / 2.0).floor()
		draw_texture_rect(picture, Rect2(spot, picture.get_size() * Vector2(-1.0 if flip_picture else 1.0, 1.0)), false, ink)
	else:
		var spot := (at + Vector2((size.x - UI.text_width(word)) / 2.0, size.y / 2.0 - 6.0)).floor()
		draw_string(UI.font_type, spot + Vector2(0.0, UI.font_type.get_ascent(UI.FONT_SIZE)), word,
				HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FONT_SIZE, ink)
