extends "res://scripts/story/story_part.gd"
## Chapter 1, mission 5: a knock at the door. (Part of chapter_1_motel_sequence.gd.)
##   1. The door shuts behind Todd. He looks at any three things in Room 3.
##   2. Hayes comes along the pavement, and takes his hat off. A knock. It's up to him when he opens, but Hayes won't go away.
##   3. Hayes has read about every case he ever worked. The last one, too.
##   4. Todd shuts the door, sits down on the bed in his coat, and he's asleep.

const NPC := preload("res://scenes/npc/npc.tscn")
const DIR := "res://assets/characters/hayes/"
const DOOR := "Door_Room3"
const THINGS := ["motel_room_bed", "motel_room_window", "motel_room_tv", "motel_room_bathroom", "motel_room_phone",
		"motel_room_towels"]
const ENOUGH := 3
const BEFORE_KNOCK := 0.9
const KNOCK_AGAIN := 9.0
const LOOKS_AWAY := 2.0    # seconds of nobody saying anything
const DAYLIGHT := Color(1.0, 0.95, 0.84)
const BRIGHT := 16.0
## How much darker the room gets round them.
const DARK := 0.45
const DARKER := 0.65
const ON_THE_BED := Vector3(0, 0, 0.22)
const WALKS := 3.0
const IN_A_HURRY := 2.6
const FAR_END := Vector3(-6.5, 0, -6.6)   # out of the picture from Room 3
const NEAR_DOOR := Vector3(9.4, 0, -6.6)

var _door: Node3D
var _drip_in := 1.0
var _dripping := true
var _answered := false
var _hayes: CharacterBody3D
var _day: SpotLight3D


## The tap. It goes on until Hayes says the wrong thing.
func _process(delta: float) -> void:
	if not _dripping or story.setup == null or story.setup.part != "room3" or get_tree().paused:
		return
	_drip_in -= delta
	if _drip_in <= 0.0:
		_drip_in = randf_range(1.7, 2.5)
		Sound.play_at("tap_drip", _spot("Tap_Spot"))


func _spot(marker: String) -> Vector3:
	return story.setup.thing(marker).global_position


func settles_in() -> void:
	story.setup.locked[DOOR] = true   # he shuts it behind him
	_door = Interactable.new()
	_door.prompt = "Open the door"
	_door.kind = "door"
	_door.reach = 0.9
	_door.priority = 5
	add_child(_door)
	_door.global_position = _spot("room3_door")
	_door.interacted.connect(_at_the_door)
	story._town_things.job("look_around")
	for key: String in THINGS:
		story.look_ats[key].interacted.connect(_looked_at.bind(key))
	while flags.get("room_looks", []).size() < ENOUGH:
		await _tick()
	await _comes_along()
	await _until_quiet()
	await _somebody_knocks()
	await _opens()
	await _talks()
	await _shuts()
	await _falls_asleep()


func _looked_at(key: String) -> void:
	var looks: Array = flags.get("room_looks", [])
	if key not in looks:
		set_flag("room_looks", looks + [key])


func _until_quiet() -> void:
	await _tick()
	await _tick()
	while _ui.busy or not player.controls_enabled:
		await _tick()


## Along the pavement from the far end, in a hurry. At the door he takes his hat off.
func _comes_along() -> void:
	_hayes = NPC.instantiate()
	_hayes.role = "Idle"
	_hayes.position = FAR_END
	level.add_child(_hayes)
	_hayes.walk_speed = IN_A_HURRY
	_wear("hayes")
	speakers.hayes = _hayes
	await _walk(_hayes, NEAR_DOOR)
	await _walk(_hayes, _spot("Visitor_Spot"))
	_hayes.face(Vector3(0, 0, 1))
	await _wait(0.5)
	_wear("hayes_holding")
	await _wait(BEFORE_KNOCK)


func _wear(sheet: String) -> void:
	_hayes.get_node("Sprite").set_sheet(load(DIR + sheet + ".png"), load(DIR + sheet + "_actions.png"))


var _knocked := false

func _at_the_door() -> void:
	if _knocked:
		_answered = true
	else:
		_talk(_lines.only_just_in)


## Until the door's opened. The second time, he says something as well.
func _somebody_knocks() -> void:
	_knocked = true
	story._town_things.job("answer")
	var times := 0
	while not _answered:
		times += 1
		Sound.play_at("knock", _spot("room3_door"))
		var left := KNOCK_AGAIN
		var spoken := times != 2
		while left > 0.0 and not _answered:
			await _tick()
			left -= get_physics_process_delta_time()
			if not spoken and left < KNOCK_AGAIN - 1.8 and not _ui.busy:
				spoken = true
				await _say(_lines.your_shadow)   # (Todd can go on walking about)
				_ui.close()


## The day comes in with him.
func _opens() -> void:
	_lock(true)
	_door.enabled = false
	story._town_things.job("")
	await _stroll(_spot("room3_door"))
	player.face(Vector3(0, 0, -1))
	await _wait(0.2)
	_day = SpotLight3D.new()
	_day.light_color = DAYLIGHT
	_day.light_energy = 0.0
	_day.spot_range = 13.0
	_day.spot_angle = 20.0
	_day.shadow_enabled = true
	level.add_child(_day)
	_day.look_at_from_position(Vector3(10.4, 3.2, -9.5), Vector3(9.9, 0.4, -3.0))
	story.setup.held_open[DOOR] = true
	story.setup.shade_room(DARK, 0.4)
	create_tween().tween_property(_day, "light_energy", BRIGHT, 0.4)
	story.setup.dim_room(0.35, 0.4)
	await _wait(0.7)


func _talks() -> void:
	await _say(_lines.hayes_who)
	_names.hayes = _names.hayes_known
	await _say(_lines.hayes_fan)
	_dripping = false
	create_tween().tween_property(_day, "light_energy", BRIGHT * 0.45, 2.5)
	story.setup.dim_room(0.15, 2.5)
	story.setup.shade_room(DARKER, 2.5)
	await _say(_lines.hayes_too_far)
	_ui.close()
	player.face(Vector3(-1, 0, 0.4))   # not at him
	await _wait(LOOKS_AWAY)
	await _say(_lines.hayes_wins)
	player.face(Vector3(0, 0, -1))
	await _say(_lines.hayes_good_night)
	_ui.close()


## And the light goes with him.
func _shuts() -> void:
	story.setup.held_open.erase(DOOR)
	create_tween().tween_property(_day, "light_energy", 0.0, 0.3)
	story.setup.dim_room(0.5, 1.2)
	await _wait(0.9)
	await _say(_lines.hayes_through_door)
	_ui.close()
	_goes()


## Back the way he came, with his hat on.
func _goes() -> void:
	await _wait(0.6)
	_wear("hayes")
	for corner: Vector3 in [NEAR_DOOR, FAR_END]:
		await _walk(_hayes, corner)
	_hayes.fade_away(0.3)


func _falls_asleep() -> void:
	await _wait(0.8)
	await _stroll(_spot("Bed_Sit"))
	player.set_physics_process(false)
	player.face(Vector3(0, 0, -1))
	player.global_position += ON_THE_BED
	player.action = "sit"
	await _wait(1.4)
	await _say(_lines.quick_stop)
	_ui.close()
	await _wait(1.0)
	story.clock.release()
	set_flag("mission_5_done")
	await _ui.fade(1.0, 1.6)
	player.action = ""
	player.global_position -= ON_THE_BED
	story.setup.shade_room(0.0, 0.01)
	story.setup.dim_room(1.0, 0.01)
	player.set_physics_process(true)


## Todd walks somewhere by himself, in a straight line.
func _stroll(to: Vector3) -> void:
	to.y = player.global_position.y
	var way := to - player.global_position
	if way.length() < 0.1:
		return
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	player.face(way)
	player.is_moving = true
	var step := 0.0
	while player.global_position.distance_to(to) > 0.02:
		await _tick()
		var delta := get_physics_process_delta_time()
		player.global_position = player.global_position.move_toward(to, WALKS * delta)
		step += delta
		if step > 0.27:
			step = 0.0
			Sound.step()
	player.is_moving = false
	player.set_physics_process(true)
