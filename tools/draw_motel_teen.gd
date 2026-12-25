extends SceneTree
## Draws the teenager at the motel's desk: her little figure and her portraits.
##   godot --headless --path . -s tools/draw_motel_teen.gd
##
## The figure (assets/characters/motel_teen/motel_teen.png, 8 frames of 16 x 32)
## is a townsperson from character_builder.gd, sitting, with her own arms, eyes
## and phone drawn over it (scripts/npc/motel_teen.gd says what each frame is).
## The phone is only ever seen from behind: nobody gets to see her game.
##
## The portraits (assets/characters/portraits/teen_<mood>.png, 64 x 64) are in
## the style of the rookie's (tools/libresprite/draw_portraits.js).

const Builder := preload("res://scripts/characters/character_builder.gd")
const Palette := preload("res://scripts/characters/character_palette.gd")
const FIGURE := "res://assets/characters/motel_teen/motel_teen.png"
const PORTRAIT := "res://assets/characters/portraits/teen_%s.png"
const LOOK := {
	"skin": Color("d8a27c"), "hair": "long", "hair_colour": Color("3a2430"), "hat": "", "glasses": "",
	"top": "polo", "top_colour": Color("3f5fa8"), "top2_colour": Color("f2f0e5"), "bottom": "trousers",
	"bottom_colour": Color("3a3944"), "shoes": "sneakers", "shoes_colour": Color("e8e4dc"), "bag": false,
	"accent_colour": Color("40808c"),
}
const SIT := 15   # the column of the actions sheet
const INK := Color("1b1418")
const SCREEN := Color("a8ecf0")   # its light on her face
## Letters used in the rows below.
const PAINT := {
	"O": Color("1b1418"), "E": Color("140f12"), "e": Color("d8a27c"), "i": Color("a86051"), "h": Color("793232"),
	"m": Color("3f5fa8"), "j": Color("6799ce"), "l": Color("222983"), "o": Color("1a115e"), "n": Color("f2f0e5"),
	"p": Color("2b2b38"), "q": Color("55526a"), "w": Color("8d8aa0"), "t": Color("40808c"), "T": Color("63b0b4"),
	"R": Color("5a1c22"), "W": Color("fffdf4"), "y": Color("e0b84c"),
}
## Her headphones, round her neck, and the badge (upside down).
const NECK := {17: "....t......t....", 18: "...OTt....tTO...", 19: "...OTt....tTO...", 20: "...Ott....ttO...", 21: "....OO....OO...."}
const EYES_DOWN := {12: "....eeeeeeee....", 13: "....iieeeeii....", 14: "....OOeeeeOO...."}
const EYES_SHUT := {12: "....OeeeeeeO....", 13: "....eOOeeOOe...."}
const HOLDING := {
	20: "..Omm......mmO..", 21: "..OmmOOOOOOmmO..", 22: "..OeOpqqqqpOeO..", 23: "..OeepqwqqpeeO..",
	24: "...OeOppppOeO...", 25: "....OOOOOOOO....",
}
const HOLDING_B := {
	20: "..Omm......mmO..", 21: "..OmmOOOOOOmeO..", 22: "..OeOpqqqqpeeO..", 23: "..OeepqwqqpOeO..",
	24: "...OeOppppOeO...", 25: "....OOOOOOOO....",
}
## Lowered into her lap.
const RESTING := {
	22: "..OeemjmmloeeO..", 23: "..OeeOOOOOOeeO..", 24: "...OepqqqqpeO...", 25: "....OpqwqqpO....", 26: "....OOOOOOOO....",
}
## Up beside her head, about to be thrown.
const RAISED := {
	14: "OO............OO", 15: "OeO..........OeO", 16: "OeeO........OeeO", 17: "OmmO........OmmO", 18: "OmmO........OmmO",
	19: "OmmmO......OmmmO", 20: ".OmmmO....OmmmO.", 21: "..OmmO....OmmO..",
	22: "...OO......OO...", 23: "..O..........O..",
}
const PHONE_UP := {10: "qqO", 11: "pwO", 12: "pqO", 13: "ppO", 14: "eeO"}


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(FIGURE.get_base_dir())
	_figure()
	for mood in ["normal", "tired", "angry", "surprised"]:
		_portrait(mood).save_png(PORTRAIT % mood)
	quit()


# ---- the figure --------------------------------------------------------------------------

func _figure() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var recipe := Palette.random_recipe(rng, 1, 0)
	recipe.merge(LOOK, true)
	var base := Builder.build_actions_sheet(recipe).get_region(Rect2i(SIT * 16, 0, 16, 32))
	# Her arms are drawn new, so the old ones go.
	for y in range(20, 28):
		for x in [0, 1, 2, 3, 12, 13, 14, 15]:
			base.set_pixel(x, y, Color.TRANSPARENT)
	_rows(base, NECK)
	base.set_pixel(9, 21, PAINT.y)

	var frames: Array[Image] = []
	for i in 8:
		frames.append(base.duplicate())
	for i in [0, 1, 2, 3]:
		_rows(frames[i], EYES_DOWN)
		_rows(frames[i], HOLDING_B if i == 1 else HOLDING)
		_light(frames[i], 0.42 if i % 2 == 0 else 0.26)
	for i in [3, 5]:   # talking
		_rows(frames[i], {15: ".......RR.......", 16: ".......hh......."})
	for i in [4, 5]:
		_rows(frames[i], RESTING)
	for i in [6, 7]:   # she lost
		_rows(frames[i], RAISED)
		_rows(frames[i], EYES_SHUT)
		_rows(frames[i], {14: ".......RR.......", 15: "......RRRR......", 16: ".......hh......."})
		for y: int in PHONE_UP:
			_letters(frames[i], 0, y + (i - 6), PHONE_UP[y])
	var sheet := Image.create(16 * 8, 32, false, Image.FORMAT_RGBA8)
	for i in 8:
		sheet.blit_rect(frames[i], Rect2i(0, 0, 16, 32), Vector2i(i * 16, 0))
	sheet.save_png(FIGURE)


## The phone lights her face from below.
func _light(img: Image, amount: float) -> void:
	for y in range(9, 17):
		for x in range(3, 13):
			var c := img.get_pixel(x, y)
			if c.a > 0.5 and c.get_luminance() > 0.5:
				img.set_pixel(x, y, c.lerp(SCREEN, amount * (y - 8) / 8.0))


func _rows(img: Image, rows: Dictionary) -> void:
	for y: int in rows:
		_letters(img, 0, y, rows[y])


func _letters(img: Image, x: int, y: int, letters: String) -> void:
	for i in letters.length():
		if letters[i] != ".":
			img.set_pixel(x + i, y, PAINT[letters[i]])


# ---- the portraits -----------------------------------------------------------------------

const HAIR := Color("3a2430")
const HAIR_DARK := Color("28161f")
const HAIR_LIGHT := Color("5b3d4c")
const SKIN := Color("d8a27c")
const SHADE := Color("b37a57")
const DEEP := Color("8e5a3e")
const LIP := Color("9c5a5a")
const BLUE := Color("3f5fa8")
const BLUE_SHADE := Color("2f4682")
const BLUE_DARK := Color("23315e")
const CREAM := Color("f2f0e5")
const CREAM_SHADE := Color("b8b5b9")

var _img: Image


## Draws on both halves at once.
func _run(from: int, to: int, y: int, c: Color) -> void:
	for x in range(from, to + 1):
		_img.set_pixel(x, y, c)
		_img.set_pixel(63 - x, y, c)


func _face(x: int, y: int, letters: String) -> void:
	var key := {"O": INK, "E": Color("140f12"), "W": Color("e8dfcf"), "S": SKIN, "s": SHADE, "n": DEEP,
			"l": LIP, "m": Color("5a2c2a"), "b": Color("2a1820"), "v": Color("8a5a62")}
	for i in letters.length():
		if letters[i] != ".":
			_run(x + i, x + i, y, key[letters[i]])


func _hair(x: int, y: int) -> Color:
	var bend := roundi((20 - y) * (20 - y) / 16.0) if y < 20 else 0
	var strand := (absi(x - 30) + bend) % 6
	if strand == 0:
		return HAIR_DARK
	return HAIR_LIGHT if y > 6 and y < 13 and strand > 3 and x > 17 and x < 40 else HAIR


func _portrait(mood: String) -> Image:
	_img = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	# Long hair, behind everything.
	var outside := {3: 23, 4: 20, 5: 18, 6: 16, 7: 15, 8: 14, 9: 13, 10: 13}
	_run(24, 31, 2, INK)
	for y in range(3, 60):
		var edge: int = outside.get(y, 12 if y < 30 else 11 if y < 44 else 10)
		_run(edge, edge, y, INK)
		if y < 9 and y > 3:
			_run(edge, outside[y - 1], y, INK)
		for x in range(edge + 1, 63 - edge):
			_img.set_pixel(x, y, _hair(x, y))
	# Neck, polo and collar.
	for y in range(40, 54):
		_run(24, 24, y, INK)
		_run(25, 31, y, SHADE if y < 46 else SKIN)
	var edge_of := [17, 14, 12, 10, 9, 8, 7, 6, 5, 4, 4, 3, 3, 3, 3, 3]
	for y in range(48, 64):
		var e: int = edge_of[y - 48]
		var open := 25 + (y - 48)
		for x in range(e, mini(open, 32)):
			_run(x, x, y, INK if x == e else BLUE_SHADE if x == e + 1 else BLUE)
		if y > 56:
			_run(10, 10, y, BLUE_DARK)
		if y < 55:
			_run(open - 5, open - 1, y, CREAM)
			_run(open - 6, open - 6, y, INK)
			_run(open, mini(open, 31), y, CREAM_SHADE)
		if y > 55:
			_run(31, 31, y, BLUE_DARK)
	# Her hair falls in front of her shoulders.
	for y in range(44, 62):
		for x in range(11, 18 if y < 56 else 18 - (y - 55)):
			_run(x, x, y, _hair(x, y))
		_run(18 if y < 56 else 18 - (y - 55), 18 if y < 56 else 18 - (y - 55), y, INK)
		_run(10, 10, y, INK)
	# Headphones, round her neck.
	for y in range(45, 58):
		var x := 20 - absi(y - 51) / 3
		for i in 6:
			_run(x + i, x + i, y, INK if i in [0, 5] or y in [45, 57] else Color("63b0b4") if i == 1 else Color("40808c"))
	# Her badge, upside down.
	for y in range(57, 62):
		for x in range(41, 52):
			_img.set_pixel(x, y, INK if y in [57, 61] or x in [41, 51] else CREAM)
	for x in range(43, 50):
		if x % 3 != 0:
			_img.set_pixel(x, 60, Color("8c3a3e"))   # (its red line belongs at the top)
	# Face.
	for y in range(13, 44):
		var side: int = {13: 27, 14: 24, 15: 22, 16: 21, 17: 20, 36: 20, 37: 20, 38: 21, 39: 22, 40: 23, 41: 25, 42: 26, 43: 28}.get(y, 19)
		_run(side - 1, side - 1, y, HAIR_DARK if y < 36 else INK)
		_run(side, 31, y, SKIN)
		_run(side, side, y, SHADE)
	_run(28, 31, 44, INK)
	_run(26, 27, 43, INK)
	# A fringe, a little untidy.
	for strand: Array in [[19, 7], [20, 6], [21, 5], [22, 5], [23, 4], [24, 3], [25, 4], [26, 3], [27, 2], [29, 2], [31, 3], [33, 2],
			[35, 3], [36, 4], [37, 3], [38, 4], [39, 5], [40, 4], [41, 6], [42, 6], [43, 7], [44, 8]]:
		for y in range(12, 13 + strand[1]):
			_img.set_pixel(strand[0], y, HAIR if strand[0] % 3 else HAIR_DARK)
	_run(20, 31, 12, HAIR_DARK)
	# Nose.
	_face(29, 27, "s")
	_face(28, 31, "nsss")
	var parts: Array = {
		"normal": [[21, 21, ".bbbbb."], [21, 24, ".vvvvv."], [21, 25, ".vvvvv."], [20, 26, "OOOOOOOO"], [21, 27, "OWEEEW."], [22, 28, "sssss"],
				[27, 37, "mmmmm"], [26, 38, "l"], [29, 39, "lll"]],
		"tired": [[21, 20, "..bbbb."], [21, 21, "bb....."], [21, 23, "..WWWW."], [21, 24, ".OWWWWO"], [21, 25, "OWWEEWO"], [21, 26, ".vvvvv."],
				[28, 36, "mmmm"], [27, 37, "mllll"], [29, 38, "lll"]],
		"angry": [[21, 19, "bb....."], [21, 20, ".bbbb.."], [21, 21, "....bbb"], [21, 24, "OO....."], [21, 25, "..OOOO."], [21, 26, "OO...OO"],
				[30, 21, "s"], [28, 34, "llll"], [27, 35, "lmmmm"], [26, 36, "lWWWWW"], [26, 37, "lmmmmm"], [26, 38, "lmmmmm"], [27, 39, "lmmll"],
				[28, 40, "llll"]],
		"surprised": [[21, 18, "..bbbb."], [21, 19, "bb....b"], [21, 23, ".OOOOO."], [21, 24, "OWWWWWO"], [21, 25, "OWEEEWO"], [21, 26, "OWEEEWO"],
				[21, 27, ".OWWWO."], [22, 28, ".OOO."], [29, 36, "lll"], [28, 37, "lmmm"], [28, 38, "lmmm"], [29, 39, "lll"]],
	}[mood]
	for part: Array in parts:
		_face(part[0], part[1], part[2])
	return _img
