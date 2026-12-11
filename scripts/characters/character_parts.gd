extends RefCounted
## NPC body parts, drawn as pixel art in "key colours".
##
## Every part (body, hair, beard, top, bottoms, shoes, glasses, hat, bag) is
## drawn with a fixed key colour per role and shade, never real colours. The
## builder (character_builder.gd) stacks the parts, outlines the result, then
## swaps each key for that NPC's colours. Because the beard and eyebrows use
## the HAIR keys, the belt uses the SHOES keys and so on, the colours that
## should match always do.
##
## Frames are 16x32 like Todd's: head rows 3-14, body 15-25, legs 26-31,
## feet on the bottom row. 3 builds per gender share one head, so hair,
## beards, glasses and hats fit every build.
##
## FRONT VIEW ONLY for now: the look is being signed off before the other
## seven directions are drawn.

enum Role { SKIN, HAIR, TOP, TOP2, BOTTOM, SHOES, ACCENT }
enum Gender { MALE, FEMALE }
enum Build { SLIM, AVERAGE, HEAVY }
enum Level { LIGHT, BASE, SHADE, DARK }

const W := 16
const H := 32
const OUTLINE := Color("1b1418")
const EYE := Color("140f12")

## Key colours: one hue per role, four brightnesses per hue (light to dark).
## Paint with these in LibreSprite to make new parts.
const ROLE_HUES: Array[float] = [30.0, 120.0, 220.0, 180.0, 280.0, 60.0, 0.0]
const LEVEL_VALUES: Array[float] = [1.0, 0.8, 0.6, 0.4]

## Letters used in the hand-drawn maps below. "O" outline, "E" eye, "." empty.
const LETTERS := {
	"k": [Role.SKIN, Level.LIGHT], "S": [Role.SKIN, Level.BASE],
	"s": [Role.SKIN, Level.SHADE], "n": [Role.SKIN, Level.DARK],
	"j": [Role.HAIR, Level.LIGHT], "h": [Role.HAIR, Level.BASE],
	"H": [Role.HAIR, Level.SHADE], "d": [Role.HAIR, Level.DARK],
	"q": [Role.ACCENT, Level.LIGHT], "a": [Role.ACCENT, Level.BASE],
	"A": [Role.ACCENT, Level.SHADE], "z": [Role.ACCENT, Level.DARK],
}

# Per gender, per build (slim, average, heavy): half-widths from the centre line.
const TORSO := [[3, 4, 5], [3, 4, 4]]
const ARM := [[3, 3, 3], [2, 2, 3]]
const LEG := [[4, 5, 5], [4, 4, 5]]
const HIP_EXTRA := [0, 1]
const ARM_END := [23, 22]   # last arm row (hands are the last two)

const HEAD := [
	[ # male, rows 3-14
		"....OOOOOOOO....",
		"...OSSSSSSSSO...",
		"..OSSSSSSSSSSO..",
		"..OkSSSSSSSSsO..",
		"..OkSSSSSSSSsO..",
		"..OSSSSSSSSSsO..",
		"..OSddSSSSddsO..",
		".OsSSESSSSESSsO.",
		".OsSSSSSSSSSSsO.",
		"..OSSSSnnSSSSO..",
		"..OsSSSSSSSSsO..",
		"...OssSSSSssO...",
	],
	[ # female, rows 3-14
		"....OOOOOOOO....",
		"...OSSSSSSSSO...",
		"..OSSSSSSSSSSO..",
		"..OkSSSSSSSSsO..",
		"..OkSSSSSSSSsO..",
		"..OSSSSSSSSSsO..",
		"..OSSdSSSSdSsO..",
		".OsSOESSSSEOSsO.",
		".OsSSSSSSSSSSsO.",
		"..OSSSSnnSSSSO..",
		"...OsSSSSSSsO...",
		"....OssSSssO....",
	],
]

## Hair styles: [first row, rows]. "." leaves whatever is underneath.
const HAIR := {
	"short": [2, [
		"....O.OO.O......",
		"...OhOhhOhOO....",
		"..OhhjhhhjhhhO..",
		"..OhHhhHhhHhhO..",
		"..OHh.Hhh..hHO..",
		"..OH........HO..",
	]],
	"buzz": [3, [
		"....OOOOOOOO....",
		"...OHhHhHhHhO...",
		"..OHhHhHhHhHhO..",
		"..OH........HO..",
	]],
	"side_part": [2, [
		".....OOOOOO.....",
		"...OOjjhhhhhOO..",
		"..OjjhhhhhhhhO..",
		"..OhhhhHHHhhhO..",
		"..OhhH.....hHO..",
		"..OH........HO..",
	]],
	"bald": [0, []],
	"long_m": [2, [
		".....OOOOOO.....",
		"...OOhhhhhhOO...",
		"..OhhjhhhhjhhO..",
		"..OhhhhhhhhhhO..",
		".OhhH......HhhO.",
		".OhH........HhO.",
		".OhO........OhO.",
		".OhO........OhO.",
		".OhO........OhO.",
		".OhO........OhO.",
		".OHO........OHO.",
		"..O..........O..",
	]],
	"long": [2, [
		".....OOOOOO.....",
		"...OOhhjjhhOO...",
		"..OhhjjhhhhhhO..",
		"..OhjhhhhhhhhO..",
		".OhhhH....HhhhO.",
		".OhhH......HhhO.",
		".OhH........HhO.",
		".OhH........HhO.",
		".OhH........HhO.",
		".OhH........HhO.",
		".OhH........HhO.",
		"OhhO........OhhO",
		"OhhO........OhhO",
		"OhhO........OhhO",
		"OHhO........OhHO",
		"OHHO........OHHO",
		".OO..........OO.",
	]],
	"bob": [2, [
		".....OOOOOO.....",
		"...OOhhjjhhOO...",
		"..OhhjjhhhhhhO..",
		"..OhjhhhhhhhhO..",
		".OhhhH....HhhhO.",
		".OhhH......HhhO.",
		".OhH........HhO.",
		".OhH........HhO.",
		".OhH........HhO.",
		".OhH........HhO.",
		".OhH........HhO.",
		".OHO........OHO.",
		"..O..........O..",
	]],
	"ponytail": [2, [
		".....OOOOOO.....",
		"...OOhhhhhhOO...",
		"..OhjjhhhhhhhO..",
		"..OhhhhhhhhhhO..",
		"..OhH......HhO..",
		"..OH........HO..",
	]],
	"bun": [0, [
		"......OOOO......",
		".....OhjhhO.....",
		"....OOOOOOOO....",
		"...OhhjhhhhhO...",
		"..OhjhhhhhhhhO..",
		"..OhhhhhhhhhhO..",
		"..OhH......HhO..",
		"..OH........HO..",
	]],
	"pixie": [2, [
		"....OOOOOOO.....",
		"...OhjhhhhhOO...",
		"..OhjhhhhhhhhO..",
		"..OhhhhhHHhhhO..",
		"..OhHH.....hHO..",
		"..OH........HO..",
	]],
}

const BEARD := {
	"full": [11, [
		"..OH........HO..",
		"..OHhddddddhHO..",
		"..OHhhhhhhhhHO..",
		"...OHhhhhhhHO...",
	]],
	"moustache": [12, [
		".....dddddd.....",
	]],
	"goatee": [12, [
		".....dddddd.....",
		"......dhhd......",
		"......OhhO......",
	]],
}

## Thin frames round each eye (a solid bar reads as sunglasses at this size).
const GLASSES := [9, ["....OOO..OOO....", "...O...OO...O..."]]

const HATS := {
	"cap": [2, [
		"....OOOOOOOO....",
		"...OaqaaaaaaO...",
		"..OaqaaaaaaaAO..",
		"..OzzzzzzzzzzO..",
		".OAAAAAAAAAAAAO.",
	]],
	"beanie": [1, [
		".......OO.......",
		"....OOOaaOOO....",
		"...OaqaaaaaaO...",
		"..OaqaaaaaaaAO..",
		"..OzAzAzAzAzAO..",
	]],
}

static var _decode := {}


## The key colour for a role and shade.
static func key(role: int, level: int) -> Color:
	var c := Color.from_hsv(ROLE_HUES[role] / 360.0, 1.0, LEVEL_VALUES[level])
	return Color8(c.r8, c.g8, c.b8)


## Which role and shade a key colour stands for; (-1, -1) for other colours.
static func decode(c: Color) -> Vector2i:
	if _decode.is_empty():
		for role in Role.size():
			for level in Level.size():
				_decode[key(role, level).to_rgba32()] = Vector2i(role, level)
	return _decode.get(c.to_rgba32(), Vector2i(-1, -1))


## Measurements for a gender and build.
static func dims(gender: int, build: int) -> Dictionary:
	return {
		"t": TORSO[gender][build], "a": ARM[gender][build], "leg": LEG[gender][build],
		"hips": TORSO[gender][build] + HIP_EXTRA[gender], "arm_end": ARM_END[gender],
	}


static func torso_hw(d: Dictionary, y: int) -> int:
	return d.hips if y >= 23 else d.t


static func leg_bottom(side: int, pose: Dictionary) -> int:
	return 31 - (1 if pose.get("lift", -1) == side else 0)


static func arm_end(d: Dictionary, pose: Dictionary) -> int:
	return d.arm_end - (2 if pose.get("reach", false) else 0)


# ---- parts -----------------------------------------------------------------

## Head, neck, torso, arms and legs, all skin. Clothes go on top.
static func draw_body(img: Image, gender: int, build: int, pose: Dictionary) -> void:
	var d := dims(gender, build)
	_stamp(img, HEAD[gender], 3)
	var last_arm := arm_end(d, pose)
	_torso_row(img, 15, d.t + 1, Role.SKIN, false)
	for y in range(16, 26):
		_torso_row(img, y, torso_hw(d, y), Role.SKIN, y <= last_arm)
	for y in range(16, last_arm + 1):
		_arm_row(img, y, d, Role.SKIN)
	if pose.get("reach", false):
		# Hands brought forward, in front of the body.
		for y in [last_arm + 1, last_arm + 2]:
			for x in [8 - d.t, 9 - d.t, 6 + d.t, 7 + d.t]:
				_put(img, x, y, Role.SKIN, Level.BASE)
	for side in 2:
		for y in range(26, leg_bottom(side, pose) + 1):
			_leg_row(img, y, d, side, Role.SKIN)


static func draw_top(img: Image, style: String, gender: int, build: int, pose: Dictionary) -> void:
	var d := dims(gender, build)
	var last_arm := arm_end(d, pose)
	var sleeve_end := last_arm - 2
	if style in ["tshirt", "polo", "blouse"]:
		sleeve_end = mini(18, last_arm)
	elif style == "dress":
		sleeve_end = mini(17, last_arm)
	var hem := 24
	# Shoulders, leaving the neck open.
	_torso_row(img, 15, d.t + 1, Role.TOP, false, Vector2i(6, 9))
	for y in range(16, hem + 1):
		_torso_row(img, y, torso_hw(d, y), Role.TOP, y <= last_arm)
	for y in range(16, sleeve_end + 1):
		_arm_row(img, y, d, Role.TOP)

	match style:
		"polo":
			for x in [5, 10]:
				_put(img, x, 15, Role.TOP2, Level.LIGHT)
			for x in range(6, 10):
				_put(img, x, 16, Role.TOP2, Level.BASE)
			_put(img, 7, 17, Role.TOP, Level.DARK)
			_put(img, 8, 17, Role.TOP, Level.DARK)
		"shirt_tie":
			for x in [6, 9]:
				_put(img, x, 15, Role.TOP, Level.LIGHT)
			for y in range(15, 22):
				_put(img, 7, y, Role.ACCENT, Level.BASE if y > 15 else Level.DARK)
				_put(img, 8, y, Role.ACCENT, Level.SHADE if y > 15 else Level.DARK)
		"jacket", "coat":
			for y in range(15, hem + 1):
				for x in range(6, 10):
					_put(img, x, y, Role.TOP2, Level.LIGHT if x == 6 else Level.BASE)
			for y in range(15, 20):
				_put(img, 5, y, Role.TOP, Level.DARK)
				_put(img, 10, y, Role.TOP, Level.DARK)
		"hoodie":
			for x in range(4, 12):
				_put(img, x, 15, Role.TOP, Level.LIGHT if x < 8 else Level.BASE)
			for y in [16, 17, 18]:
				_put(img, 6, y, Role.TOP2, Level.BASE)
				_put(img, 9, y, Role.TOP2, Level.BASE)
			for x in range(5, 11):
				_put(img, x, 21, Role.TOP, Level.SHADE)
		"sweater":
			for x in range(8 - d.t + 1, 8 + d.t - 1):
				_put(img, x, hem, Role.TOP, Level.DARK if x % 2 == 0 else Level.SHADE)
		"blouse":
			_put(img, 7, 16, Role.TOP2, Level.BASE)
			_put(img, 8, 16, Role.TOP2, Level.BASE)

	if style == "coat":
		# Long coat over the trousers, flaring slightly, split up the middle.
		for y in range(25, 29):
			var hw := torso_hw(d, y) + (1 if y >= 27 else 0)
			_torso_row(img, y, hw, Role.TOP, false)
			_put(img, 7, y, Role.TOP, Level.DARK)
	elif style == "dress":
		for y in range(25, 29):
			_torso_row(img, y, torso_hw(d, y) + (y - 23) / 2, Role.TOP, false)


static func draw_bottom(img: Image, style: String, gender: int, build: int, pose: Dictionary) -> void:
	var d := dims(gender, build)
	match style:
		"trousers", "shorts":
			for y in [24, 25]:
				_torso_row(img, y, torso_hw(d, y), Role.BOTTOM, false)
			# Belt matches the shoes.
			for x in range(8 - torso_hw(d, 24) + 1, 8 + torso_hw(d, 24) - 1):
				_put(img, x, 24, Role.SHOES, Level.DARK)
			for side in 2:
				var last := leg_bottom(side, pose) - 2 if style == "trousers" else 27
				for y in range(26, last + 1):
					_leg_row(img, y, d, side, Role.BOTTOM)
		"skirt", "long_skirt":
			var last := 27 if style == "skirt" else 30
			for y in range(23, last + 1):
				_torso_row(img, y, torso_hw(d, y) + (y - 23) / 2, Role.BOTTOM, false)
			for y in range(24, last + 1, 2):
				_put(img, 7, y, Role.BOTTOM, Level.SHADE)


static func draw_shoes(img: Image, style: String, gender: int, build: int, pose: Dictionary) -> void:
	var d := dims(gender, build)
	for side in 2:
		var bottom := leg_bottom(side, pose)
		var top := bottom - (3 if style == "boots" else 2)
		for y in range(top, bottom + 1):
			for i in range(d.leg + 1):   # a pixel wider than the leg
				var x: int = (7 - d.leg + i) if side == 0 else (8 + d.leg - i)
				if i == d.leg:
					_put_fixed(img, x, y, OUTLINE)
				elif style == "sneakers" and y == bottom - 1:
					_put(img, x, y, Role.SHOES, Level.LIGHT)
				else:
					_put(img, x, y, Role.SHOES, Level.LIGHT if i == 1 and y == top else Level.BASE)


static func draw_hair(img: Image, style: String) -> void:
	var h: Array = HAIR.get(style, [0, []])
	_stamp(img, h[1], h[0])


static func draw_beard(img: Image, style: String) -> void:
	if BEARD.has(style):
		_stamp(img, BEARD[style][1], BEARD[style][0])


static func draw_glasses(img: Image) -> void:
	_stamp(img, GLASSES[1], GLASSES[0])


static func draw_hat(img: Image, style: String) -> void:
	if HATS.has(style):
		_stamp(img, HATS[style][1], HATS[style][0])


## A strap across the chest and a bag on the right hip.
static func draw_bag(img: Image, gender: int, build: int, _pose: Dictionary) -> void:
	var d := dims(gender, build)
	var x: int = 8 - d.t + 1
	for y in range(16, 23):
		_put(img, x, y, Role.ACCENT, Level.DARK)
		x += 1
	for y in range(21, 25):
		for bx in range(7 + d.t - 2, 7 + d.t + 2):
			var level := Level.LIGHT if y == 21 else (Level.SHADE if bx == 7 + d.t + 1 else Level.BASE)
			_put(img, bx, y, Role.ACCENT, level)


## Turns every pixel on the edge of the figure into outline, like Todd's.
static func outline(img: Image) -> void:
	var src := img.duplicate() as Image
	for y in H:
		for x in W:
			if src.get_pixel(x, y).a < 0.5:
				continue
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = Vector2i(x, y) + o
				if n.x < 0 or n.y < 0 or n.x >= W or n.y >= H or src.get_pixelv(n).a < 0.5:
					img.set_pixel(x, y, OUTLINE)
					break


## Checks every hand-drawn map is 16 pixels wide. Returns the problems found.
static func check_maps() -> PackedStringArray:
	var problems := PackedStringArray()
	var groups := {"head": {"m": [3, HEAD[0]], "f": [3, HEAD[1]]}, "hair": HAIR, "beard": BEARD, "hat": HATS,
			"glasses": {"glasses": GLASSES}}
	for group in groups:
		for name in groups[group]:
			var rows: Array = groups[group][name][1]
			for i in rows.size():
				if (rows[i] as String).length() != W:
					problems.append("%s %s row %d is %d wide" % [group, name, i, (rows[i] as String).length()])
	return problems


# ---- drawing helpers ---------------------------------------------------------

static func _put(img: Image, x: int, y: int, role: int, level: int) -> void:
	if x >= 0 and y >= 0 and x < W and y < H:
		img.set_pixel(x, y, key(role, level))


static func _put_fixed(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < W and y < H:
		img.set_pixel(x, y, c)


static func _stamp(img: Image, rows: Array, top: int) -> void:
	for i in rows.size():
		var row: String = rows[i]
		for x in row.length():
			var ch := row[x]
			if ch == ".":
				continue
			elif ch == "O":
				_put_fixed(img, x, top + i, OUTLINE)
			elif ch == "E":
				_put_fixed(img, x, top + i, EYE)
			elif LETTERS.has(ch):
				_put(img, x, top + i, LETTERS[ch][0], LETTERS[ch][1])


## One row of torso, centred. Next to the arms the edge is a dark crease;
## otherwise lit from the left and shaded on the right.
static func _torso_row(img: Image, y: int, hw: int, role: int, with_arms: bool,
		skip := Vector2i(99, -99)) -> void:
	var x0 := 8 - hw
	var x1 := 7 + hw
	for x in range(x0, x1 + 1):
		if x >= skip.x and x <= skip.y:
			continue
		var level := Level.BASE
		if with_arms and (x == x0 or x == x1):
			level = Level.DARK
		elif x == x0 + 1:
			level = Level.LIGHT
		elif x >= x1 - 1:
			level = Level.SHADE
		_put(img, x, y, role, level)


static func _arm_row(img: Image, y: int, d: Dictionary, role: int) -> void:
	for side in 2:
		for i in d.a:   # i = 0 is the outer edge
			var x: int = (8 - d.t - d.a + i) if side == 0 else (7 + d.t + d.a - i)
			_put(img, x, y, role, Level.BASE if i == d.a - 1 else Level.SHADE)


static func _leg_row(img: Image, y: int, d: Dictionary, side: int, role: int) -> void:
	for i in d.leg:   # i = 0 is the outer edge
		var x: int = (8 - d.leg + i) if side == 0 else (7 + d.leg - i)
		if i == d.leg - 1:
			_put_fixed(img, x, y, OUTLINE)   # the line between the legs
		elif i == d.leg - 2:
			_put(img, x, y, role, Level.SHADE)
		else:
			_put(img, x, y, role, Level.BASE)
