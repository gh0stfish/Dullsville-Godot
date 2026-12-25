extends "res://scripts/story/story_part.gd"
## Chapter 1, mission 4: a young officer on his way past. He walks by, stops,
## looks again, and it's really him. His hat falls off, he grabs it, and he's
## gone, into the sheriff's office. Todd can walk about all the while.
##
## (He's Officer Hayes. Todd doesn't know that yet, so nothing says so.)

const NPC := preload("res://scenes/npc/npc.tscn")
const DIR := "res://assets/characters/hayes/"
## Between the station and the motel: where Todd has to be for it (x, z).
const ON_THE_WAY := Rect2(-34.0, 36.0, 70.0, 47.0)
## Where he might come from: the furthest one that's out of sight, but not too far.
const COMES_FROM := [Vector3(-5.6, 0.2, 43), Vector3(-5.6, 0.2, 60), Vector3(-5.6, 0.2, 85), Vector3(-25, 0.2, 70),
		Vector3(-25, 0.2, 50), Vector3(9, 0.2, 43), Vector3(9, 0.2, 62), Vector3(-28, 0.2, 43), Vector3(34, 0.2, 42)]
const DOOR := Vector3(-51.5, 0.2, 50.2)
const WALKS := 1.9
const RUNS := 5.4
const PAST_HIM := 3.2     # metres, before it sinks in

var _hayes: CharacterBody3D
var _hat: Sprite3D
var _worn: Texture2D = load(DIR + "hayes.png")
var _bare: Texture2D = load(DIR + "hayes_bare.png")
var _moves: Texture2D = load(DIR + "hayes_actions.png")


## Runs by itself, next to the story.
func start() -> void:
	_put_in_door()
	if flags.has("hayes_ran"):
		return
	while not (ON_THE_WAY.has_point(Vector2(player.global_position.x, player.global_position.z)) and player.controls_enabled):
		await _tick()
	_come_along()
	await _walk_past()
	await _look_again()
	await _drop_the_hat()
	await _run_off()


## The sheriff's office. He's holding it shut.
func _put_in_door() -> void:
	var door := Interactable.new()
	door.prompt = "Try the door"
	door.kind = "door"
	door.reach = 1.6
	door.lines_key = "sheriff_door"
	add_child(door)
	door.global_position = DOOR


func _come_along() -> void:
	var from: Vector3 = COMES_FROM[0]
	var best := INF
	var camera := get_viewport().get_camera_3d()
	var picture := get_viewport().get_visible_rect().grow(20.0)
	for spot: Vector3 in COMES_FROM:
		var away := spot.distance_to(player.global_position)
		if away < best and away > 10.0 and not picture.has_point(camera.unproject_position(spot + Vector3.UP)):
			best = away
			from = spot
	_hayes = NPC.instantiate()
	_hayes.role = "Idle"
	_hayes.walk_speed = WALKS
	_hayes.floor_max_angle = deg_to_rad(70.0)   # kerbs
	_hayes.floor_snap_length = 0.25
	_hayes.position = from
	level.add_child(_hayes)
	_wear(true)


func _wear(hat: bool) -> void:
	_hayes.get_node("Sprite").set_sheet(_worn if hat else _bare, _moves if hat else null)


## Straight for him, to pass by his shoulder, and a few steps on.
func _walk_past() -> void:
	var gone := 0.0
	var way := Vector3.ZERO
	while true:
		var to_him := player.global_position - _hayes.global_position
		to_him.y = 0.0
		if way == Vector3.ZERO or to_him.length() > 3.0 and to_him.dot(way) > 0.0:
			way = to_him.normalized()
			var side := way.cross(Vector3.UP) * 1.2
			_hayes.walk_to(player.global_position + side + way * 8.0)
		elif to_him.dot(way) < 0.0:
			gone = to_him.length()
			if gone > PAST_HIM:
				break
		elif not _hayes.is_walking():
			_hayes.walk_to(_hayes.global_position + way * 8.0)
		await _tick()
	_hayes.stop()


func _look_at_him() -> void:
	_hayes.face(player.global_position - _hayes.global_position)


func _look_again() -> void:
	var on: Vector3 = _hayes.facing
	await _wait(0.45)
	_look_at_him()
	await _wait(0.8)
	_hayes.face(on)      # no. It can't be.
	await _wait(0.7)
	_look_at_him()
	await _wait(0.55)


func _drop_the_hat() -> void:
	_wear(false)
	_hat = Sprite3D.new()
	_hat.texture = load(DIR + "hayes_hat.png")
	_hat.pixel_size = 1.0 / 16.0
	_hat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_hat.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	level.add_child(_hat)
	var head: Vector3 = _hayes.global_position + Vector3.UP * 2.0
	var back: Vector3 = -_hayes.facing
	var ground: Vector3 = _hayes.global_position + back * 0.9 + Vector3.UP * 0.2
	_hat.global_position = head
	var fall := create_tween()
	fall.tween_property(_hat, "global_position", head + back * 0.35 + Vector3.UP * 0.35, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	fall.tween_property(_hat, "global_position", ground, 0.34).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	fall.tween_callback(Sound.play_at.bind("box_pickup", ground, 0.4))
	fall.tween_property(_hat, "global_position", ground + back * 0.15 + Vector3.UP * 0.18, 0.1)
	fall.tween_property(_hat, "global_position", ground + back * 0.25, 0.1)
	await fall.finished
	await _wait(0.75)
	_hayes.face(back)
	_hayes.walk_speed = 3.0
	var there: Vector3 = _hat.global_position - back * 0.45
	there.y = 0.0
	_hayes.walk_to(there)
	await _wait(0.35)
	_hayes.stop()
	_hayes.is_interacting = true
	await _wait(0.4)
	_hat.queue_free()
	_hayes.is_interacting = false
	_wear(true)
	_look_at_him()
	await _wait(0.35)


func _run_off() -> void:
	_hayes.walk_speed = RUNS
	_hayes.get_node("Sprite").walk_fps = 16.0
	_say_it.call_deferred()
	# Not through the buildings.
	var at := _hayes.global_position
	var route: Array[Vector3] = [Vector3(-51.5, 0.2, 47.0), DOOR]
	if at.x < -14.0:
		if at.z > 50.0:
			route = [Vector3(-25.3, 0.2, maxf(at.z, 70.0)), Vector3(-25.3, 0.2, 49.6), Vector3(-51.5, 0.2, 49.6), DOOR]
	elif at.z > 47.0:
		route.push_front(Vector3(-9.0, 0.2, 46.0))
	for corner in route:
		await _walk(_hayes, corner)
	Sound.play_at("door_open", DOOR)
	_hayes.fade_away(0.25)
	await _wait(0.45)
	Sound.play_at("door_close", DOOR)
	set_flag("hayes_ran")


func _say_it() -> void:
	await _wait(1.3)
	while _ui.busy or not player.controls_enabled:
		await _tick()
	_ui.dims_scene = false   # (he can walk on: nothing's locked)
	await _say(_lines.friendly_town)
	_ui.close()
	_ui.dims_scene = true
