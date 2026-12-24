extends "res://scripts/story/store/store_part.gd"
## The store, beats 5 to 7: a man in a long coat walks in, swaps a cereal box
## and leaves without buying anything. The rookie brings him up, Todd finds the
## swap on the security cameras, and then the box itself.

const FootageUI := preload("res://scripts/ui/footage_ui.gd")
## The swap animation's length, and when in it the box lands on the shelf.
const SWAP_LENGTH := 3.2
const SWAP_PLACED := 2.1
## If he takes this long to go, the rookie brings him up anyway.
const PATIENCE := 60.0

var _man: CharacterBody3D
var _came_in := false

# The CCTV tape of his visit.
var _recording: Array = []
var _rec_time := 0.0
var _swap_window := Vector2(INF, INF)
var _box_down_at := INF


## The security cameras record him while he's in the shop.
func _physics_process(delta: float) -> void:
	if is_instance_valid(_man):
		_rec_time += delta
		_recording.append({"t": _rec_time, "pos": _man.global_position, "facing": _man.facing,
				"moving": _man.is_moving, "act": _man.is_interacting})


# ---- beats -----------------------------------------------------------------------

## 5. How the refund went is still on the rookie's mind, and then the man. He
## only brings him up once he's gone, so if Todd is over there before that it's
## the refund first, and small talk until then.
func hear_about_him() -> void:
	if not _came_in:   # picked up from a save: he comes in again
		visit()
	story.rookie_phase = "suspicious"
	_ui.set_objective(_lines.objectives.talk_rookie)
	_mark([[rookie, 2.3]])
	var refund_news: Array = _lines.rookie_after_refund_won if flags.get("refund_won", true) \
			else _lines.rookie_after_refund_lost
	var waited := 0.0
	while true:
		story.rookie_asked = false
		while not story.rookie_asked:
			await _tick()
			waited += get_physics_process_delta_time()
		rookie.face(player.global_position - rookie.global_position)
		if not is_instance_valid(_man) or (waited > PATIENCE and _swap_window.y < INF):
			break
		if refund_news.is_empty():
			await story.rookie_small_talk()
		else:
			await _talk(refund_news)
			refund_news = []
	_mark([])
	await _talk(refund_news + _lines.rookie_suspicious)
	set_flag("cameras_open")


## 6. Through the staff door, and the tape.
func check_the_cameras() -> void:
	story.rookie_phase = "after"
	_ui.set_objective(_lines.objectives.cameras)
	var staff := _interactable(story.staff_door)
	staff.prompt = "Staff room"
	staff.priority = 10
	_mark([[story.staff_door, 2.0]])
	await staff.interacted
	_mark([])
	await _talk(_lines.staff_door)
	set_flag("entered_staff_room")
	open_staff_room()
	await _go_to(staff_room.arrival.global_position, true)
	_ui.set_objective(_lines.objectives.monitors)
	await _talk(_lines.staff_room_enter)
	var monitors := staff_room.get_node("Use/Monitors")
	monitors.enabled = true
	_mark([[monitors, 1.9]])
	await monitors.interacted
	_mark([])
	_ui.set_objective("")   # it would cover the tape's clock
	monitors.enabled = false
	await _talk(_lines.monitors)
	set_flag("check_cameras")
	await _watch_footage()
	set_flag("footage_solved")


## 7. The box he left behind.
func find_the_box() -> void:
	_ui.set_objective(_lines.objectives.find_box)
	var box := swapped_box()
	var box_use := _interactable(box)
	box_use.enabled = true
	_mark([[box, 0.6]])
	await box_use.interacted
	_mark([])
	box_use.enabled = false
	await _talk(_lines.examine_swapped_box)
	Sound.play("box_pickup")
	box.visible = false
	set_flag("took_box")


# ---- saving, and picking it up from a save -----------------------------------------

## The tape has to be kept: it's what he really did, this time round.
func tape() -> Dictionary:
	return {"recording": _recording, "swap_window": _swap_window, "box_down_at": _box_down_at}


## He's been and gone. The box is on the shelf until Todd takes it.
func already_left() -> void:
	_came_in = true
	_recording = _saved.get("recording", [])
	_swap_window = _saved.get("swap_window", Vector2(INF, INF))
	_box_down_at = _saved.get("box_down_at", INF)
	swapped_box().visible = not flags.has("took_box")
	story.rookie_phase = "after"


## Todd can come and go through the staff door.
func open_staff_room() -> void:
	var staff := _interactable(story.staff_door)
	staff.prompt = "Staff room"
	staff.priority = 10
	staff.interacted.connect(_enter_staff_room)


# ---- his visit -------------------------------------------------------------------

func swapped_box() -> Node3D:
	return level.get_node("ClosingProps/SwappedBox")


## Walks in, wanders the aisles, lingers by the cereal, leaves.
func visit() -> void:
	_came_in = true
	set_flag("suspicious_man_arrived")
	_man = _spawn(story.stranger_look, 6060, 0, 1)
	Sound.play_at("door_chime", _man.global_position)
	speakers.stranger = _man
	_man.walk_speed = 1.5
	var look := Interactable.new()
	look.prompt = "Look"
	look.lines_key = "stranger_ignore"
	_man.add_child(look)
	await _walk(_man, door.inside_point())
	for marker in story.points.get_children():
		if not is_instance_valid(_man):
			return
		if marker.name.begins_with("SusPath") or marker.name.begins_with("SusLinger"):
			await _walk(_man, marker.global_position)
			if marker.name.begins_with("SusLinger") and is_instance_valid(_man):
				await _swap(-marker.global_basis.z)
	await _send_out(_man)


## Facing the shelf, the swap (character_sprite.gd "swap"): glance left, right,
## hand into the coat, box out, onto the shelf, one more glance, the real box
## tucked into the coat. 3.2 seconds.
func _swap(shelf: Vector3) -> void:
	_man.face(shelf)
	await _wait(0.6)
	if not is_instance_valid(_man):
		return
	_swap_window.x = _rec_time
	_box_down_at = _rec_time + SWAP_PLACED
	_man.is_interacting = true
	_man.action = "swap"
	await _wait(SWAP_PLACED)
	swapped_box().visible = true   # it's on the shelf now
	await _wait(SWAP_LENGTH - SWAP_PLACED)
	if not is_instance_valid(_man):
		return
	_man.is_interacting = false
	_man.action = ""
	_swap_window.y = _rec_time
	set_flag("box_swapped")
	await _wait(1.5)


# ---- the staff room and the tape ---------------------------------------------------

func _enter_staff_room() -> void:
	if not _ui.busy and player.controls_enabled:
		await _go_to(staff_room.arrival.global_position, true)


func leave_staff_room() -> void:
	if not _ui.busy and player.controls_enabled:
		await _go_to(_point("StaffDoorInside"))


## The tape: find the moment he swaps the box and mark it on the right camera.
func _watch_footage() -> void:
	_lock(true)
	var people := _hide_people()
	var ghost := _spawn(story.stranger_look, 6060, 0, 1)
	ghost.set_physics_process(false)
	ghost.visible = false
	var footage: Node = FootageUI.new()
	footage.setup(player.get_viewport().find_world_3d())
	footage.recording = _recording
	footage.ghost = ghost
	footage.prop = swapped_box()
	footage.prop_time = _box_down_at
	footage.cameras = [
		{"name": "BACK", "from": _point("FootageBackFrom"), "to": _point("FootageBackLook")},
		{"name": "AISLES", "from": _point("FootageAisleFrom"), "to": _point("FootageAisleLook")},
	]
	get_tree().root.add_child(footage)
	Sound.hush(0.15)   # just him and the tape
	footage.paused_by_story = true
	# (On touch screens the keys are buttons under the tape.)
	await _say(_lines.footage_help if footage.shows_keys() else _lines.footage_help.slice(0, 1))
	_ui.close()
	footage.paused_by_story = false
	var wrong := 0
	var solved := false
	while not solved:
		var mark: Array = await footage.marked
		var t: float = mark[0]
		var cam: int = mark[1]
		footage.paused_by_story = true
		var on_time := t >= _swap_window.x - 0.4 and t <= _swap_window.y + 0.6
		if on_time and cam == 1:
			solved = true
			await _say(_lines.thought_box_swap)
		elif on_time:
			await _say(_lines.footage_mark_wrong_angle)
		else:
			wrong += 1
			await _say(_lines.footage_mark_wrong)
			if wrong == 2:
				await _say(_lines.footage_hint_1)
			elif wrong >= 4:
				await _say(_lines.footage_hint_2)
		_ui.close()
		footage.paused_by_story = false
	footage.finish()
	Sound.hush(1.0)
	ghost.queue_free()
	_show_people(people)
	swapped_box().visible = true
	await _talk(_lines.footage_done)
	_lock(false)


## Everyone in the shop goes out of sight while the tape plays (it's the past).
func _hide_people() -> Array:
	var hidden: Array = []
	for npc in story.container.get_children() + [rookie]:
		if npc is Node3D and npc.visible:
			npc.visible = false
			hidden.append(npc)
	return hidden


func _show_people(people: Array) -> void:
	for npc in people:
		if is_instance_valid(npc):
			npc.visible = true
