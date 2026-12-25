extends Node3D
## The swapped cereal box Todd takes home (the Blender asset
## assets/props/cereal_box/cereal_box_swapped.glb, instanced as "Set"). Origin
## at the box's centre; the front faces local +Z; 0.27 x 0.37 x 0.10 m.
##
## The model is a closed box with the "open here" flap printed on top, so the
## flap that opens is built here: a copy of the printed top, hinged at the
## back edge, over a dark opening. The hair caught under the flap (the
## asset's "Hair" node) is coloured ginger.
##
## In the inspect view (inspect_ui.gd) its parts can be clicked:
##   hair     a clue: zoomed in on, then collected (it goes)
##   flap     opens / shuts the top
##   inside   with the flap open: a clue ("contents"), the papers inside
##   box      the rest: turn it over
## flip_and_empty() is the box being tipped up on the table so the papers
## fall out.

## The atlas (cereal_box_swapped.png) and where the top face is on it.
const ATLAS_SIZE := Vector2(528, 408)
const TOP_RECT := Rect2(0, 264, 192, 72)
## Box size (m), from the asset.
const SIZE := Vector3(0.2697, 0.3708, 0.1011)
const FLAP_OPEN_DEGREES := -110.0
const HAIR_COLOUR := Color(0.8, 0.38, 0.16)   # ginger
const PART_NAMES := {"hair": "Hair", "flap": "Top flap", "inside": "Inside the box", "box": "Cereal box"}

var open := false
var hair_collected := false
## The papers are out of it. The hair may still be there.
var emptied := false

@onready var box_mesh: MeshInstance3D = $Set/CerealBox_Swapped
@onready var hair: MeshInstance3D = $Set/CerealBox_Swapped/Hair

var flap: MeshInstance3D
var opening: MeshInstance3D
var _inside: CollisionShape3D


func _ready() -> void:
	var box_material := box_mesh.mesh.surface_get_material(0) as BaseMaterial3D
	if box_material:
		box_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var ginger := StandardMaterial3D.new()
	ginger.albedo_color = HAIR_COLOUR
	ginger.roughness = 0.5
	hair.material_override = ginger
	_build_flap(box_material)


## Opens (or shuts) the top flap over `seconds`.
func set_open(value: bool, seconds := 0.4) -> void:
	open = value
	opening.visible = true
	if _inside:
		_inside.disabled = not open
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(flap, "rotation_degrees:x", FLAP_OPEN_DEGREES if open else 0.0, seconds)
	if not open:
		tween.tween_callback(func() -> void: opening.visible = open)


## Takes the hair away (it's in Todd's evidence now).
func collect_hair() -> void:
	hair_collected = true
	hair.visible = false


## Matches another copy (the one just inspected): hair, flap.
func copy_state_from(other: Node3D) -> void:
	if other.hair_collected and not hair_collected:
		collect_hair()
	if other.open != open:
		set_open(other.open, 0.0)


## A fresh copy for the inspect view, made the same as the real one: what's been
## taken from it stays taken.
func start_like(real: Node3D) -> void:
	emptied = real.emptied
	copy_state_from(real)


## Tipped up over the table: the box rises, turns over, gives a shake, and
## `papers` (hidden until now) fall out to `landing` (world positions, flat on
## the table); then it's set down beside them. Awaitable.
func flip_and_empty(papers: Array, landing: Array, set_down_at: Vector3) -> void:
	if not open:
		set_open(true, 0.2)
		await get_tree().create_timer(0.25, false).timeout
	emptied = true
	var start := global_position
	var lift := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	lift.tween_property(self, "global_position", start + Vector3.UP * 0.3, 0.5)
	lift.tween_property(self, "rotation:x", rotation.x + PI, 0.6)
	await lift.finished
	var shake := create_tween()
	for i in 3:
		shake.tween_property(self, "position:y", position.y - 0.04, 0.07)
		shake.tween_property(self, "position:y", position.y, 0.07)
	await shake.finished
	# Out of the opening (now at the bottom), down onto the table.
	var mouth: Vector3 = global_transform * Vector3(0, SIZE.y / 2.0, 0)
	for i in papers.size():
		var paper: Node3D = papers[i]
		var rest: Basis = paper.global_basis
		paper.global_position = mouth
		paper.global_basis = rest.rotated(Vector3.UP, 0.6 * (1 if i % 2 == 0 else -1))
		paper.visible = true
		var fall := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fall.tween_property(paper, "global_position", landing[i], 0.45)
		fall.tween_property(paper, "quaternion", rest.get_rotation_quaternion(), 0.45)
		await get_tree().create_timer(0.25, false).timeout
	await get_tree().create_timer(0.4, false).timeout
	# Righted and put down out of the way.
	var down := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	down.tween_property(self, "rotation:x", rotation.x - PI, 0.5)
	down.tween_property(self, "global_position", set_down_at, 0.5)
	await down.finished


# ---- inspecting ---------------------------------------------------------------------

## Gives the parts collision so clicks can find them (each body's metadata
## "part"). Only for the copy in the inspect view.
func make_inspectable() -> void:
	var body := StaticBody3D.new()
	body.set_meta("part", "box")
	var shape := CollisionShape3D.new()
	shape.shape = box_mesh.mesh.create_trimesh_shape()
	body.add_child(shape)
	box_mesh.add_child(body)
	# The hair: a fat target, it's only a strand.
	var hair_box := hair.get_aabb()
	_add_shape(hair, "hair", _box(hair_box.size + Vector3(0.02, 0.02, 0.02)), hair_box.get_center())
	# The flap: a slab over it, turning with it.
	_add_shape(flap, "flap", _box(Vector3(SIZE.x, 0.012, SIZE.z)), Vector3(0, 0.004, SIZE.z / 2.0))
	# Inside: the opening, only there while the flap's open.
	_inside = _add_shape(box_mesh, "inside", _box(Vector3(SIZE.x * 0.85, 0.03, SIZE.z * 0.8)),
			Vector3(0, SIZE.y / 2.0 - 0.01, 0))
	_inside.disabled = not open


func use_part(part: String) -> String:
	match part:
		"hair":
			return "hair" if not hair_collected else ""
		"flap":
			set_open(not open)
		"inside":
			return "contents" if open and not emptied else ""
	return ""


## After the view has shown a clue: the hair is taken.
func after_clue(clue: String) -> void:
	if clue == "hair":
		collect_hair()


func part_cursor(part: String) -> String:
	match part:
		"hair", "flap":
			return "inspect"
		"inside" when not emptied:
			return "inspect" if open else "inspect_blocked"
	return "hand_open"


func part_centre(part: String) -> Vector3:
	match part:
		"hair":
			return hair.global_transform * hair.get_aabb().get_center()
		"flap", "inside":
			return global_transform * Vector3(0, SIZE.y / 2.0, 0)
	return global_position


## The faint glow on what's still to find: the hair, then the way in (the
## flap while it's shut, the opening once it's up).
func glow_targets(found: Array) -> Array:
	var spots := []
	if "hair" not in found and not hair_collected:
		spots.append([hair, -1])
	if "contents" not in found and not emptied:
		spots.append([opening if open else flap, -1])
	return spots


func clue_shot(clue: String, eye: Vector3) -> Array:
	var up := global_basis.y.normalized()
	var front := global_basis.z.normalized()
	match clue:
		"hair":
			var at := hair.global_transform * hair.get_aabb().get_center()
			return [at + front * 0.12 + up * 0.05, at]
		"contents":
			var top := global_transform * Vector3(0, SIZE.y / 2.0, 0)
			var side := eye - top
			side -= up * side.dot(up)
			side = side.normalized() * 0.05 if side.length() > 0.001 else front * 0.05
			return [top + up * 0.26 + side, top - up * 0.06]
	return []


## How far the inspect view starts from it.
func view_distance() -> float:
	return 1.0   # the whole box in view, top and all


# ---- the flap ------------------------------------------------------------------------

func _build_flap(box_material: Material) -> void:
	var w := SIZE.x / 2.0
	var d := SIZE.z
	var uv0 := TOP_RECT.position / ATLAS_SIZE
	var uv1 := TOP_RECT.end / ATLAS_SIZE
	# Hinged at the back edge: z = 0 there, the front edge at z = d.
	var verts := PackedVector3Array([Vector3(-w, 0, 0), Vector3(w, 0, 0), Vector3(w, 0, d), Vector3(-w, 0, d)])
	var uvs := PackedVector2Array([Vector2(uv0.x, uv0.y), Vector2(uv1.x, uv0.y), Vector2(uv1.x, uv1.y), Vector2(uv0.x, uv1.y)])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var flap_material := (box_material.duplicate() if box_material else StandardMaterial3D.new()) as BaseMaterial3D
	flap_material.cull_mode = BaseMaterial3D.CULL_DISABLED   # its underside shows when it's up
	mesh.surface_set_material(0, flap_material)
	flap = MeshInstance3D.new()
	flap.name = "Flap"
	flap.mesh = mesh
	flap.position = Vector3(0, SIZE.y / 2.0 + 0.0015, -SIZE.z / 2.0)
	box_mesh.add_child(flap)
	# The dark inside, seen once the flap's up.
	var hole := PlaneMesh.new()
	hole.size = Vector2(SIZE.x - 0.01, SIZE.z - 0.01)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.17, 0.12, 0.09)
	dark.roughness = 0.9
	hole.material = dark
	opening = MeshInstance3D.new()
	opening.name = "Opening"
	opening.mesh = hole
	opening.position = Vector3(0, SIZE.y / 2.0 + 0.0008, 0)
	opening.visible = false
	box_mesh.add_child(opening)


func _add_shape(parent: Node3D, part: String, shape: Shape3D, at: Vector3) -> CollisionShape3D:
	var body := StaticBody3D.new()
	body.set_meta("part", part)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = at
	body.add_child(collision)
	parent.add_child(body)
	return collision


static func _box(size: Vector3) -> BoxShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	return shape
