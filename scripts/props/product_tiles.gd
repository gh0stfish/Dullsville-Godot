extends RefCounted
## Product art on item faces: each item gets a flat quad showing one tile,
## picked at random, of a product strip (assets/environment/store/: crisps,
## cans, bottles, magazines, scratch_cards, sweets; the variants sit side by
## side in one PNG). Used by shelf_unit.gd, bin_fill.gd and tile_grid.gd.

const SHADER := preload("res://assets/materials/product_tiles.gdshader")
const DIR := "res://assets/environment/store/"
## Strip name -> number of tiles in it.
const TILES := {"crisps": 4, "cans": 4, "bottles": 4, "magazines": 4, "scratch_cards": 6, "sweets": 4}

static var _materials := {}


## The size of one tile in metres (16 px per metre).
static func tile_size(strip: String) -> Vector2:
	var tex: Texture2D = load(DIR + strip + ".png")
	return Vector2(tex.get_width() / float(TILES[strip]), tex.get_height()) / 16.0


## A node drawing a tile quad at each transform (a unit quad facing +Z, so
## scale it to the face). `rng` picks the tiles.
static func faces(strip: String, transforms: Array, rng: RandomNumberGenerator) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = transforms.size()
	for i in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])
		multimesh.set_instance_custom_data(i, Color(rng.randi() % TILES[strip], 0, 0, 0))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.material_override = material(strip)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


static func material(strip: String) -> ShaderMaterial:
	if not _materials.has(strip):
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter("strip", load(DIR + strip + ".png"))
		mat.set_shader_parameter("tiles", float(TILES[strip]))
		_materials[strip] = mat
	return _materials[strip]
