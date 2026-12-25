extends SceneTree
## Makes the town map Todd buys (assets/ui/map/town_map.png) out of the user's
## painted map, at the size the UI's pixels are.
##   godot --headless --path . -s tools/town_map_picture.gd -- <dullsville_town_map.webp>

func _initialize() -> void:
	var picture := Image.load_from_file(OS.get_cmdline_user_args()[0])
	picture.convert(Image.FORMAT_RGB8)
	picture.resize(836, 470, Image.INTERPOLATE_LANCZOS)
	picture.save_png("res://assets/ui/map/town_map.png")
	quit()
