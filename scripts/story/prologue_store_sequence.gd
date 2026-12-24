extends "res://scripts/story/story_director.gd"
## The store opening, beat by beat (the user's version). Each part has a
## script of its own in scripts/story/store/; this one has the order they come
## in, the people and things of the scene, and what Todd can do between beats.
##
## opening.gd
##   1. Todd starts behind the till, serving. The rookie is in aisle 2,
##      struggling with the cereal shelf.
##   2. The rookie gives up and comes over (or Todd goes to him first), asks
##      Todd to sort the shelf and takes over the till.
##   3. Todd tidies three messy spots. As he picks up the first box a woman
##      comes in; she browses, then waits at the counter.
## refund.gd
##   4. Back at the till the rookie asks for help: she wants a refund. Todd
##      questions her: pick the reply that exposes each lie.
## stranger.gd
##   5. Meanwhile a suspicious man walks in, lingers by the cereal, and leaves
##      without buying anything.
##   6. The rookie brings him up; Todd goes through the staff door into the
##      back room and checks the CCTV footage: scrub the tape and mark the
##      moment the man swaps a cereal box.
##   7. Todd finds the swapped box in aisle 2 and takes it.
## closing.gd
##   8. Closing time. The rookie splits the list: Todd counts the till, mops
##      up a spill and pulls the blinds; the rookie serves the last customer
##      and switches off the coffee machine. Then the lights.
##   9. Todd goes out of the front door into the street (street.tscn).
## Between beats Todd can look at things around the store and chat to
## shoppers (lines from the Phaser version of the store).
##
## All the words come from data/dialogue/prologue_store.json.

const DIALOGUE := "res://data/dialogue/prologue_store.json"

@export var rookie: CharacterBody3D
@export var till: Node3D
@export var door: Node3D
## Markers: RookieGreet, RefundSpot, SusPath*, SusLinger* (in path order).
@export var points: Node3D
## Messy spots in aisle 2: each has an Interactable child.
@export var mess: Node3D
@export var staff_door: Node3D
@export var npc_scene: PackedScene
## Where story NPCs are added.
@export var container: Node3D
## The back room (staff_room.tscn): its FromStore marker and Use/Monitors,
## Use/BackToShop interactables.
@export var staff_room: Node3D
## The woman's kettle and its box (scenes/props/refund_kettle.tscn) on the
## counter: hidden until she brings it in.
@export var refund_kettle: Node3D
## The woman with the refund and the suspicious man: fixed looks.
@export var lady_look := {}
@export var stranger_look := {}

## What the rookie's up to: aisle, walking, asking, cashier, done, suspicious,
## after, closing. It decides what he says when Todd talks to him.
var rookie_phase := "aisle"
## Todd has come over to hear what the rookie has to say.
var rookie_asked := false

var opening: Node
var refund: Node
var stranger: Node
var closing: Node

var _rookie_line := 0
var _blinds_down := false
## The close-up camera while a line has a focus, and the camera it took over from.
var _closeup: Camera3D
var _closeup_from: Camera3D


func _ready() -> void:
	Sound.surface = "tile"
	Sound.hush(1.0, 0.05)
	Sound.ambience("amb_store")
	Sound.music("mus_store_radio")   # the shop's own radio, up in the ceiling
	level_name = "store"
	dialogue_path = DIALOGUE
	speakers.rookie = rookie
	opening = _add_part(preload("res://scripts/story/store/opening.gd"))
	refund = _add_part(preload("res://scripts/story/store/refund.gd"))
	stranger = _add_part(preload("res://scripts/story/store/stranger.gd"))
	closing = _add_part(preload("res://scripts/story/store/closing.gd"))
	await _setup_story()
	opening.set_up()
	_setup_interactables()
	_pick_up()
	# Let the navigation bake and the NPCs settle first.
	for i in 5:
		await _tick()
	if _from != "":
		_show_room(_in_the_staff_room())   # (the pixel view is up by now)
	_play_beats()


func _beats() -> Array:
	return [
		["", opening.serve_and_swap],
		["shelf", opening.tidy_the_shelf],
		["refund", refund.play],
		["the man", stranger.hear_about_him],
		["cameras", stranger.check_the_cameras],
		["the box", stranger.find_the_box],
		["closing", closing.close_up_shop],
		["home time", closing.go_home],
	]


## What the later beats need to be told that the flags can't say.
func _to_save(beat: String) -> Dictionary:
	match beat:
		"cameras":
			return stranger.tape()
		"home time":
			return {"rookie": rookie.global_position}
	return {}


## Continuing a saved game: puts the shop the way it was as that beat began.
func _pick_up() -> void:
	var beats := _beats().map(func(b: Array) -> String: return b[0])
	var now := beats.find(_from)
	var past := func(beat: String) -> bool: return now >= beats.find(beat)
	if _from == "":
		return
	if _from == "shelf":
		opening.already_swapped()
	else:
		opening.already_tidied()
	if past.call("cameras"):
		stranger.already_left()
	if past.call("the box"):
		stranger.open_staff_room()
	if past.call("home time"):
		closing.already_closed()


func _in_the_staff_room() -> bool:
	var here := player.global_position
	return here.distance_to(staff_room.arrival.global_position) < here.distance_to(till.global_position)


# ---- between the beats ----------------------------------------------------------

func _setup_interactables() -> void:
	var talk: Node3D = Interactable.new()
	talk.prompt = "Talk"
	talk.reach = 2.6
	talk.priority = 5
	rookie.add_child(talk)
	talk.interacted.connect(_on_rookie)
	staff_room.get_node("Use/Monitors").enabled = false
	staff_room.get_node("Use/BackToShop").interacted.connect(stranger.leave_staff_room)


func _before_lines(it: Node3D) -> bool:
	if it.get_parent() == staff_door and flags.has("cameras_open"):
		return false   # the story handles the door now
	return super(it)


func _lines_key(it: Node3D) -> String:
	if it.action == "blinds":
		return "blinds_down" if _blinds_down else "blinds_up"
	return it.lines_key


func _do_action(action: String) -> void:
	match action:
		"blinds":
			Sound.play("blinds")
			set_blinds(not _blinds_down)


## The store window's blinds: all the way down, or rolled up.
func set_blinds(down: bool) -> void:
	_blinds_down = down
	if down:
		closing.blinds_down()
	var wall := get_node_or_null("../Fixtures/SideWall")
	if wall == null:
		return
	var blinds: CSGBox3D = wall.get_node("Blinds")
	blinds.size.y = 1.55 if down else 0.14
	blinds.position.y = 1.8 if down else 2.53
	wall.get_node("BlindsBar").position.y = 1.04 if down else 2.45
	for i in 4:
		var slat: Node3D = wall.get_node("Slat%d" % (i + 1))
		slat.visible = down
		slat.position.y = 1.3 + i * 0.35


func _on_rookie() -> void:
	match rookie_phase:
		"aisle", "walking":
			opening.requested = true   # Todd went to him: same conversation
		"cashier", "done":
			if not _ui.busy:
				await rookie_small_talk()
		"after":
			if not _ui.busy:
				await _talk(_lines.rookie_after[0])
		"closing":
			if not _ui.busy:
				await _talk(_lines.rookie_closing)
		"suspicious":
			rookie_asked = true


## A word with the rookie while he minds the till. The first of his lines sends
## Todd to aisle 2, so it's left out once the shelf is tidy.
func rookie_small_talk() -> void:
	var options: Array = _lines.rookie_idle
	if flags.has("shelf_tidied"):
		options = options.slice(1)
	await _talk(options[_rookie_line % options.size()])
	_rookie_line += 1


# ---- close-ups --------------------------------------------------------------------

## Close-ups for the lines named in the dialogue's "line_focus" table. At
## 16 px per metre a sticker or the inside of a kettle is a pixel or two, so
## for those lines a close-up camera takes over the view, then hands back.
##   store_sticker   the store's own price sticker on the box being tidied
##   kettle_sticker  the other shop's sticker on the refund kettle's box
##   kettle_inside   the lid swings open: the limescale inside the kettle
func _start_focus(focus: String) -> void:
	var shot := _focus_shot(focus)
	if shot.is_empty():
		return
	if _closeup == null:
		_closeup_from = player.get_viewport().get_camera_3d()
		_closeup = Camera3D.new()
		_closeup.name = "CloseUp"
		_closeup.fov = 35.0
		_closeup.near = 0.01
		add_child(_closeup)
	_closeup.global_position = shot[0]
	_closeup.look_at(shot[1], Vector3.UP)
	_closeup.current = true
	_ui.close_up = true


func _end_focus(_focus: String) -> void:
	if _closeup == null:
		return
	_ui.close_up = false
	if is_instance_valid(_closeup_from):
		_closeup_from.current = true
		if _closeup_from.has_method("snap"):
			_closeup_from.snap()
	_closeup.queue_free()
	_closeup = null


## [camera position, point to look at] for a focus, or [] if there's nothing to show.
func _focus_shot(focus: String) -> Array:
	# Flat, towards the game camera: close-ups look the same way the player does.
	var game_cam := _closeup_from if _closeup else player.get_viewport().get_camera_3d()
	var toward := game_cam.global_basis.z
	toward.y = 0.0
	toward = toward.normalized()
	match focus:
		"store_sticker":
			if opening.tidy_spot == null:
				return []
			var sticker := opening.tidy_spot.find_child("PriceSticker", true, false) as Node3D
			if sticker == null:
				return []
			var at := sticker.global_position
			return [at + Vector3.UP * 0.2 + toward * 0.1, at]
		"kettle_sticker":
			var at: Vector3 = refund_kettle.sticker_centre()
			var front: Vector3 = refund_kettle.price_sticker.global_basis.z.normalized()
			return [at + front * 0.16 + Vector3.UP * 0.03, at]
		"kettle_inside":
			refund_kettle.open_lid()
			var base: Vector3 = refund_kettle.kettle.global_position
			return [base + Vector3.UP * 0.55 + toward * 0.12, base + Vector3.UP * 0.06]
	return []


# ---- people -----------------------------------------------------------------------

func _point(marker: String) -> Vector3:
	return points.get_node(marker).global_position


## Someone for the story, coming in at the door.
func _spawn(look: Dictionary, look_seed: int, gender: int, build: int) -> CharacterBody3D:
	var npc: CharacterBody3D = npc_scene.instantiate()
	npc.role = "Idle"
	npc.look_seed = look_seed
	npc.gender = gender
	npc.build = build
	npc.outfit_overrides = look
	npc.position = container.to_local(door.door_point())
	container.add_child(npc)
	npc.fade_in()
	return npc
