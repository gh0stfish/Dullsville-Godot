extends CanvasLayer
## The pause screen: Esc, Start on a gamepad, or the touch pause button.
## Freezes the whole game (get_tree().paused) and shows Resume, Objective
## (what Todd's doing, and hints for it), Settings, Controls and Quit to menu (the opening screen, which has the Quit that closes the game).
## Esc / back steps out of it again.
##
## It's a case folder with a typed page in it (case_page.gd, which does the
## picking), and the game behind goes dark and pale.
##
## While something is being inspected, Esc puts that down instead
## (inspect_ui.gd).
##
## Added by story_ui.gd, so every level has it. Anything that must wait while
## the game is paused should use a timer that stops too:
## get_tree().create_timer(seconds, false).

const UI := preload("res://scripts/ui/story_ui.gd")
const Sound := preload("res://scripts/systems/sound.gd")
const Keys := preload("res://scripts/ui/key_names.gd")
const CasePage := preload("res://scripts/ui/case_page.gd")
const Curtain := preload("res://scripts/ui/curtain.gd")
const Save := preload("res://scripts/systems/save_game.gd")
# The folder and the page in it, in 1x pixels.
const FOLDER_TAB := 13.0      # how far the tab sticks up
const FOLDER_EDGE := Vector2(13.0, 15.0)   # folder around the page (less below)
const WIDEST := 230.0         # a line on the Objective page
const FOLDER_INK := Color(0.898, 0.808, 0.706)   # sand, on the brown

var _page := ""   # "" = not paused
var _back_to := ""   # the page Esc goes to ("" = back to the game)
var _closing := false   # on the way out: nothing more to pick
var _cursor_before := "pointer"
var _root: Control
var _folder: Control
var _paper: CasePage

func _ready() -> void:
	layer = 20   # over everything
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("pause_menu")
	_build()
	get_viewport().size_changed.connect(_layout)
	visible = false


func _exit_tree() -> void:
	if _page != "":
		get_tree().paused = false


func is_open() -> bool:
	return _page != ""


func open() -> void:
	if _page != "":
		return
	get_tree().paused = true
	var cursor := get_node_or_null("/root/Cursor")
	if cursor:
		_cursor_before = cursor.current
		cursor.set_cursor("pointer")
	visible = true
	Sound.play("ui_open")
	_show_main()


## Back to the game. It stays frozen for a moment longer, so the press that
## picked Resume doesn't also talk to someone.
func resume() -> void:
	if _page == "" or _closing:
		return
	_closing = true
	visible = false
	for i in 2:
		await get_tree().physics_frame
		await get_tree().process_frame
	var cursor := get_node_or_null("/root/Cursor")
	if cursor:
		cursor.set_cursor(_cursor_before)
	_page = ""
	_closing = false
	get_tree().paused = false


## To the opening screen. The menu stays up while it goes dark.
func _leave() -> void:
	_closing = true
	Curtain.to_title(get_tree())


func _process(_delta: float) -> void:
	if _closing:
		return
	if _page == "":
		if Input.is_action_just_pressed("pause") and not _esc_is_taken():
			open()
		return
	if Input.is_action_just_pressed("pause") or Input.is_action_just_pressed("ui_cancel"):
		Sound.play("ui_back")
		if _back_to == "":
			resume()
		else:
			_show_main()
	else:
		_paper.read_keys()


## Mouse, and taps (Godot turns those into mouse clicks).
func _input(event: InputEvent) -> void:
	var mouse := event as InputEventMouse
	if mouse == null or _page == "" or _closing:
		return
	_paper.point(mouse)
	get_viewport().set_input_as_handled()


## Is something being inspected that Esc puts down?
func _esc_is_taken() -> bool:
	for view in get_tree().get_nodes_in_group("inspect_view"):
		if view.takes_esc():
			return true
	return false


# ---- the pages ----------------------------------------------------------------

func _show_main() -> void:
	_page = "main"
	_back_to = ""
	_paper.start(ProjectSettings.get_setting("application/config/name"))
	_paper.add_row("Resume", resume, "ui_back")
	if get_tree().get_first_node_in_group("story_ui"):
		_paper.add_row("Objective", _show_objective)
	_paper.add_row("Settings", _show_settings)
	_paper.add_row("Controls", _show_controls)
	_paper.add_row("Quit to menu", _show_quit)
	_end_page()


## What he's doing now. The hints come one at a time, for whoever asks.
func _show_objective() -> void:
	_page = "objective"
	_back_to = "main"
	var story: Node = get_tree().get_first_node_in_group("story_ui")
	_paper.start("Objective")
	for job: String in (story.objective if story.objective != "" else "Nothing right now.").split("\n"):
		var done := job.begins_with("[x] ")
		_write_wrapped(Keys.fill(job.trim_prefix("[x] ").trim_prefix("[ ] ")), UI.INK_DONE if done else UI.INK)
	if story.hints_shown > 0:
		_paper.y += 5.0
		_paper.write("Hints" if story.hints_shown > 1 else "Hint", _paper.LEFT, UI.INK_RED)
		_paper.y += _paper.LINE
		for i in story.hints_shown:
			_write_wrapped(story.hints[i], UI.INK)
	if story.hints_shown < story.hints.size():
		_paper.add_row("Another hint" if story.hints_shown > 0 else "Show a hint", func() -> void:
			story.hints_shown += 1
			_show_objective())
	_paper.add_row("Back", _show_main, "ui_back")
	_end_page()


func _write_wrapped(text: String, ink: Color) -> void:
	var line := ""
	for word in text.split(" "):
		if line != "" and UI.text_width(line + " " + word) > WIDEST:
			_paper.write(line, _paper.LEFT, ink)
			_paper.y += _paper.LINE
			line = word
		else:
			line = (line + " " + word).strip_edges()
	_paper.write(line, _paper.LEFT, ink)
	_paper.y += _paper.LINE


func _show_controls() -> void:
	_page = "controls"
	_back_to = "main"
	_paper.write_controls()
	_paper.add_row("Back", _show_main, "ui_back")
	_end_page()


func _show_settings() -> void:
	_page = "settings"
	_back_to = "main"
	_paper.write_settings()
	_paper.add_row("Back", _show_main, "ui_back")
	_end_page()


func _show_quit() -> void:
	_page = "quit"
	_back_to = "main"
	_paper.start("Quit to menu?")
	var lines := ["Continue takes you back to where", "it last said Saved."] if Save.kept \
			else ["Nothing's been saved yet.", "You'd start again from the beginning."]
	for line in lines:
		_paper.write(line, _paper.LEFT, UI.INK)
		_paper.y += _paper.LINE
	# In this order a double-click on "Quit to menu" lands on "Keep playing".
	_paper.add_row("Quit", _leave)
	_paper.add_row("Keep playing", _show_main, "ui_back")
	_end_page(1)


## Sizes the folder to the page. `picked` is the row that starts out picked.
func _end_page(picked := 0) -> void:
	_paper.finish(picked)
	_folder.size = _paper.size + Vector2(FOLDER_EDGE.x * 2.0, FOLDER_TAB + FOLDER_EDGE.y * 2.0 - 1.0)
	_layout()


# ---- building it --------------------------------------------------------------

func _layout() -> void:
	if not is_inside_tree():
		return   # on its way out (quitting to the menu)
	var window := get_viewport().get_visible_rect().size
	var s := UI.ui_scale(window.y)
	_root.scale = Vector2(s, s)
	_root.size = (window / s).ceil()
	_folder.position = ((_root.size - _folder.size) / 2.0).round()


func _build() -> void:
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_root)
	# The same dimmer as behind dialogue, further down, and with nothing darker
	# at the bottom.
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dimmer := ShaderMaterial.new()
	dimmer.shader = load("res://assets/materials/ui_dim.gdshader")
	dimmer.set_shader_parameter("amount", 1.0)
	dimmer.set_shader_parameter("colour", 0.22)
	dimmer.set_shader_parameter("bright", 0.4)
	dimmer.set_shader_parameter("dark", 0.7)
	dimmer.set_shader_parameter("tint", 0.45)
	dimmer.set_shader_parameter("desk", Vector2(2.0, 3.0))
	dim.material = dimmer
	_root.add_child(dim)

	_folder = UI.sheet(UI.paper_style("pause/folder.png", 98, 18, 6, 6), Vector2(4.0, 5.0))
	_root.add_child(_folder)
	var tab := UI.make_label("PAUSED", UI.font_type, UI.FONT_SIZE, FOLDER_INK)
	tab.position = Vector2(30.0, 5.0)
	_folder.add_child(tab)
	_paper = CasePage.new()
	_paper.position = FOLDER_EDGE + Vector2(0.0, FOLDER_TAB)
	_folder.add_child(_paper)
