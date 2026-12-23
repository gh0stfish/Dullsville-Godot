extends SceneTree
## Takes the two pictures the opening screen needs from the game itself:
##   photo    the shop at night, as a faded print (assets/ui/title/photo.png)
##   splash   the shut case file, for Godot to show while the game starts up
##            (assets/ui/title/splash.png)
##
##   godot --path . --resolution 1152x648 --script res://tools/title_pictures.gd -- photo
## then the same with splash. Let the editor (or --import) pick them up after.

const DIR := "res://assets/ui/title/"
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
# The photo: where Todd stands, how close the camera is, and which part of the
# picture is printed (at half the window's size).
const STAND := Vector3(-41.5, 0.25, 6.2)
const ZOOM := 14.0
const CROP := Rect2i(82, 0, 170, 132)


func _initialize() -> void:
	_run("splash" if "splash" in OS.get_cmdline_user_args() else "photo")


func _run(what: String) -> void:
	await process_frame
	if what == "splash":
		change_scene_to_file("res://scenes/main/title.tscn")
		await process_frame
		await process_frame
		current_scene.set_process(false)   # it stays shut
		current_scene._loading.visible = false
		var splash := await _half_size_picture()
		# (Quitting in the middle of loading the level prints errors.)
		while ResourceLoader.load_threaded_get_status(current_scene.first_level) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await process_frame
		splash.save_png(DIR + "splash.png")
	else:
		change_scene_to_file("res://scenes/exteriors/street.tscn")
		await create_timer(2.0).timeout
		var player := get_first_node_in_group("player")
		player.controls_enabled = false
		player.global_position = STAND
		root.get_camera_3d().size = ZOOM
		root.get_camera_3d().snap()
		await create_timer(0.4).timeout
		for layer in root.find_children("*", "CanvasLayer", true, false):
			layer.visible = false
		_print(await _half_size_picture()).save_png(DIR + "photo.png")
	print("took the ", what)
	quit()


func _half_size_picture() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	picture.resize(picture.get_width() / 2, picture.get_height() / 2, Image.INTERPOLATE_NEAREST)
	return picture


## An old print: brown shadows, cream lights, a little of the colour left, and a
## pale border that's deeper at the bottom.
func _print(picture: Image) -> Image:
	var photo := Image.create_empty(CROP.size.x + 10, CROP.size.y + 17, false, Image.FORMAT_RGB8)
	photo.fill(Color8(12, 12, 16))
	photo.fill_rect(Rect2i(1, 1, photo.get_width() - 2, photo.get_height() - 2), Color8(234, 226, 210))
	photo.fill_rect(Rect2i(4, 4, CROP.size.x + 2, CROP.size.y + 2), Color8(47, 30, 29))
	for y in CROP.size.y:
		for x in CROP.size.x:
			var c := picture.get_pixel(CROP.position.x + x, CROP.position.y + y)
			var light := pow(minf(1.0, (c.r * 0.35 + c.g * 0.45 + c.b * 0.2) * 1.24), 0.72)
			light = minf(1.0, floorf(light * 12.0 + (BAYER[(y & 3) * 4 + (x & 3)] + 0.5) / 16.0) / 12.0)
			photo.set_pixel(5 + x, 5 + y, Color8(30, 26, 34).lerp(Color8(238, 222, 190), light).lerp(c, 0.3))
	return photo
