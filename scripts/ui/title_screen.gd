extends CanvasLayer
## The opening screen (scenes/main/title.tscn, the scene the game starts with):
## a case file on a dark desk, under one lamp. It's shut while the first level
## loads in the background, then it opens: a photo of the shop on one side, the
## name of the game and the menu on the other.
##
## The name is drawn lettering (assets/ui/title/, from draw_paper_ui.js), as is
## the picture Godot shows while it starts up (splash.png). Both that and the
## photo are taken from the game by tools/title_pictures.gd: run it again if the
## street or this screen changes.
##
## The theme (mus_menu) starts with the folder still shut and plays on as it
## opens: it's all one scene, so there's nothing to carry over.

const UI := preload("res://scripts/ui/story_ui.gd")
const Sound := preload("res://scripts/systems/sound.gd")
const CasePage := preload("res://scripts/ui/case_page.gd")
const Curtain := preload("res://scripts/ui/curtain.gd")
const Settings := preload("res://scripts/systems/settings.gd")
const Save := preload("res://scripts/systems/save_game.gd")
const DIR := UI.UI_DIR + "title/"
# The folder, shut, in 1x pixels. Open, it's twice as wide.
const TAB := 13.0             # how far the tab sticks up
const COVER := Vector2(252.0, 248.0)
const PAGE_AT := Vector2(13.0, 14.0)
const PAGE_SIZE := Vector2(226.0, 220.0)
const SHEET_AT := Vector2(22.0, 17.0)
const SHEET_SIZE := Vector2(206.0, 214.0)
const FOLDER_INK := Color(0.898, 0.808, 0.706)   # sand, on the brown
const STAMP_INK := Color(0.733, 0.396, 0.388, 0.92)
const LEAST_WIDTH := 540.0    # what the open folder needs
## Seconds it stays shut at least, so the name can be read, and to open.
const SHUT := 1.4
const OPENING := 0.9

## What New game opens: the pixel view, with the shop in it.
@export_file("*.tscn") var first_level := "res://scenes/main/game.tscn"
## What's typed on the folder's tab.
@export var tab_text := "CASE 1"

## "loading", "opening", "menu", "sheet" (Controls, Settings... on top of it) or
## "leaving".
var state := "loading"

var _time := 0.0
var _open := 0.0           # 0 = shut, 1 = open
var _lit: Array[ShaderMaterial] = []
var _root: Control
var _desk: TextureRect
var _clutter: Control      # on the desk, around the middle of the window
var _file: Control         # its left edge is the folder's spine
var _cover: Control
var _inside: Control       # the other side of the cover
var _spine: Control
var _page: CasePage
var _shade: ColorRect
var _top_sheet: CasePage
var _loading: Label


func _ready() -> void:
	# Back from the game, whatever was still playing makes way for the theme.
	Sound.hush(1.0, 0.05)
	Sound.music("mus_menu", 0.4)
	Sound.ambience("")
	# The game's pixel view turns the window's stretching off (pixel_renderer.gd).
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	Settings.load_up()
	Settings.apply_window(get_window())
	_build()
	_write_menu()
	get_viewport().size_changed.connect(_layout)
	_layout()
	ResourceLoader.load_threaded_request(first_level)


func _process(delta: float) -> void:
	_time += delta
	match state:
		"loading":
			_loading.text = "Loading" + ".".repeat(int(_time * 2.5) % 4)
			var loading := ResourceLoader.load_threaded_get_status(first_level)
			if loading != ResourceLoader.THREAD_LOAD_IN_PROGRESS and _time >= SHUT:
				_open_file()
		"menu":
			_page.read_keys()
		"sheet":
			if Input.is_action_just_pressed("pause") or Input.is_action_just_pressed("ui_cancel"):
				Sound.play("ui_back")
				_close_sheet()
			else:
				_top_sheet.read_keys()


## The phone's Back button. On a sheet it's Esc, as everywhere (back_button.gd).
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and state in ["loading", "opening", "menu"]:
		_quit()


func _input(event: InputEvent) -> void:
	var mouse := event as InputEventMouse
	if mouse == null:
		return
	if state == "menu":
		_page.point(mouse)
	elif state == "sheet":
		_top_sheet.point(mouse)


# ---- what it does ---------------------------------------------------------------

func _open_file() -> void:
	state = "opening"
	_loading.visible = false
	Sound.play("page_turn")
	var turn := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	turn.tween_method(_set_open, 0.0, 1.0, OPENING)
	await turn.finished
	state = "menu"


func _write_menu() -> void:
	_page.start("", 90.0)
	_picture("casefiles_page", Vector2(16.0, 20.0), UI.INK_RED, _page.writing)
	_picture("dullsville_page", Vector2(16.0, 50.0), UI.INK, _page.writing)
	_red_line(Vector2(1.0, 92.0), PAGE_SIZE.x - 2.0, 0.25, _page.writing)
	var saved := Save.exists()
	if saved:   # one more row to fit in
		_page.row_height = 22.0
		_page.add_row("Continue", _continue_game, "ui_stamp")
	else:
		_page.y += 4.0
	_page.add_row("New game", _ask_first if saved else _new_game, "ui_select" if saved else "ui_stamp")
	_page.add_row("Settings", _open_settings)
	_page.add_row("Controls", _open_controls)
	# (Phone apps on iOS and web pages don't close themselves.)
	if not (OS.has_feature("web") or OS.has_feature("ios")):
		_page.add_row("Quit", _quit)
	if saved:
		_page.y -= 7.0
	_page.finish(0, PAGE_SIZE)


## Where the story was saved. (If the save's gone in the meantime, from the start.)
func _continue_game() -> void:
	if Save.pick_up() == "":
		Save.start_over()
	_start_game()


func _new_game() -> void:
	Save.start_over()
	_start_game()


## `first_level` opens at Save.place, or at the beginning.
func _start_game() -> void:
	state = "leaving"
	Sound.music("", 1.4)   # gone by the time the shop's radio comes on
	var level: PackedScene = ResourceLoader.load_threaded_get(first_level)
	Curtain.go_to(get_tree(), level)


## (Just long enough to hear the key go down.)
func _quit() -> void:
	state = "leaving"
	Sound.music("", 0.25)
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()


func _open_controls() -> void:
	_top_sheet.write_controls()   # each time: there may be a gamepad by now
	_top_sheet.add_row("Back", _close_sheet, "ui_back")
	_show_sheet()


func _open_settings() -> void:
	_top_sheet.write_settings()
	_top_sheet.add_row("Credits", _open_credits)
	_top_sheet.add_row("Back", _close_sheet, "ui_back")
	_show_sheet()


## (Off the Settings page: the menu itself has no room for another row.)
func _open_credits() -> void:
	_top_sheet.write_credits()
	_top_sheet.add_row("Back", _open_settings, "ui_back")
	_show_sheet()


## There's a saved game, and a new one will take its place.
func _ask_first() -> void:
	_top_sheet.start("New game?")
	for line in ["There's a saved game.", "Starting again will replace it."]:
		_top_sheet.write(line, _top_sheet.LEFT, UI.INK)
		_top_sheet.y += _top_sheet.LINE
	_top_sheet.add_row("Start again", _new_game, "ui_stamp")
	_top_sheet.add_row("Back", _close_sheet, "ui_back")
	_show_sheet(1)


func _show_sheet(picked := 0) -> void:
	state = "sheet"
	_top_sheet.finish(picked)
	_layout()
	_shade.visible = true
	_top_sheet.visible = true


func _close_sheet() -> void:
	state = "menu"
	_shade.visible = false
	_top_sheet.visible = false


# ---- laying it out ----------------------------------------------------------------

## Turns the cover. It narrows to its edge, and then its other side comes down
## on the left while the folder moves over to the middle.
func _set_open(share: float) -> void:
	_open = share
	var turned := cos(share * PI)   # 1 = lying shut, 0 = on its edge, -1 = lying open
	_cover.visible = turned > 0.0
	_cover.scale.x = maxf(1.0, roundf(COVER.x * turned)) / COVER.x
	_inside.visible = turned <= 0.0
	_inside.scale.x = maxf(1.0, roundf(COVER.x * -turned)) / COVER.x
	# Away from the lamp as it comes up.
	var light := lerpf(0.55, 1.0, absf(turned))
	_cover.modulate = Color(light, light, light)
	_inside.modulate = Color(light, light, light)
	_spine.modulate.a = clampf(-turned, 0.0, 1.0)
	_file.position = Vector2(roundf(_root.size.x / 2.0 - COVER.x / 2.0 * (1.0 - share)), _top())


func _top() -> float:
	return floorf((_root.size.y - TAB - COVER.y) / 2.0) - 4.0


func _layout() -> void:
	var window := get_viewport().get_visible_rect().size
	var s := maxi(1, mini(UI.ui_scale(window.y), floori(window.x / LEAST_WIDTH)))
	_root.scale = Vector2(s, s)
	_root.size = (window / s).ceil()
	for light in _lit:
		light.set_shader_parameter("window", _root.size)
		light.set_shader_parameter("pixel", float(s))
	_clutter.position = (_root.size / 2.0).round()
	_loading.position = Vector2(_clutter.position.x + COVER.x / 2.0 - 60.0, _top() + TAB + COVER.y + 10.0)
	_top_sheet.position = ((_root.size - _top_sheet.size) / 2.0).round()
	_set_open(_open)


# ---- building it --------------------------------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_root)
	var on_desk := _lamplight(0.1, 0.72)
	_desk = TextureRect.new()
	_desk.texture = load(DIR + "desk.png")
	_desk.stretch_mode = TextureRect.STRETCH_TILE
	_desk.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_desk.set_anchors_preset(Control.PRESET_FULL_RECT)
	_desk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desk.material = on_desk
	_root.add_child(_desk)
	_clutter = _holder(_root)
	_picture("../dialogue/cup_ring", Vector2(-218.0, 66.0), Color(UI.CUP_RING, 0.55), _clutter)
	_picture("pencil", Vector2(156.0, 58.0) + Vector2(2.0, 4.0), Color(0, 0, 0, 0.5), _clutter)
	_picture("pencil", Vector2(156.0, 58.0), Color.WHITE, _clutter).material = on_desk

	var on_folder := _lamplight(0.45, 0.6)
	_file = _holder(_root)
	var back := UI.sheet(UI.paper_style("pause/folder.png", 98, 18, 6, 6), Vector2(5.0, 7.0))
	back.size = COVER + Vector2(0.0, TAB)
	back.get_node("Paper").material = on_folder
	_file.add_child(back)
	var tab := UI.make_label(tab_text, UI.font_type, UI.FONT_SIZE, FOLDER_INK)
	tab.position = Vector2(10.0 + floorf((84.0 - UI.text_width(tab_text)) / 2.0), 3.0)
	_file.add_child(tab)
	_page = CasePage.new()
	_page.position = PAGE_AT + Vector2(0.0, TAB)
	_file.add_child(_page)
	_build_inside(on_folder)
	_build_cover(on_folder)
	_spine = _holder(_file)
	_spine.draw.connect(func() -> void:
		for i in range(-7, 8):
			_spine.draw_rect(Rect2(i, TAB + 1.0, 1.0, COVER.y - 2.0), Color(0.047, 0.047, 0.063, 0.5 - absf(i) * 0.06)))

	_loading = UI.make_label("Loading", UI.font_type, UI.FONT_SIZE, Color(0.72, 0.71, 0.725))
	_root.add_child(_loading)
	# The other pages are on a sheet of their own, put down on top.
	_shade = ColorRect.new()
	_shade.color = Color(0.047, 0.047, 0.063, 0.6)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.visible = false
	_root.add_child(_shade)
	_top_sheet = CasePage.new()
	_top_sheet.visible = false
	_root.add_child(_top_sheet)


## The front: a label with the name of the series, and this case stamped below.
func _build_cover(light: ShaderMaterial) -> void:
	_cover = _side(light)
	_cover.position = Vector2(0.0, TAB)
	var label := _sheet(Rect2(16.0, 30.0, COVER.x - 32.0, 62.0), _cover)
	for line in [[4.0, 1.0], [6.0, 0.5], [57.0, 1.0]]:
		_red_line(Vector2(4.0, line[0]), label.size.x - 8.0, line[1], label)
	var name_width: float = load(DIR + "casefiles.png").get_width()
	_picture("casefiles", Vector2(floorf((label.size.x - name_width) / 2.0), 17.0), UI.INK, label)
	var stamp_width: float = load(DIR + "dullsville_stamp.png").get_width()
	_picture("dullsville_stamp", Vector2(floorf((COVER.x - stamp_width) / 2.0), 134.0), STAMP_INK, _cover)


## The other side of it: a sheet with a photo of the shop clipped on.
func _build_inside(light: ShaderMaterial) -> void:
	_inside = _side(light)
	_inside.position = Vector2(-COVER.x, TAB)
	_inside.pivot_offset = Vector2(COVER.x, 0.0)
	# Its shadow, all that shows of it: up to where the back's own one starts.
	var shadow := ColorRect.new()
	shadow.color = Color(0.015, 0.01, 0.012, UI.SHADOW.a)
	shadow.position = Vector2(5.0, COVER.y)
	shadow.size = Vector2(COVER.x, 7.0)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inside.add_child(shadow)
	var sheet := _sheet(Rect2(SHEET_AT, SHEET_SIZE), _inside)
	for line in [[182.0, 100.0], [192.0, 118.0], [202.0, 84.0]]:   # pencilled over long ago
		var faded := ColorRect.new()
		faded.color = Color(UI.INK_DONE, 0.4)
		faded.position = Vector2(16.0, line[0])
		faded.size = Vector2(line[1], 1.0)
		faded.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sheet.add_child(faded)
	_picture("photo", Vector2(13.0 + 3.0, 14.0 + 4.0), Color(0, 0, 0, 0.5), sheet)
	_picture("photo", Vector2(13.0, 14.0), Color.WHITE, sheet)
	_picture("../dialogue/cup_ring", Vector2(152.0, 172.0), UI.CUP_RING, sheet)
	_picture("clip", Vector2(34.0, -5.0), Color.WHITE, sheet)


func _side(light: ShaderMaterial) -> Control:
	var side := Panel.new()
	side.add_theme_stylebox_override("panel", UI.paper_style("title/cover.png", 4, 4, 4, 4))
	side.material = light
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.size = COVER
	_file.add_child(side)
	return side


## A plain piece of paper with its shadow.
func _sheet(area: Rect2, on: Control) -> Control:
	var sheet := UI.sheet(UI.paper_style("prompts/label.png", 3, 3, 3, 3))
	sheet.position = area.position
	sheet.size = area.size
	var light := ShaderMaterial.new()
	light.shader = load("res://assets/materials/ui_paper.gdshader")
	light.set_shader_parameter("ruled", false)
	light.set_shader_parameter("lamp_x", 0.55)
	light.set_shader_parameter("shadow", 0.26)
	light.set_shader_parameter("size", area.size)
	sheet.get_node("Paper").material = light
	on.add_child(sheet)
	return sheet


func _picture(file: String, at: Vector2, tint: Color, on: Control) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = load((DIR + file + ".png").simplify_path())
	picture.position = at
	picture.modulate = tint
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(picture)
	return picture


func _red_line(at: Vector2, length: float, strength: float, on: Control) -> void:
	var line := ColorRect.new()
	line.color = Color(UI.INK_RED, strength)
	line.position = at
	line.size = Vector2(length, 1.0)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(line)


func _holder(on: Control) -> Control:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(holder)
	return holder


func _lamplight(everywhere: float, lamp: float) -> ShaderMaterial:
	var light := ShaderMaterial.new()
	light.shader = load("res://assets/materials/ui_lamplight.gdshader")
	light.set_shader_parameter("everywhere", everywhere)
	light.set_shader_parameter("lamp", lamp)
	_lit.append(light)
	return light
