extends RefCounted
## Builds a character sprite sheet from a recipe (see character_palette.gd).
##
## For each part it uses the hand-drawn, key-coloured PNG if there is one:
##   res://assets/characters/parts/<kind>/<file>.png   (96x256, Todd's layout)
##     body/<gender>_<build>          e.g. body/female_heavy.png
##     tops|bottoms|shoes|bags/<style>_<gender>_<build>
##     hair|beards|hats|glasses/<style>_<gender>   e.g. glasses/sunglasses_male.png
## with gender "male"/"female" and build "slim"/"average"/"heavy".
## Parts that haven't been drawn yet fall back to the code-drawn versions in
## character_parts.gd (front view only, used for every direction).
##
## The parts are stacked in order, outlined, and the key colours swapped for
## the recipe's colours. Sheets are cached, so identical recipes share one.
##
## Each recipe also gets an actions sheet (talk, browse, pay, fidget, the box
## swap, sit, carry: see character_sprite.gd) from every part's
## <file>_actions.png (336x128: 21 columns x 4 rows), built the same way. The
## held items in parts/items/ (the swapped cereal box, a carried box) are real
## colours and go on top of everything, not recoloured; each only shows on
## its own columns, so every actions sheet carries both.

const Parts := preload("res://scripts/characters/character_parts.gd")
const Palette := preload("res://scripts/characters/character_palette.gd")

const PARTS_DIR := "res://assets/characters/parts/"
const COLUMNS := 6
const ROWS := 8
const GENDERS: Array[String] = ["male", "female"]
const BUILDS: Array[String] = ["slim", "average", "heavy"]
## Poses for the columns: idle, walk 1-4, interact (same as Todd's sheets).
const POSES := [
	{}, {"lift": 1}, {}, {"lift": 0}, {}, {"reach": true},
]
const OUTER_TOPS: Array[String] = ["coat", "dress"]
const ACTION_COLUMNS := 21
const ACTION_ROWS := 4
const ITEMS: Array[String] = ["cereal_box", "carry_box"]

static var _sheets := {}
static var _action_sheets := {}
static var _parts := {}
static var _missing_reported := {}


## The finished sheet for a recipe, ready for a character sprite.
static func sheet_texture(recipe: Dictionary) -> ImageTexture:
	var key := Palette.recipe_key(recipe)
	if not _sheets.has(key):
		_sheets[key] = ImageTexture.create_from_image(build_sheet(recipe))
	return _sheets[key]


## The actions sheet for a recipe.
static func actions_texture(recipe: Dictionary) -> ImageTexture:
	var key := Palette.recipe_key(recipe)
	if not _action_sheets.has(key):
		_action_sheets[key] = ImageTexture.create_from_image(build_actions_sheet(recipe))
	return _action_sheets[key]


static func build_sheet(r: Dictionary) -> Image:
	var sheet := Image.create(Parts.W * COLUMNS, Parts.H * ROWS, false, Image.FORMAT_RGBA8)
	for layer in _layers(r):
		var part := _part(layer[0], layer[1], r)
		sheet.blend_rect(part, Rect2i(Vector2i.ZERO, part.get_size()), Vector2i.ZERO)
	_outline(sheet)
	_recolour(sheet, Palette.ramps_for(r))
	return sheet


static func build_actions_sheet(r: Dictionary) -> Image:
	var size := Vector2i(Parts.W * ACTION_COLUMNS, Parts.H * ACTION_ROWS)
	var sheet := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for layer in _layers(r):
		var part := _png("%s%s/%s_actions.png" % [PARTS_DIR, layer[0], layer[1]], size)
		if part:
			sheet.blend_rect(part, Rect2i(Vector2i.ZERO, part.get_size()), Vector2i.ZERO)
	_outline(sheet)
	_recolour(sheet, Palette.ramps_for(r))
	var g: String = GENDERS[r.gender]
	var b: String = BUILDS[r.build]
	for item in ITEMS:
		var overlay := _png("%sitems/%s_%s_%s_actions.png" % [PARTS_DIR, item, g, b], size)
		if overlay:
			sheet.blend_rect(overlay, Rect2i(Vector2i.ZERO, overlay.get_size()), Vector2i.ZERO)
	return sheet


## The parts a recipe is made of, bottom layer first: [kind, file].
static func _layers(r: Dictionary) -> Array:
	var g: String = GENDERS[r.gender]
	var b: String = BUILDS[r.build]
	var layers: Array = [["body", "%s_%s" % [g, b]]]
	var outer: bool = r.top in OUTER_TOPS
	if not outer:
		layers.append(["tops", "%s_%s_%s" % [r.top, g, b]])
	if r.bottom != "":
		layers.append(["bottoms", "%s_%s_%s" % [r.bottom, g, b]])
	layers.append(["shoes", "%s_%s_%s" % [r.shoes, g, b]])
	if outer:
		layers.append(["tops", "%s_%s_%s" % [r.top, g, b]])
	if r.beard != "":
		layers.append(["beards", "%s_%s" % [r.beard, g]])
	if r.hair != "bald":
		layers.append(["hair", "%s_%s" % [r.hair, g]])
	if r.glasses != "":   # "glasses" or "sunglasses"
		layers.append(["glasses", "%s_%s" % [r.glasses, g]])
	if r.hat != "":
		layers.append(["hats", "%s_%s" % [r.hat, g]])
	if r.bag:
		layers.append(["bags", "bag_%s_%s" % [g, b]])
	return layers


## A drawn PNG as an RGBA image, or null (with one warning) if it's missing.
static func _png(path: String, expected: Vector2i) -> Image:
	if _parts.has(path):
		return _parts[path]
	var img: Image = null
	if ResourceLoader.exists(path):
		img = (load(path) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		if img.get_size() != expected:
			push_warning("%s is %s, expected %s" % [path, img.get_size(), expected])
	elif not _missing_reported.has(path):
		_missing_reported[path] = true
		push_warning("No actions art: %s" % path)
	_parts[path] = img
	return img


## A part's key-coloured sheet: the drawn PNG, or the code-drawn stand-in.
static func _part(kind: String, file: String, r: Dictionary) -> Image:
	var path := "%s%s/%s.png" % [PARTS_DIR, kind, file]
	if _parts.has(path):
		return _parts[path]
	var img: Image
	if ResourceLoader.exists(path):
		img = (load(path) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		if img.get_size() != Vector2i(Parts.W * COLUMNS, Parts.H * ROWS):
			push_warning("%s is %s, expected %dx%d" % [path, img.get_size(), Parts.W * COLUMNS, Parts.H * ROWS])
	else:
		img = _generated(kind, r)
	_parts[path] = img
	return img


## Draws one part with the code in character_parts.gd, front view, into
## every direction row.
static func _generated(kind: String, r: Dictionary) -> Image:
	var g: int = r.gender
	var b: int = r.build
	var sheet := Image.create(Parts.W * COLUMNS, Parts.H * ROWS, false, Image.FORMAT_RGBA8)
	for col in COLUMNS:
		var pose: Dictionary = POSES[col]
		var frame := Image.create(Parts.W, Parts.H, false, Image.FORMAT_RGBA8)
		match kind:
			"body": Parts.draw_body(frame, g, b, pose)
			"tops": Parts.draw_top(frame, r.top, g, b, pose)
			"bottoms": Parts.draw_bottom(frame, r.bottom, g, b, pose)
			"shoes": Parts.draw_shoes(frame, r.shoes, g, b, pose)
			"beards": Parts.draw_beard(frame, r.beard)
			"hair": Parts.draw_hair(frame, "long_m" if r.hair == "long" and g == Parts.Gender.MALE else r.hair)
			"glasses": Parts.draw_glasses(frame)
			"hats": Parts.draw_hat(frame, r.hat)
			"bags": Parts.draw_bag(frame, g, b, pose)
		for row in ROWS:
			sheet.blit_rect(frame, Rect2i(0, 0, Parts.W, Parts.H), Vector2i(col * Parts.W, row * Parts.H))
	return sheet


## Edge pixels of each frame's figure become outline (frames don't touch).
static func _outline(sheet: Image) -> void:
	var w := sheet.get_width()
	var h := sheet.get_height()
	var src := sheet.get_data()
	var out := src.duplicate()
	var o := Parts.OUTLINE
	for y in h:
		for x in w:
			var i := (y * w + x) * 4
			if src[i + 3] < 128:
				continue
			var fx := x % Parts.W
			var fy := y % Parts.H
			var edge := fx == 0 or fy == 0 or fx == Parts.W - 1 or fy == Parts.H - 1 \
					or src[i - 1] < 128 or src[i + 7] < 128 \
					or src[i - w * 4 + 3] < 128 or src[i + w * 4 + 3] < 128
			if edge:
				out[i] = o.r8
				out[i + 1] = o.g8
				out[i + 2] = o.b8
	sheet.set_data(w, h, false, Image.FORMAT_RGBA8, out)


## Swaps every key colour for the matching shade of the recipe's colours.
static func _recolour(sheet: Image, ramps: Dictionary) -> void:
	var swap := {}
	for role in ramps:
		for level in 4:
			var c: Color = ramps[role][level]
			swap[Parts.key(role, level).to_rgba32()] = PackedByteArray([c.r8, c.g8, c.b8])
	var data := sheet.get_data()
	for i in range(0, data.size(), 4):
		if data[i + 3] < 128:
			continue
		var k := (data[i] << 24) | (data[i + 1] << 16) | (data[i + 2] << 8) | 0xff
		if swap.has(k):
			var c: PackedByteArray = swap[k]
			data[i] = c[0]
			data[i + 1] = c[1]
			data[i + 2] = c[2]
	sheet.set_data(sheet.get_width(), sheet.get_height(), false, Image.FORMAT_RGBA8, data)
