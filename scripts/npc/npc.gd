extends CharacterBody3D
## A townsperson: builds its look from the character parts, walks with the
## navigation mesh, and is driven by a "brain" picked with `role`:
##   Wander   strolls around where it was placed
##   Shopper  browses shelves, queues at the till, pays, leaves (shopper_brain.gd)
##   Browsing a shopper who only looks round, until the story says otherwise
##   Cashier  works the till (cashier_brain.gd)
##   Passerby walks down the street and is gone (passerby_brain.gd)
##   Idle     stands still (story scripts can drive it with walk_to / face)
##
## Look: `look_seed` 0 = a new random person every run; any other number
## always gives the same person. `gender` / `build` -1 = random.
## `outfit_overrides` replaces parts of the random recipe, e.g. a uniform:
##   {"top": "polo", "top_colour": Color(...)}
##
## Exposes `facing`, `is_moving` and `is_interacting`, which
## character_sprite.gd uses to pick the frame.
##
## Todd in the way: the NPC notices him a couple of metres off and curves
## round whichever side has room (see "steering round Todd"). With no room on
## either side it waits for him to move, and if that takes too long, squeezes
## past. It never pushes.

signal arrived
signal blocked

const Palette := preload("res://scripts/characters/character_palette.gd")
const Builder := preload("res://scripts/characters/character_builder.gd")
const Interactable := preload("res://scripts/systems/interactable.gd")
const BRAINS := {
	"Wander": preload("res://scripts/npc/brains/wander_brain.gd"),
	"Shopper": preload("res://scripts/npc/brains/shopper_brain.gd"),
	"Browsing": preload("res://scripts/npc/brains/shopper_brain.gd"),
	"Cashier": preload("res://scripts/npc/brains/cashier_brain.gd"),
	"Passerby": preload("res://scripts/npc/brains/passerby_brain.gd"),
}

@export_enum("Wander", "Shopper", "Browsing", "Cashier", "Passerby", "Idle") var role := "Wander"
@export var look_seed := 0
@export_enum("Random:-1", "Male:0", "Female:1") var gender := -1
@export_enum("Random:-1", "Slim:0", "Average:1", "Heavy:2") var build := -1
@export var outfit_overrides := {}
@export var walk_speed := 1.4
## Wander role: stroll within this distance of the starting point.
@export var wander_radius := 3.0
## Shopper role: set by the spawner for people who walk in from outside.
@export var came_from_outside := false
## Shopper role: skip the shelves and go straight to the counter.
@export var straight_to_counter := false

## Screen-down for the store camera, so idle NPCs face the player.
var facing := Vector3(-0.7071, 0, -0.7071)
var is_moving := false
var is_interacting := false
## What the sprite plays from the actions sheet: "talk", "browse", "pay",
## "sit", "swap", "carry"... ("" = walk / idle). See character_sprite.gd.
var action := ""
## Seconds into `action`, for replays (the CCTV ghost); -1 = the sprite keeps time.
var action_time := -1.0
## The recipe this NPC was built from (see character_palette.gd).
var recipe := {}
var brain: Node
## While true the NPC stands still and its brain waits (someone is talking to it).
var held := false

## Steering round Todd.
const NOTICE := 2.8          # how far ahead he's noticed (metres)
const CLEARANCE := 1.0       # how far to stay from him, given the room (body centre to body centre)
const TOUCHING := 0.66       # never walk closer than this
const LOOK_AHEAD := 1.3      # how far ahead walls and shelves are checked (metres)
const PATIENCE := 1.4        # seconds waiting with no way round before squeezing past
const TURN_RATE := 9.0       # how quickly the walking direction changes
## The ways it considers, in degrees either side of where it wants to go.
const WAYS := [0.0, 12.0, -12.0, 25.0, -25.0, 40.0, -40.0, 57.0, -57.0, 76.0, -76.0, 98.0, -98.0, 125.0, -125.0]

var _destination := Vector3.ZERO
var _heading := Vector3.ZERO     # the smoothed walking direction
var _off_course := false         # has had to go round: watch for walls till it's there
var _new_path_in := 0.0
var _waited := 0.0
var _squeezing := false
var _todd: CharacterBody3D
var _body_shape := CapsuleShape3D.new()
var _walking := false
var _last_progress_pos := Vector3.ZERO
var _no_progress_time := 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var _sprite: Sprite3D = $Sprite
@onready var _agent: NavigationAgent3D = $Agent


func _ready() -> void:
	var looks := RandomNumberGenerator.new()
	if look_seed != 0:
		looks.seed = look_seed
	else:
		looks.randomize()
	recipe = Palette.random_recipe(looks, gender, build)
	recipe.merge(outfit_overrides, true)
	_body_shape.radius = 0.27
	_body_shape.height = 1.5
	_sprite.call("set_sheet", Builder.sheet_texture(recipe), Builder.actions_texture(recipe))
	set_role(role)


## Switches what drives this NPC, e.g. the rookie going from "Idle" (moved
## by the story) to "Cashier" once he takes over the till.
func set_role(new_role: String) -> void:
	role = new_role
	if brain:
		for sig in [arrived, blocked]:
			for c in sig.get_connections():
				if c.callable.get_object() == brain:
					sig.disconnect(c.callable)
		brain.queue_free()
		brain = null
	stop()
	is_interacting = false
	if role == "Shopper":
		add_to_group("shoppers")
		_add_small_talk("shopper_chatter")
	elif role == "Passerby":
		_add_small_talk("passerby_chatter")
	elif is_in_group("shoppers"):
		remove_from_group("shoppers")
	if BRAINS.has(role):
		brain = Node.new()
		brain.name = "Brain"
		brain.set_script(BRAINS[role])
		add_child(brain)
		brain.call("start", self)


## Coming in through a door: fades in instead of popping up.
func fade_in(seconds := 0.35) -> void:
	_sprite.modulate.a = 0.0
	create_tween().tween_property(_sprite, "modulate:a", 1.0, seconds)


## Out through a door: fades away and is gone.
func fade_away(seconds := 0.3) -> void:
	stop()
	var tween := create_tween()
	tween.tween_property(_sprite, "modulate:a", 0.0, seconds)
	tween.tween_callback(queue_free)


## What can be seen of this person and what they're doing, for lines that
## only suit some people (the dialogue file's "who", "if" and "unless"):
##   headphones, delivery, jogger   how they look
##   walking, sitting               what they're doing
##   browsing, queueing, leaving, at_<spot>   from the shopper's brain
func traits() -> Array[String]:
	var list: Array[String] = []
	if recipe.get("hat", "") == "headphones":
		list.append("headphones")
	for kind in ["delivery", "jogger"]:
		if has_meta(kind):
			list.append(kind)
	if action == "sit":
		list.append("sitting")
	elif _walking:
		list.append("walking")
	if brain and brain.has_method("traits"):
		list.append_array(brain.call("traits"))
	return list


## Lets Todd talk to this NPC: a random entry from `lines_key` in the level's
## dialogue file (played by the level's story script).
func _add_small_talk(lines_key: String) -> void:
	if has_node("SmallTalk"):
		return
	var talk: Node3D = Interactable.new()
	talk.name = "SmallTalk"
	talk.prompt = "Talk"
	talk.lines_key = lines_key
	talk.pick_one = true
	add_child(talk)


## Walk to a point, finding a way round shelves. Emits `arrived` there, or
## `blocked` if it can't make progress for a while.
func walk_to(point: Vector3) -> void:
	if _destination.distance_to(point) > 0.5:
		_off_course = false
	_destination = point
	_walking = true
	_no_progress_time = 0.0
	_last_progress_pos = global_position
	_agent.target_position = point


## Called by the till when this NPC has paid; the brain decides what's next.
func on_served() -> void:
	if brain and brain.has_method("on_served"):
		brain.call("on_served")


func stop() -> void:
	_walking = false


func face(direction: Vector3) -> void:
	direction.y = 0.0
	if direction.length() > 0.01:
		facing = direction.normalized()


func is_walking() -> bool:
	return _walking


func flat_distance_to(point: Vector3) -> float:
	var d := point - global_position
	d.y = 0.0
	return d.length()


func _physics_process(delta: float) -> void:
	if brain and brain.has_method("tick") and not held:
		brain.call("tick", delta)

	var direction := Vector3.ZERO
	if _walking and not held:
		if flat_distance_to(_destination) < 0.2:
			_walking = false
			arrived.emit()
		else:
			var next := _destination
			if _navigation_ready():
				next = _agent.get_next_path_position()
			direction = next - global_position
			direction.y = 0.0
			# No path (no navigation mesh, or target off it): head straight there.
			if direction.length() < 0.05:
				direction = _destination - global_position
				direction.y = 0.0
			direction = _round_todd(direction.normalized(), delta)
	if direction == Vector3.ZERO:
		_heading = Vector3.ZERO
	else:
		# Turn smoothly, so a side-step is a curve.
		_heading = direction if _heading == Vector3.ZERO else \
				_heading.lerp(direction, 1.0 - exp(-TURN_RATE * delta))
		direction = _heading.normalized() if _heading.length() > 0.1 else direction
		direction = _keep_off_todd(direction)

	velocity.x = direction.x * walk_speed
	velocity.z = direction.z * walk_speed
	if not is_on_floor():
		velocity.y -= _gravity * delta
	move_and_slide()

	is_moving = direction != Vector3.ZERO
	if is_moving:
		facing = direction.normalized()
	if is_moving or _waited > 0.0:
		# Stuck behind someone or something?
		if global_position.distance_to(_last_progress_pos) > 0.3:
			_last_progress_pos = global_position
			_no_progress_time = 0.0
		else:
			_no_progress_time += delta
			if _no_progress_time > 2.5:
				_no_progress_time = 0.0
				blocked.emit()


# ---- steering round Todd ----------------------------------------------------

## The way to walk, given the way the path goes: the same, or curving past
## Todd if he's in it. ZERO = nowhere to go, wait.
##
## It tries a fan of directions and takes the cheapest: close to the way it
## wants to go and the way it's already going, clear of walls, and passing
## Todd with room to spare (allowing for where he's walking).
func _round_todd(way: Vector3, delta: float) -> Vector3:
	if _todd == null or not is_instance_valid(_todd):
		_todd = get_tree().get_first_node_in_group("player") as CharacterBody3D
	if _todd == null:
		return way
	var to_him := _flat(_todd.global_position - global_position)
	var distance := to_him.length()
	if _squeezing:
		if distance > CLEARANCE and to_him.dot(way) < 0.0 or distance > NOTICE:
			_squeeze(false)
		return way
	# Someone in a hurry looks further ahead.
	var near := distance < NOTICE * maxf(1.0, walk_speed / 1.6) \
			and absf(_todd.global_position.y - global_position.y) < 1.5
	if not near and not _off_course:
		_waited = 0.0
		return way
	# He's standing right where this NPC wants to be: stop short and wait, and
	# make do with standing next to him if he doesn't move.
	if near and distance < CLEARANCE + 0.15 and _flat(_todd.global_position - _destination).length() < TOUCHING:
		_waited += delta
		if _waited > PATIENCE * 2.0:
			_waited = 0.0
			_walking = false
			arrived.emit()
		return Vector3.ZERO
	var best := Vector3.ZERO
	var best_cost := INF
	for degrees in WAYS:
		var there := way.rotated(Vector3.UP, deg_to_rad(degrees))
		var cost := deg_to_rad(absf(degrees))
		if _heading != Vector3.ZERO:
			cost += _heading.angle_to(there) * 0.5
		if near:
			var gap := _gap_to_todd(there, to_him)
			if gap < TOUCHING:
				continue
			cost += maxf(0.0, CLEARANCE - gap) * 5.0
		if cost >= best_cost:
			continue
		var room := _room_ahead(there)
		if room < 0.3:
			continue
		cost += (1.0 - room / LOOK_AHEAD) * 1.5
		if cost < best_cost:
			best = there
			best_cost = cost
		if degrees == 0.0 and cost < 0.05:
			break   # nothing in the way at all
	if best == Vector3.ZERO:
		# No way round: wait for him to move, and in the end squeeze by.
		_waited += delta
		if near and _waited > PATIENCE:
			_squeeze(true)
			return way
		return Vector3.ZERO
	_waited = 0.0
	if best != way:
		_off_course = true
		# Find the way again from here, or it would turn back for a corner of
		# the old path it has just walked round.
		_new_path_in -= delta
		if _new_path_in <= 0.0:
			_new_path_in = 0.3
			_agent.target_position = _destination
	return best


## How close this NPC would come to Todd over the next moment, walking that way.
func _gap_to_todd(way: Vector3, to_him: Vector3) -> float:
	var closing := way * walk_speed - _flat(_todd.velocity)
	if closing.length() < 0.05:
		return to_him.length()
	var most := minf(1.8, flat_distance_to(_destination) / walk_speed)
	var when := clampf(to_him.dot(closing) / closing.length_squared(), 0.0, most)
	if when <= 0.0:
		return maxf(to_him.length(), TOUCHING)   # going away from him: always fine
	return (to_him - closing * when).length()


## How far it can walk that way before a wall, a shelf or the edge of the
## kerb (up to LOOK_AHEAD). Todd isn't counted.
func _room_ahead(way: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var look := minf(LOOK_AHEAD, flat_distance_to(_destination) + 0.1)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _body_shape
	query.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * 1.0)
	query.motion = way * look
	query.collision_mask = 1
	query.exclude = [get_rid(), _todd.get_rid()]
	var free: float = space.cast_motion(query)[0] * look
	var foot := global_position + way * minf(0.5, look)
	var down := PhysicsRayQueryParameters3D.create(foot + Vector3.UP * 0.5, foot + Vector3.DOWN * 0.12, 1, query.exclude)
	if space.intersect_ray(down).is_empty():
		return 0.0
	return LOOK_AHEAD if free >= look - 0.01 else free


## Takes the part of a step that would walk into Todd out of it.
func _keep_off_todd(way: Vector3) -> Vector3:
	if _todd == null or not is_instance_valid(_todd) or _squeezing:
		return way
	var to_him := _flat(_todd.global_position - global_position)
	var distance := to_him.length()
	if distance > TOUCHING + 0.04 or distance < 0.01 or absf(_todd.global_position.y - global_position.y) > 1.5:
		return way
	var toward := to_him / distance
	return way - toward * maxf(way.dot(toward), 0.0)


## Squeezing past: for a moment the two of them don't collide.
func _squeeze(on: bool) -> void:
	_squeezing = on
	_waited = 0.0
	if on:
		add_collision_exception_with(_todd)
		_todd.add_collision_exception_with(self)
	elif is_instance_valid(_todd):
		remove_collision_exception_with(_todd)
		_todd.remove_collision_exception_with(self)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _navigation_ready() -> bool:
	var map := _agent.get_navigation_map()
	return map.is_valid() and NavigationServer3D.map_get_iteration_id(map) > 0
