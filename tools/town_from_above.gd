extends SceneTree
## Makes the picture the little map in the corner shows (town_hud.gd): the town
## straight from above, north up, 2 pixels to a metre.
##   godot --path . -s tools/town_from_above.gd      (it needs a window)

const OUT := "res://assets/ui/map/town_from_above.png"
## The same numbers are in town_hud.gd.
const MIDDLE := Vector2(-8.0, -8.0)
const SIZE := Vector2(512.0, 320.0)


func _initialize() -> void:
	_make.call_deferred()


func _make() -> void:
	var view := SubViewport.new()
	view.size = SIZE * 2.0
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var town: Node3D = load("res://scenes/exteriors/town.tscn").instantiate()
	town.set_script(null)
	town.get_node("town_trees3d").visible = false   # they'd hide the streets
	view.add_child(town)
	var light := WorldEnvironment.new()
	light.environment = Environment.new()
	light.environment.background_mode = Environment.BG_COLOR
	light.environment.background_color = Color("40543c")
	light.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	light.environment.ambient_light_color = Color.WHITE
	view.add_child(light)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = SIZE.y
	camera.far = 400.0
	camera.position = Vector3(MIDDLE.x, 200.0, MIDDLE.y)
	camera.rotation = Vector3(-PI / 2.0, PI, 0.0)
	view.add_child(camera)
	camera.make_current()
	for i in 10:
		await process_frame
	var picture := view.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	picture.save_png(OUT)
	quit()
