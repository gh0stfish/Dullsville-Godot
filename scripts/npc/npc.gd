extends CharacterBody3D
## A townsperson: builds its look from the character parts, walks with the
## navigation mesh, and is driven by a "brain" picked with `role`:
##   Wander   strolls around where it was placed
##   Shopper  browses shelves, queues at the till, pays, leaves (shopper_brain.gd)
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

signal arrived
signal blocked

const Palette := preload("res://scripts/characters/character_palette.gd")
const Builder := preload("res://scripts/characters/character_builder.gd")
const Interactable := preload("res://scripts/systems/interactable.gd")
const BRAINS := {
	"Wander": preload("res://scripts/npc/brains/wander_brain.gd"),
	"Shopper": preload("res://scripts/npc/brains/shopper_brain.gd"),
	"Cashier": preload("res://scripts/npc/brains/cashier_brain.gd"),
	"Passerby": preload("res://scripts/npc/brains/passerby_brain.gd"),
}

@export_enum("Wander", "Shopper", "Cashier", "Passerby", "Idle") var role := "Wander"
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

var _destination := Vector3.ZERO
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
			direction = direction.normalized()

	velocity.x = direction.x * walk_speed
	velocity.z = direction.z * walk_speed
	if not is_on_floor():
		velocity.y -= _gravity * delta
	move_and_slide()

	is_moving = direction != Vector3.ZERO
	if is_moving:
		facing = direction
		# Stuck behind someone or something?
		if global_position.distance_to(_last_progress_pos) > 0.3:
			_last_progress_pos = global_position
			_no_progress_time = 0.0
		else:
			_no_progress_time += delta
			if _no_progress_time > 2.5:
				_no_progress_time = 0.0
				blocked.emit()


func _navigation_ready() -> bool:
	var map := _agent.get_navigation_map()
	return map.is_valid() and NavigationServer3D.map_get_iteration_id(map) > 0
