@tool
extends Node3D
## A city street tree: an upright pixel-art sprite standing in a flat pit tile
## that lies on the pavement (roots pushing up the slabs, or an iron grate).
## Art: assets/environment/trees/, drawn by tools/libresprite/draw_trees.js.
##
## The origin is the base of the trunk, on the pavement surface. The sprite
## turns to face the camera like the characters, at the same 16 px per metre.
## It goes see-through while Todd is behind its leaves.

enum Kind { YOUNG, PLANE, LINDEN, GUARDED }
enum PitStyle { HEAVED, GRATE, NONE }

const ART_DIR := "res://assets/environment/trees/"
const TREE_FILES: Array[String] = ["young", "plane", "linden", "guarded"]
const PIT_FILES: Array[String] = ["heaved", "grate"]

@export var kind: Kind = Kind.PLANE:
	set(value):
		kind = value
		_refresh()
@export var pit: PitStyle = PitStyle.HEAVED:
	set(value):
		pit = value
		_refresh()
## Mirror the tree, so a row of the same kind doesn't look copy-pasted.
@export var flip := false:
	set(value):
		flip = value
		_refresh()
## Quarter turns of the pit tile, for the same reason.
@export_range(0, 3) var pit_turns := 0:
	set(value):
		pit_turns = value
		_refresh()
## Must match the pixel renderer.
@export var pixels_per_metre := 16.0

## How solid it is with Todd behind it, and how long the change takes.
const SEE_THROUGH := 0.38
const FADE_SECONDS := 0.3
## The part of Todd that has to be in the leaves: his size in pixels, and how
## much of him.
const TODD_SIZE := Vector2i(12, 28)
const HIDDEN_SHARE := 0.25

static var _shapes := {}   # kind -> where the tree's picture is solid (BitMap)

var _solid := 1.0

@onready var _sprite: Sprite3D = $Sprite
@onready var _pit: MeshInstance3D = $Pit


func _ready() -> void:
	_refresh()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _sprite == null:
		return
	# Seen from above, an upright sprite looks squashed; stretch it back so each
	# sheet pixel is one screen pixel tall (as character_sprite.gd does).
	var cam := get_viewport().get_camera_3d()
	if cam:
		var down := cam.global_basis.z.y
		_sprite.scale = Vector3(1.0, 1.0 / sqrt(maxf(1.0 - down * down, 0.01)), 1.0)
		_fade(SEE_THROUGH if _hides_todd(cam) else 1.0, delta)


func _fade(to: float, delta: float) -> void:
	if is_equal_approx(_solid, to):
		return
	_solid = move_toward(_solid, to, delta * (1.0 - SEE_THROUGH) / FADE_SECONDS)
	_sprite.modulate.a = _solid
	# Solid, it's cut out hard like all the pixel art; part-way, it has to blend.
	var whole := is_equal_approx(_solid, 1.0)
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD if whole else SpriteBase3D.ALPHA_CUT_DISABLED


## Is Todd behind this tree, with a good part of him covered by it?
func _hides_todd(cam: Camera3D) -> bool:
	var todd := get_tree().get_first_node_in_group("player") as Node3D
	if todd == null or _sprite.texture == null:
		return false
	var away := todd.global_position - global_position
	if away.dot(cam.global_basis.z) >= 0.0:
		return false   # he's in front of it
	# Where his feet are on the tree's picture, in its own pixels.
	var size := Vector2i(_sprite.texture.get_size())
	var x := roundi(size.x / 2.0 + away.dot(cam.global_basis.x) * pixels_per_metre)
	var y := roundi(size.y - away.dot(cam.global_basis.y) * pixels_per_metre)
	var him := Rect2i(Vector2i(x - TODD_SIZE.x / 2, y - TODD_SIZE.y), TODD_SIZE)
	if not him.intersects(Rect2i(Vector2i.ZERO, size)):
		return false
	var shape := _shape()
	var covered := 0
	for py in range(him.position.y, him.end.y, 2):
		for px in range(him.position.x, him.end.x, 2):
			var at := Vector2i(size.x - 1 - px if flip else px, py)
			if at.x >= 0 and at.y >= 0 and at.x < size.x and at.y < size.y and shape.get_bitv(at):
				covered += 1
	return covered * 4 >= TODD_SIZE.x * TODD_SIZE.y * HIDDEN_SHARE


## Which of its picture's pixels are solid, worked out once for each kind.
func _shape() -> BitMap:
	if not _shapes.has(kind):
		var shape := BitMap.new()
		shape.create_from_image_alpha(_sprite.texture.get_image(), 0.5)
		_shapes[kind] = shape
	return _shapes[kind]


func _refresh() -> void:
	if not is_node_ready():
		return
	var tex := load(ART_DIR + "tree_%s.png" % TREE_FILES[kind]) as Texture2D
	_sprite.texture = tex
	_sprite.pixel_size = 1.0 / pixels_per_metre
	_sprite.flip_h = flip
	if tex:
		_sprite.offset = Vector2(0, tex.get_height() / 2.0)   # trunk base at the origin

	_pit.visible = pit != PitStyle.NONE
	if pit != PitStyle.NONE:
		var mat := _pit.material_override as StandardMaterial3D
		mat.albedo_texture = load(ART_DIR + "pit_%s.png" % PIT_FILES[pit])
	_pit.rotation.y = pit_turns * PI / 2.0
