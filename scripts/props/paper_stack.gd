extends Node3D
## What falls out of the swapped cereal box: the train ticket, with a letter
## folded in three behind it. Flat papers facing local +Z, origin at the
## middle of the stack; lay the node flat to put it on a table.
##
## In the inspect view (inspect_ui.gd), the ticket first, as it's on top
## (picking at the letter before that gets the ticket too):
##   ticket   zoom in and read it
##   letter   it's slid out from behind the ticket to the front, unfolded,
##            then zoomed in on: the "J.R." at the bottom
## The letter is three panels (its texture split in thirds along the
## creases), hinged so the top and bottom fold over the middle.

const Sound := preload("res://scripts/systems/sound.gd")
const TICKET := preload("res://assets/props/papers/train_ticket.png")
const LETTER := preload("res://assets/props/papers/letter.png")
const TICKET_SIZE := Vector2(0.096, 0.048)
const LETTER_SIZE := Vector2(0.128, 0.179)
const PAPER_BACK := Color(0.93, 0.91, 0.85)
## The letter coming out and opening: slide, then each fold.
const SLIDE_SECONDS := 0.45
const FOLD_SECONDS := 0.4
const PART_NAMES := {"ticket": "Train ticket", "letter": "Folded letter"}

var letter_open := false
var _ticket_read := false

var ticket: MeshInstance3D
var letter: Node3D
var _top_fold: Node3D
var _bottom_fold: Node3D
var _middle: MeshInstance3D
var _top_back: MeshInstance3D
var _letter_shape: CollisionShape3D


func _ready() -> void:
	var third := LETTER_SIZE.y / 3.0
	# The letter, folded, behind the ticket and peeking out past it.
	letter = Node3D.new()
	letter.name = "Letter"
	letter.position = Vector3(-0.012, -0.006, 0.0)
	letter.rotation.z = deg_to_rad(4.0)
	add_child(letter)
	_middle = _panel(letter, 1, Vector3.ZERO)
	_top_fold = Node3D.new()
	_top_fold.position = Vector3(0, third / 2.0, 0.0008)
	letter.add_child(_top_fold)
	_top_back = _panel(_top_fold, 0, Vector3(0, third / 2.0, 0))
	_bottom_fold = Node3D.new()
	_bottom_fold.position = Vector3(0, -third / 2.0, 0.0004)
	letter.add_child(_bottom_fold)
	_panel(_bottom_fold, 2, Vector3(0, -third / 2.0, 0))
	_top_fold.rotation.x = PI      # folded down over the middle
	_bottom_fold.rotation.x = -PI  # folded up under it
	# The ticket on top.
	ticket = _quad(TICKET, TICKET_SIZE, Vector2(1, 1), Vector2.ZERO)
	ticket.name = "Ticket"
	ticket.position = Vector3(0.006, 0.004, 0.003)
	ticket.rotation.z = deg_to_rad(-3.0)
	add_child(ticket)


## Slides the letter out in front of the ticket and unfolds it. Awaitable.
func open_letter(seconds_scale := 1.0) -> void:
	if letter_open:
		return
	letter_open = true
	if _letter_shape:
		(_letter_shape.shape as BoxShape3D).size = Vector3(LETTER_SIZE.x, LETTER_SIZE.y, 0.01)
	var slide := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	slide.tween_property(letter, "position", Vector3(0.0, 0.0, 0.009), SLIDE_SECONDS * seconds_scale)
	slide.tween_property(letter, "rotation:z", 0.0, SLIDE_SECONDS * seconds_scale)
	# The ticket goes aside, next to the letter, where it can still be read.
	slide.tween_property(ticket, "position", Vector3(LETTER_SIZE.x / 2.0 + TICKET_SIZE.x / 2.0 + 0.008, -0.035, 0.003),
			SLIDE_SECONDS * seconds_scale)
	slide.tween_property(ticket, "rotation:z", deg_to_rad(-8.0), SLIDE_SECONDS * seconds_scale)
	await slide.finished
	if seconds_scale == 1.0:
		Sound.play("paper")
	var unfold := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	unfold.tween_property(_top_fold, "rotation:x", 0.0, FOLD_SECONDS * seconds_scale)
	unfold.tween_property(_bottom_fold, "rotation:x", 0.0, FOLD_SECONDS * seconds_scale)
	await unfold.finished


## Matches another copy (the one just inspected): the letter opened.
func copy_state_from(other: Node3D) -> void:
	if other.letter_open and not letter_open:
		open_letter(0.01)


# ---- inspecting ---------------------------------------------------------------------

func make_inspectable() -> void:
	_add_body(ticket, "ticket", Vector3(TICKET_SIZE.x, TICKET_SIZE.y, 0.006))
	_letter_shape = _add_body(letter, "letter", Vector3(LETTER_SIZE.x, LETTER_SIZE.y / 3.0, 0.004))


func use_part(part: String) -> String:
	match part:
		"ticket":
			Sound.play("ticket")
			return "ticket"
		"letter":
			if not _ticket_read:
				return "ticket"
			open_letter()
			return "letter"
	return ""


## The letter takes a moment to come out and unfold before the view zooms in.
func clue_delay(clue: String) -> float:
	return SLIDE_SECONDS + FOLD_SECONDS * 2.0 + 0.1 if clue == "letter" else 0.0


func part_name(part: String) -> String:
	if part == "letter" and letter_open:
		return "Letter"
	return PART_NAMES.get(part, "")


func part_cursor(_part: String) -> String:
	return "inspect"


func part_centre(part: String) -> Vector3:
	return letter.global_position if part == "letter" else ticket.global_position


## The inspect view asks this as it opens and after every clue, so it's also
## how a fresh copy knows the ticket has been read.
func glow_targets(found: Array) -> Array:
	var spots := []
	_ticket_read = "ticket" in found
	if not _ticket_read:
		spots.append([ticket, -1])
	elif "letter" not in found:
		spots.append([_top_back if not letter_open else _middle, -1])
	return spots


## Close enough to read. The letter is framed on its lower half, where it's signed.
func clue_shot(clue: String, _eye: Vector3) -> Array:
	var front := global_basis.z.normalized()
	var up := global_basis.y.normalized()
	if clue == "letter":
		var at := global_transform * Vector3(0.0, -LETTER_SIZE.y * 0.28, 0.009)
		return [at + front * LETTER_SIZE.y * 1.1, at]
	var t := ticket.global_position
	return [t + front * TICKET_SIZE.x * 1.25 + up * 0.002, t]


func view_distance() -> float:
	return 0.42


## The view turns about the middle of the stack.
func view_centre() -> Vector3:
	return global_position


# ---- building it ------------------------------------------------------------------------

## One third of the letter (0 top, 1 middle, 2 bottom): the written side
## facing +Z, a plain back facing -Z.
func _panel(parent: Node3D, third: int, at: Vector3) -> MeshInstance3D:
	var size := Vector2(LETTER_SIZE.x, LETTER_SIZE.y / 3.0)
	var front := _quad(LETTER, size, Vector2(1, 1.0 / 3.0), Vector2(0, third / 3.0))
	front.position = at
	parent.add_child(front)
	var back := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	var plain := StandardMaterial3D.new()
	plain.albedo_color = PAPER_BACK
	plain.roughness = 0.85
	quad.material = plain
	back.mesh = quad
	back.position = at
	back.rotation.y = PI
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(back)
	return back if third == 0 else front


func _quad(texture: Texture2D, size: Vector2, uv_scale: Vector2, uv_offset: Vector2) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.roughness = 0.85
	material.uv1_scale = Vector3(uv_scale.x, uv_scale.y, 1)
	material.uv1_offset = Vector3(uv_offset.x, uv_offset.y, 0)
	quad.material = material
	var mesh := MeshInstance3D.new()
	mesh.mesh = quad
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh


func _add_body(parent: Node3D, part: String, size: Vector3) -> CollisionShape3D:
	var body := StaticBody3D.new()
	body.set_meta("part", part)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)
	return shape
