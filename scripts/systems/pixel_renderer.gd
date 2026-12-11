extends Node
## Renders the 3D game at a low internal resolution and blows it up with
## nearest-neighbour scaling, so the 3D world reads as pixel art.
##
## Expects a SubViewportContainer "View" with a SubViewport "View/Viewport"
## holding the level, and a CanvasLayer "Hud" with a Label "Hud/Info".
## UI in the Hud stays at full window resolution.
##
## Test keys: F9 cycles the internal resolution, F10 toggles edge outlines,
## F11 toggles whole-number scaling.

const EDGE_SHADER := preload("res://assets/materials/pixel_edges.gdshader")

## Internal resolutions to try (F9 cycles). The first one is used at start.
@export var resolutions: Array[Vector2i] = [
	Vector2i(640, 360), Vector2i(480, 270), Vector2i(426, 240), Vector2i(640, 640),
]
## How many screen pixels one metre covers. Keeps the pixel density the same
## at every resolution; a lower resolution just shows less of the world.
@export var pixels_per_metre := 16.0
## Scale by whole numbers only (2x, 3x...) so every pixel is the same size.
## Leaves black borders when the window isn't a multiple.
@export var integer_scaling := true
## Dark outlines on silhouettes, light lines on edges.
@export var outlines := true
@export var show_info := true

var _index := 0
var _edges: MeshInstance3D
var _camera: Camera3D

@onready var _container: SubViewportContainer = $View
@onready var _viewport: SubViewport = $View/Viewport
@onready var _info: Label = $Hud/Info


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
		var want := resolutions[0] * 2
		if window.size.x < want.x or window.size.y < want.y:
			window.size = want
			window.move_to_center()
	window.size_changed.connect(_layout)

	_camera = _viewport.get_camera_3d()
	_add_edges()
	_apply()


func _process(_delta: float) -> void:
	_info.visible = show_info
	if not show_info:
		return
	var res := resolutions[_index]
	var ppm: float = _camera.get("pixels_per_metre") if _camera else pixels_per_metre
	_info.text = "%dx%d  x%s  %d px/m  outlines %s  whole-pixel %s\nF9 resolution   F10 outlines   F11 whole-pixel   wheel zoom" % [
		res.x, res.y, _fmt(_container.scale.x), ppm, "on" if outlines else "off",
		"on" if integer_scaling else "off"]


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_F9:
			_index = (_index + 1) % resolutions.size()
			_apply()
		KEY_F10:
			set_outlines(not outlines)
		KEY_F11:
			integer_scaling = not integer_scaling
			_layout()


func set_resolution_index(index: int) -> void:
	_index = posmod(index, resolutions.size())
	if is_node_ready():
		_apply()


func set_outlines(enabled: bool) -> void:
	outlines = enabled
	if _edges:
		_edges.visible = enabled


func _apply() -> void:
	var res := resolutions[_index]
	_viewport.size = res
	_container.size = res
	if _camera and "pixels_per_metre" in _camera:
		_camera.set("pixels_per_metre", pixels_per_metre)
	_layout()


## Scales the low-res picture up to fill the window, centred.
func _layout() -> void:
	var window := Vector2(get_window().size)
	var res := Vector2(resolutions[_index])
	var s := minf(window.x / res.x, window.y / res.y)
	if integer_scaling and s >= 1.0:
		s = floorf(s)
	_container.scale = Vector2(s, s)
	_container.position = ((window - res * s) / 2.0).floor()


## A screen-covering quad on the camera that draws the outlines.
func _add_edges() -> void:
	if _camera == null:
		return
	var material := ShaderMaterial.new()
	material.shader = EDGE_SHADER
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
