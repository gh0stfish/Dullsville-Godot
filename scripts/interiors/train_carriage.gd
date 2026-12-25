extends Node3D
## The train carriage: everything that moves in it but the people. The country
## going by in two layers, the small dip at each rail joint, the sunlight that
## the telegraph poles keep crossing, and the camera, which only slides along
## the carriage.
##
## The camera sees +X on the left and -X, the way the train's going, on the right.

const PIXELS_PER_METRE := 16.0
## How fast the two strips go by at full speed (metres a second), and how long
## each is before it repeats.
const FAR_SPEED := 0.6
const NEAR_SPEED := 5.0
const FAR_LENGTH := 32.0
const NEAR_LENGTH := 24.0
## Telegraph poles in the near strip: how far apart, and where one is at the start.
const POLES_APART := 12.0
const POLE_AT := 9.4
## Todd's window, where a pole going past makes the sun blink.
const TODDS_WINDOW := 2.9
## Between rail joints at full speed, and when in that time the carriage is down.
const JOINT_SECONDS := 1.5
const DIPS := [Vector2(0.0, 0.09), Vector2(0.17, 0.24)]
## Half the carriage's length: the camera doesn't look past the ends.
const HALF_LENGTH := 8.3

@export var camera: Camera3D
## What the camera follows: this slides, Todd doesn't move it up and down.
@export var camera_spot: Node3D
@export var player: Node3D
## train_window_views.glb: what goes by outside.
@export var views: Node3D
@export var sun: DirectionalLight3D
## The strips take no light, so this is the light on them.
@export var light_outside := Color(0.735, 0.748, 0.866)

## 1 = full speed, 0 = standing.
var speed := 1.0
## The camera keeps up with Todd along the carriage.
var follows := true

var _far := 0.0
var _near := 0.0
var _joint := 0.0
var _sun_full := 1.0

@onready var _far_view: Node3D = views.get_node("View_Far")
@onready var _near_view: Node3D = views.get_node("View_Near")


func _ready() -> void:
	_sun_full = sun.light_energy
	# (Or no sun gets in.)
	for view: MeshInstance3D in views.find_children("View_*", "MeshInstance3D"):
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for strip: String in ["View_Sky", "View_Far", "View_Near"]:
		var view: MeshInstance3D = views.get_node(strip)
		var lit: BaseMaterial3D = view.get_active_material(0).duplicate()
		lit.albedo_color = light_outside
		view.material_override = lit
	# The station isn't here until the train gets there.
	views.get_node("View_Platform").visible = false


func _process(delta: float) -> void:
	_far = fmod(_far + FAR_SPEED * speed * delta, FAR_LENGTH)
	_near = fmod(_near + NEAR_SPEED * speed * delta, NEAR_LENGTH)
	# In whole pixels, or they shimmer.
	_far_view.position.x = snappedf(_far, 1.0 / PIXELS_PER_METRE)
	_near_view.position.x = snappedf(_near, 1.0 / PIXELS_PER_METRE)

	_joint = fmod(_joint + speed * delta, JOINT_SECONDS)
	var down := speed > 0.05 and DIPS.any(func(dip: Vector2) -> bool: return _joint >= dip.x and _joint < dip.y)
	camera.v_offset = 1.0 / PIXELS_PER_METRE if down else 0.0

	# A pole goes past Todd's window: the sun blinks.
	var pole := fposmod(POLE_AT + _near - TODDS_WINDOW, POLES_APART)
	sun.light_energy = _sun_full * (0.45 if pole < 0.6 and speed > 0.05 else 1.0)

	if follows:
		camera_spot.position.x = keep_inside(player.global_position.x - 0.9)


## The nearest x the camera can look at without showing the end of the carriage.
func keep_inside(x: float) -> float:
	var half := get_viewport().get_visible_rect().size.x / PIXELS_PER_METRE / 2.0
	var most := maxf(0.0, HALF_LENGTH - half)
	return clampf(x, -most, most)
