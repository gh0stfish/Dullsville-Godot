@tool
extends Node3D
## A city street tree: an upright pixel-art sprite standing in a flat pit tile
## that lies on the pavement (roots pushing up the slabs, or an iron grate).
## Art: assets/environment/trees/, drawn by tools/libresprite/draw_trees.js.
##
## The origin is the base of the trunk, on the pavement surface. The sprite
## turns to face the camera like the characters, at the same 16 px per metre.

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

@onready var _sprite: Sprite3D = $Sprite
@onready var _pit: MeshInstance3D = $Pit


func _ready() -> void:
	_refresh()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or _sprite == null:
		return
	# Seen from above, an upright sprite looks squashed; stretch it back so each
	# sheet pixel is one screen pixel tall (as character_sprite.gd does).
	var cam := get_viewport().get_camera_3d()
	if cam:
		var down := cam.global_basis.z.y
		_sprite.scale = Vector3(1.0, 1.0 / sqrt(maxf(1.0 - down * down, 0.01)), 1.0)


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
