extends "res://scripts/story/story_director.gd"
## The store opening, beat by beat (the user's version):
##   1. Todd starts behind the till, serving. The rookie is in aisle 2,
##      struggling with the cereal shelf.
##   2. The rookie gives up and comes over (or Todd goes to him first), asks
##      Todd to sort the shelf and takes over the till.
##   3. Todd tidies three messy spots. As he picks up the first box a woman
##      comes in; she browses, then waits at the counter.
##   4. Back at the till the rookie asks for help: she wants a refund. Todd
##      questions her: pick the reply that exposes each lie.
##   5. Meanwhile a suspicious man walks in, lingers by the cereal, and leaves
##      without buying anything.
##   6. The rookie brings him up; Todd goes through the staff door into the
##      back room and checks the CCTV footage: scrub the tape and mark the
##      moment the man swaps a cereal box.
##   7. Todd finds the swapped box in aisle 2 and takes it.
##   8. Closing time. The rookie splits the list: Todd counts the till, mops
##      up a spill and pulls the blinds; the rookie serves the last customer
##      and switches off the coffee machine. Then the lights.
##   9. Todd goes out of the front door into the street (street.tscn).
## Between beats Todd can look at things around the store and chat to
## shoppers (lines from the Phaser version of the store).
##
## All the words come from data/dialogue/prologue_store.json. A line is
## [speaker, text] or [speaker, text, mood]; the mood picks the close-up
## portrait. Story progress is kept in `flags`, so a save system can store it.

const FootageUI := preload("res://scripts/ui/footage_ui.gd")
const DIALOGUE := "res://data/dialogue/prologue_store.json"
const STREET := "res://scenes/exteriors/street.tscn"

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

var _served := 0
var _tidied := 0
var _rookie_talk: Node3D
var _rookie_phase := "aisle"   # aisle, walking, asking, cashier, done, suspicious, after, closing
var _rookie_requested := false
var _rookie_line := 0
var _fumble_time := 0.0
var _stranger: CharacterBody3D
var _lady: CharacterBody3D
var _lady_waiting := false   # she's at the counter

# The CCTV tape of the suspicious man's visit.
var _recording: Array = []
var _rec_time := 0.0
var _swap_window := Vector2(INF, INF)
var _swapped_box_at := INF
## The swap animation's length, and when in it the box lands on the shelf.
const SWAP_LENGTH := 3.2
const SWAP_PLACED := 2.1

# Closing time.
var _closing := false
var _jobs := {"till": false, "spill": false, "blinds": false, "customer": false, "coffee": false}
var _has_mop := false
var _late_customer: Node3D
var _goodnight := false   # the rookie's saying goodnight: his own jobs stop

var _serve_use: Node3D
var _serves := 0
var _rookie_asked := false   # Todd has come over to hear what he has to say
## The close-up camera while a line has a focus, and the camera it took over from.
var _closeup: Camera3D
var _closeup_from: Camera3D
## The messy spot being tidied (for the store-sticker close-up).
var _tidy_spot: Node3D


func _ready() -> void:
	Sound.surface = "tile"
	Sound.hush(1.0, 0.05)
	Sound.ambience("amb_store")
	Sound.music("mus_store_radio")   # the shop's own radio, up in the ceiling
	dialogue_path = DIALOGUE
	speakers.rookie = rookie
	await _setup_story()
	till.customer_served.connect(_on_served)
	_setup_interactables()
	# Let the navigation bake and the NPCs settle first.
	for i in 5:
		await _tick()
	_run()


func _physics_process(delta: float) -> void:
	# The rookie fiddling with the shelf until he gives up.
	if _rookie_phase == "aisle" and rookie:
		_fumble_time += delta
		rookie.is_interacting = fmod(_fumble_time, 1.6) < 0.5
	# Todd serves at the till himself until the rookie takes over.
	if _serve_use:
		var can_serve: bool = _rookie_phase in ["aisle", "walking"] and till.player_can_serve()
		if can_serve != _serve_use.enabled:
			_serve_use.enabled = can_serve
			_mark([[_serve_use, 1.3]] if can_serve else [])
	# The security cameras record the suspicious man while he's in the shop.
	if is_instance_valid(_stranger):
		_rec_time += delta
		_recording.append({"t": _rec_time, "pos": _stranger.global_position, "facing": _stranger.facing,
				"moving": _stranger.is_moving, "act": _stranger.is_interacting})


func _run() -> void:
	# 1. Todd behind the till; the rookie in aisle 2, fighting the shelf.
	rookie.face(Vector3(0, 0, 1))
	_ui.set_objective(_lines.objectives.serve)
	await _talk(_lines.start)
	var waited := 0.0
	while not _rookie_requested and _served < 2 and waited < 35.0:
		await _tick()
		waited += get_physics_process_delta_time()

	# 2. He gives up and comes over, unless Todd went to him first.
	if not _rookie_requested:
		_rookie_phase = "walking"
		rookie.is_interacting = false
		var greet := _point("RookieGreet")   # across the counter from the till
		rookie.walk_speed = 1.9   # flustered
		rookie.walk_to(greet)
		while not _rookie_requested and rookie.flat_distance_to(greet) > 0.3:
			await _tick()
			if not rookie.is_walking() and rookie.flat_distance_to(greet) > 0.3:
				rookie.walk_to(greet)
	_rookie_phase = "asking"
	rookie.stop()
	rookie.is_interacting = false
	rookie.face(player.global_position - rookie.global_position)
	player.face(rookie.global_position - player.global_position)
	await _talk(_lines.rookie_asks)
	set_flag("rookie_asked")
	_mark([])
	# Todd can leave the booth now.
	get_node("../PlayerWalls/BoothGate/Shape").set_deferred("disabled", true)
	rookie.walk_speed = 1.4
	rookie.set_role("Cashier")
	_rookie_phase = "cashier"

	# 3. Tidy aisle 2.
	_update_shelf_objective()
	for spot in mess.get_children():
		_interactable(spot).enabled = true
	while _tidied < mess.get_child_count():
		await _tick()
	_mark([])
	await _talk(_lines.mess_done)
	set_flag("shelf_tidied")
	_rookie_phase = "done"

	# 4. The refund. She came in with the first box (_tidy) and is at the
	# counter by now, or nearly. The rookie doesn't shout across the shop: he
	# waits for Todd to come back.
	var lady := _lady
	_refund_on_the_counter()
	_ui.set_objective(_lines.objectives.back_to_till)
	_mark([[rookie, 2.3]])
	await _wait_until_near(rookie, EARSHOT)
	while not refund_kettle.visible or _ui.busy:
		await _tick()
	_mark([])
	rookie.face(player.global_position - rookie.global_position)
	await _talk(_lines.refund_call)
	_ui.set_objective(_lines.objectives.refund)
	var talk := Interactable.new()
	talk.prompt = "Talk"
	talk.reach = 2.6       # across the counter
	talk.priority = 10     # she comes before small talk
	lady.add_child(talk)
	_mark([[lady, 2.3]])
	await talk.interacted
	_mark([])
	talk.enabled = false
	var won: bool = await _interrogation(lady)
	set_flag("refund_won", won)
	# Refunded: the rookie takes the kettle behind the counter. Caught out
	# ("Keep your stupid kettle."): she leaves it there.
	if not won:
		refund_kettle.visible = false
	_send_out(lady)

	# 5-6. The rookie: how the refund went is still on his mind, and then the
	# man. He only brings him up once he's gone, so if Todd is over there before
	# that it's the refund first, and small talk until then.
	_rookie_phase = "suspicious"
	_ui.set_objective(_lines.objectives.talk_rookie)
	_mark([[rookie, 2.3]])
	var refund_news: Array = _lines.rookie_after_refund_won if won else _lines.rookie_after_refund_lost
	var wait_for_him := 0.0
	while true:
		_rookie_asked = false
		while not _rookie_asked:
			await _tick()
			wait_for_him += get_physics_process_delta_time()
		rookie.face(player.global_position - rookie.global_position)
		if not is_instance_valid(_stranger) or wait_for_him > 60.0:
			break
		if refund_news.is_empty():
			await _rookie_small_talk()
		else:
			await _talk(refund_news)
			refund_news = []
	_mark([])
	await _talk(refund_news + _lines.rookie_suspicious)
	_rookie_phase = "after"
	set_flag("cameras_open")
	_ui.set_objective(_lines.objectives.cameras)
	var staff := _interactable(staff_door)
	staff.prompt = "Staff room"
	staff.priority = 10
	_mark([[staff_door, 2.0]])
	await staff.interacted
	_mark([])
	await _talk(_lines.staff_door)
	set_flag("entered_staff_room")
	staff.interacted.connect(_enter_staff_room)   # free to come and go now
	await _go_to(staff_room.arrival.global_position)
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

	# 7. The box he left behind.
	_ui.set_objective(_lines.objectives.find_box)
	var box_use := _interactable(_swapped_box())
	box_use.enabled = true
	_mark([[_swapped_box(), 0.6]])
	await box_use.interacted
	_mark([])
	box_use.enabled = false
	await _talk(_lines.examine_swapped_box)
	Sound.play("box_pickup")
	_swapped_box().visible = false
	set_flag("took_box")

	# 8. Closing time.
	await _closing_time()

	# 9. Out the front door and into the street: the level ends in the
	# doorway (there's nothing outside, and the gate keeps Todd in).
	get_node("../LookAt/FrontDoor").enabled = false   # "my shift isn't over yet"
	_ui.set_objective(_lines.objectives.go_home)
	var way_out: Node3D = door.doorway()
	_mark([[way_out, 1.2]])
	while player.global_position.distance_to(way_out.global_position) > 1.4:
		await _tick()
	_mark([])
	_lock(true)
	_ui.set_objective("")
	Sound.play("door_chime")
	Sound.ambience("", 0.8)
	await _ui.fade(1.0, 0.8)
	set_flag("left_store")
	_change_level(STREET)




## Closing time: evening, the list split between Todd and the rookie, then
## the lights. Returns when the rookie sends Todd home.
func _closing_time() -> void:
	_lock(true)
	await _ui.fade(1.0, 0.8)
	_ui.set_objective("")
	_ui.show_card(_lines.closing_card)
	Sound.ambience("amb_fridges")   # the vents are off, and there's nobody left to browse
	_closing = true
	door.enabled = false
	refund_kettle.visible = false   # put away by the evening
	for npc in get_tree().get_nodes_in_group("shoppers"):
		npc.queue_free()
	_evening()
	_set_blinds(false)
	get_node("../ClosingProps/Spill").visible = true
	player.global_position = _point("ClosingStart") + Vector3(0, 0.05, 0)
	player.velocity = Vector3.ZERO
	rookie.global_position = till.cashier_spot.global_position
	rookie.set_role("Cashier")
	_rookie_phase = "closing"
	var cam := player.get_viewport().get_camera_3d()
	if cam and cam.has_method("snap"):
		cam.snap()
	await get_tree().create_timer(2.0, false).timeout
	_ui.show_card("")
	await _ui.fade(0.0, 0.8)
	_lock(false)
	rookie.face(player.global_position - rookie.global_position)
	player.face(rookie.global_position - player.global_position)
	await _talk(_lines.closing_split)
	_make_closing_jobs()
	# The daytime look-at line ("lights go last") would contradict closing.
	get_node("../LookAt/LightSwitch").enabled = false
	_update_closing_objective()
	_rookie_closing_half()   # he gets on with his half meanwhile
	while not _all_jobs_done():
		await _tick()
	_ui.set_objective(_lines.objectives.lights)
	_mark([[get_node("../ClosingProps/Lights"), 1.6]])
	while not flags.has("lights_off"):
		await _tick()
	_mark([])
	await get_tree().create_timer(1.0, false).timeout
	while _ui.busy:
		await _tick()
	# The rookie comes over to say goodnight (dropping whatever he was doing:
	# his half of the jobs is done by now).
	_goodnight = true
	rookie.set_role("Idle")
	var near_todd := player.global_position + (rookie.global_position - player.global_position).normalized() * 1.4
	var walked := 0.0
	rookie.walk_to(near_todd)
	while rookie.flat_distance_to(near_todd) > 0.4 and walked < 20.0:
		await _tick()
		walked += get_physics_process_delta_time()
		if not rookie.is_walking():
			rookie.walk_to(near_todd)
	rookie.stop()
	rookie.face(player.global_position - rookie.global_position)
	player.face(rookie.global_position - player.global_position)
	await _talk(_lines.closing_goodnight if flags.get("refund_won", true) else _lines.closing_goodnight_lost)
	set_flag("shift_ended")


func _make_closing_jobs() -> void:
	var props := get_node("../ClosingProps")
	var look := get_node("../LookAt")
	var jobs := [
		["CountTill", look.get_node("Register").global_position, "Count the till", 1.3, _count_till],
		["TakeMop", look.get_node("Mop").global_position, "Take the mop", 1.2, _take_mop],
		["MopSpill", props.get_node("Spill").global_position, "Mop", 1.3, _mop_spill],
		["Lights", look.get_node("LightSwitch").global_position, "Lights", 1.0, _lights],
	]
	for j in jobs:
		var it: Node3D = Interactable.new()
		it.name = j[0]
		it.prompt = j[2]
		it.reach = j[3]
		it.priority = 10
		props.add_child(it)
		it.global_position = j[1]
		it.interacted.connect((j[4] as Callable).bind(it))


func _all_jobs_done() -> bool:
	for job in _jobs:
		if not _jobs[job]:
			return false
	return true


func _job_done(job: String, it: Node3D = null) -> void:
	_jobs[job] = true
	if it:
		it.enabled = false
	set_flag("closing_" + job)
	_update_closing_objective()


func _update_closing_objective() -> void:
	if _all_jobs_done():
		return
	var props := get_node("../ClosingProps")
	var todo: Array = []
	if not _jobs.till:
		todo.append([props.get_node("CountTill"), 1.4])
	if not _jobs.spill:
		todo.append([props.get_node("MopSpill") if _has_mop else props.get_node("TakeMop"), 1.4])
	if not _jobs.blinds:
		todo.append([get_node("../LookAt/Window"), 1.9])
	_mark(todo)
	var o: Dictionary = _lines.objectives
	var rows := [o.closing_mine]
	for job in ["till", "spill", "blinds"]:
		rows.append(("[x] " if _jobs[job] else "[ ] ") + o["closing_" + job])
	rows.append(o.closing_rookie)
	for job in ["customer", "coffee"]:
		rows.append(("[x] " if _jobs[job] else "[ ] ") + o["closing_" + job])
	_ui.set_objective("\n".join(rows))


func _count_till(it: Node3D) -> void:
	if _ui.busy or _jobs.till:
		return
	if not till._queue.is_empty() or (is_instance_valid(_late_customer) and not _jobs.customer):
		await _talk(_lines.closing_till_wait)
		return
	player.is_interacting = true
	Sound.play("coins")
	await _talk(_lines.closing_till)
	player.is_interacting = false
	_job_done("till", it)


func _take_mop(_it: Node3D) -> void:
	if _ui.busy:
		return
	if _has_mop or _jobs.spill:
		await _talk(_lines.closing_mop_have)
		return
	_has_mop = true
	# He takes it off the wall (the 3D mop goes when it's in his hands).
	_lock(true)
	player.face(_it.global_position - player.global_position)
	player.action = "mop_pickup"
	await get_tree().create_timer(0.35, false).timeout
	get_node("../Fixtures/BackWall/Mop").visible = false
	await get_tree().create_timer(0.3, false).timeout
	player.action = "mop_hold"   # and carries it over to the spill
	_lock(false)
	_update_closing_objective()
	await _talk(_lines.closing_mop_take)


func _mop_spill(it: Node3D) -> void:
	if _ui.busy or _jobs.spill:
		return
	if not _has_mop:
		await _talk(_lines.closing_spill_look)
		return
	# Mopping it up: the mop swept back and forth over the spill.
	_lock(true)
	player.face(it.global_position - player.global_position)
	player.action = "mop"
	for i in 3:
		Sound.play("mop", 1.0, 0.1)
		await get_tree().create_timer(0.68, false).timeout
	await _talk(_lines.closing_spill_done)
	get_node("../ClosingProps/Spill").visible = false
	player.action = ""   # puts it back
	_has_mop = false
	get_node("../Fixtures/BackWall/Mop").visible = true
	_job_done("spill", it)


func _lights(it: Node3D) -> void:
	if _ui.busy or flags.has("lights_off"):
		return
	if not _all_jobs_done():
		await _talk(_lines.closing_lights_not_yet)
		return
	it.enabled = false
	Sound.play("light_switch")
	Sound.music("", 0.15)   # the radio goes off with the lights: just the fridges now
	_lights_off()
	_ui.set_objective("To do:\n[x] " + _lines.objectives.lights)
	await _talk(_lines.closing_lights_off)
	set_flag("lights_off")


## The rookie's half: serve the last customer, then the coffee machine.
func _rookie_closing_half() -> void:
	await get_tree().create_timer(0.5, false).timeout
	_late_customer = door.spawn(true)   # straight to the counter
	speakers.customer = _late_customer
	var served := [false]
	var on_served := func(c: Node3D) -> void:
		if c == _late_customer:
			served[0] = true
			c.held = true
	till.customer_served.connect(on_served)
	while not served[0] and is_instance_valid(_late_customer):
		await _tick()
	till.customer_served.disconnect(on_served)
	await _bark(_lines.customer_late, _late_customer)
	if is_instance_valid(_late_customer):
		_late_customer.held = false
	_job_done("customer")
	await get_tree().create_timer(1.0, false).timeout
	rookie.set_role("Idle")
	rookie.walk_speed = 2.0   # it's closing time; he wants to go home too
	await _walk(rookie, _point("CoffeeSpot"))
	rookie.face(Vector3(0, 0, 1))
	rookie.is_interacting = true
	await get_tree().create_timer(1.5, false).timeout
	rookie.is_interacting = false
	get_node("../Fixtures/CoffeeStation/Machine1Light").visible = false
	Sound.play_at("coffee_off", rookie.global_position)
	var coffee := get_node("../LookAt/Coffee")
	coffee.lines_key = "examine_coffee_off"
	coffee.cycle = false
	coffee.prompt = "Look"
	_job_done("coffee")
	await _bark(_lines.rookie_coffee_done)
	# Back to the till, unless it's time to say goodnight first.
	await _walk(rookie, till.cashier_spot.global_position, func() -> bool: return not _goodnight)
	if _goodnight or not is_inside_tree():
		return
	rookie.walk_speed = 1.4
	rookie.set_role("Cashier")


## Someone speaking up when there's a gap in the conversation, but only if
## Todd is close enough to hear (nobody talks to an empty room).
func _bark(lines: Array, speaker: Node3D = null) -> void:
	while is_inside_tree() and (_ui.busy or not player.controls_enabled):
		await _tick()
	if not is_inside_tree():
		return
	var who := speaker if speaker else rookie
	if is_instance_valid(who) and who.global_position.distance_to(player.global_position) <= EARSHOT * 1.5:
		await _talk(lines)


func _update_shelf_objective() -> void:
	_ui.set_objective(_lines.objectives.shelf % [_tidied, mess.get_child_count()])
	var left: Array = []
	for spot in mess.get_children():
		if spot.visible:
			left.append([spot, 0.9])
	_mark(left)


func _evening() -> void:
	var sun: DirectionalLight3D = get_node("../Lighting/Sun")
	sun.light_energy = 0.1
	sun.light_color = Color(0.5, 0.58, 0.85)
	var env: Environment = get_node("../Lighting/WorldEnvironment").environment
	env.ambient_light_energy = 0.28


func _lights_off() -> void:
	for light in get_node("../Lighting/StoreLights").get_children():
		light.visible = false
	var env: Environment = get_node("../Lighting/WorldEnvironment").environment
	env.ambient_light_energy = 0.1


## The tape: find the moment he swaps the box and mark it on the right camera.
func _watch_footage() -> void:
	_lock(true)
	var people := _hide_people()
	var ghost := _spawn(stranger_look, 6060, 0, 1)
	ghost.set_physics_process(false)
	ghost.visible = false
	var footage: Node = FootageUI.new()
	footage.setup(player.get_viewport().find_world_3d())
	footage.recording = _recording
	footage.ghost = ghost
	footage.prop = _swapped_box()
	footage.prop_time = _swapped_box_at
	var view := get_node("../StoryPoints")
	footage.cameras = [
		{"name": "BACK", "from": view.get_node("FootageBackFrom").global_position,
			"to": view.get_node("FootageBackLook").global_position},
		{"name": "AISLES", "from": view.get_node("FootageAisleFrom").global_position,
			"to": view.get_node("FootageAisleLook").global_position},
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
	_swapped_box().visible = true
	await _talk(_lines.footage_done)
	_lock(false)


## Everyone in the shop goes out of sight while the tape plays (it's the past).
func _hide_people() -> Array:
	var hidden: Array = []
	for npc in container.get_children() + [rookie]:
		if npc is Node3D and npc.visible:
			npc.visible = false
			hidden.append(npc)
	return hidden


func _show_people(people: Array) -> void:
	for npc in people:
		if is_instance_valid(npc):
			npc.visible = true


func _swapped_box() -> Node3D:
	return get_node("../ClosingProps/SwappedBox")


## Questions the woman claim by claim. Two wrong answers and she gets her
## refund anyway. Returns true if Todd catches her out.
func _interrogation(lady: CharacterBody3D) -> bool:
	_lock(true)
	player.face(lady.global_position - player.global_position)
	# "Look first. Talk second." Todd looks for himself: the clue lines play
	# when he finds them in the inspect view. What he misses he can't use: an
	# answer that "needs" a clue is only there once it's been found. Until then
	# he can ask for another look instead, which costs nothing.
	var clue_lines: Dictionary = _lines.inspect.refund_kettle   # clue -> line text
	var intro: Array = _lines.refund_intro
	await _say(intro.filter(func(l: Array) -> bool: return not clue_lines.values().has(l[1])))
	_ui.close()
	var found: Array = await _look_for_yourself(refund_kettle.get_node("Inspect"), intro, clue_lines)
	var mistakes := 0
	for claim in _lines.refund_claims:
		var solved := false
		while not solved and mistakes < 2:
			await _say(claim.claim)
			var options: Array = claim.options
			options = options.map(func(o: Dictionary) -> Dictionary:
				if not o.has("needs") or o.needs in found:
					return o
				return {"text": _lines.refund_look_again, "look": true})
			var pick: int = await _ui.choose(options.map(func(o: Dictionary) -> String: return o.text),
					_names.get("todd", "Todd"), _portrait("todd", "normal"))
			if options[pick].has("look"):
				await _say(_lines.refund_looking)
				_ui.close()
				found = await _look_for_yourself(refund_kettle.get_node("Inspect"), intro, clue_lines)
				continue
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


## Lets Todd move again until he's inspected `thing` (inspect mode, then
## interact) and put it down. Each clue found plays its line from `lines`.
## Returns the clues found.
func _look_for_yourself(thing: Node3D, lines: Array, clue_lines: Dictionary) -> Array:
	var before: String = _ui.objective
	_ui.set_objective(_lines.objectives.inspect_kettle)
	_mark([[thing, 0.6]])
	var play_clue := func(clue: String) -> void:
		for line in lines:
			if line[1] == clue_lines.get(clue, ""):
				await _say_line(line)
				_ui.close()
	thing.found.connect(play_clue)
	_lock(false)
	var found: Array = await thing.inspected
	# A clue line might still be up as the view is put down.
	while _ui.busy:
		await _tick()
	thing.found.disconnect(play_clue)
	_lock(true)
	_mark([])
	_ui.set_objective(before)
	return found


## Walks in, wanders the aisles, lingers by the cereal, leaves.
func _suspicious_visit() -> void:
	_stranger = _spawn(stranger_look, 6060, 0, 1)
	Sound.play_at("door_chime", _stranger.global_position)
	speakers.stranger = _stranger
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
				# Facing the shelf, the swap (character_sprite.gd "swap"): glance
				# left, right, hand into the coat, box out, onto the shelf, one more
				# glance, the real box tucked into the coat. 3.2 seconds.
				var shelf: Vector3 = -marker.global_basis.z
				_stranger.face(shelf)
				await get_tree().create_timer(0.6, false).timeout
				if not is_instance_valid(_stranger):
					return
				_swap_window.x = _rec_time
				_swapped_box_at = _rec_time + SWAP_PLACED
				_stranger.is_interacting = true
				_stranger.action = "swap"
				await get_tree().create_timer(SWAP_PLACED, false).timeout
				_swapped_box().visible = true   # it's on the shelf now
				await get_tree().create_timer(SWAP_LENGTH - SWAP_PLACED, false).timeout
				if not is_instance_valid(_stranger):
					return
				_stranger.is_interacting = false
				_stranger.action = ""
				_swap_window.y = _rec_time
				set_flag("box_swapped")
				await get_tree().create_timer(1.5, false).timeout
	await _send_out(_stranger)


func _send_out(npc: CharacterBody3D) -> void:
	await _walk(npc, door.inside_point())
	if is_instance_valid(npc):
		await _walk(npc, door.door_point())
	if is_instance_valid(npc):
		npc.fade_away()


## The woman with the refund comes in as Todd picks up the first box, and has
## a look round like anyone else.
func _lady_comes_in() -> void:
	_lady = _spawn(lady_look, 5150, 1, 1)
	Sound.play_at("door_chime", _lady.global_position)
	speakers.lady = _lady
	_lady.came_from_outside = true
	_lady.set_role("Browsing")


## She's seen enough: over to the counter, where she waits.
func _lady_to_counter() -> void:
	_lady.set_role("Idle")
	await _walk(_lady, _point("RefundSpot"))
	_lady.face(till.cashier_spot.global_position - _lady.global_position)
	_lady_waiting = true


## Once she's at the counter and the shelf is tidy, the kettle goes on the
## counter, and the suspicious man comes in.
func _refund_on_the_counter() -> void:
	while not _lady_waiting:
		await _tick()
	refund_kettle.visible = true
	set_flag("suspicious_man_arrived")
	_suspicious_visit()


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
	_serve_use = Interactable.new()
	_serve_use.name = "ServeUse"
	_serve_use.prompt = "Serve"
	_serve_use.reach = 1.5
	_serve_use.priority = 10
	_serve_use.enabled = false
	get_node("../LookAt/Register").add_child(_serve_use)
	_serve_use.interacted.connect(_serve_customer)
	staff_room.get_node("Use/Monitors").enabled = false
	staff_room.get_node("Use/BackToShop").interacted.connect(_leave_staff_room)


var _blinds_down := false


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
			_set_blinds(not _blinds_down)


## The store window's blinds: all the way down, or rolled up.
func _set_blinds(down: bool) -> void:
	_blinds_down = down
	if _closing and down and not _jobs.blinds:
		# They stay down for the night, like the other jobs once they're done.
		_job_done.call_deferred("blinds", get_node("../LookAt/Window"))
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
		"cashier", "done":
			if not _ui.busy:
				await _rookie_small_talk()
		"after":
			if not _ui.busy:
				await _talk(_lines.rookie_after[0])
		"closing":
			if not _ui.busy:
				await _talk(_lines.rookie_closing)
		"suspicious":
			_rookie_asked = true


## A word with the rookie while he minds the till. The first of his lines sends
## Todd to aisle 2, so it's left out once the shelf is tidy.
func _rookie_small_talk() -> void:
	var options: Array = _lines.rookie_idle
	if flags.has("shelf_tidied"):
		options = options.slice(1)
	await _talk(options[_rookie_line % options.size()])
	_rookie_line += 1


func _on_served(_customer: Node3D) -> void:
	_served += 1
	Sound.play_at("register", till.serve_spot.global_position)


## Todd rings up the customer at the counter (before the rookie takes over).
func _serve_customer() -> void:
	if _ui.busy or not till.player_can_serve():
		return
	var customer: Node3D = till._queue[0]
	speakers.customer = customer
	customer.held = true
	customer.face(player.global_position - customer.global_position)
	player.is_interacting = true
	var lines: Array = _lines.customer_counter if _serves == 0 else _lines.customer_counter_quick.pick_random()
	await _talk(lines)
	player.is_interacting = false
	_serves += 1
	if is_instance_valid(customer):
		customer.held = false
		till.serve_now()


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
			if _tidy_spot == null:
				return []
			var sticker := _tidy_spot.find_child("PriceSticker", true, false) as Node3D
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


## Through a door: fade out, move Todd, put the camera on him, fade in.
func _go_to(where: Vector3) -> void:
	_lock(true)
	Sound.play("door_open")
	await _ui.fade(1.0, 0.35)
	player.global_position = where + Vector3(0, 0.05, 0)
	player.velocity = Vector3.ZERO
	var cam := player.get_viewport().get_camera_3d()
	if cam and cam.has_method("snap"):
		cam.snap()
	await _tick()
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
	if _lady == null:
		_lady_comes_in()   # with the first box
	player.action = ""
	player.is_interacting = true
	_tidy_spot = spot
	Sound.play("shelf")
	await _talk([_lines.mess[_tidied % _lines.mess.size()]])
	player.is_interacting = false
	spot.visible = false
	_tidied += 1
	if _tidied == mess.get_child_count() - 1:
		_lady_to_counter()   # one to go: she's there before Todd is
	# He carries what he's picked up until the shelf is done.
	player.action = "carry" if _tidied < mess.get_child_count() else ""
	if _tidied < mess.get_child_count():
		_update_shelf_objective()


# ---- dialogue -------------------------------------------------------------------

# ---- NPC helpers -----------------------------------------------------------------

## Walks an NPC to a point; keeps trying if it gets pushed off course. Gives
## up if `keep_going` (optional) says to stop, or the level has been left.
func _walk(npc: CharacterBody3D, point: Vector3, keep_going := Callable()) -> void:
	if not is_instance_valid(npc):
		return
	npc.walk_to(point)
	while is_inside_tree() and is_instance_valid(npc) and npc.flat_distance_to(point) > 0.25 			and (not keep_going.is_valid() or keep_going.call()):
		await _tick()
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
	npc.position = container.to_local(door.door_point())
	container.add_child(npc)
	npc.fade_in()
	return npc
