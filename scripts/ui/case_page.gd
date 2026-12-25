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
## A row can also have something to set on it (add_setting): left / right, a
## click or a drag changes it. The Controls and Settings pages are both written
## here, as both menus have them, and so are the credits.
##
## Rows are picked with up / down and interact (or Enter), or with the mouse or
## a tap. Whoever owns the page passes those on, with read_keys() and point(),
## while it's the one in front.

const UI := preload("res://scripts/ui/story_ui.gd")
const Keys := preload("res://scripts/ui/key_names.gd")
const Sound := preload("res://scripts/systems/sound.gd")
const Settings := preload("res://scripts/systems/settings.gd")
const LEFT := 13.0
const LINE := 13.0
const ROW_HEIGHT := 24.0      # big enough for a thumb
const LEAST_WIDTH := 186.0
# A scale on a row: "-", some boxes, "+".
const SCALE_AT := 104.0       # the first box
const SCALE_STEP := 9.0
const SCALE_BOX := Vector2(7.0, 9.0)
const SCALE_ENDS := 13.0      # from the boxes to the "-" and the "+"

## Where the next thing goes, from the top.
var y := 0.0
## How tall a row is on this page.
var row_height := ROW_HEIGHT
## Everything on the page: put pictures in here too.
var writing: Control

var _wide := 0.0       # how wide it has to be so far
var _index := 0
var _time := 0.0
var _rows: Array[Control] = []
var _labels: Array[Label] = []
var _actions: Array[Callable] = []
var _sounds: Array[String] = []
var _settings: Array[Dictionary] = []   # {} for a row that's just picked
var _sliding := false   # the button's held down on a scale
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
	_settings.clear()
	_sliding = false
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
	label.position = Vector2(25.0, floorf(row_height / 3.0))
	row.add_child(label)
	y += row_height
	_rows.append(row)
	_labels.append(label)
	_actions.append(action)
	_sounds.append(sound)
	_settings.append({})


## A row with something to set. `read` says what it's at, and `change` is called
## with what it should be: from 0 to `most`, on a scale, or true and false if
## `most` is 1.
func add_setting(text: String, read: Callable, change: Callable, most := 1) -> void:
	add_row(text, Callable(), "")
	var index := _rows.size() - 1
	var dial := Control.new()
	dial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dial.draw.connect(_draw_setting.bind(dial, index))
	_rows[index].add_child(dial)
	_settings[index] = {"read": read, "change": change, "most": most, "dial": dial}
	_wide = maxf(_wide, SCALE_AT + most * SCALE_STEP + SCALE_ENDS + LEFT if most > 1 else 0.0)


## Sizes the paper to what's on it, but no smaller than `least`. `picked` is
## the row that starts out picked.
func finish(picked := 0, least := Vector2.ZERO) -> void:
	size = Vector2(_wide, y + 19.0).max(least)
	for row in _rows:
		row.size = Vector2(size.x, row_height)
	_light.set_shader_parameter("size", size)
	_red_line.size = Vector2(size.x - 2.0, 1.0)
	select(picked)


func select(index: int) -> void:
	_index = index
	for i in _rows.size():
		_labels[i].add_theme_color_override("font_color", UI.INK_PICKED if i == index else UI.INK_FADED)
		if _settings[i]:
			_settings[i].dial.queue_redraw()
	var top := _rows[index].position.y
	var text_at := _labels[index].position.y
	_pick_mark.position.y = top + text_at
	_light.set_shader_parameter("picked", Vector4(1.0, top + text_at - 4.0, size.x - 4.0, 14.0))


## Keyboard and gamepad. Call it every frame.
func read_keys() -> void:
	var before := _index
	if Input.is_action_just_pressed("move_up") or Input.is_action_just_pressed("ui_up"):
		select(posmod(_index - 1, _rows.size()))
	elif Input.is_action_just_pressed("move_down") or Input.is_action_just_pressed("ui_down"):
		select(posmod(_index + 1, _rows.size()))
	elif _settings[_index] and (Input.is_action_just_pressed("move_left") or Input.is_action_just_pressed("ui_left")):
		_set_to(_index, _read(_index) - 1)
	elif _settings[_index] and (Input.is_action_just_pressed("move_right") or Input.is_action_just_pressed("ui_right")):
		_set_to(_index, _read(_index) + 1)
	elif Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("ui_accept"):
		_pick(_index)
		return   # it may be another page now
	if _index != before:
		Sound.play("ui_move")


## The mouse, and taps (Godot turns those into mouse clicks).
func point(mouse: InputEventMouse) -> void:
	if _sliding:
		if mouse.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_set_to(_index, _level_at(mouse.position), false)
			return
		_sliding = false
	for i in _rows.size():
		if _rows[i].get_global_rect().has_point(mouse.position):
			var click := mouse as InputEventMouseButton
			var picked := click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT
			if i != _index and not picked:
				Sound.play("ui_move")
			select(i)
			if picked and _settings[i] and _settings[i].most > 1:
				_press_scale(mouse.position)
			elif picked:
				_pick(i)
			break


func _pick(index: int) -> void:
	if _settings[index]:   # one up, and round again from the top
		_set_to(index, posmod(_read(index) + 1, _settings[index].most + 1))
		return
	Sound.play(_sounds[index])
	_actions[index].call()


# ---- rows with something to set -------------------------------------------------

func _read(index: int) -> int:
	return int(_settings[index].read.call())


## (`tick` false while sliding: a click for every box would rattle.)
func _set_to(index: int, level: int, tick := true) -> void:
	var setting := _settings[index]
	level = clampi(level, 0, setting.most)
	if level == _read(index):
		return
	setting.change.call(level if setting.most > 1 else level == 1)
	setting.dial.queue_redraw()
	if tick:
		Sound.play("ui_move")


## A press on the picked row's scale: a box, or the "-" or "+" at its ends.
func _press_scale(at: Vector2) -> void:
	var x := _across(at)
	var length: float = _settings[_index].most * SCALE_STEP
	if x < -SCALE_ENDS * 2.0:
		return   # on the words
	if x < -2.0:
		_set_to(_index, _read(_index) - 1)
	elif x > length + 2.0:
		_set_to(_index, _read(_index) + 1)
	else:
		_sliding = true
		_set_to(_index, _level_at(at))


func _level_at(at: Vector2) -> int:
	return ceili(_across(at) / SCALE_STEP)


## How far a point in the window is along the picked row's boxes.
func _across(at: Vector2) -> float:
	return (_rows[_index].get_global_transform().affine_inverse() * at).x - SCALE_AT


func _draw_setting(dial: Control, index: int) -> void:
	var setting := _settings[index]
	var level := _read(index)
	var top := _labels[index].position.y
	var ink := UI.INK_PICKED if index == _index else UI.INK_FADED
	var words := Vector2(SCALE_AT, top + UI.font_type.get_ascent(UI.FONT_SIZE))
	if setting.most == 1:
		dial.draw_string(UI.font_type, words, "On" if level else "Off", HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FONT_SIZE, ink)
		return
	for i in setting.most:
		var box := Rect2(Vector2(SCALE_AT + i * SCALE_STEP, top - 1.0), SCALE_BOX)
		if i < level:
			dial.draw_rect(box, ink)
		else:   # an empty one: just its edges
			for edge in [Rect2(box.position, Vector2(box.size.x, 1.0)), Rect2(box.position + Vector2(0.0, box.size.y - 1.0), Vector2(box.size.x, 1.0)),
					Rect2(box.position, Vector2(1.0, box.size.y)), Rect2(box.position + Vector2(box.size.x - 1.0, 0.0), Vector2(1.0, box.size.y))]:
				dial.draw_rect(edge, Color(UI.INK_FADED, 0.6))
	for end in [["-", -SCALE_ENDS], ["+", setting.most * SCALE_STEP + SCALE_ENDS - UI.text_width("+") - 2.0]]:
		dial.draw_string(UI.font_type, words + Vector2(end[1], 0.0), end[0], HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FONT_SIZE, ink)


## The whole Settings page but its last row.
func write_settings() -> void:
	start("Settings")
	for row in [["Music", "music"], ["Sounds", "sounds"]]:
		add_setting(row[0], func() -> int: return Settings.volumes[row[1]],
				func(level: int) -> void: Settings.set_volume(row[1], level), Settings.LOUDEST)
	if Engine.is_embedded_in_editor():
		add_row("Full screen (not in the editor)", func() -> void: pass)
	elif Settings.has_window():
		add_setting("Full screen", func() -> bool: return Settings.full_screen,
				func(on: bool) -> void: Settings.set_full_screen(on, get_window()))


# ---- the credits ----------------------------------------------------------------

## Whoever's work is in the game and has to be named. The same is in CREDITS.md:
## change both. The singers' licence (CC BY 4.0) asks for all of this: who they
## are, where they're from, the licence, and that they were changed.
const CREDITS: Array[String] = [
	"Voices in the Chapter 1 trailer",
	"\"VocalSet: A Singing Voice Dataset\" (2018)",
	"by Julia Wilkins, Prem Seetharaman,",
	"Alison Wahl and Bryan Pardo",
	"",
	"From \"VocalSet & Annotated VocalSet\"",
	"by Santiago Donaher",
	"zenodo.org/records/10200775",
	"",
	"Licence: CC BY 4.0",
	"creativecommons.org/licenses/by/4.0",
	"Changed: cut up, re-pitched, slowed, echoed.",
]


## The whole Credits page but its last row. The first line is a heading, and an
## empty one leaves a gap.
func write_credits() -> void:
	start("Credits")
	for i in CREDITS.size():
		if CREDITS[i] == "":
			y += 5.0
			continue
		write(CREDITS[i], LEFT, UI.INK_RED if i == 0 else UI.INK)
		y += LINE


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
		["Talk, use", Keys.of("interact", 9)],
		["Next line", "%s, Space, Enter or click" % Keys.of("interact")],
		["Inspect", Keys.of("inspect", 9)],
		["Pause, put something down", Keys.of("pause", 9)],
		["Something in your hands"],
		["Turn it", "drag or " + walk],
		["Closer, further", "wheel or + / -"],
	] + cctv
