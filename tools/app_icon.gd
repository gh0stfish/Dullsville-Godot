extends SceneTree
## Makes the game's icon from Todd's portrait: him on white paper, as in the
## dialogue, with the dark coming in from the edges (assets/ui/app_icon/).
##   icon                 the window and the PC game, and phones before Android 8
##   android_foreground   Todd, and
##   android_background   the paper behind him: Android cuts its own shape out of
##                        the two (only the middle 288 pixels are sure to show)
##   android_monochrome   his shape alone, which Android colours in to match the
##                        phone's theme
##
##   godot --headless --path . --script res://tools/app_icon.gd
## Run it again if his portrait changes. Let the editor (or --import) pick them
## up after. The Android ones are set in the export settings (Launcher Icons).

const DIR := "res://assets/ui/app_icon/"
const PORTRAIT := "res://assets/characters/todd/todd_portrait_normal.png"
const PAPER := [Color8(237, 235, 226), Color8(226, 220, 206), Color8(199, 184, 163), Color8(140, 116, 102), Color8(64, 46, 50)]
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const COAT := Color8(116, 84, 58)
const ANDROID := 432   # what Android asks for, in pixels
const PIXEL := 5       # how big one pixel of the art is in it
## The corners of `icon`: how many pixels each row leaves out.
const CORNER := [8, 6, 4, 3, 2, 2, 1, 1]


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var art := ceili(ANDROID / float(PIXEL) / 2.0) * 2
	var at := Vector2i((art - 64) / 2, (art - 64) / 2 + 7)
	_enlarged(_todd(art, at)).save_png(DIR + "android_foreground.png")
	_enlarged(_paper(art, Vector2(art / 2.0, art / 2.0 - 4.0), 43.0)).save_png(DIR + "android_background.png")
	_enlarged(_shape(_todd(art, at))).save_png(DIR + "android_monochrome.png")

	var icon := _paper(64, Vector2(32, 28), 46.0)
	icon.blend_rect(_todd(64, Vector2i(0, 4)), Rect2i(0, 0, 64, 64), Vector2i.ZERO)
	for y in CORNER.size():
		for x in CORNER[y]:
			for corner in [Vector2i(x, y), Vector2i(63 - x, y), Vector2i(x, 63 - y), Vector2i(63 - x, 63 - y)]:
				icon.set_pixelv(corner, Color.TRANSPARENT)
	icon.resize(256, 256, Image.INTERPOLATE_NEAREST)
	icon.save_png(DIR + "icon.png")
	print("made the icons")
	quit()


## White under the lamp, dark at the edges.
func _paper(side: int, lamp: Vector2, reach: float) -> Image:
	var paper := Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	for y in side:
		for x in side:
			var far := pow(minf(Vector2(x, y).distance_to(lamp) / reach, 1.0), 2.6) * (PAPER.size() - 1)
			var step := int(far + (BAYER[(y & 3) * 4 + (x & 3)] + 0.5) / 16.0)
			paper.set_pixel(x, y, PAPER[mini(step, PAPER.size() - 1)])
	return paper


## His portrait, with the coat carried on to the edges of the picture.
func _todd(side: int, at: Vector2i) -> Image:
	var portrait: Image = load(PORTRAIT).get_image()
	portrait.convert(Image.FORMAT_RGBA8)
	var picture := Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	for y in range(at.y, side):
		for x in side:
			var from := Vector2i(x, y) - at
			from.y = mini(from.y, 63)
			from.x = clampi(from.x, 0, 63)
			var c := portrait.get_pixelv(from)
			# Without the outline down its sides, only along the top.
			if (from.x < 2 or from.x > 61) and c.a > 0.5 and portrait.get_pixel(from.x, from.y - 1).a > 0.5:
				c = COAT
			picture.set_pixel(x, y, c)
	return picture


## Only what's dark in it (hair, eyes, beard, coat, tie), in white.
func _shape(picture: Image) -> Image:
	for y in picture.get_height():
		for x in picture.get_width():
			var c := picture.get_pixel(x, y)
			picture.set_pixel(x, y, Color.WHITE if c.a > 0.5 and c.get_luminance() < 0.42 else Color.TRANSPARENT)
	return picture


func _enlarged(art: Image) -> Image:
	art.resize(art.get_width() * PIXEL, art.get_height() * PIXEL, Image.INTERPOLATE_NEAREST)
	var spare := (art.get_width() - ANDROID) / 2
	return art.get_region(Rect2i(spare, spare, ANDROID, ANDROID))
