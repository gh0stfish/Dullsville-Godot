extends Node3D
## A small yellow diamond turning and bobbing over whatever the current
## objective needs, so it's always clear where to go. Put it as a child of the
## target; the story script adds and removes them as objectives change.
##
## When the target is off screen, an arrow at the edge of the screen points
## to it. The arrow is drawn into the low-res game view, so it's the same
## pixel size as everything else.

const MARKER := preload("res://assets/ui/objective/marker.png")
const ARROW := preload("res://assets/ui/objective/arrow.png")
const FRAMES := 4
const FPS := 6.0
## Keep the arrow this far (low-res pixels) inside the screen edge.
const EDGE := 8.0

## Height above the target's origin.
@export var height := 1.6
## Colour of the diamond (and the edge arrow). Inspect mode uses a blue one.
@export var tint := Color.WHITE
## Show the edge arrow when it's off screen.
@export var edge_arrow := true

var _time := 0.0
var _diamond: Sprite3D
var _arrow: Sprite2D


func _ready() -> void:
	_diamond = Sprite3D.new()
	_diamond.texture = MARKER
	_diamond.hframes = FRAMES
	_diamond.pixel_size = 1.0 / 16.0
	_diamond.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_diamond.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_diamond.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_diamond.shaded = false
	_diamond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_diamond.layers = 1 | 2   # seen in the store and the staff room
	_diamond.modulate = tint
	add_child(_diamond)
	position = Vector3(0, height, 0)

	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	_arrow = Sprite2D.new()
	_arrow.texture = ARROW
	_arrow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_arrow.visible = false
	_arrow.modulate = tint
	layer.add_child(_arrow)


func _process(delta: float) -> void:
	_time += delta
	position.y = height + sin(_time * 3.0) * 0.08
	_diamond.frame = int(_time * FPS) % FRAMES
	_update_arrow()


## Shows the edge arrow when the diamond is outside the view.
func _update_arrow() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not is_visible_in_tree() or not edge_arrow:
		_arrow.visible = false
		return
	var view := get_viewport().get_visible_rect().size
	var at := cam.unproject_position(_diamond.global_position)
	var inside := Rect2(Vector2.ZERO, view).grow(-2.0).has_point(at)
	_arrow.visible = not inside
	if inside:
		return
	var centre := view / 2.0
	var direction := (at - centre).normalized()
	# Where the line from the centre to the target leaves the screen.
	var half := centre - Vector2(EDGE, EDGE)
	var t := minf(half.x / maxf(absf(direction.x), 0.001), half.y / maxf(absf(direction.y), 0.001))
	_arrow.position = (centre + direction * t).round()
	# The art points right; turn it in whole 45-degree steps so it stays crisp.
	_arrow.rotation = snappedf(direction.angle(), PI / 4.0)
