extends "res://scripts/story/store/store_part.gd"
## The store, beats 8 and 9: closing time. The rookie splits the list: Todd
## counts the till, mops up a spill and pulls the blinds; the rookie serves the
## last customer and switches off the coffee machine. Then the lights, and out
## of the front door.

const STREET := "res://scenes/exteriors/street.tscn"

## It's closing time.
var under_way := false

var _jobs := {"till": false, "spill": false, "blinds": false, "customer": false, "coffee": false}
var _has_mop := false
var _late_customer: Node3D
var _goodnight := false   # the rookie's saying goodnight: his own jobs stop


# ---- beats -----------------------------------------------------------------------

## 8. Evening, the list split between Todd and the rookie, then the lights.
## Over when the rookie sends Todd home.
func close_up_shop() -> void:
	_lock(true)
	await _ui.fade(1.0, 0.8)
	_ui.set_objective("")
	_ui.show_card(_lines.closing_card)
	_shut_the_door()
	story.set_blinds(false)
	level.get_node("ClosingProps/Spill").visible = true
	player.global_position = _point("ClosingStart") + Vector3(0, 0.05, 0)
	player.velocity = Vector3.ZERO
	rookie.global_position = till.cashier_spot.global_position
	rookie.set_role("Cashier")
	story._show_room(false)
	await _wait(2.0)
	_ui.show_card("")
	await _ui.fade(0.0, 0.8)
	_lock(false)
	_face_the_rookie()
	await _talk(_lines.closing_split)
	_make_jobs()
	_update_list()
	_rookies_half()   # he gets on with his half meanwhile
	while not _all_done():
		await _tick()
	_ui.set_objective(_lines.objectives.lights)
	_mark([[level.get_node("ClosingProps/Lights"), 1.6]])
	while not flags.has("lights_off"):
		await _tick()
	_mark([])
	await _wait(1.0)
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
	_face_the_rookie()
	await _talk(_lines.closing_goodnight if flags.get("refund_won", true) else _lines.closing_goodnight_lost)
	set_flag("shift_ended")


## 9. Out the front door and into the street: the level ends in the doorway
## (there's nothing outside, and the gate keeps Todd in).
func go_home() -> void:
	level.get_node("LookAt/FrontDoor").enabled = false   # "my shift isn't over yet"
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
	story._change_level(STREET)


# ---- picking it up from a save -----------------------------------------------------

## Everything's done and dark; the rookie has said goodnight.
func already_closed() -> void:
	_shut_the_door()
	for job in _jobs:
		_jobs[job] = true
	story.set_blinds(true)
	level.get_node("LookAt/Window").enabled = false
	_coffee_off()
	Sound.music("")
	_lights_off()
	_goodnight = true
	rookie.set_role("Idle")
	rookie.global_position = _saved.get("rookie", rookie.global_position)


## The blinds are down: they stay down for the night, like the other jobs once
## they're done.
func blinds_down() -> void:
	if under_way and not _jobs.blinds:
		_job_done.call_deferred("blinds", level.get_node("LookAt/Window"))


# ---- the shop in the evening ---------------------------------------------------------

## Nobody else comes in, and it's getting dark out.
func _shut_the_door() -> void:
	Sound.ambience("amb_fridges")   # the vents are off, and there's nobody left to browse
	under_way = true
	door.enabled = false
	refund_kettle.visible = false   # put away by the evening
	# The daytime look-at line ("lights go last") would contradict closing.
	level.get_node("LookAt/LightSwitch").enabled = false
	for npc in get_tree().get_nodes_in_group("shoppers"):
		npc.queue_free()
	story.rookie_phase = "closing"
	var sun: DirectionalLight3D = level.get_node("Lighting/Sun")
	sun.light_energy = 0.1
	sun.light_color = Color(0.5, 0.58, 0.85)
	_environment().ambient_light_energy = 0.28


func _lights_off() -> void:
	for light in level.get_node("Lighting/StoreLights").get_children():
		light.visible = false
	_environment().ambient_light_energy = 0.1


func _environment() -> Environment:
	return level.get_node("Lighting/WorldEnvironment").environment


# ---- the list ------------------------------------------------------------------------

func _make_jobs() -> void:
	var props := level.get_node("ClosingProps")
	var look := level.get_node("LookAt")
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


func _all_done() -> bool:
	return not _jobs.values().has(false)


func _job_done(job: String, it: Node3D = null) -> void:
	_jobs[job] = true
	if it:
		it.enabled = false
	set_flag("closing_" + job)
	_update_list()


func _update_list() -> void:
	if _all_done():
		return
	var props := level.get_node("ClosingProps")
	var todo: Array = []
	if not _jobs.till:
		todo.append([props.get_node("CountTill"), 1.4])
	if not _jobs.spill:
		todo.append([props.get_node("MopSpill") if _has_mop else props.get_node("TakeMop"), 1.4])
	if not _jobs.blinds:
		todo.append([level.get_node("LookAt/Window"), 1.9])
	_mark(todo)
	var o: Dictionary = _lines.objectives
	var rows := [o.closing_mine]
	for job in ["till", "spill", "blinds"]:
		rows.append(("[x] " if _jobs[job] else "[ ] ") + o["closing_" + job])
	rows.append(o.closing_rookie)
	for job in ["customer", "coffee"]:
		rows.append(("[x] " if _jobs[job] else "[ ] ") + o["closing_" + job])
	_ui.set_objective("\n".join(rows))


# ---- Todd's half -----------------------------------------------------------------------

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


func _take_mop(it: Node3D) -> void:
	if _ui.busy:
		return
	if _has_mop or _jobs.spill:
		await _talk(_lines.closing_mop_have)
		return
	_has_mop = true
	# He takes it off the wall (the 3D mop goes when it's in his hands).
	_lock(true)
	player.face(it.global_position - player.global_position)
	player.action = "mop_pickup"
	await _wait(0.35)
	level.get_node("Fixtures/BackWall/Mop").visible = false
	await _wait(0.3)
	player.action = "mop_hold"   # and carries it over to the spill
	_lock(false)
	_update_list()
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
		await _wait(0.68)
	await _talk(_lines.closing_spill_done)
	level.get_node("ClosingProps/Spill").visible = false
	player.action = ""   # puts it back
	_has_mop = false
	level.get_node("Fixtures/BackWall/Mop").visible = true
	_job_done("spill", it)


func _lights(it: Node3D) -> void:
	if _ui.busy or flags.has("lights_off"):
		return
	if not _all_done():
		await _talk(_lines.closing_lights_not_yet)
		return
	it.enabled = false
	Sound.play("light_switch")
	Sound.music("", 0.15)   # the radio goes off with the lights: just the fridges now
	_lights_off()
	_ui.set_objective("To do:\n[x] " + _lines.objectives.lights)
	await _talk(_lines.closing_lights_off)
	set_flag("lights_off")


# ---- the rookie's half -----------------------------------------------------------------

## Serve the last customer, then the coffee machine.
func _rookies_half() -> void:
	await _wait(0.5)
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
	await _wait(1.0)
	rookie.set_role("Idle")
	rookie.walk_speed = 2.0   # it's closing time; he wants to go home too
	await _walk(rookie, _point("CoffeeSpot"))
	rookie.face(Vector3(0, 0, 1))
	rookie.is_interacting = true
	await _wait(1.5)
	rookie.is_interacting = false
	Sound.play_at("coffee_off", rookie.global_position)
	_coffee_off()
	_job_done("coffee")
	await _bark(_lines.rookie_coffee_done, rookie)
	# Back to the till, unless it's time to say goodnight first.
	await _walk(rookie, till.cashier_spot.global_position, func() -> bool: return not _goodnight)
	if _goodnight or not is_inside_tree():
		return
	rookie.walk_speed = 1.4
	rookie.set_role("Cashier")


func _coffee_off() -> void:
	level.get_node("Fixtures/CoffeeStation/Machine1Light").visible = false
	var coffee := level.get_node("LookAt/Coffee")
	coffee.lines_key = "examine_coffee_off"
	coffee.cycle = false
	coffee.prompt = "Look"
