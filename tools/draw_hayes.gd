extends SceneTree
## Draws Officer Hayes: a young townsperson from character_builder.gd in the
## sheriff's office's shirt and tie, with a hat that's too big for him.
##   godot --headless --path . -s tools/draw_hayes.gd
## Makes assets/characters/hayes/: hayes (the walk sheet), hayes_actions,
## hayes_bare (the walk sheet without the hat), hayes_hat (the hat, on the
## ground) and hayes_holding (and _actions: the hat in his hands). And his
## portraits, assets/characters/portraits/hayes_<mood>.png.

const Builder := preload("res://scripts/characters/character_builder.gd")
const Palette := preload("res://scripts/characters/character_palette.gd")
const DIR := "res://assets/characters/hayes/"
const LOOK := {
	"skin": Color("e0b08c"), "hair": "short", "hair_colour": Color("8a5a30"), "hat": "", "beard": "", "glasses": "",
	"bag": false, "top": "shirt_tie", "top_colour": Color("a8926a"), "top2_colour": Color("3a3944"),
	"accent_colour": Color("3a3944"), "bottom": "trousers", "bottom_colour": Color("5c4a38"), "shoes": "boots",
	"shoes_colour": Color("4a3226"),
}
const HAT := [
	"....OOO..OOO....",
	"...OllbOObbbO...",
	"...OlbbbbbbdO...",
	"...OBBBBBBBBO...",
	"OOOObbbbbbbdOOOO",
	"OllbbbbbbbbbbddO",
	".OOOOOOOOOOOOOO.",
]
## In his hands, against his chest: from the front, and from the side.
const HELD := ["..OOOOOO..", ".OllbbbdO.", ".OBBBBBBO.", "eOlbbbbdOe", "eOOOOOOOOe"]
const HELD_SIDE := [".OOOO.", "OlbbdO", "OBBBBO", "eebbdO", "OOOOO."]
const PORTRAIT := "res://assets/characters/portraits/hayes_%s.png"
const PAINT := {"e": Color("e0b08c"), "O": Color("1b1418"), "l": Color("b8935e"), "b": Color("93693f"), "d": Color("6e4b2f"), "B": Color("3a2a22")}


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var recipe := Palette.random_recipe(rng, 0, 0)
	recipe.merge(LOOK, true)
	var bare: Image = Builder.build_sheet(recipe)
	bare.save_png(DIR + "hayes_bare.png")
	_with_hats(bare).save_png(DIR + "hayes.png")
	_with_hats(Builder.build_actions_sheet(recipe)).save_png(DIR + "hayes_actions.png")
	_hat().save_png(DIR + "hayes_hat.png")
	_holding(bare).save_png(DIR + "hayes_holding.png")
	_holding(Builder.build_actions_sheet(recipe)).save_png(DIR + "hayes_holding_actions.png")
	for mood in ["normal", "surprised", "worried"]:
		_portrait(mood).save_png(PORTRAIT % mood)
	quit()


func _hat() -> Image:
	var hat := Image.create(16, HAT.size(), false, Image.FORMAT_RGBA8)
	for y in HAT.size():
		for x in 16:
			if HAT[y][x] != ".":
				hat.set_pixel(x, y, PAINT[HAT[y][x]])
	return hat


## One on every head, wherever it is in its frame.
func _with_hats(sheet: Image) -> Image:
	var done: Image = sheet.duplicate()
	var hat := _hat()
	for top in range(0, sheet.get_height(), 32):
		for left in range(0, sheet.get_width(), 16):
			var frame := sheet.get_region(Rect2i(left, top, 16, 32))
			var head := frame.get_used_rect()
			if head.size == Vector2i.ZERO:
				continue
			var crown := frame.get_region(Rect2i(0, head.position.y, 16, 8)).get_used_rect()
			var middle := crown.position.x + crown.size.x / 2
			var worn := Image.create(16, 32, false, Image.FORMAT_RGBA8)
			worn.blend_rect(hat, Rect2i(0, 0, 16, HAT.size()), Vector2i(middle - 8, maxi(head.position.y - 2, 0)))
			done.blend_rect(worn, Rect2i(0, 0, 16, 32), Vector2i(left, top))
	return done


## The rows of a sheet: from the front, his left, his right, his back.
func _holding(sheet: Image) -> Image:
	var done: Image = sheet.duplicate()
	for top in range(0, sheet.get_height(), 32):
		var row := top / 32
		if row % 4 == 3:
			continue
		var held: Array = HELD if row % 4 == 0 else HELD_SIDE
		for left in range(0, sheet.get_width(), 16):
			var head := sheet.get_region(Rect2i(left, top, 16, 32)).get_used_rect()
			if head.size == Vector2i.ZERO:
				continue
			var x: int = [3, 1, 9][row % 4]
			for y in held.size():
				for i in held[y].length():
					var letter: String = held[y][i if row % 4 != 1 else held[y].length() - 1 - i]
					if letter != ".":
						done.set_pixel(left + x + i, top + head.position.y + 17 + y, PAINT[letter])
	return done


# ---- the portraits: in the style of the teenager's (draw_motel_teen.gd) ---------------------------

const INK := Color("1b1418")
const SKIN := Color("e0b08c")
const SHADE := Color("bd8763")
const DEEP := Color("96624a")
const HAIR := Color("8a5a30")
const HAIR_DARK := Color("5e3a20")
const HAIR_LIGHT := Color("ad7a44")
const SHIRT := Color("a8926a")
const SHIRT_DARK := Color("857150")
const TIE := Color("3a3944")

var _img: Image


## Draws on both halves at once.
func _run(from: int, to: int, y: int, c: Color) -> void:
	for x in range(from, to + 1):
		_img.set_pixel(x, y, c)
		_img.set_pixel(63 - x, y, c)


func _face(x: int, y: int, letters: String) -> void:
	var key := {"O": INK, "E": Color("3d2a1c"), "W": Color("f2ece0"), "S": SKIN, "s": SHADE, "n": DEEP,
			"l": Color("a8625a"), "m": Color("5a2c2a"), "b": HAIR_DARK, "r": Color("dc9a80"), "f": Color("c98f6a")}
	for i in letters.length():
		if letters[i] != ".":
			_run(x + i, x + i, y, key[letters[i]])


func _portrait(mood: String) -> Image:
	_img = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	# Neck, and a uniform a size too big: the collar stands away from it.
	for y in range(40, 56):
		_run(24, 24, y, INK)
		_run(25, 31, y, SHADE if y < 47 else SKIN)
	var edge_of := [18, 14, 11, 9, 7, 6, 5, 4, 3, 3, 2, 2, 2, 2, 2]
	for y in range(49, 64):
		var e: int = edge_of[y - 49]
		var open := 24 + (y - 49)
		for x in range(e, mini(open, 32)):
			_run(x, x, y, INK if x == e else SHIRT_DARK if x < e + 3 else SHIRT)
		if y > 57:
			_run(10, 10, y, SHIRT_DARK)
	for y in range(46, 58):   # collar
		var x := 19 + maxi(0, (y - 49) / 2)
		_run(x, x, y, INK)
		_run(x + 1, mini(x + 5 + maxi(0, y - 51), 30), y, SHIRT.lightened(0.14))
		_run(mini(x + 6 + maxi(0, y - 51), 31), mini(x + 6 + maxi(0, y - 51), 31), y, INK)
	for y in range(53, 64):   # tie
		_run(30 if y < 56 else 29, 31, y, TIE)
		_run(29 if y < 56 else 28, 29 if y < 56 else 28, y, INK)
	for x in range(15, 23):   # his badge, very straight
		for y in range(57, 63):
			var tip := absi(x - 18) + absi(y - 60) * 1
			if tip < 4:
				_img.set_pixel(63 - x, y, Color("d8b04c") if tip < 3 else INK)
	# Ears.
	for y in range(26, 34):
		_run(15, 15, y, INK)
		_run(16, 18, y, SKIN if y < 32 else SHADE)
	_run(16, 18, 25, INK)
	_run(16, 18, 34, INK)
	_run(17, 17, 29, SHADE)
	# Face.
	for y in range(12, 45):
		var side: int = {12: 24, 13: 22, 14: 21, 15: 20, 36: 20, 37: 20, 38: 21, 39: 22, 40: 23, 41: 24, 42: 26, 43: 28, 44: 30}.get(y, 19)
		_run(side - 1, side - 1, y, INK)
		_run(side, 31, y, SKIN)
		_run(side, side, y, SHADE)
	_run(29, 31, 45, INK)
	# Short hair, combed for the occasion, with a dent all round it from the hat.
	var outside := {4: 27, 5: 24, 6: 22, 7: 20, 8: 19, 9: 18, 10: 17, 11: 17}
	_run(27, 31, 3, INK)
	for y in range(4, 26):
		var edge: int = outside.get(y, 17 if y < 22 else 18)
		_run(edge, edge, y, INK)
		if outside.has(y - 1):
			_run(edge, outside[y - 1], y, INK)
		var inner := 31 if y < 13 else 21 if y < 17 else 20 if y < 21 else 19
		for x in range(edge + 1, inner + 1):
			for side_x: int in [x, 63 - x]:
				var strand := posmod(side_x + y / 2, 5)
				_img.set_pixel(side_x, y, HAIR_DARK if strand == 0 or y == 12 else HAIR_LIGHT if y in [6, 7] and strand > 2 else HAIR)
	for lock: Array in [[22, 5], [23, 4], [24, 4], [25, 3], [26, 3], [27, 2], [28, 2], [29, 1], [33, 1], [35, 2], [36, 2], [38, 3], [39, 4], [40, 4], [41, 5]]:
		for y in range(13, 13 + lock[1]):
			_img.set_pixel(lock[0], y, HAIR if lock[0] % 3 else HAIR_DARK)
	for tuft: Vector2i in [Vector2i(36, 2), Vector2i(37, 1), Vector2i(38, 2), Vector2i(37, 2)]:   # (one bit won't lie down)
		_img.set_pixel(tuft.x, tuft.y, INK if tuft.y == 1 or tuft.x != 37 else HAIR)
	# Nose, freckles, red cheeks.
	_face(29, 28, "s")
	_face(28, 32, "nsss")
	_face(21, 32, "rrrr")
	_face(21, 33, "rfrf")
	_face(23, 31, "f")
	var parts: Array = {
		"normal": [[21, 19, ".bbbbb."], [21, 20, "bb...b."], [21, 23, ".OOOOO."], [21, 24, "OWWWWWO"], [21, 25, "OWWEEWO"], [21, 26, "OWWEEWO"],
				[22, 27, "OOOOO"], [24, 36, "m......."], [25, 37, "mmmmmmm"], [26, 38, "WWWWWW"], [27, 39, "mmmmm"], [28, 40, "ssss"]],
		"surprised": [[21, 17, "..bbbb."], [21, 18, ".bb..b."], [21, 21, ".OOOOO."], [21, 22, "OWWWWWO"], [21, 23, "OWWEEWO"], [21, 24, "OWWEEWO"],
				[21, 25, "OWWEEWO"], [21, 26, "OWWWWWO"], [22, 27, "OOOOO"], [24, 35, "m......."], [25, 36, "mmmmmmm"], [25, 37, "mWWWWWW"],
				[26, 38, "mmmmmm"], [26, 39, "mmllll"], [27, 40, "mmmmm"], [29, 41, "sss"]],
		"worried": [[21, 21, "bb....."], [21, 20, "..bb..."], [21, 19, "....bbb"], [21, 23, ".OOOOO."], [21, 24, "OWWWWWO"], [21, 25, "OWWEEWO"],
				[21, 26, "OWWEEWO"], [22, 27, "OOOOO"], [28, 36, "mmmm"], [27, 37, "m"], [26, 38, "m"], [29, 39, "sss"]],
	}[mood]
	for part: Array in parts:
		_face(part[0], part[1], part[2])
	return _img
