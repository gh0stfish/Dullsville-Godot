extends Control
## A typed page out of a case file: a heading over a red line, some text, and
## rows to pick from. The pause menu (pause_menu.gd) and the opening screen
## (title_screen.gd) are made of these. Laid out in the UI's 1x pixels.
##
##   page.start("Controls")
##   page.write("Walk", page.LEFT, UI.INK)
##   page.y += page.LINE
##   page.add_row("Back", go_back, "ui_back")   # what it sounds like, picked
##   page.finish()      # sizes the paper to what's on it
##
## Rows are picked with up / down and interact (or Enter), or with the mouse or
## a tap. Whoever owns the page passes those on, with read_keys() and point(),
## while it's the one in front.

const UI := preload("res://scripts/ui/story_ui.gd")
const Keys := preload("res://scripts/ui/key_names.gd")
const Sound := preload("res://scripts/systems/sound.gd")
const LEFT := 13.0
const LINE := 13.0
const ROW_HEIGHT := 24.0      # big enough for a thumb
const LEAST_WIDTH := 186.0

## Where the next thing goes, from the top.
var y := 0.0
## Everything on the page: put pictures in here too.
var writing: Control

var _wide := 0.0       # how wide it has to be so far
var _index := 0
var _time := 0.0
var _rows: Array[Control] = []
var _labels: Array[Label] = []
var _actions: Array[Callable] = []
var _sounds: Array[String] = []
var _light: ShaderMaterial
var _red_line: ColorRect
var _pick_mark: TextureRect


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paper := UI.sheet(UI.paper_style("dialogue/card.png", 4, 16, 16, 4))
	paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(paper)
	_light = ShaderMaterial.new()
	_light.shader = load("res://assets/materials/ui_paper.gdshader")
	_light.set_shader_parameter("ruled", false)
	_light.set_shader_parameter("lamp_x", 0.4)
	_light.set_shader_parameter("shadow", 0.2)
	paper.get_node("Paper").material = _light
	_red_line = ColorRect.new()
	_red_line.color = Color(UI.INK_RED, 0.5)
	_red_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_red_line)
	writing = Control.new()
	writing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(writing)
	_pick_mark = TextureRect.new()
	_pick_mark.texture = load(UI.UI_DIR + "dialogue/pick_mark.png")
	_pick_mark.modulate = UI.INK_RED
	_pick_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pick_mark)


## The pointer beside the picked row nudges right.
func _process(delta: float) -> void:
	_time += delta
	_pick_mark.position.x = 14.0 + int(_time * 2.5) % 2


## Clears it for new writing. `line_at` is how far down the red line goes.
func start(heading: String, line_at := 24.0) -> void:
	for old in writing.get_children():
		writing.remove_child(old)
		old.queue_free()
	_rows.clear()
	_labels.clear()
	_actions.clear()
	_sounds.clear()
	_wide = LEAST_WIDTH
	y = 11.0
	if heading != "":
		write(heading, LEFT, UI.INK_RED)
	_red_line.position = Vector2(1.0, line_at)
	y = line_at + 8.0


## Types something at the current height.
func write(text: String, x: float, ink: Color) -> void:
	var label := UI.make_label(text, UI.font_type, UI.FONT_SIZE, ink)
	label.position = Vector2(x, y)
	writing.add_child(label)
	_wide = maxf(_wide, x + UI.text_width(text) + LEFT)


func add_row(text: String, action: Callable, sound := "ui_select") -> void:
	var row := Control.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.position = Vector2(0.0, y)
	writing.add_child(row)
	var label := UI.make_label(text, UI.font_type, UI.FONT_SIZE, UI.INK_FADED)
	label.position = Vector2(25.0, 8.0)
	row.add_child(label)
	y += ROW_HEIGHT
	_rows.append(row)
	_labels.append(label)
	_actions.append(action)
	_sounds.append(sound)


## Sizes the paper to what's on it, but no smaller than `least`. `picked` is
## the row that starts out picked.
func finish(picked := 0, least := Vector2.ZERO) -> void:
	size = Vector2(_wide, y + 19.0).max(least)
	for row in _rows:
		row.size = Vector2(size.x, ROW_HEIGHT)
	_light.set_shader_parameter("size", size)
	_red_line.size = Vector2(size.x - 2.0, 1.0)
	select(picked)


func select(index: int) -> void:
	_index = index
	for i in _rows.size():
		_labels[i].add_theme_color_override("font_color", UI.INK_PICKED if i == index else UI.INK_FADED)
	var top := _rows[index].position.y
	_pick_mark.position.y = top + 8.0
	_light.set_shader_parameter("picked", Vector4(1.0, top + 4.0, size.x - 4.0, 14.0))


## Keyboard and gamepad. Call it every frame.
func read_keys() -> void:
	var before := _index
	if Input.is_action_just_pressed("move_up") or Input.is_action_just_pressed("ui_up"):
		select(posmod(_index - 1, _rows.size()))
	elif Input.is_action_just_pressed("move_down") or Input.is_action_just_pressed("ui_down"):
		select(posmod(_index + 1, _rows.size()))
	elif Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("ui_accept"):
		_pick(_index)
		return   # it may be another page now
	if _index != before:
		Sound.play("ui_move")


## The mouse, and taps (Godot turns those into mouse clicks).
func point(mouse: InputEventMouse) -> void:
	for i in _rows.size():
		if _rows[i].get_global_rect().has_point(mouse.position):
			var click := mouse as InputEventMouseButton
			var picked := click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT
			if i != _index and not picked:
				Sound.play("ui_move")
			select(i)
			if picked:
				_pick(i)
			break


func _pick(index: int) -> void:
	Sound.play(_sounds[index])
	_actions[index].call()


# ---- the controls ---------------------------------------------------------------

## The whole Controls page but its last row. The keys come from the Input Map,
## so it's never out of date.
func write_controls() -> void:
	start("Controls")
	var lines := _control_lines()
	var keys_at := 0.0
	for line in lines:
		if line.size() == 2:
			keys_at = maxf(keys_at, LEFT + UI.text_width(line[0]) + 14.0)
	for line in lines:
		if line.size() == 1:
			y += 4.0   # a little air above a heading
			write(line[0], LEFT, UI.INK_RED)
		else:
			write(line[0], LEFT, UI.INK_FADED)
			write(line[1], keys_at, UI.INK)
		y += LINE


## [what, keys] for each line; [heading] on its own for a heading.
func _control_lines() -> Array:
	if OS.has_feature("mobile"):
		return [
			["Walk", "the stick"],
			["Run", "push it well past its ring"],
			["Talk, use", "the big note"],
			["Next line", "tap the card"],
			["Answer", "tap it, then tap again"],
			["Inspect", "the Inspect note"],
			["Put something down", "the Back note"],
			["Turn something over", "drag it"],
		]
	var cctv := [
		["The CCTV"],
		["Play, pause", Keys.of("cctv_play", 9)],
		["Rewind, fast-forward", "%s / %s (hold)" % [Keys.of("cctv_rewind"), Keys.of("cctv_forward")]],
		["Switch camera", "%s / %s" % [Keys.of("cctv_camera_1"), Keys.of("cctv_camera_2")]],
		["Mark the moment", Keys.of("cctv_mark", 9)],
	]
	if Keys.pad:
		return [
			["Walk", "left stick"],
			["Run", Keys.of("sprint") + " (hold)"],
			["Talk, use, next line", Keys.of("interact")],
			["Inspect", Keys.of("inspect")],
			["Pause", Keys.of("pause")],
			["Something in your hands"],
			["Turn it", "left stick"],
			["Look at the middle of it", Keys.of("interact")],
			["Put it down", Keys.of("ui_cancel")],
		] + cctv
	var walk := ""
	for action in ["move_up", "move_left", "move_down", "move_right"]:
		walk += Keys.of(action)
	return [
		["Walk", walk + " or arrow keys"],
		["Run", Keys.of("sprint", 9) + " (hold)"],
		["Talk, use, next line", Keys.of("interact", 9)],
		["Inspect", Keys.of("inspect", 9)],
		["Pause, put something down", Keys.of("pause", 9)],
		["Something in your hands"],
		["Turn it", "drag or " + walk],
		["Closer, further", "wheel or + / -"],
	] + cctv
