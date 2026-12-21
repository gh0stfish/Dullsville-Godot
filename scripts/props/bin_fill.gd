@tool
extends Node3D
## Fills a box-shaped space with loose items: fruit in a crate, tubs in a
## freezer, sweets in a counter tray. Decoration only (no collision): put it on
## or in something solid.
##
## The origin is the centre of the bottom of the space. Rebuilds itself from
## these settings, so only the settings are saved in the scene.

const Palette := preload("res://scripts/props/store_palette.gd")
const Tiles := preload("res://scripts/props/product_tiles.gd")

enum Shape { SPHERE, BOX }

const GENERATED := &"_generated"

## Footprint (x, z) and the tallest the pile can get (y).
@export var size := Vector3(1.0, 0.2, 1.0):
	set(value):
		size = value
		_queue_build()
@export var shape: Shape = Shape.SPHERE:
	set(value):
		shape = value
		_queue_build()
@export var item_size := Vector3(0.14, 0.14, 0.14):
	set(value):
		item_size = Vector3(maxf(value.x, 0.01), maxf(value.y, 0.01), maxf(value.z, 0.01))
		_queue_build()
## Each item picks one of these at random.
@export var colours: PackedColorArray = PackedColorArray([Color("b45252")]):
	set(value):
		colours = value
		_queue_build()
## Pile items higher in the middle (fruit) instead of in flat layers (tubs).
@export var mound := true:
	set(value):
		mound = value
		_queue_build()
## Product art on top of each item (seen from above): a strip from
## assets/environment/store/, e.g. "sweets". "none" = plain colours.
@export_enum("none", "sweets", "crisps", "cans", "bottles", "magazines", "scratch_cards") var top_art := "none":
	set(value):
		top_art = value
		_queue_build()
## Change this to shuffle the items without changing anything else.
@export var stock_seed := 1:
	set(value):
		stock_seed = value
		_queue_build()

var _build_queued := false


func _ready() -> void:
	_build()


func _queue_build() -> void:
	if _build_queued or not is_inside_tree():
		return
	_build_queued = true
	_build.call_deferred()


func _build() -> void:
	_build_queued = false
	for child in get_children():
		if child.has_meta(GENERATED):
			remove_child(child)
			child.queue_free()
	if colours.is_empty():
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = hash(stock_seed)
	var cols := maxi(1, int(size.x / item_size.x))
	var rows := maxi(1, int(size.z / item_size.z))
	var max_layers := maxi(1, int(size.y / item_size.y))
	var transforms: Array[Transform3D] = []
	var picked: Array[Color] = []
	for c in cols:
		for r in rows:
			var layers := max_layers
			if mound:
				# 0 at the centre, 1 at the edges.
				var dx := absf((c + 0.5) / cols - 0.5) * 2.0
				var dz := absf((r + 0.5) / rows - 0.5) * 2.0
				layers = maxi(1, roundi(max_layers * (1.0 - 0.6 * maxf(dx, dz))))
			for layer in layers:
				var jitter := Vector3(rng.randf_range(-0.15, 0.15) * item_size.x, 0,
						rng.randf_range(-0.15, 0.15) * item_size.z) if mound else Vector3.ZERO
				var pos := Vector3(-size.x / 2.0 + (c + 0.5) * item_size.x,
						(layer + 0.5) * item_size.y,
						-size.z / 2.0 + (r + 0.5) * item_size.z) + jitter
				var basis := Basis(Vector3.UP, rng.randf() * TAU) if mound else Basis.IDENTITY
				transforms.append(Transform3D(basis.scaled(item_size), pos))
				picked.append(colours[rng.randi() % colours.size()])

	var mesh: Mesh
	if shape == Shape.SPHERE:
		var sphere := SphereMesh.new()
		sphere.radius = 0.5
		sphere.height = 1.0
		sphere.radial_segments = 8
		sphere.rings = 4
		mesh = sphere
	else:
		mesh = BoxMesh.new()

	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for i in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])
		multimesh.set_instance_color(i, picked[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.material_override = Palette.per_instance_colour()
	instance.set_meta(GENERATED, true)
	add_child(instance)

	if top_art != "none":
		# A flat tile on the top of each item, facing up.
		var tops: Array = []
		var lie_flat := Basis(Vector3.RIGHT, -PI / 2.0)
		for t in transforms:
			var spin := t.basis.orthonormalized()
			tops.append(Transform3D(spin * lie_flat * Basis.from_scale(Vector3(item_size.x, item_size.z, 1)),
					t.origin + Vector3(0, item_size.y / 2.0 + 0.003, 0)))
		var art := Tiles.faces(top_art, tops, rng)
		art.set_meta(GENERATED, true)
		add_child(art)
