extends Sprite3D
## A street pigeon: stands about, bobs its head, pecks, walks a few steps.
## When someone comes close (Todd or anyone in "passersby") it flies off,
## and comes back to land somewhere nearby a while later.
##
## Art: pigeon.png (6 frames of 10x9, facing left: idle, idle bob, peck,
## peck, walk, walk) and pigeon_flying.png (2 frames of 14x9). The node's
## origin is its feet.

const SIT := preload("res://assets/environment/street_details/props/pigeon.png")
const FLY := preload("res://assets/environment/street_details/props/pigeon_flying.png")

## How close someone can get before it flies (metres).
@export var nervous_distance := 2.2
## Where it may land again: a box (x and z ranges) on the pavement.
@export var area := AABB(Vector3(-38, 0.2, 4.6), Vector3(76, 0, 2.2))

enum State { IDLE, PECK, WALK, FLY, AWAY }

var _state := State.IDLE
var _timer := 0.0
var _time := 0.0
var _walk_dir := Vector3.ZERO
var _fly_dir := Vector3.ZERO
var _home := Vector3.ZERO


func _ready() -> void:
	pixel_size = 1.0 / 16.0
	billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	shaded = true
	_sit()
	_timer = randf_range(0.5, 2.5)


func _process(delta: float) -> void:
	_time += delta
	_timer -= delta
	var cam := get_viewport().get_camera_3d()
	if cam:   # stretch like the characters, so a pixel is a pixel
		var down := cam.global_basis.z.y
		scale = Vector3(1.0, 1.0 / sqrt(maxf(1.0 - down * down, 0.01)), 1.0)
	match _state:
		State.IDLE:
			frame = int(_time * 2.0) % 2
			if _someone_close():
				_fly_off()
			elif _timer <= 0.0:
				_next()
		State.PECK:
			frame = 2 + int(_time * 5.0) % 2
			if _someone_close():
				_fly_off()
			elif _timer <= 0.0:
				_next()
		State.WALK:
			frame = 4 + int(_time * 6.0) % 2
			global_position += _walk_dir * 0.35 * delta
			if _someone_close():
				_fly_off()
			elif _timer <= 0.0:
				_next()
		State.FLY:
			frame = int(_time * 10.0) % 2
			global_position += _fly_dir * 5.0 * delta
			if _timer <= 0.0:
				_state = State.AWAY
				visible = false
				_timer = randf_range(15.0, 35.0)
		State.AWAY:
			if _timer <= 0.0:
				_land()


func _next() -> void:
	var roll := randf()
	if roll < 0.35:
		_state = State.IDLE
		_timer = randf_range(1.0, 3.0)
	elif roll < 0.7:
		_state = State.PECK
		_timer = randf_range(0.8, 2.0)
	else:
		_state = State.WALK
		_timer = randf_range(0.6, 1.6)
		_walk_dir = Vector3(randf_range(-1, 1), 0, randf_range(-0.4, 0.4)).normalized()
		_face(_walk_dir)


func _someone_close() -> bool:
	var people: Array = get_tree().get_nodes_in_group("passersby")
	var todd := get_tree().get_first_node_in_group("player")
	if todd:
		people.append(todd)
	for p in people:
		if is_instance_valid(p) and (p as Node3D).global_position.distance_to(global_position) < nervous_distance:
			return true
	return false


func _fly_off() -> void:
	_state = State.FLY
	texture = FLY
	hframes = 2
	frame = 0
	offset = Vector2(0, FLY.get_height() / 2.0)
	_fly_dir = Vector3(randf_range(-1, 1), randf_range(0.8, 1.2), randf_range(-0.2, 0.6)).normalized()
	_face(_fly_dir)
	_timer = 2.5


func _land() -> void:
	global_position = Vector3(randf_range(area.position.x, area.end.x), area.position.y,
			randf_range(area.position.z, area.end.z))
	if _someone_close():
		_timer = 5.0   # try again later
		return
	visible = true
	_sit()
	_next()


func _sit() -> void:
	_state = State.IDLE
	texture = SIT
	hframes = 6
	frame = 0
	offset = Vector2(0, SIT.get_height() / 2.0)


## The art faces left on screen; flip it to face right.
func _face(direction: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		flip_h = direction.dot(cam.global_basis.x) > 0.0
