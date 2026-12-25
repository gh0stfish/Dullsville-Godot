extends SceneTree
## Draws Officer Hayes: a young townsperson from character_builder.gd in the
## sheriff's office's shirt and tie, with a hat that's too big for him.
##   godot --headless --path . -s tools/draw_hayes.gd
## Makes assets/characters/hayes/: hayes (the walk sheet), hayes_actions,
## hayes_bare (the walk sheet without the hat) and hayes_hat (the hat, on the
## ground).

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
const PAINT := {"O": Color("1b1418"), "l": Color("b8935e"), "b": Color("93693f"), "d": Color("6e4b2f"), "B": Color("3a2a22")}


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
