extends Node
## Turns the Blender motel (assets/environment/motel/motel_interior.glb) into
## somewhere to walk: collision, lamps, doors that open as Todd comes up to
## them, and only the part he's in on show. From the desk nobody sees into
## Room 3, and the other way round.

const Sound := preload("res://scripts/systems/sound.gd")
## The front wall, and the wall between reception and Room 3.
const FRONT := -4.82
const ROOM_3 := 7.125
const FLOOR := Rect2(-8.9, -7.9, 21.6, 13.35)   # x, z
## Not to bump into: roofs over what's shut, what only throws shadows, the ground.
const NOT_SOLID := ["Closed_", "Shadow_", "Floor", "Pavement", "Number_", "Wire_", "Breaker_", "Lamp_Glow", "TV_Glow", "Key_", "WaterHeater"]
## Round, so he slides past it on his way to the breakers.
const HEATER := Vector3(3.76, 1.0, 3.45)
## Doors: how near Todd has to be to their middle.
const DOORS := ["Door_Lobby_L", "Door_Lobby_R", "Door_Electrical", "Door_Room3", "Door_Bathroom"]
const OPENS_AT := 1.45
const SHUTS_AT := 2.1
## The reception's lamps and Room 3's: how bright. The rest are off.
const LAMPS := {
	"light_lobby": 0.9, "light_desk": 1.1, "light_lounge": 0.7, "light_office": 0.6, "light_electrical": 0.9,
	"light_monitor": 0.35, "light_lamp": 2.0, "light_bathroom": 0.9,
}
## Along the desk, so the computer isn't in front of her (see motel.tscn).
const CHAIR_MOVES := Vector3(0.65, 0, 0)
const WARM := Color(1.0, 0.82, 0.58)

@export var model: Node3D
@export var player: Node3D
## Whoever is at the desk: out of sight with the reception.
@export var at_desk: Node3D

## Which part he's in: "reception", "room3" or "outside".
var part := ""
## The electricity in Room 3.
var power := false:
	set(value):
		power = value
		_show_part()
## Doors that stay shut.
var locked := {"Door_Room3": true}
## Doors that stay open.
var held_open := {}

var _doors: Array[Dictionary] = []
var _lamps := {}
var _paints := {}          # Room 3's materials -> their colours (shade_room)
var _shade := 0.0
var _window := OmniLight3D.new()   # Room 3's, from outside


func _ready() -> void:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.name.begins_with("Shadow_"):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		if NOT_SOLID.any(func(start: String) -> bool: return mesh.name.begins_with(start)):
			continue
		mesh.create_trimesh_collision()
		for shape: CollisionShape3D in mesh.find_children("*", "CollisionShape3D", true, false):
			if shape.shape is ConcavePolygonShape3D:
				shape.shape.backface_collision = true
	thing("ReceptionChair").position += CHAIR_MOVES
	_put_down_floor()
	for cover: String in ["Closed_Reception", "Closed_Room3"]:
		var roof: MeshInstance3D = thing(cover)
		roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in roof.mesh.get_surface_count():
			var paint := roof.get_active_material(i).duplicate() as BaseMaterial3D
			paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			roof.set_surface_override_material(i, paint)
	for unseen: String in ["Wire_Fixed", "Breaker_3_Green", "TV_Glow"]:
		thing(unseen).visible = false
	for marker: String in LAMPS:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("68c2d3") if marker == "light_monitor" else WARM
		lamp.light_energy = LAMPS[marker]
		lamp.omni_range = 2.0 if marker == "light_monitor" else 5.0
		lamp.omni_attenuation = 1.2
		lamp.shadow_enabled = marker == "light_lamp"
		thing(marker).add_child(lamp)
		_lamps[marker] = lamp
	_window.light_color = WARM
	_window.light_energy = 1.6
	_window.omni_range = 2.6
	_window.position = Vector3(8.37, 1.0, -5.5)
	add_child(_window)
	for door_name: String in DOORS:
		var door: MeshInstance3D = thing(door_name)
		var box := door.global_transform * door.get_aabb()
		_doors.append({"node": door, "shut": door.rotation_degrees.y, "turn": door.get_meta("extras")["opens"],
				"middle": box.get_center(), "open": false,
				"shapes": door.find_children("*", "CollisionShape3D", true, false)})
	_show_part()


## Anything in the model, by its name.
func thing(called: String) -> Node3D:
	return model.find_child(called, true, false)


func _put_down_floor() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	var middle := Vector3(FLOOR.get_center().x, 0, FLOOR.get_center().y)
	for wall: Array in [
			[middle + Vector3(0, -0.5, 0), Vector3(FLOOR.size.x, 1, FLOOR.size.y)],
			[Vector3(middle.x, 1.5, FLOOR.position.y), Vector3(FLOOR.size.x, 4, 0.1)],
			[Vector3(FLOOR.position.x, 1.5, middle.z), Vector3(0.1, 4, FLOOR.size.y)],
			[Vector3(FLOOR.end.x, 1.5, middle.z), Vector3(0.1, 4, FLOOR.size.y)]]:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = wall[1]
		shape.position = wall[0]
		body.add_child(shape)
	var heater := CollisionShape3D.new()
	heater.shape = CylinderShape3D.new()
	heater.shape.radius = 0.34
	heater.position = HEATER
	body.add_child(heater)


func _physics_process(_delta: float) -> void:
	var at := player.global_position
	var now := "outside" if at.z < FRONT else "room3" if at.x > ROOM_3 else "reception"
	if now != part:
		part = now
		Sound.surface = {"outside": "pavement", "room3": "wood", "reception": "tile"}[now]
		_show_part()
	for door in _doors:
		var near := Vector2(at.x - door.middle.x, at.z - door.middle.z).length()
		var open: bool = held_open.has(door.node.name) or (not locked.has(door.node.name) and near < (SHUTS_AT if door.open else OPENS_AT))
		if open != door.open:
			_turn(door, open)


func _turn(door: Dictionary, open: bool) -> void:
	door.open = open
	if door.node.is_visible_in_tree() and door.node.name != "Door_Lobby_R":   # (they go together)
		Sound.play("door_open" if open else "door_close", 0.6)
	for shape: CollisionShape3D in door.shapes:
		shape.set_deferred("disabled", open)
	swing(door.node, door.shut + (door.turn if open else 0.0))
	if door.node.name == "Door_Room3":
		swing(thing("Shadow_Door"), door.shut + (door.turn if open else 0.0))


## Turns a door or a lid on its hinge.
func swing(what: Node3D, to_degrees: float, seconds := 0.35) -> void:
	create_tween().tween_property(what, "rotation_degrees:y", to_degrees, seconds).set_trans(Tween.TRANS_SINE)


## How bright Room 3's own lamps are, 0 to 1.
func dim_room(to: float, seconds: float) -> void:
	for marker: String in ["light_lamp", "light_bathroom"]:
		create_tween().tween_property(_lamps[marker], "light_energy", LAMPS[marker] * to, seconds)


## Takes the light out of Room 3: 0 = as it is, 1 = black, and a little bluer on
## the way there.
func shade_room(to: float, seconds: float) -> void:
	if _paints.is_empty():
		for mesh: MeshInstance3D in thing("Zone_Room3").find_children("*", "MeshInstance3D", true, false):
			for i in mesh.mesh.get_surface_count():
				var paint := mesh.get_active_material(i) as BaseMaterial3D
				if paint and not mesh.name.ends_with("_Glow"):
					paint = paint.duplicate()
					mesh.set_surface_override_material(i, paint)
					_paints[paint] = paint.albedo_color
	create_tween().tween_method(func(shade: float) -> void:
		_shade = shade
		var tint := Color(1.0 - shade, 1.0 - shade * 0.94, 1.0 - shade * 0.82)
		for paint: BaseMaterial3D in _paints:
			var colour: Color = _paints[paint]
			paint.albedo_color = Color(colour.r * tint.r, colour.g * tint.g, colour.b * tint.b, colour.a), _shade, to, seconds)


func _show_part() -> void:
	if part == "":
		return
	thing("Zone_Reception").visible = part == "reception"
	thing("Zone_Room3").visible = part == "room3"
	at_desk.visible = part == "reception"
	thing("Closed_Reception").visible = part != "reception"
	thing("Closed_Room3").visible = part != "room3"
	thing("Lamp_Glow").visible = power
	for marker: String in _lamps:
		var in_room_3: bool = marker in ["light_lamp", "light_bathroom"]
		_lamps[marker].visible = part == ("room3" if in_room_3 else "reception") and (power or not in_room_3)
	_window.visible = power and part != "room3"
