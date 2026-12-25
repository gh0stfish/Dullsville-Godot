extends "res://scripts/story/story_director.gd"
## Chapter 1, missions 4 and 5: the motel. Mission 4: one room left. (From town, and back to it whenever he
## likes: chapter_1_station_sequence.gd.)
##   1. The teenager at the desk doesn't look up from her phone. They're fully
##      booked, but for one room with no electricity.
##   2. So Todd fixes it: the breaker, which won't stay on; the junction box, and
##      a loose wire in it; the toolbox; the wires (wires_ui.gd); the breaker again.
##   3. Back at the desk she looks up. The room's his, and the key.
## What to do is on the pause menu's Objective page. Only the light has arrows.
##
## Then mission 5, in Room 3: chapter_1_knock.gd.
##
## All the words come from data/dialogue/chapter_1_motel.json.

const DIALOGUE := "res://data/dialogue/chapter_1_motel.json"
const OnTheTown := preload("res://scripts/story/on_the_town.gd")
const MotelSetup := preload("res://scripts/interiors/motel_setup.gd")
const MotelTeen := preload("res://scripts/npc/motel_teen.gd")
const DayClock := preload("res://scripts/systems/day_clock.gd")
const WiresUI := preload("res://scripts/ui/wires_ui.gd")
const Knock := preload("res://scripts/story/chapter_1_knock.gd")
const Curtain := preload("res://scripts/ui/curtain.gd")
## Where this building stands in the town (add to a place in here).
const IN_TOWN := Vector3(54.0, 0.0, 60.2)
## Out on the paving in front of it.
const OUT_THERE := Vector3(54.0, 0.2, 52.3)
const INSIDE := -3.6       # Room 3: this far in, and the door can shut behind him
const KERB := -7.25
const ENDS := [-8.3, 12.1]
## Look-ats: the marker in the model, how close, and the word on the prompt.
const LOOK_ATS := {
	"motel_key_rack": [1.0, "Look at the keys"],
	"motel_leaflets": [1.1, "Look at the leaflets"],
	"motel_poster": [1.3, "Look at the poster"],
	"motel_stairs": [1.0, "Look up the stairs"],
	"motel_chairs": [1.2, "Look"],
	"motel_water_heater": [0.7, "Look"],
	"motel_vending": [1.1, "Look"],
	"motel_room_bed": [1.0, "Look at the bed"],
	"motel_room_window": [1.1, "Look out of the window"],
	"motel_room_tv": [1.0, "Look at the television"],
	"motel_room_bathroom": [1.0, "Look at the bathroom"],
	"motel_room_phone": [0.8, "Look at the phone"],
	"motel_room_towels": [0.8, "Look at the towels"],
}
const SILENCE := 3.2       # he just stands there
const SLIP_SECONDS := 7.0
const SLIP_LEAST := 1.0

@export var clock: DayClock
@export var setup: MotelSetup
@export var teen: MotelTeen

var _town_things: OnTheTown
var _knock: Knock
var look_ats := {}         # name -> its interactable
var _desk: Node3D
var _panel: Node3D
var _box: Node3D
var _toolbox: Node3D
var _panel_open := false
var _front: Node3D         # the way in
var _marked: Array = []    # what the arrow's over: [node, height]
var _marked_from := ""
var _pushing := 0.0
var _leaving := false


func _ready() -> void:
	Sound.surface = "tile"
	level_name = "motel"
	dialogue_path = DIALOGUE
	_town_things = _add_part(OnTheTown)
	_town_things.clock = clock
	_town_things.place = IN_TOWN
	_town_things.map_starts_at = "motel"
	_knock = _add_part(Knock)
	await _setup_story()
	_ui.fade(1.0, 0.0)
	_town_things.start(true)
	if not flags.has("mission_5_done"):
		clock.hold("midday")   # until he's asleep
	speakers.teen = teen
	_furnish()
	if _from == "":   # in from the street
		_from = "key" if flags.has("room_3_key") else "desk" if flags.has("motel_power") \
				else "light" if flags.has("motel_job") else ""
	set_flag("been_in_motel")
	Sound.ambience("amb_station", 2.0)
	Sound.hush(0.25, 0.5)
	for i in 3:
		await _tick()
	_ui.fade(0.0, 0.6)
	_lock(false)
	_play_beats()


func _exit_tree() -> void:
	Sound.hush(1.0, 0.5)


func _beats() -> Array:
	return [["", _asks_for_a_room], ["light", _fixes_the_light], ["desk", _back_to_the_desk], ["key", _has_the_key],
			["room", _knock.settles_in], ["asleep", _not_built_yet]]


func _to_save(_beat: String) -> Dictionary:
	_town_things.keep()
	return {}


func _furnish() -> void:
	_front = Node3D.new()
	add_child(_front)
	_front.global_position = setup.thing("Outside_Door").global_position
	for key: String in LOOK_ATS:
		look_ats[key] = _put(key, key, LOOK_ATS[key][1], LOOK_ATS[key][0])
	_desk = _put("At_Desk", "", "Talk", 1.3)
	_desk.kind = "talk"
	_desk.priority = 5
	_panel = _put("breaker_panel", "", "Look at the breakers", 0.95)
	_box = _put("junction_box", "", "Look in the box", 0.95)
	_toolbox = _put("toolbox", "", "Look in the toolbox", 1.5)
	for job: Node3D in [_panel, _box, _toolbox]:
		job.priority = 4
		job.enabled = false
	_panel.interacted.connect(_at_the_panel)
	_box.interacted.connect(_at_the_box)
	_toolbox.interacted.connect(_at_the_toolbox)
	setup.power = flags.has("motel_power")
	setup.thing("Screwdriver").visible = not flags.has("screwdriver")
	setup.thing("Key_Room3").visible = not flags.has("room_3_key")
	_show_wire()
	_set_breaker(setup.power)
	if flags.has("breaker_tripped"):
		_open_panel(0.01)
	if flags.has("box_seen"):
		_open_lid("JunctionBox_Cover", 0.01)
	if flags.has("room_3_key"):
		setup.locked.clear()


## The arrow over the next thing for the light. From outside, over the front door.
func _point_at(job: Node3D, height := 0.0) -> void:
	_marked = [job, height] if job else []
	_marked_from = setup.part
	if job == null:
		_mark([])
	else:
		_mark([_marked if setup.part == "reception" else [_front, 2.6]])


func _put(marker: String, lines_key: String, prompt: String, reach: float) -> Node3D:
	var it := Interactable.new()
	it.prompt = prompt
	it.kind = "look"
	it.reach = reach
	it.lines_key = lines_key
	add_child(it)
	it.global_position = setup.thing(marker).global_position
	return it


## She's on her phone, or not: the dialogue file says for which lines that changes.
func _say_line(line: Array) -> void:
	var pose: String = _lines.poses.get(line[1], "")
	if pose != "":
		teen.pose = pose
		if pose == "lost":
			Sound.play("phone_lose")
	await super(line)


# ---- 1. the desk ----------------------------------------------------------------------------

func _asks_for_a_room() -> void:
	_town_things.next_job()
	await _desk.interacted
	_lock(true)
	player.face(Vector3(0, 0, 1))
	await _say(_lines.desk)
	_ui.close()
	await _wait(SILENCE)     # he doesn't move
	await _say(_lines.gives_in)
	_ui.close()
	set_flag("motel_job")
	await _wait(0.8)
	_lock(false)


# ---- 2. the light ---------------------------------------------------------------------------

signal _lights_on

func _fixes_the_light() -> void:
	for job: Node3D in [_panel, _box, _toolbox]:
		job.enabled = true
	_box.enabled = flags.has("breaker_tripped")
	_desk.interacted.connect(_nags)
	_mark_job()
	await _lights_on
	_point_at(null)
	_desk.interacted.disconnect(_nags)
	for job: Node3D in [_panel, _box]:
		job.enabled = false
	await _wait(0.8)


func _nags() -> void:
	_talk(_lines.not_yet)


## What there is to do next, for the Objective page and the arrow.
func _mark_job() -> void:
	_town_things.next_job()
	if flags.has("wire_fixed") or not flags.has("breaker_tripped"):
		_point_at(_panel, 2.3)
	elif flags.has("box_seen") and not flags.has("screwdriver"):
		_point_at(_toolbox, 2.1)
	else:
		_point_at(_box, 2.2)


func _at_the_panel() -> void:
	_lock(true)
	if flags.has("wire_fixed"):
		_set_breaker(true)
		Sound.play("breaker_on")
		await _wait(0.5)
		setup.power = true
		set_flag("motel_power")
		await _say(_lines.power_back)
		_ui.close()
		_lights_on.emit()
	elif flags.has("breaker_tripped"):
		await _say(_lines.panel_again)
		_ui.close()
	else:
		_open_panel()
		await _wait(0.45)
		await _say(_lines.panel)
		_ui.close()
		_set_breaker(true)
		Sound.play("breaker_on")
		await _wait(0.55)
		_flash(setup.thing("Breaker_3").global_position + Vector3(0, 0, -0.2))
		_set_breaker(false)
		Sound.play("breaker_trip")
		await _wait(0.5)
		await _say(_lines.trips)
		_ui.close()
		set_flag("breaker_tripped")
		_box.enabled = true
		_mark_job()
	_lock(false)


func _open_panel(seconds := 0.4) -> void:
	if _panel_open:
		return
	_panel_open = true
	_open_lid("BreakerPanel_Door", seconds)


func _open_lid(called: String, seconds := 0.4) -> void:
	var lid := setup.thing(called)
	setup.swing(lid, lid.rotation_degrees.y + lid.get_meta("extras")["opens"], seconds)
	if seconds > 0.1:
		Sound.play("panel_open")


func _set_breaker(on: bool) -> void:
	var breaker := setup.thing("Breaker_3")
	create_tween().tween_property(breaker, "rotation:z", 0.0 if on else PI, 0.07)
	setup.thing("Breaker_3_Green").visible = on
	setup.thing("Breaker_3_Red").visible = not on


func _flash(at: Vector3) -> void:
	var light := OmniLight3D.new()
	light.light_color = Color("cfe8ff")
	light.omni_range = 3.0
	light.light_energy = 5.0
	add_child(light)
	light.global_position = at
	var out := create_tween()
	for strength in [0.0, 3.0, 0.0, 1.5, 0.0]:
		out.tween_property(light, "light_energy", strength, 0.05)
	out.tween_callback(light.queue_free)


func _at_the_box() -> void:
	_lock(true)
	if not flags.has("box_seen"):
		_open_lid("JunctionBox_Cover")
		await _wait(0.45)
		set_flag("box_seen")
	if flags.has("wire_fixed"):
		await _say(_lines.box_done)
		_ui.close()
		_lock(false)
		return
	if not flags.has("wires_tried"):
		await _say(_lines.box)
	if not flags.has("screwdriver"):
		await _say(_lines.needs_screwdriver)
		_ui.close()
		_mark_job()
		_lock(false)
		return
	_ui.close()
	set_flag("wires_tried")
	var wires := WiresUI.new()
	get_tree().root.add_child(wires)
	var done: bool = await wires.closed
	await _tick()
	await _tick()
	if done:
		set_flag("wire_fixed")
		_show_wire()
		await _say(_lines.box_done)
		_ui.close()
		_mark_job()
		_keep_place("light")
	_lock(false)


func _show_wire() -> void:
	setup.thing("Wire_Fixed").visible = flags.has("wire_fixed")
	setup.thing("Wire_Loose").visible = not flags.has("wire_fixed")


func _at_the_toolbox() -> void:
	if flags.has("screwdriver"):
		_talk(_lines.toolbox_again)
		return
	_lock(true)
	Sound.play("toolbox")
	await _wait(0.4)
	setup.thing("Screwdriver").visible = false
	set_flag("screwdriver")
	await _say(_lines.toolbox)
	_ui.close()
	_mark_job()
	_lock(false)


# ---- 3. the key -----------------------------------------------------------------------------

func _back_to_the_desk() -> void:
	_town_things.next_job()
	await _desk.interacted
	_lock(true)
	player.face(Vector3(0, 0, 1))
	await _say(_lines.room_is_yours)
	_ui.close()
	setup.thing("Key_Room3").visible = false
	Sound.play("keys")
	teen.pose = "play"
	setup.locked.clear()
	set_flag("room_3_key")
	set_flag("mission_4_done")
	await _wait(0.9)
	_lock(false)


## On his way round to it.
func _has_the_key() -> void:
	_town_things.next_job()
	while setup.part != "room3" or player.global_position.z < INSIDE:
		await _tick()


## Mission 6 is that evening. Until it's built: a slip, and the opening screen.
func _not_built_yet() -> void:
	_lock(true)
	_leaving = true
	Sound.ambience("", 2.0)
	await _ui.fade(1.0, 1.2)
	_ui.show_card(_lines.to_be_continued)
	var up := 0.0
	while up < SLIP_SECONDS:
		await _tick()
		up += get_physics_process_delta_time()
		if up > SLIP_LEAST and (StoryUI.next_pressed() or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
			break
	Curtain.to_title(get_tree())


# ---- back out into town -----------------------------------------------------------------------

## Off the pavement in front: he's back in the street.
func _physics_process(delta: float) -> void:
	if not _marked.is_empty() and setup.part != _marked_from:
		_point_at(_marked[0], _marked[1])
	if _leaving or _ui == null or _ui.busy or not player.controls_enabled:
		_pushing = 0.0
		return
	var at := player.global_position
	var at_edge := at.z < KERB or (setup.part == "outside" and (at.x < ENDS[0] or at.x > ENDS[1]))
	_pushing = _pushing + delta if at_edge and player.is_moving else 0.0
	if _pushing > 0.15:
		_out_to_town()


func _out_to_town() -> void:
	_leaving = true
	_lock(true)
	await _ui.fade(1.0, 0.4)
	_town_things.keep()
	Save.place = {"level": "station", "beat": "town",
			"at": OUT_THERE + Vector3(player.global_position.x, 0, 0), "facing": player.facing}
	_change_level(Save.LEVELS.station)
