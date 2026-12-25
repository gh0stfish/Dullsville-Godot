extends SceneTree
## Paints the dream in Chapter 1, mission 2 (scripts/cutscenes/dream.gd): warm
## light, and the two of them only shadows against it, out of focus, her arm up to
## his. Her face is never drawn: there's a glare over it.
##
##   godot --headless --path . --script res://tools/dream_picture.gd
##
## And Todd asleep, for the bed he dreams it in (there's nobody lying down on the
## character sheets).
##
## The middle 380 x 180 is what every window shows; the rest is for wide ones.

const DIR := "res://assets/story/dream/"
const SIZE := Vector2i(640, 360)
const LIGHT_AT := Vector2(262, 112)   # behind her
const CREAM := Color("f8ecd0")
const GLOW := Color("f0c48a")
const DUSK := Color("b8705a")
const EDGE := Color("5e3542")
# Out of focus: [from, to, radius there, radius there, colour], back to front.
const HIM := Color("4a2f38")
const HIS_HAIR := Color("35222c")
const HER := Color("55395a")
const HER_HAIR := Color("33233c")
const HIS_BODY := [
	[Vector2(404, 140), Vector2(410, 172), 15, 24, HIM],
	[Vector2(392, 184), Vector2(436, 188), 20, 24, HIM],
	[Vector2(410, 206), Vector2(412, 380), 47, 52, HIM],
	[Vector2(391, 114), Vector2(387, 131), 24, 15, HIM],
	[Vector2(371, 121), Vector2(367, 125), 5, 3, HIM],
	[Vector2(403, 104), Vector2(410, 114), 26, 21, HIS_HAIR],
	[Vector2(388, 90), Vector2(404, 88), 12, 16, HIS_HAIR],
]
const HER_BODY := [
	[Vector2(303, 156), Vector2(299, 180), 10, 13, HER],
	[Vector2(296, 196), Vector2(314, 198), 19, 17, HER],
	[Vector2(304, 208), Vector2(296, 380), 26, 48, HER],
	[Vector2(313, 121), Vector2(319, 133), 22, 14, HER],
	[Vector2(301, 116), Vector2(293, 128), 27, 25, HER_HAIR],
	[Vector2(287, 130), Vector2(276, 222), 22, 13, HER_HAIR],
	# her arm, up to his
	[Vector2(312, 202), Vector2(332, 226), 13, 11, HER],
	[Vector2(332, 226), Vector2(366, 204), 11, 8, HER],
	[Vector2(366, 204), Vector2(380, 196), 8, 6, HER],
]
## How far out of focus they are, in pixels, and the part of the picture they're in.
const BLUR := 4
const THEM := Rect2i(200, 0, 300, 360)
# Asleep on his back, his head up and to the right, the way the bed goes. The same
# colours as his character sheet, back to front.
const ASLEEP_SIZE := Vector2i(30, 22)
const ASLEEP_LINE := Color("1b1418")
const ASLEEP := [
	[Vector2(4.5, 13.5), Vector2(5, 13.2), 1.7, 1.7, Color("2a1c15")],
	[Vector2(7.5, 16), Vector2(8, 15.7), 1.7, 1.7, Color("4b3426")],
	[Vector2(6.5, 12.8), Vector2(12, 10), 1.8, 2.2, Color("2e3a5a")],
	[Vector2(9.5, 14.8), Vector2(14, 12.4), 1.8, 2.2, Color("1f273f")],
	[Vector2(13.4, 11.4), Vector2(18.4, 9), 3.7, 3.9, Color("543c29")],
	[Vector2(12.8, 10.6), Vector2(17.8, 8.2), 3.0, 3.2, Color("74543a")],
	[Vector2(14, 11), Vector2(19, 8.6), 1.1, 1.3, Color("e8dfcf")],
	[Vector2(15, 10.6), Vector2(18.6, 8.8), 0.5, 0.5, Color("26252e")],
	[Vector2(18.6, 12.2), Vector2(14.6, 12.6), 1.3, 1.1, Color("74543a")],
	[Vector2(13.4, 11.6), Vector2(13.6, 11.6), 1.0, 1.0, Color("d8a27c")],
	[Vector2(23.4, 5.6), Vector2(23.8, 6.4), 4.4, 4.2, Color("44301f")],
	[Vector2(22, 6.4), Vector2(22.4, 7.4), 3.3, 3.2, Color("d8a27c")],
	[Vector2(19.8, 7.0), Vector2(21.2, 9.4), 1.6, 1.6, Color("4a3324")],
]
const SHUT_EYES := [Vector2i(21, 5), Vector2i(22, 5), Vector2i(23, 8), Vector2i(24, 8)]


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	_light().save_png(DIR + "light.png")
	_figures().save_png(DIR + "figures.png")
	_glare().save_png(DIR + "glare.png")
	_asleep().save_png(DIR + "asleep.png")
	quit()


## How far a point is outside a limb (less than 0 = inside), and how far along it.
func _limb(at: Vector2, from: Vector2, to: Vector2, r1: float, r2: float) -> Vector2:
	var along := clampf((at - from).dot(to - from) / (to - from).length_squared(), 0.0, 1.0)
	return Vector2(at.distance_to(from.lerp(to, along)) - lerpf(r1, r2, along), along)


func _light() -> Image:
	var image := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGB8)
	for y in SIZE.y:
		for x in SIZE.x:
			var away := ((Vector2(x, y) - LIGHT_AT) * Vector2(0.8, 1.0)).length() / 260.0
			var c := CREAM.lerp(GLOW, smoothstep(0.05, 0.34, away))
			c = c.lerp(DUSK, smoothstep(0.28, 0.75, away))
			image.set_pixel(x, y, c.lerp(EDGE, smoothstep(0.65, 1.3, away)))
	return image


func _figures() -> Image:
	var image := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	var sharp := PackedColorArray()   # colours times how solid they are, for the blur
	for y in THEM.size.y:
		for x in THEM.size.x:
			var at := Vector2(THEM.position) + Vector2(x, y)
			var c := Color(0, 0, 0, 0)
			for body: Array in [HIS_BODY, HER_BODY]:
				var inside := 0.0
				var own := Color()
				for part: Array in body:
					var d := _limb(at, part[0], part[1], part[2], part[3]).x
					if d < 0.0:
						own = part[4]
						inside = minf(inside, d)
				if inside < 0.0:
					# The light comes round their edges.
					var rim := smoothstep(-7.0, 0.0, inside) * clampf(1.0 - at.distance_to(LIGHT_AT) / 170.0, 0.0, 1.0)
					c = own.lerp(GLOW, rim * 0.6)
			sharp.append(c)
	for i in 3:
		sharp = _smear(_smear(sharp, Vector2i(1, 0)), Vector2i(0, 1))
	for y in THEM.size.y:
		for x in THEM.size.x:
			var c := sharp[y * THEM.size.x + x]
			if c.a > 0.004:
				image.set_pixel(THEM.position.x + x, y, Color(c.r / c.a, c.g / c.a, c.b / c.a, c.a))
	return image


## Each pixel becomes the average of the ones along from it, both ways.
func _smear(from: PackedColorArray, along: Vector2i) -> PackedColorArray:
	var to := PackedColorArray()
	to.resize(from.size())
	for y in THEM.size.y:
		for x in THEM.size.x:
			var sum := Color(0, 0, 0, 0)
			for i in range(-BLUR, BLUR + 1):
				var at := (Vector2i(x, y) + along * i).clamp(Vector2i.ZERO, THEM.size - Vector2i.ONE)
				sum += from[at.y * THEM.size.x + at.x]
			to[y * THEM.size.x + x] = sum / (BLUR * 2 + 1)
	return to


## Added on top, over her face.
func _glare() -> Image:
	var image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var away := Vector2(x - 63.5, y - 63.5).length() / 64.0
			image.set_pixel(x, y, Color(CREAM, pow(clampf(1.0 - away, 0.0, 1.0), 1.6)))
	return image


func _asleep() -> Image:
	var image := Image.create(ASLEEP_SIZE.x, ASLEEP_SIZE.y, false, Image.FORMAT_RGBA8)
	for y in ASLEEP_SIZE.y:
		for x in ASLEEP_SIZE.x:
			for part in ASLEEP:
				if _limb(Vector2(x + 0.5, y + 0.5), part[0], part[1], part[2], part[3]).x < 0.0:
					image.set_pixel(x, y, part[4])
	for eye: Vector2i in SHUT_EYES:
		image.set_pixelv(eye, Color("33231a"))
	var inside := image.duplicate() as Image
	for y in range(1, ASLEEP_SIZE.y - 1):
		for x in range(1, ASLEEP_SIZE.x - 1):
			if inside.get_pixel(x, y).a == 0.0 and (inside.get_pixel(x - 1, y).a + inside.get_pixel(x + 1, y).a
					+ inside.get_pixel(x, y - 1).a + inside.get_pixel(x, y + 1).a) > 0.0:
				image.set_pixel(x, y, ASLEEP_LINE)
	return image
