extends Node3D
## The refund woman's kettle and its opened box, on the counter (the Blender
## asset assets/props/refund_kettle/refund_kettle_set.glb, instanced as "Set").
## Origin on the counter top; the box front faces local +Z.
##
## The two clues in it:
##   KettleBox/PriceSticker  "KESTREL'S £14.99": another shop's sticker
##   Kettle (inside)         a thick crust of limescale; open the Lid to see it
##
## In the inspect view (inspect_ui.gd) the parts can be clicked: call
## `make_inspectable()` on the copy being inspected, then `use_part()` with
## what the click hit. The story script frames the clues with close-ups too,
## for anything the player didn't find (see prologue_store_sequence.gd).

## The lid's hinge angle when fully open (about its local Y, from the asset).
const LID_OPEN_DEGREES := -70.0
## What each clickable part is called on screen.
const PART_NAMES := {"kettle": "Kettle", "lid": "Lid", "inside": "Inside the kettle",
	"box": "Box", "sticker": "Price sticker"}

var lid_open := false

@onready var kettle: Node3D = $Set/Kettle
@onready var lid: Node3D = $Set/Kettle/Lid
@onready var box: Node3D = $Set/KettleBox
@onready var price_sticker: MeshInstance3D = $Set/KettleBox/PriceSticker

var _inside: CollisionShape3D


func _ready() -> void:
	# Pixel-art textures: keep them sharp in the close-ups.
	for mesh in find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var mat := mesh.mesh.surface_get_material(i) as BaseMaterial3D
			if mat:
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST


## Swings the lid open (or shut) over `seconds`.
func open_lid(open := true, seconds := 0.5) -> void:
	lid_open = open
	if _inside:
		_inside.disabled = not open   # you can only look in with the lid up
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(lid, "rotation_degrees:y", LID_OPEN_DEGREES if open else 0.0, seconds)


## Matches another copy (the one just inspected): lid open or shut.
func copy_state_from(other: Node3D) -> void:
	if other.lid_open != lid_open:
		open_lid(other.lid_open, 0.0)


## The middle of the price sticker, in world space.
func sticker_centre() -> Vector3:
	return price_sticker.global_transform * price_sticker.get_aabb().get_center()


# ---- inspecting ---------------------------------------------------------------------

## Gives the parts collision so clicks can find them. Each body has the
## metadata "part" (see PART_NAMES). Only for a copy in the inspect view: the
## one on the counter doesn't need it.
func make_inspectable() -> void:
	_add_mesh_body(kettle, "kettle")
	_add_mesh_body(box, "box")
	# The lid: a slab over its mesh, turning with it.
	var lid_box: AABB = (lid as MeshInstance3D).get_aabb()
	_add_shape_body(lid, "lid", _box_shape(lid_box.size + Vector3(0.01, 0.02, 0.01)), lid_box.get_center())
	# The sticker: a thin slab just proud of the box front, so it's hit first.
	var sticker_box := price_sticker.get_aabb()
	_add_shape_body(price_sticker, "sticker", _box_shape(Vector3(sticker_box.size.x, sticker_box.size.y, 0.012)),
			sticker_box.get_center() + Vector3(0, 0, 0.004))
	# Inside: the opening under the lid, only there while it's open.
	var opening := lid.position + Vector3(lid_box.get_center().x, -0.03, lid_box.get_center().z)
	var sphere := SphereShape3D.new()
	sphere.radius = 0.06
	_inside = _add_shape_body(kettle, "inside", sphere, opening)
	_inside.disabled = not lid_open


## What happens when a part is clicked. Returns the clue it gives away
## ("sticker", "limescale") or "" if none. The lid is the way in: clicking it
## shut opens it and looks straight inside; clicking it open shuts it.
func use_part(part: String) -> String:
	match part:
		"lid":
			open_lid(not lid_open)
			return "limescale" if lid_open else ""
		"sticker":
			return "sticker"
		"inside":
			return "limescale" if lid_open else ""
	return ""


## The mouse cursor over a part in the inspect view: "inspect" where there's
## something to find (the sticker, the lid, inside once it's open),
## "inspect_blocked" where there's nothing to see yet (inside, lid shut),
## "hand_open" over the rest (it can be turned over).
func part_cursor(part: String) -> String:
	match part:
		"sticker", "lid":
			return "inspect"
		"inside":
			return "inspect" if lid_open else "inspect_blocked"
	return "hand_open"


## The spots that glow faintly in the inspect view, for the clues not found
## yet: [mesh, surface] pairs (surface -1 = the whole mesh). The limescale is
## behind the lid, so the lid glows until it's open, then the crust inside.
func glow_targets(found: Array) -> Array:
	var spots := []
	if "sticker" not in found:
		spots.append([price_sticker, -1])
	if "limescale" not in found:
		if not lid_open:
			spots.append([lid, -1])
		else:
			var k := kettle as MeshInstance3D
			for i in k.mesh.get_surface_count():
				var mat := k.mesh.surface_get_material(i)
				if mat and mat.resource_name.begins_with("Dull_Limescale"):
					spots.append([k, i])
	return spots


## Where the inspect view's camera goes to show a clue, framed: [position,
## point to look at]. `eye` is where the camera is now, to come in from that side.
func clue_shot(clue: String, eye: Vector3) -> Array:
	match clue:
		"sticker":
			var at := sticker_centre()
			var front := price_sticker.global_basis.z.normalized()
			return [at + front * 0.12 + Vector3.UP * 0.015, at]
		"limescale":
			var base := kettle.global_position
			var side := eye - base
			side.y = 0.0
			side = side.normalized() * 0.09 if side.length() > 0.001 else Vector3(0, 0, 0.09)
			return [base + Vector3.UP * 0.5 + side, base + Vector3.UP * 0.07]
	return []


## Where to turn the view to when a part is clicked (world space).
func part_centre(part: String) -> Vector3:
	match part:
		"kettle", "lid", "inside":
			var k := kettle as MeshInstance3D
			return k.global_transform * k.get_aabb().get_center()
		"box":
			var b := box as MeshInstance3D
			return b.global_transform * b.get_aabb().get_center()
		"sticker":
			return sticker_centre()
	return global_position


func _add_mesh_body(mesh: Node3D, part: String) -> void:
	var body := StaticBody3D.new()
	body.set_meta("part", part)
	var shape := CollisionShape3D.new()
	shape.shape = (mesh as MeshInstance3D).mesh.create_trimesh_shape()
	(shape.shape as ConcavePolygonShape3D).backface_collision = true
	body.add_child(shape)
	mesh.add_child(body)


func _add_shape_body(parent: Node3D, part: String, shape: Shape3D, at: Vector3) -> CollisionShape3D:
	var body := StaticBody3D.new()
	body.set_meta("part", part)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = at
	body.add_child(collision)
	parent.add_child(body)
	return collision


static func _box_shape(size: Vector3) -> BoxShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	return shape
