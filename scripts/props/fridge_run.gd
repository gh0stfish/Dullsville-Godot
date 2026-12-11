@tool
extends Node3D
## A run of glass-door drinks fridges with a lit sign on top.
##
## Faces local +Z: rotate the node until +Z points into the room. The origin is
## the centre of the footprint, on the floor. Like ShelfUnit, it rebuilds
## itself from these settings, so only the settings are saved in the scene.

const Palette := preload("res://scripts/props/store_palette.gd")

const KICK := 0.2      # dark strip along the floor
const HEADER := 0.25   # frame above the doors
const GENERATED := &"_generated"

@export var length := 6.0:
	set(value):
		length = maxf(value, 1.0)
		_queue_build()
@export var depth := 0.9:
	set(value):
		depth = maxf(value, 0.4)
		_queue_build()
@export var height := 2.3:
	set(value):
		height = maxf(value, 1.0)
		_queue_build()
## Roughly how wide each glass door is; the run is split into equal doors.
@export var door_width := 1.0:
	set(value):
		door_width = maxf(value, 0.4)
		_queue_build()
@export_range(1, 8) var levels := 5:
	set(value):
		levels = value
		_queue_build()
@export var header_text := "COLD DRINKS":
	set(value):
		header_text = value
		_queue_build()
@export var header_colour := Color("4b80ca"):
	set(value):
		header_colour = value
		_queue_build()
## Change this to shuffle the drinks without changing anything else.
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

	var body := Palette.flat(Palette.WHITE)
	var dark := Palette.flat(Palette.CHARCOAL)
	var steel := Palette.flat(Palette.LIGHT_GREY, 0.4)
	var half_l := length / 2.0
	var half_d := depth / 2.0
	var inside_h := height - KICK - HEADER
	var inside_y := KICK + inside_h / 2.0

	# Cabinet: back, sides, kick strip and the frame above the doors.
	_add_box(Vector3(length, height, 0.06), Vector3(0, height / 2.0, -half_d + 0.03), body)
	for end in [-1.0, 1.0]:
		_add_box(Vector3(0.06, height, depth), Vector3(end * (half_l - 0.03), height / 2.0, 0), body)
	_add_box(Vector3(length, KICK, depth), Vector3(0, KICK / 2.0, 0), dark)
	_add_box(Vector3(length, HEADER, depth), Vector3(0, height - HEADER / 2.0, 0), body)

	# Lit back wall inside, so the fridges glow.
	_add_box(Vector3(length - 0.12, inside_h, 0.02), Vector3(0, inside_y, -half_d + 0.07),
			Palette.glowing(Palette.WHITE, 0.6))

	# Sign on top.
	_add_box(Vector3(length, 0.35, 0.06), Vector3(0, height + 0.175, half_d - 0.03),
			Palette.glowing(header_colour, 0.35))
	if not header_text.is_empty():
		var label := Label3D.new()
		label.text = header_text
		label.font_size = 48
		label.pixel_size = 0.005
		label.outline_size = 0
		label.modulate = Palette.WHITE
		label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		label.position = Vector3(0, height + 0.175, half_d + 0.002)
		label.set_meta(GENERATED, true)
		add_child(label)

	# Shelves and drinks.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(stock_seed)
	var level_gap := inside_h / levels
	var shelf_depth := depth - 0.2
	var bottles := []
	var cartons := []
	for level in levels:
		var y := KICK + level * level_gap
		_add_box(Vector3(length - 0.12, 0.02, shelf_depth), Vector3(0, y + 0.01, -0.05), steel)
		_stock_level(y + 0.02, level_gap - 0.06, half_d - 0.14, half_l - 0.1, rng, bottles, cartons)
	_add_products(bottles, _cylinder_mesh())
	_add_products(cartons, BoxMesh.new())

	# Glass doors, with dark frames between them and a handle on each.
	var doors := maxi(1, roundi(length / door_width))
	var each := (length - 0.12) / doors
	var glass := Palette.glass()
	for i in doors:
		var left := -half_l + 0.06 + i * each
		var pane := _add_box(Vector3(each - 0.05, inside_h, 0.02), Vector3(left + each / 2.0, inside_y, half_d - 0.03), glass)
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add_box(Vector3(0.03, 0.6, 0.04), Vector3(left + each - 0.1, KICK + inside_h * 0.5, half_d + 0.01), steel)
	for i in doors + 1:
		_add_box(Vector3(0.05, inside_h, 0.06), Vector3(-half_l + 0.06 + i * each, inside_y, half_d - 0.03), dark)

	var solid := StaticBody3D.new()
	solid.set_meta(GENERATED, true)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(length, height, depth)
	shape.shape = box_shape
	shape.position = Vector3(0, height / 2.0, 0)
	solid.add_child(shape)
	add_child(solid)


## Bottles (several rows deep) or cartons, in runs of the same drink.
func _stock_level(floor_y: float, max_h: float, front_z: float, half_w: float,
		rng: RandomNumberGenerator, bottles: Array, cartons: Array) -> void:
	var x := -half_w
	while x < half_w:
		var colour := Palette.DRINK_COLOURS[rng.randi() % Palette.DRINK_COLOURS.size()]
		var run := rng.randi_range(4, 9)
		var is_carton := rng.randf() < 0.25
		var w := 0.1 if is_carton else 0.08
		var h := minf((0.22 if is_carton else 0.26) * rng.randf_range(0.85, 1.1), max_h)
		for _i in run:
			if x + w > half_w:
				return
			for row in 3:
				var z := front_z - w / 2.0 - row * (w + 0.02)
				var t := Transform3D(Basis.from_scale(Vector3(w, h, w)), Vector3(x + w / 2.0, floor_y + h / 2.0, z))
				(cartons if is_carton else bottles).append([t, colour])
			x += w + 0.015


func _cylinder_mesh() -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.5
	mesh.bottom_radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 8
	mesh.rings = 1
	return mesh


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
