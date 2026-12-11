extends RefCounted
## Colours from the Dullsville palette (assets/palette/dullsville.hex in the old
## Phaser repo), shared by the store prop scripts so every prop stays on palette.
## Load it with: const Palette := preload("res://scripts/props/store_palette.gd")

const WHITE := Color("f2f0e5")
const LIGHT_GREY := Color("b8b5b9")
const GREY := Color("868188")
const DARK_GREY := Color("646365")
const CHARCOAL := Color("45444f")
const BLACK := Color("212123")
const NAVY := Color("43436a")
const BLUE := Color("4b80ca")
const CYAN := Color("68c2d3")
const MINT := Color("a2dcc7")
const YELLOW := Color("ede19e")
const ORANGE := Color("d3a068")
const RED := Color("b45252")
const PLUM := Color("6a536e")
const BROWN := Color("80493a")
const TAN := Color("a77b5b")
const CREAM := Color("e5ceb4")
const LIME := Color("c2d368")
const GREEN := Color("8ab060")
const TEAL := Color("567b79")
const OLIVE := Color("7b7243")
const PINK := Color("edc8c4")
const MAGENTA := Color("cf8acb")

# Product colours, one list per kind of stock.
const CEREAL_COLOURS: Array[Color] = [RED, YELLOW, ORANGE, BLUE, GREEN, MAGENTA, TAN]
const SNACK_COLOURS: Array[Color] = [RED, ORANGE, YELLOW, PLUM, GREEN, CYAN, NAVY]
const CAN_COLOURS: Array[Color] = [RED, LIGHT_GREY, LIME, OLIVE, BLUE, WHITE]
const BOTTLE_COLOURS: Array[Color] = [CYAN, MINT, PINK, BLUE, WHITE, BROWN, TEAL]
const MAGAZINE_COLOURS: Array[Color] = [RED, YELLOW, CYAN, MAGENTA, WHITE, BLUE, LIME]
const DRINK_COLOURS: Array[Color] = [RED, ORANGE, LIME, CYAN, BLUE, YELLOW, PINK]


## A plain, matte material in one colour.
static func flat(color: Color, roughness := 0.85) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material


## A material that glows (fridge lights, screens, signs).
static func glowing(color: Color, energy := 1.0) -> StandardMaterial3D:
	var material := flat(color)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material


## See-through glass.
static func glass(tint := Color(0.64, 0.86, 0.78, 0.18)) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = tint
	material.roughness = 0.05
	return material


## For MultiMesh products: each instance supplies its own colour.
static func per_instance_colour() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true   # palette colours are sRGB, like albedo_color
	material.roughness = 0.8
	return material
