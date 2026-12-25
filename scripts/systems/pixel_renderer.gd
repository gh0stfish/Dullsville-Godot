extends Node
## Renders the 3D game at a low internal resolution and blows it up with
## nearest-neighbour scaling, so the 3D world reads as pixel art.
##
## The picture always fills the window, with no black borders: the scale is
## a whole number picked from the window height (2x at 720p, 3x at 1080p for
## a 360-pixel-tall target), and the internal width follows the window's shape.
##
## Expects a SubViewportContainer "View" with a SubViewport "View/Viewport"
## holding the level, and a CanvasLayer "Hud" with a Label "Hud/Info".
## UI in the Hud stays at full window resolution.
##
## `change_level()` swaps the level (in group "game", so levels can find it).
##
## Test keys, only while `show_info` is on: F9 cycles the target height, F10
## toggles edge lines, F11 toggles whole-number scaling.

const EDGE_SHADER := preload("res://assets/materials/pixel_edges.gdshader")
const Save := preload("res://scripts/systems/save_game.gd")

## Roughly how many pixels tall the low-res picture is (F9 cycles).
## The exact height depends on the window, to keep the scale a whole number.
@export var target_heights: Array[int] = [360, 270, 240]
## The same for small rooms: fewer pixels, so everything's bigger.
@export var close_up_height := 240
## How many low-res pixels one metre covers. Character sheets are drawn at
## the same density (16 px/m: a 16x32 frame is 1 x 2 m).
@export var pixels_per_metre := 16.0
## Scale by whole numbers only, so every pixel is the same size.
@export var integer_scaling := true
## Black outlines around objects, light edge lines on walls.
@export var outlines := true
## Hide Label3D text (sign lettering). At 16 px/m it's too small to read and
## breaks up into white specks; signs need pixel-font art instead.
@export var hide_3d_text := true
## The size and scale, top left, and the test keys. For testing, not for players:
## tick it on the Game node in scenes/main/game.tscn.
@export var show_info := false

## Blows the finished picture up from its middle (a cutscene moving in on something).
var zoom := 1.0:
	set(value):
		zoom = value
		if is_node_ready():
			_place_view()

var _index := 0
var _scale := 1.0
var _close_up := false
var _edges: MeshInstance3D
var _camera: Camera3D

@onready var _container: SubViewportContainer = $View
@onready var _viewport: SubViewport = $View/Viewport
@onready var _info: Label = $Hud/Info


## Continuing a saved game: the level it's in goes in the view in place of the
## store, before the store has started.
func _enter_tree() -> void:
	Save.try_level()
	var path := Save.level_path()
	var view := get_node("View/Viewport")
	if path == "" or view.get_child_count() == 0 or view.get_child(0).scene_file_path == path:
		return
	for old in view.get_children():
		view.remove_child(old)
		old.free()
	view.add_child((load(path) as PackedScene).instantiate())


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color.BLACK)
	_container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_container.stretch = false
	_viewport.msaa_3d = Viewport.MSAA_DISABLED
	_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	_viewport.use_taa = false

	# Lay the view out in real window pixels, not the project's stretch units.
	var window := get_window()
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	if not OS.has_feature("mobile") and window.mode == Window.MODE_WINDOWED:
		var want := Vector2i(1280, 720)
		if window.size.x < want.x or window.size.y < want.y:
			window.size = want
			window.move_to_center()
	window.size_changed.connect(_layout)

	add_to_group("game")
	_layout()
	_bind_level()


## Swaps the level in the view for a new one (the store for the street...).
## The dialogue box and the HUD stay; the new level brings its own camera.
func change_level(scene: PackedScene) -> Node:
	for old in _viewport.get_children():
		_viewport.remove_child(old)
		old.queue_free()
	_camera = null
	_edges = null
	zoom = 1.0
	var level := scene.instantiate()
	_viewport.add_child(level)
	_bind_level()
	return level


## The level has gone over to another of its cameras for good (from outside the
## train to inside it).
func camera_changed() -> void:
	if is_instance_valid(_edges):
		_edges.queue_free()
	_edges = null
	_bind_level()


## Sets up the level's camera for pixel mode and hides its 3D text.
func _bind_level() -> void:
	_camera = _viewport.get_camera_3d()
	if _camera and "pixels_per_metre" in _camera:
		_camera.set("pixels_per_metre", _density())
	set_close_up(_camera != null and _camera.get("close_up") == true)
	_add_edges()
	if hide_3d_text:
		for label in _viewport.find_children("*", "Label3D", true, false):
			(label as Label3D).visible = false


func _process(_delta: float) -> void:
	_info.visible = show_info
	if not show_info:
		return
	var res := _viewport.size
	var ppm: float = _camera.get("pixels_per_metre") if _camera else pixels_per_metre
	_info.text = "%dx%d  x%s  %d px/m  outlines %s  whole-pixel %s\nF9 resolution   F10 outlines   F11 whole-pixel" % [
		res.x, res.y, _fmt(_container.scale.x), ppm, "on" if outlines else "off",
		"on" if integer_scaling else "off"]


func _unhandled_input(event: InputEvent) -> void:
	if not show_info:
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_F9:
			set_target_index(_index + 1)
		KEY_F10:
			set_outlines(not outlines)
		KEY_F11:
			integer_scaling = not integer_scaling
			_layout()


func set_target_index(index: int) -> void:
	_index = posmod(index, target_heights.size())
	if is_node_ready():
		_layout()


## The closer view, for small rooms. A level's camera can ask for it from the
## start (`close_up`); a story script can switch it, e.g. at the staff room door.
func set_close_up(on: bool) -> void:
	_close_up = on
	if is_node_ready():
		_layout()


func set_outlines(enabled: bool) -> void:
	outlines = enabled
	if _edges:
		_edges.visible = enabled


## Picks the scale and the low-res size so the picture fills the window.
func _layout() -> void:
	var window := Vector2(get_window().size)
	var target := float(close_up_height if _close_up else target_heights[_index])
	# A camera can ask for its own height (the train carriage is very low).
	if is_instance_valid(_camera) and int(_camera.get("picture_height")) > 0:
		target = float(_camera.get("picture_height"))
	var s := window.y / target
	if integer_scaling:
		s = maxf(1.0, roundf(s))
	var res := Vector2i(ceili(window.x / s), ceili(window.y / s))
	# Even sizes put the screen centre on a pixel corner, which the camera
	# and sprite snapping rely on.
	res += Vector2i(res.x % 2, res.y % 2)
	_viewport.size = res
	_container.size = res
	_scale = s
	_place_view()


func _place_view() -> void:
	var s := _scale * zoom
	_container.scale = Vector2(s, s)
	# Any extra pixel or two hangs off the edges evenly.
	_container.position = ((Vector2(get_window().size) - Vector2(_viewport.size) * s) / 2.0).floor()


## How many pixels a metre covers: the usual, unless the camera looks from afar.
func _density() -> float:
	var far: Variant = _camera.get("far_view")
	return far if far else pixels_per_metre


## A screen-covering quad on the camera that draws the edge lines. Phones do
## without: their renderers can't give it the surface directions it needs, and
## it would be a grey square over Todd.
func _add_edges() -> void:
	if _camera == null or RenderingServer.get_current_rendering_method() != "forward_plus":
		return
	var material := ShaderMaterial.new()
	material.shader = EDGE_SHADER
	# First in the transparent pass: sprites, glass and labels draw on top.
	material.render_priority = Material.RENDER_PRIORITY_MIN
	# From afar one pixel covers more ground, so what counts as an edge grows too.
	var afar := pixels_per_metre / _density()
	if afar > 1.0:
		material.set_shader_parameter("depth_threshold", 0.3 * afar)
		material.set_shader_parameter("grass_threshold", 1.0 * afar)
	_edges = MeshInstance3D.new()
	_edges.name = "PixelEdges"
	_edges.mesh = QuadMesh.new()
	_edges.material_override = material
	_edges.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_edges.extra_cull_margin = 16384.0
	_edges.position = Vector3(0, 0, -1)   # in front of the camera, so never culled
	_edges.visible = outlines
	_camera.add_child(_edges)


static func _fmt(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, roundf(value)) else "%.2f" % value
