extends CharacterBody3D
## A townsperson: builds its look from the character parts, then idles or
## wanders around where it was placed.
##
## Look: `look_seed` 0 = a new random person every run; any other number
## always gives the same person (use that for named characters until they
## get hand-picked recipes). `gender` / `build` -1 = random.
##
## Exposes `facing` and `is_moving` like the player, so the same
## character_sprite.gd animates it.

const Palette := preload("res://scripts/characters/character_palette.gd")
const Builder := preload("res://scripts/characters/character_builder.gd")

@export var look_seed := 0
@export_enum("Random:-1", "Male:0", "Female:1") var gender := -1
@export_enum("Random:-1", "Slim:0", "Average:1", "Heavy:2") var build := -1
## Walk around within this distance of the starting point. 0 = stand still.
@export var wander_radius := 3.0
@export var walk_speed := 1.4
@export var pause_min := 1.0
@export var pause_max := 4.0

var facing := Vector3.FORWARD
var is_moving := false
## The recipe this NPC was built from (see character_palette.gd).
var recipe := {}

var _home := Vector3.ZERO
var _target := Vector3.ZERO
var _pause := 0.0
var _stuck_time := 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _rng := RandomNumberGenerator.new()

@onready var _sprite: Sprite3D = $Sprite


func _ready() -> void:
	var looks := RandomNumberGenerator.new()
	if look_seed != 0:
		looks.seed = look_seed
	else:
		looks.randomize()
	recipe = Palette.random_recipe(looks, gender, build)
	_sprite.call("set_sheet", Builder.sheet_texture(recipe))
	_rng.randomize()
	_home = global_position
	_target = _home
	_pause = _rng.randf_range(0.0, pause_max)


func _physics_process(delta: float) -> void:
	var to_target := _target - global_position
	to_target.y = 0.0
	var moving := false
	if _pause > 0.0:
		_pause -= delta
	elif to_target.length() < 0.15:
		_choose_next()
	else:
		moving = true

	var direction := to_target.normalized() if moving else Vector3.ZERO
	velocity.x = direction.x * walk_speed
	velocity.z = direction.z * walk_speed
	if not is_on_floor():
		velocity.y -= _gravity * delta
	var before := global_position
	move_and_slide()

	is_moving = moving
	if moving:
		facing = direction
		# Blocked by a shelf or someone: give up on this spot.
		if global_position.distance_to(before) < walk_speed * delta * 0.25:
			_stuck_time += delta
			if _stuck_time > 0.6:
				_choose_next()
		else:
			_stuck_time = 0.0


func _choose_next() -> void:
	_stuck_time = 0.0
	_pause = _rng.randf_range(pause_min, pause_max)
	if wander_radius <= 0.0:
		_target = global_position
		return
	var angle := _rng.randf() * TAU
	var distance := _rng.randf_range(wander_radius * 0.3, wander_radius)
	_target = _home + Vector3(cos(angle), 0.0, sin(angle)) * distance
