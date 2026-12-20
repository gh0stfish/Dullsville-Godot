extends Node
## The store opening, beat by beat (the user's version):
##   1. Todd starts behind the till, serving. The rookie is in aisle 2,
##      struggling with the cereal shelf.
##   2. The rookie gives up and comes over (or Todd goes to him first), asks
##      Todd to sort the shelf and takes over the till.
##   3. Todd tidies three messy spots.
##   4. A woman comes in and goes straight to the counter for a refund. Todd
##      questions her: pick the reply that exposes each lie.
##   5. Meanwhile a suspicious man walks in, lingers by the cereal, and leaves
##      without buying anything.
##   6. The rookie brings him up; Todd goes through the staff door into the
##      back room and checks the CCTV monitors (the footage itself isn't
##      built yet).
## Between beats Todd can look at things around the store and chat to
## shoppers (lines from the Phaser version of the store).
##
## All the words come from data/dialogue/prologue_store.json. A line is
## [speaker, text] or [speaker, text, mood]; the mood picks the close-up
## portrait. Story progress is kept in `flags`, so a save system can store it.

signal flag_changed(flag: String, value: Variant)

const StoryUI := preload("res://scripts/ui/story_ui.gd")
const Interactable := preload("res://scripts/systems/interactable.gd")
const DIALOGUE := "res://data/dialogue/prologue_store.json"
const TODD_PORTRAITS := "res://assets/characters/todd/todd_portrait_%s%s.png"
const PORTRAITS := "res://assets/characters/portraits/%s_%s.png"

@export var player: CharacterBody3D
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
## The woman with the refund and the suspicious man: fixed looks.
@export var lady_look := {}
@export var stranger_look := {}
## Which of Todd's outfits his portraits show: "uniform" (the store) or "coat".
@export_enum("uniform", "coat") var todd_outfit := "uniform"

var flags := {}

var _ui: Node
var _lines := {}
var _names := {}
var _served := 0
var _tidied := 0
var _rookie_talk: Node3D
var _rookie_phase := "aisle"   # aisle, walking, asking, cashier, done, after
var _rookie_requested := false
var _rookie_line := 0
var _fumble_time := 0.0
var _stranger: CharacterBody3D
var _portrait_cache := {}


func _ready() -> void:
	_lines = JSON.parse_string(FileAccess.get_file_as_string(DIALOGUE))
	_names = _lines.speakers
	_ui = get_tree().get_first_node_in_group("story_ui")
	if _ui == null:   # running the store scene on its own
		_ui = StoryUI.new()
		get_tree().root.add_child.call_deferred(_ui)
		await _ui.ready
	till.customer_served.connect(_on_served)
	_setup_interactables()
	get_tree().node_added.connect(_on_node_added)
	# Let the navigation bake and the NPCs settle first.
	for i in 5:
		await get_tree().physics_frame
	_run()


func set_flag(flag: String, value: Variant = true) -> void:
	flags[flag] = value
	flag_changed.emit(flag, value)


func _physics_process(delta: float) -> void:
	# The rookie fiddling with the shelf until he gives up.
	if _rookie_phase == "aisle" and rookie:
		_fumble_time += delta
		rookie.is_interacting = fmod(_fumble_time, 1.6) < 0.5


func _run() -> void:
	# 1. Todd behind the till; the rookie in aisle 2, fighting the shelf.
	rookie.face(Vector3(0, 0, 1))
	_ui.set_objective(_lines.objectives.serve)
	await _talk(_lines.start)
	var waited := 0.0
	while not _rookie_requested and _served < 2 and waited < 25.0:
		await get_tree().physics_frame
		waited += get_physics_process_delta_time()

	# 2. He gives up and comes over, unless Todd went to him first.
	if not _rookie_requested:
		_rookie_phase = "walking"
		rookie.is_interacting = false
		var greet := _point("RookieGreet")   # across the counter from the till
		rookie.walk_speed = 1.9   # flustered
		rookie.walk_to(greet)
		while not _rookie_requested and rookie.flat_distance_to(greet) > 0.3:
			await get_tree().physics_frame
			if not rookie.is_walking() and rookie.flat_distance_to(greet) > 0.3:
				rookie.walk_to(greet)
	_rookie_phase = "asking"
	rookie.stop()
	rookie.is_interacting = false
	rookie.face(player.global_position - rookie.global_position)
	player.face(rookie.global_position - player.global_position)
	await _talk(_lines.rookie_asks)
	set_flag("rookie_asked")
	rookie.walk_speed = 1.4
	rookie.set_role("Cashier")
	_rookie_phase = "cashier"

	# 3. Tidy aisle 2.
	_ui.set_objective(_lines.objectives.shelf)
	for spot in mess.get_children():
		_interactable(spot).enabled = true
	while _tidied < mess.get_child_count():
		await get_tree().physics_frame
	await _talk(_lines.mess_done)
	set_flag("shelf_tidied")
	_rookie_phase = "done"

	# 4. The refund. The suspicious man comes in as she reaches the counter.
	var lady := _spawn(lady_look, 5150, 1, 1)
	await _walk(lady, door.inside_point())
	await _walk(lady, _point("RefundSpot"))
	lady.face(till.cashier_spot.global_position - lady.global_position)
	set_flag("suspicious_man_arrived")
	_suspicious_visit()
	await _talk(_lines.refund_call)
	_ui.set_objective(_lines.objectives.refund)
	var talk := Interactable.new()
	talk.prompt = "Talk"
	talk.reach = 2.6       # across the counter
	talk.priority = 10     # she comes before small talk
	lady.add_child(talk)
	await talk.interacted
	talk.enabled = false
	var won: bool = await _interrogation(lady)
	set_flag("refund_won", won)
	_ui.set_objective("")
	_send_out(lady)

	# 5-6. The rookie mentions the man; to the cameras.
	var wait_for_him := 0.0
	while is_instance_valid(_stranger) and wait_for_him < 60.0:
		await get_tree().physics_frame
		wait_for_him += get_physics_process_delta_time()
	await _talk(_lines.rookie_suspicious)
	_rookie_phase = "after"
	set_flag("cameras_open")
	_ui.set_objective(_lines.objectives.cameras)
	var staff := _interactable(staff_door)
	staff.prompt = "Staff room"
	staff.priority = 10
	await staff.interacted
	await _talk(_lines.staff_door)
	set_flag("entered_staff_room")
	staff.interacted.connect(_enter_staff_room)   # free to come and go now
	await _go_to(staff_room.arrival.global_position)
	_ui.set_objective(_lines.objectives.monitors)
	await _talk(_lines.staff_room_enter)
	var monitors := staff_room.get_node("Use/Monitors")
	monitors.enabled = true
	await monitors.interacted
	await _talk(_lines.monitors)
	set_flag("check_cameras")
	_lock(true)
	_ui.set_objective("")
	await _ui.fade(1.0, 1.0)
	_ui.show_card(_lines.to_be_continued)


## Questions the woman claim by claim. Two wrong answers and she gets her
## refund anyway. Returns true if Todd catches her out.
func _interrogation(lady: CharacterBody3D) -> bool:
	_lock(true)
	player.face(lady.global_position - player.global_position)
	await _say(_lines.refund_intro)
	var mistakes := 0
	for claim in _lines.refund_claims:
		var solved := false
		while not solved and mistakes < 2:
			await _say(claim.claim)
			var options: Array = claim.options
			var pick: int = await _ui.choose(options.map(func(o: Dictionary) -> String: return o.text))
			await _say(options[pick].reply)
			if options[pick].correct:
				solved = true
			else:
				mistakes += 1
		if mistakes >= 2:
			break
	var won := mistakes < 2
	await _say(_lines.refund_win if won else _lines.refund_lose)
	_ui.close()
	_lock(false)
	return won


## Walks in, wanders the aisles, lingers by the cereal, leaves.
func _suspicious_visit() -> void:
	_stranger = _spawn(stranger_look, 6060, 0, 1)
	_stranger.walk_speed = 1.5
	var look := Interactable.new()
	look.prompt = "Look"
	look.lines_key = "stranger_ignore"
	_stranger.add_child(look)
	await _walk(_stranger, door.inside_point())
	for marker in points.get_children():
		if not is_instance_valid(_stranger):
			return
		if marker.name.begins_with("SusPath") or marker.name.begins_with("SusLinger"):
			await _walk(_stranger, marker.global_position)
			if marker.name.begins_with("SusLinger") and is_instance_valid(_stranger):
				_stranger.face(-marker.global_basis.z)
				await get_tree().create_timer(5.0).timeout
	await _walk(_stranger, door.inside_point())
	await _walk(_stranger, door.outside_point())
	if is_instance_valid(_stranger):
		_stranger.queue_free()


func _send_out(npc: CharacterBody3D) -> void:
	await _walk(npc, door.inside_point())
	await _walk(npc, door.outside_point())
	if is_instance_valid(npc):
		npc.queue_free()


# ---- interactions -------------------------------------------------------------

func _setup_interactables() -> void:
	for spot in mess.get_children():
		var it := _interactable(spot)
		it.enabled = false
		it.interacted.connect(_tidy.bind(spot))
	_rookie_talk = Interactable.new()
	_rookie_talk.prompt = "Talk"
	_rookie_talk.reach = 2.6
	_rookie_talk.priority = 5
	rookie.add_child(_rookie_talk)
	_rookie_talk.interacted.connect(_on_rookie)
	staff_room.get_node("Use/Monitors").enabled = false
	staff_room.get_node("Use/BackToShop").interacted.connect(_leave_staff_room)
	for it in get_tree().get_nodes_in_group("interactables"):
		_connect_lines(it)


## Shoppers spawned later get their small talk hooked up too.
func _on_node_added(node: Node) -> void:
	if node.get_script() == Interactable:
		_connect_lines.call_deferred(node)


func _connect_lines(it: Node) -> void:
	if not is_instance_valid(it) or (it.lines_key == "" and it.action == "") 			or it.interacted.is_connected(_play_lines):
		return
	it.interacted.connect(_play_lines.bind(it))


## Look-at things, small talk and little actions (not the main story):
## do the interactable's action, then play its lines.
func _play_lines(it: Node3D) -> void:
	if _ui.busy:
		return
	if it.get_parent() == staff_door and flags.has("cameras_open"):
		return   # the story handles the door now
	if it.action != "":
		_do_action(it.action)
	var lines := _lines_for(it)
	it.uses += 1
	if lines.is_empty():
		return
	var npc := it.get_parent() as CharacterBody3D
	var holding := npc != null and "held" in npc
	if holding:
		npc.held = true
		npc.face(player.global_position - npc.global_position)
	await _talk(lines)
	if holding and is_instance_valid(npc):
		npc.held = false


## Which lines an interactable plays this time.
##   plain: the same lines every time
##   cycle: the next entry each visit, then the last one again and again
##   pick_one: a random entry; for people, one "personality" they keep, and
##     after the first chat a brush-off from "<key>_again" if there is one
func _lines_for(it: Node3D) -> Array:
	var key: String = it.lines_key
	if it.action == "blinds":
		key = "blinds_down" if _blinds_down else "blinds_up"
	if not _lines.has(key):
		return []
	var entry: Array = _lines[key]
	if it.cycle:
		return entry[mini(it.uses, entry.size() - 1)]
	if it.pick_one:
		if it.uses > 0 and _lines.has(key + "_again"):
			return _lines[key + "_again"].pick_random()
		if not it.has_meta("persona"):
			it.set_meta("persona", randi() % entry.size())
		return entry[it.get_meta("persona")]
	return entry


var _blinds_down := false


func _do_action(action: String) -> void:
	match action:
		"blinds":
			_set_blinds(not _blinds_down)


## The store window's blinds: all the way down, or rolled up.
func _set_blinds(down: bool) -> void:
	_blinds_down = down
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
	match _rookie_phase:
		"aisle", "walking":
			_rookie_requested = true   # Todd went to him: same conversation
		"cashier":
			if not _ui.busy:
				var options: Array = _lines.rookie_idle
				await _talk(options[_rookie_line % options.size()])
				_rookie_line += 1
		"after":
			if not _ui.busy:
				await _talk(_lines.rookie_after[0])


## Todd's first sale before the rookie takes over: a short exchange.
func _on_served(customer: Node3D) -> void:
	_served += 1
	if _served != 1 or flags.has("rookie_asked") or _ui.busy or not is_instance_valid(customer):
		return
	if till.cashier_spot.global_position.distance_to(player.global_position) > 1.0:
		return
	customer.held = true
	customer.face(player.global_position - customer.global_position)
	await _talk(_lines.customer_counter)
	if is_instance_valid(customer):
		customer.held = false


## Through a door: fade out, move Todd, put the camera on him, fade in.
func _go_to(where: Vector3) -> void:
	_lock(true)
	await _ui.fade(1.0, 0.35)
	player.global_position = where + Vector3(0, 0.05, 0)
	player.velocity = Vector3.ZERO
	var cam := player.get_viewport().get_camera_3d()
	if cam and cam.has_method("snap"):
		cam.snap()
	await get_tree().physics_frame
	await _ui.fade(0.0, 0.35)
	_lock(false)


func _enter_staff_room() -> void:
	if not _ui.busy and player.controls_enabled:
		await _go_to(staff_room.arrival.global_position)


func _leave_staff_room() -> void:
	if not _ui.busy and player.controls_enabled:
		await _go_to(_point("StaffDoorInside"))


func _tidy(spot: Node3D) -> void:
	var it := _interactable(spot)
	if not it.enabled:
		return
	it.enabled = false
	player.is_interacting = true
	await _talk([_lines.mess[_tidied % _lines.mess.size()]])
	player.is_interacting = false
	spot.visible = false
	_tidied += 1


func _interactable(node: Node) -> Node3D:
	for child in node.get_children():
		if child.get_script() == Interactable:
			return child
	return null


# ---- dialogue -------------------------------------------------------------------

## Shows lines, keeping the box open (for conversations with choices).
func _say(lines: Array) -> void:
	for line in lines:
		var speaker: String = line[0]
		var mood: String = line[2] if line.size() > 2 else "normal"
		var portrait := _portrait(speaker, mood)
		if speaker == "thought":
			await _ui.say("", line[1], true, portrait)
		else:
			await _ui.say(_names.get(speaker, speaker), line[1], false, portrait)


## A short scene: Todd can't move until it's over.
func _talk(lines: Array) -> void:
	_lock(true)
	await _say(lines)
	_ui.close()
	_lock(false)


## The close-up for a speaker and mood, or null if there isn't one yet.
func _portrait(speaker: String, mood: String) -> Texture2D:
	var key := speaker + ":" + mood
	if _portrait_cache.has(key):
		return _portrait_cache[key]
	var paths: Array[String] = []
	if speaker == "todd" or speaker == "thought":
		var outfit := "uniform_" if todd_outfit == "uniform" else ""
		paths = [TODD_PORTRAITS % [outfit, mood], TODD_PORTRAITS % [outfit, "normal"]]
	else:
		paths = [PORTRAITS % [speaker, mood], PORTRAITS % [speaker, "normal"]]
	var tex: Texture2D = null
	for path in paths:
		if ResourceLoader.exists(path):
			tex = load(path)
			break
	_portrait_cache[key] = tex
	return tex


func _lock(on: bool) -> void:
	player.controls_enabled = not on


# ---- NPC helpers -----------------------------------------------------------------

## Walks an NPC to a point; keeps trying if it gets pushed off course.
func _walk(npc: CharacterBody3D, point: Vector3) -> void:
	if not is_instance_valid(npc):
		return
	npc.walk_to(point)
	while is_instance_valid(npc) and npc.flat_distance_to(point) > 0.25:
		await get_tree().physics_frame
		if is_instance_valid(npc) and not npc.is_walking() and not npc.held and npc.flat_distance_to(point) > 0.25:
			npc.walk_to(point)


func _point(marker: String) -> Vector3:
	return points.get_node(marker).global_position


func _spawn(look: Dictionary, look_seed: int, gender: int, build: int) -> CharacterBody3D:
	var npc: CharacterBody3D = npc_scene.instantiate()
	npc.role = "Idle"
	npc.look_seed = look_seed
	npc.gender = gender
	npc.build = build
	npc.outfit_overrides = look
	npc.position = container.to_local(door.outside_point())
	container.add_child(npc)
	return npc
