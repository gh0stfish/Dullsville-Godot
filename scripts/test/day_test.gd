extends "res://scripts/systems/pixel_renderer.gd"
## Somewhere to try out the time of day (day_clock.gd): the prologue's street
## without its story, with some people about. Only for testing. It never saves,
## and the real street stays as it is, always night.
##
## Run scenes/test/day_test.tscn. The keys are on the screen; H hides them.

const JUMPS := {KEY_1: "morning", KEY_2: "midday", KEY_3: "evening", KEY_4: "dusk", KEY_5: "night", KEY_6: "first_light"}
const SPEEDS := [1.0, 5.0, 20.0, 60.0]
## While R is held down: a whole day in half a minute.
const FAST := 60.0
## People who stay near one spot: [x, z, role, way they face].
const PEOPLE := [
	[-31.0, 5.2, "Idle", Vector3(-1, 0, 0)], [-32.2, 5.2, "Idle", Vector3(1, 0, 0)],
	[-28.3, 6.3, "Idle", Vector3(0, 0, -1)], [-36.3, 5.4, "Wander", Vector3(0, 0, -1)],
	[-22.0, 5.5, "Wander", Vector3(0, 0, -1)], [-4.0, 5.2, "Idle", Vector3(0, 0, -1)],
	[9.0, 5.4, "Idle", Vector3(-1, 0, 0)], [22.0, 5.2, "Wander", Vector3(0, 0, -1)],
	# Out in the open, at the corner by the shop.
	[-37.5, 4.7, "Idle", Vector3(-1, 0, 0)], [-35.4, 4.6, "Wander", Vector3(0, 0, -1)],
]

@export var clock: Node
@export var street: Node3D
@export var shadows: Node
@export var npc_scene: PackedScene

## How far C turns the camera, one press after the other (degrees).
const TURNS := [0.0, 20.0, -20.0]

var _speed := 0
var _turn := 0
var _straight := Basis.IDENTITY
var _pools: StandardMaterial3D
var _pools_full := Color.BLACK
var _trees: Array[Sprite3D] = []

@onready var _keys: Label = $Hud/Keys


func _enter_tree() -> void:
	# Before the street starts: no story, and the shop is open.
	street.get_node("StreetSequence").free()
	street.get_node("Details").shop_open = true


func _ready() -> void:
	super()
	for i in PEOPLE.size():
		var person: CharacterBody3D = npc_scene.instantiate()
		person.role = PEOPLE[i][2]
		person.look_seed = 40 + i
		person.wander_radius = 1.5
		person.position = Vector3(PEOPLE[i][0], 0.25, PEOPLE[i][1])
		street.get_node("People").add_child(person)
		person.face(PEOPLE[i][3])
	_straight = street.get_node("Camera3D").global_basis
	# This street was painted for the night: its far lamps' light is only
	# painted on the ground, and its trees are dark.
	var pools: MeshInstance3D = street.get_node("Scenery/Lamplight")
	_pools = pools.mesh.surface_get_material(0)
	_pools_full = _pools.albedo_color
	for tree in street.find_children("*", "Node3D", true, false):
		if "pit_turns" in tree:
			_trees.append(tree.get_node("Sprite"))


func _process(delta: float) -> void:
	super(delta)
	var fast := Input.is_physical_key_pressed(KEY_R)
	clock.speed = FAST if fast else SPEEDS[_speed]
	_pools.albedo_color = _pools_full * clock.lamps
	for tree in _trees:
		var tint := Color.WHITE.lerp(Color(0.5, 0.54, 0.66), clock.lamps)
		tree.modulate = Color(tint, tree.modulate.a)
	_keys.text = "%s   %s\n1 morning  2 midday  3 evening  4 dusk  5 night  6 first light\nHold R to speed up time   T keep it faster   Space pause   C turn camera   O people's shadows   H hide this" % [
		clock.time_of_day.replace("_", " "),
		"stopped" if not clock.running else ("speeding up" if fast else "speed x%d" % int(clock.speed))]


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if JUMPS.has(key.physical_keycode):
		clock.jump_to(JUMPS[key.physical_keycode])
	match key.physical_keycode:
		KEY_SPACE:
			clock.running = not clock.running
		KEY_T:
			_speed = (_speed + 1) % SPEEDS.size()
		KEY_C:
			_turn = (_turn + 1) % TURNS.size()
			var cam: Camera3D = street.get_node("Camera3D")
			cam.global_basis = Basis(Vector3.UP, deg_to_rad(TURNS[_turn])) * _straight
			cam.snap()
		KEY_O:
			shadows.enabled = not shadows.enabled
		KEY_H:
			_keys.visible = not _keys.visible
