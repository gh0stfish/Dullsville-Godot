extends RefCounted
## Colours for NPCs, and random outfits whose colours go together.
##
## A "recipe" is a Dictionary describing one character: body, parts and
## colours. character_builder.gd turns a recipe into a sprite sheet.
## random_recipe() makes passers-by; named characters can use a fixed recipe
## (or a fixed seed) so they always look the same.
##
## Matching rules:
##   - beard and eyebrows use the hair colour (the parts are drawn that way);
##   - the belt uses the shoe colour;
##   - trousers and skirts are mostly neutral and must differ clearly in
##     brightness from the top;
##   - the accent (tie, cap, bag) is picked away from the top's hue so it shows;
##   - the undershirt/collar is a light neutral, or a dark one under a light top;
##   - dyed and grey hair are uncommon.

const Parts := preload("res://scripts/characters/character_parts.gd")

const SKIN_TONES: Array[Color] = [
	Color("f4ceac"), Color("e4b28c"), Color("d8a27c"), Color("ba805a"), Color("926040"), Color("68422e"),
]
const HAIR_NATURAL: Array[Color] = [
	Color("221c1e"), Color("3a281e"), Color("63422a"), Color("84422a"), Color("c4a060"), Color("9c7c4e"),
]
const HAIR_GREY: Array[Color] = [Color("969294"), Color("d6d2cc")]
const HAIR_DYED: Array[Color] = [Color("805496"), Color("b04046"), Color("40808c")]

## Muted small-town clothes.
const NEUTRALS: Array[Color] = [
	Color("2e3a5a"), Color("3a3944"), Color("252128"), Color("46608c"), Color("b09a70"),
	Color("74543a"), Color("e2d6be"), Color("807e84"), Color("e8e4dc"), Color("646a40"),
]
const COLOURS: Array[Color] = [
	Color("803038"), Color("a85434"), Color("c8a040"), Color("346044"), Color("36787a"),
	Color("6ea0c8"), Color("60406e"), Color("c48c96"), Color("b03e3a"), Color("d0783c"),
]
const LIGHT_NEUTRALS: Array[Color] = [Color("e8e4dc"), Color("e2d6be"), Color("b8b5b9")]
const DARK_NEUTRALS: Array[Color] = [Color("2e3a5a"), Color("3a3944"), Color("252128")]
const SHOE_DARK: Array[Color] = [Color("252128"), Color("4a3226"), Color("3a3944"), Color("5c3a28")]
const SHOE_LIGHT: Array[Color] = [Color("e8e4dc"), Color("b8b5b9"), Color("6ea0c8")]

const HAIR_STYLES := [
	["short", "buzz", "side_part", "long", "curly", "receding", "bald"],
	["long", "bob", "ponytail", "bun", "pixie", "curly", "braid"],
]
const BEARDS: Array[String] = ["full", "moustache", "goatee", "stubble"]
const TOPS := [
	["tshirt", "longsleeve", "shirt_tie", "polo", "sweater", "hoodie", "jacket", "coat", "vest", "cardigan"],
	["tshirt", "longsleeve", "polo", "sweater", "hoodie", "jacket", "coat", "vest", "cardigan", "blouse", "dress"],
]
const BOTTOMS := [["trousers", "trousers", "trousers", "shorts"], ["trousers", "trousers", "skirt", "long_skirt"]]
const HATS: Array[String] = ["cap", "beanie", "flat_cap"]
## People you can tell apart at a glance, because some lines only suit them
## (npc.gd `traits`): outfit pieces laid over a random recipe.
##   headphones  over-ear headphones, for "Back to the music."
##   jogger      t-shirt, shorts and trainers, moving fast
##   delivery    a courier's cap, jacket and shoulder bag in matching colours
const LOOKS := {
	"headphones": {"hat": "headphones"},
	"jogger": {"hat": "", "top": "tshirt", "bottom": "shorts", "shoes": "sneakers", "bag": false, "glasses": ""},
	"delivery": {"hat": "cap", "top": "jacket", "bottom": "trousers", "bag": true},
}
const HEADPHONE_COLOURS: Array[Color] = [Color("e8e4dc"), Color("b03e3a"), Color("6ea0c8"), Color("c8a040")]
## Glasses are uncommon; sunglasses rarer still.
const GLASSES: Array[String] = ["glasses", "glasses", "glasses", "sunglasses"]


## A random character. Pass -1 to let gender or build be random too.
static func random_recipe(rng: RandomNumberGenerator, gender := -1, build := -1) -> Dictionary:
	var r := {}
	r.gender = gender if gender >= 0 else rng.randi() % 2
	r.build = build if build >= 0 else rng.randi() % 3
	r.skin = _pick(rng, SKIN_TONES)

	var roll := rng.randf()
	if roll < 0.12:
		r.hair_colour = _pick(rng, HAIR_GREY)
	elif roll < 0.17:
		r.hair_colour = _pick(rng, HAIR_DYED)
	else:
		r.hair_colour = _pick(rng, HAIR_NATURAL)
	r.hair = _pick(rng, HAIR_STYLES[r.gender])
	r.beard = _pick(rng, BEARDS) if r.gender == Parts.Gender.MALE and rng.randf() < 0.35 else ""

	r.top = _pick(rng, TOPS[r.gender])
	r.top_colour = _pick(rng, COLOURS) if rng.randf() < 0.55 else _pick(rng, NEUTRALS)
	r.top2_colour = _pick(rng, DARK_NEUTRALS) if _lum(r.top_colour) > 0.7 else _pick(rng, LIGHT_NEUTRALS)

	r.bottom = "" if r.top == "dress" else _pick(rng, BOTTOMS[r.gender])
	r.bottom_colour = _pick(rng, NEUTRALS)
	for i in 12:
		var candidate: Color = _pick(rng, NEUTRALS) if rng.randf() < 0.8 else _pick(rng, COLOURS)
		if absf(_lum(candidate) - _lum(r.top_colour)) >= 0.15 and not candidate.is_equal_approx(r.top_colour):
			r.bottom_colour = candidate
			break

	if rng.randf() < 0.25:
		r.shoes = "sneakers"
		r.shoes_colour = _pick(rng, SHOE_LIGHT)
	else:
		r.shoes = "boots" if rng.randf() < 0.3 else "shoes"
		r.shoes_colour = _pick(rng, SHOE_DARK)

	r.accent_colour = _accent_for(rng, r.top_colour)
	r.glasses = _pick(rng, GLASSES) if rng.randf() < 0.2 else ""
	r.hat = _pick(rng, HATS) if rng.randf() < 0.12 else ""
	r.bag = rng.randf() < 0.15
	return r


## The outfit pieces for one of LOOKS, ready for npc.gd `outfit_overrides`.
static func look(kind: String, rng: RandomNumberGenerator) -> Dictionary:
	var r: Dictionary = LOOKS[kind].duplicate()
	match kind:
		"headphones":
			r.accent_colour = _pick(rng, HEADPHONE_COLOURS)
		"delivery":
			r.top_colour = Color("2e3a5a")
			r.accent_colour = Color("d0783c")
	return r


## The 4-shade ramps (light, base, shade, dark) for every role of a recipe.
static func ramps_for(r: Dictionary) -> Dictionary:
	return {
		Parts.Role.SKIN: ramp(r.skin),
		Parts.Role.HAIR: ramp(r.hair_colour),
		Parts.Role.TOP: ramp(r.top_colour),
		Parts.Role.TOP2: ramp(r.top2_colour),
		Parts.Role.BOTTOM: ramp(r.bottom_colour),
		Parts.Role.SHOES: ramp(r.shoes_colour),
		Parts.Role.ACCENT: ramp(r.accent_colour),
	}


## Light, base, shade and dark versions of a colour, pixel-art style:
## highlights lean warm, shadows lean cool and get more saturated.
static func ramp(base: Color) -> Array[Color]:
	var light := Color.from_hsv(_lean_hue(base.h, 0.14, 0.03), base.s * 0.8,
			minf(base.v * 1.15 + 0.05, 1.0))
	var shade := Color.from_hsv(_lean_hue(base.h, 0.72, 0.04), minf(base.s * 1.1 + 0.05, 1.0), base.v * 0.78)
	var dark := Color.from_hsv(_lean_hue(base.h, 0.72, 0.07), minf(base.s * 1.15 + 0.1, 1.0), base.v * 0.56)
	return [light, base, shade, dark]


## A short text that is the same for identical recipes (for caching).
static func recipe_key(r: Dictionary) -> String:
	var keys := r.keys()
	keys.sort()
	var parts := PackedStringArray()
	for k in keys:
		var v = r[k]
		parts.append("%s=%s" % [k, v.to_html() if v is Color else str(v)])
	return ";".join(parts)


static func _accent_for(rng: RandomNumberGenerator, top: Color) -> Color:
	var options: Array[Color] = []
	for c in COLOURS:
		var hue_gap := absf(wrapf(c.h - top.h, -0.5, 0.5))
		if top.s < 0.2 or hue_gap >= 0.2:
			options.append(c)
	return _pick(rng, options if not options.is_empty() else COLOURS)


static func _lean_hue(h: float, target: float, amount: float) -> float:
	var d := wrapf(target - h, -0.5, 0.5)
	return wrapf(h + clampf(d, -amount, amount), 0.0, 1.0)


static func _lum(c: Color) -> float:
	return c.get_luminance()


static func _pick(rng: RandomNumberGenerator, list: Array) -> Variant:
	return list[rng.randi() % list.size()]
