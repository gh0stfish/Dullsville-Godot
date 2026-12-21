@tool
extends Node3D
## A store shelf that stocks itself with products.
##
## Double-sided by default (an aisle gondola, products on both long sides).
## Turn off double_sided for a wall shelf: it then faces local +Z, so rotate
## the node until +Z points into the room.
##
## The origin is the centre of the footprint, on the floor. The frame, the
## products and the collision box are rebuilt from the settings below, in the
## editor and in game, so only the settings are saved in the scene file.

const Palette := preload("res://scripts/props/store_palette.gd")
const Tiles := preload("res://scripts/props/product_tiles.gd")

enum Stock { SNACKS, CEREAL, CANS, BOTTLES, MAGAZINES }

## Products with drawn art: their fronts show a random tile of the strip, and
## they're sized to the art (16 px per metre) so it stays crisp. Cereal is
## still plain coloured boxes.
const STRIPS := {Stock.SNACKS: "crisps", Stock.CANS: "cans", Stock.BOTTLES: "bottles", Stock.MAGAZINES: "magazines"}

const BASE_HEIGHT := 0.12   # the dark plinth along the floor
const SPINE := 0.05         # thickness of the central (or back) panel
const EDGE_MARGIN := 0.04   # gap between the products and the shelf ends
const GENERATED := &"_generated"

@export var length := 4.0:
	set(value):
		length = maxf(value, 0.5)
		_queue_build()
@export var depth := 1.0:
	set(value):
		depth = maxf(value, 0.3)
		_queue_build()
@export var height := 2.0:
	set(value):
		height = maxf(value, 0.6)
		_queue_build()
@export_range(1, 8) var levels := 4:
	set(value):
		levels = value
		_queue_build()
@export var double_sided := true:
	set(value):
		double_sided = value
		_queue_build()
## Products on the +Z side.
@export var stock_front: Stock = Stock.SNACKS:
	set(value):
		stock_front = value
		_queue_build()
## Products on the -Z side (double-sided shelves only).
@export var stock_back: Stock = Stock.SNACKS:
	set(value):
		stock_back = value
		_queue_build()
## 1 = fully stocked, lower values leave gaps.
@export_range(0.0, 1.0) var fill := 0.9:
	set(value):
		fill = value
		_queue_build()
## Colour of the end panels and the top rail.
@export var accent := Color("b45252"):
	set(value):
		accent = value
		_queue_build()
## Change this to shuffle the products without changing anything else.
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

	var frame := Palette.flat(Palette.LIGHT_GREY)
	var dark := Palette.flat(Palette.CHARCOAL)
	var strip := Palette.flat(Palette.WHITE)
	var trim := Palette.flat(accent)
	var half_l := length / 2.0
	var half_d := depth / 2.0
	var upright := height - BASE_HEIGHT

	# Plinth, spine/back panel, top rail and end panels.
	_add_box(Vector3(length, BASE_HEIGHT, depth - 0.04), Vector3(0, BASE_HEIGHT / 2.0, 0), dark)
	var spine_z := 0.0 if double_sided else -half_d + SPINE / 2.0
	_add_box(Vector3(length, upright, SPINE), Vector3(0, BASE_HEIGHT + upright / 2.0, spine_z), frame)
	_add_box(Vector3(length + 0.08, 0.06, depth), Vector3(0, height + 0.03, 0), trim)
	for end in [-1.0, 1.0]:
		_add_box(Vector3(0.04, height, depth), Vector3(end * (half_l + 0.02), height / 2.0, 0), trim)

	# One entry per stocked side: [front edge z, spine-side z, stock].
	var sides := []
	if double_sided:
		sides.append([half_d, SPINE / 2.0, stock_front])
		sides.append([-half_d, -SPINE / 2.0, stock_back])
	else:
		sides.append([half_d, spine_z + SPINE / 2.0, stock_front])

	var level_gap := (upright - 0.1) / levels
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(stock_seed)
	var boxes := []        # [Transform3D, Color] for box-shaped products
	var cylinders := []    # [Transform3D, Color] for cans and bottles
	var faces := {}        # strip name -> [Transform3D] of the art quads on the fronts

	for side in sides:
		var front_z: float = side[0]
		var inner_z: float = side[1]
		var facing := signf(front_z)
		var shelf_depth := absf(front_z - inner_z)
		var shelf_z := (front_z + inner_z) / 2.0
		for level in levels:
			var y := BASE_HEIGHT + level * level_gap
			_add_box(Vector3(length, 0.035, shelf_depth), Vector3(0, y + 0.0175, shelf_z), frame)
			_add_box(Vector3(length, 0.05, 0.012), Vector3(0, y + 0.01, front_z), strip)
			_stock_level(side[2], y + 0.035, level_gap - 0.08, front_z, facing, shelf_depth - 0.04,
					half_l, rng, boxes, cylinders, faces)

	_add_products(boxes, BoxMesh.new())
	var can := CylinderMesh.new()
	can.top_radius = 0.5
	can.bottom_radius = 0.5
	can.height = 1.0
	can.radial_segments = 8
	can.rings = 1
	_add_products(cylinders, can)
	for strip_name in faces:
		var art := Tiles.faces(strip_name, faces[strip_name], rng)
		art.set_meta(GENERATED, true)
		add_child(art)

	# One solid box for the player to bump into.
	var body := StaticBody3D.new()
	body.set_meta(GENERATED, true)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(length, height, depth)
	shape.shape = box_shape
	shape.position = Vector3(0, height / 2.0, 0)
	body.add_child(shape)
	add_child(body)


## Fills one shelf level on one side, left to right, in runs of the same
## product so it reads like real brands on a shelf.
func _stock_level(stock: Stock, floor_y: float, max_h: float, front_z: float, facing: float,
		row_depth: float, half_l: float, rng: RandomNumberGenerator, boxes: Array, cylinders: Array,
		faces: Dictionary) -> void:
	var colours: Array[Color] = Palette.SNACK_COLOURS
	var width := 0.2
	var base_h := 0.26
	var round_items := false
	match stock:
		Stock.CEREAL:
			colours = Palette.CEREAL_COLOURS
			width = 0.26
			base_h = 0.36
		Stock.CANS:
			colours = Palette.CAN_COLOURS
			width = 0.11
			base_h = 0.13
			round_items = true
		Stock.BOTTLES:
			colours = Palette.BOTTLE_COLOURS
			width = 0.09
			base_h = 0.28
			round_items = true
		Stock.MAGAZINES:
			colours = Palette.MAGAZINE_COLOURS
			width = 0.22
			base_h = 0.3

	var strip: String = STRIPS.get(stock, "")
	var face_list: Array = faces.get_or_add(strip, []) if strip != "" else []
	if strip != "":
		var tile := Tiles.tile_size(strip)
		width = tile.x
		base_h = tile.y
	# The art quad turns to face the aisle on this side.
	var face_basis := Basis(Vector3.UP, PI) if facing < 0.0 else Basis.IDENTITY

	var x := -half_l + EDGE_MARGIN
	var run_left := 0
	var colour := colours[0]
	var item_h := base_h
	while x + width <= half_l - EDGE_MARGIN:
		if run_left <= 0:
			run_left = rng.randi_range(2, 6)
			colour = colours[rng.randi() % colours.size()]
			item_h = minf(base_h * (1.0 if strip != "" else rng.randf_range(0.85, 1.1)), max_h)
		if rng.randf() <= fill:
			var cx := x + width / 2.0
			if round_items:
				# Cans and bottles: a few rows deep, front row at the shelf edge.
				var rows := clampi(int(row_depth / (width + 0.01)), 1, 3)
				for row in rows:
					var z := front_z - facing * (0.03 + width / 2.0 + row * (width + 0.01))
					var basis := Basis.from_scale(Vector3(width, item_h, width))
					cylinders.append([Transform3D(basis, Vector3(cx, floor_y + item_h / 2.0, z)), colour])
				if strip != "":
					face_list.append(Transform3D(face_basis.scaled(Vector3(width, item_h, 1)),
							Vector3(cx, floor_y + item_h / 2.0, front_z - facing * 0.025)))
			else:
				# Boxes: one long box stands in for a row of the same product.
				var d := row_depth if stock != Stock.MAGAZINES else 0.04
				var z := front_z - facing * (0.02 + d / 2.0)
				var basis := Basis.from_scale(Vector3(width, item_h, d))
				boxes.append([Transform3D(basis, Vector3(cx, floor_y + item_h / 2.0, z)), colour])
				if strip != "":
					face_list.append(Transform3D(face_basis.scaled(Vector3(width, item_h, 1)),
							Vector3(cx, floor_y + item_h / 2.0, front_z - facing * 0.015)))
		x += width + 0.02
		run_left -= 1


func _add_products(items: Array, mesh: Mesh) -> void:
	if items.is_empty():
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = items.size()
	for i in items.size():
		multimesh.set_instance_transform(i, items[i][0])
		multimesh.set_instance_color(i, items[i][1])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.material_override = Palette.per_instance_colour()
	instance.set_meta(GENERATED, true)
	add_child(instance)


func _add_box(size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	instance.set_meta(GENERATED, true)
	add_child(instance)
	return instance
