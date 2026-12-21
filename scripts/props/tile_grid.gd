@tool
extends Node3D
## A grid of product tiles on a flat face, e.g. scratch cards on the lottery
## display: `cols` x `rows` tiles of a product strip, a random tile in each
## cell. Faces local +Z; the origin is the centre of the grid.

const Tiles := preload("res://scripts/props/product_tiles.gd")
const GENERATED := &"_generated"

@export_enum("scratch_cards", "sweets", "crisps", "cans", "bottles", "magazines") var strip := "scratch_cards":
	set(value):
		strip = value
		_build.call_deferred()
@export var cols := 4:
	set(value):
		cols = maxi(value, 1)
		_build.call_deferred()
@export var rows := 2:
	set(value):
		rows = maxi(value, 1)
		_build.call_deferred()
## Gap between tiles (metres).
@export var gap := 0.02:
	set(value):
		gap = value
		_build.call_deferred()
@export var stock_seed := 1:
	set(value):
		stock_seed = value
		_build.call_deferred()


func _ready() -> void:
	_build()


func _build() -> void:
	if not is_inside_tree():
		return
	for child in get_children():
		if child.has_meta(GENERATED):
			remove_child(child)
			child.queue_free()
	var size := Tiles.tile_size(strip)
	var step := size + Vector2(gap, gap)
	var transforms: Array = []
	for c in cols:
		for r in rows:
			var pos := Vector3((c - (cols - 1) / 2.0) * step.x, ((rows - 1) / 2.0 - r) * step.y, 0)
			transforms.append(Transform3D(Basis.from_scale(Vector3(size.x, size.y, 1)), pos))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(stock_seed)
	var faces := Tiles.faces(strip, transforms, rng)
	faces.set_meta(GENERATED, true)
	add_child(faces)
