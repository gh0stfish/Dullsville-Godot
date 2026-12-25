extends "res://scripts/story/story_director.gd"
## Chapter 1 out of doors in Dullsville. Mission 3, second half: the station
## (from the train: chapter_1_arrival_sequence.gd).
##   1. He's the only one who gets off. The doors shut, the train goes, and it
##      stays on him until there's nothing left to hear of it. Then the town.
##   2. The kiosk, and a map. Without one he won't leave the station.
##   3. The map (map_ui.gd): find the motel, and the pencil goes round it.
##   4. He can look at the map again whenever he likes, and go. The whole town is
##      open to him then (town.gd, open_up), and there are people about.
## Mission 4 starts on the way: Hayes (chapter_1_hayes_passes.gd), and the motel's
## doors (chapter_1_motel_sequence.gd). He can come back out of them into town
## whenever he likes, which is the beat "town".
##
## His money, the time and the little map are on_the_town.gd's.
##
## All the words come from data/dialogue/chapter_1_station.json.

const DIALOGUE := "res://data/dialogue/chapter_1_station.json"
const OnTheTown := preload("res://scripts/story/on_the_town.gd")
const HayesPasses := preload("res://scripts/story/chapter_1_hayes_passes.gd")
const TownWalkers := preload("res://scripts/exteriors/town_walkers.gd")
const DayClock := preload("res://scripts/systems/day_clock.gd")
const Builder := preload("res://scripts/characters/character_builder.gd")
const Palette := preload("res://scripts/characters/character_palette.gd")
const Keys := preload("res://scripts/ui/key_names.gd")

## Where the train's door is, and where he stops on the platform.
const IN_THE_DOOR := Vector3(-46.2, 0.74, 111.0)
const OUTSIDE_IT := Vector3(-44.7, 0.56, 108.7)
const TRAIN_PULLS := 1.1    # metres a second, every second
const TRAIN_TOP := 14.0
const TRAIN_GONE := -330.0
const LEAVING_SECONDS := 15.0   # until it can't be heard
const TOWN_SECONDS := 5.0
## Look-ats: where, how close, and the word on the prompt.
const LOOK_ATS := {
	"station_times": [Vector3(-6.4, 0.2, 100.2), 1.5, "Look at the timetable"],
	"station_bench": [Vector3(-42.75, 0.6, 108.1), 1.2, "Look"],
	"station_crossword": [Vector3(-49.9, 0.6, 107.7), 1.2, "Look at the crossword"],
	"station_phone": [Vector3(-24.75, 0.2, 104.7), 1.3, "Look"],
	"station_far": [Vector3(-55.5, 0.6, 110.2), 1.6, "Look across"],
}
## Behind the counter, and leaning right out over it.
const SELLER_IN := Vector3(-31.9, 1.12, 103.22)
const SELLER_OUT := Vector3(-31.9, 1.1, 102.55)
const COUNTER := Vector3(-31.9, 0.2, 101.9)
const SELLER_LOOK := {
	"hair": "bun", "hair_colour": Color("969294"), "glasses": "glasses", "hat": "", "beard": "",
	"top": "cardigan", "top_colour": Color("803038"), "bag": false,
}
## The rows of a 16 x 32 frame that show above the counter.
const SELLER_ROWS := 19
## He won't go further than this without a map (and with one, he's off).
const STATION := Rect2(-37.6, 98.1, 40.0, 13.0)   # x, z
const PLATFORM_BACK := 106.4
## The town outside, when he has it all to himself.
const MOTEL_SIGN := Vector3(12.0, 0.2, 45.4)
## Its door on the street, and just inside it (in the motel level).
const ROOM_3 := Vector3(64.09, 0.2, 55.0)
const IN_ROOM_3 := Vector3(10.05, 0.05, -3.2)
const MOTEL_LEVEL := "res://scenes/interiors/motel.tscn"
## Kerbs are higher than he can step up otherwise.
const STEPS_UP := 70.0

@export var train: Node3D
@export var train_doors: TrainDoors
@export var camera: Camera3D
## Sees the whole town at once.
@export var town_camera: Camera3D
@export var sun: DirectionalLight3D
@export var clock: DayClock
@export var town: Node3D
@export var walkers: TownWalkers
@export var walls: Node3D

## The town takes seconds to load: it's kept while he's in the motel.
static var loaded_town: PackedScene

var _train_speed := 0.0
var _train_going := false
var _kiosk: Node3D        # the interactable
var _seller: Sprite3D
var _seller_talks := false
var _map: CanvasLayer
var _has_map: bool:
	get: return _town_things.has_map
	set(value): _town_things.has_map = value
var _town_things: OnTheTown
var _hayes: HayesPasses
var _open := false
var _pushing := 0.0
var _edge_said := false


func _ready() -> void:
	Sound.surface = "pavement"
	level_name = "station"
	dialogue_path = DIALOGUE
	_town_things = _add_part(OnTheTown)
	_town_things.clock = clock
	_hayes = _add_part(HayesPasses)
	await _setup_story()
	_town_things.start(_from != "")
	loaded_town = load(scene_path())
	_ui.fade(1.0, 0.0)
	_ui.set_objective("")
	_furnish()
	_put_in_seller()
	if _from != "":
		train.visible = false
		Sound.ambience("amb_station", 2.0)
	for i in 4:
		await _tick()   # the town's first frames are slow ones
	_play_beats()


func _beats() -> Array:
	return [["", _gets_off], ["kiosk", _buy_a_map], ["find", _find_the_motel], ["go", _on_his_way],
			["town", _back_in_town]]


func _to_save(_beat: String) -> Dictionary:
	_town_things.keep()
	return {}


static func scene_path() -> String:
	return Save.LEVELS.station


func _process(delta: float) -> void:
	if _train_going:
		_train_speed = minf(_train_speed + TRAIN_PULLS * delta, TRAIN_TOP)
		train.position.x -= _train_speed * delta
		if train.position.x < TRAIN_GONE:
			_train_going = false
			train.visible = false
	if _seller:
		_show_seller()


func _furnish() -> void:
	for key: String in LOOK_ATS:
		var look := Interactable.new()
		look.prompt = LOOK_ATS[key][2]
		look.kind = "look"
		look.lines_key = key
		look.reach = LOOK_ATS[key][1]
		add_child(look)
		look.global_position = LOOK_ATS[key][0]
	# The page under the bench: a grid, nearly all filled in.
	var page := Image.create(9, 9, false, Image.FORMAT_RGBA8)
	page.fill(Color("f2f0e5"))
	for y in range(1, 8):
		for x in range(1, 8):
			if (x * 3 + y * 5) % 7 < 2:
				page.set_pixel(x, y, Color("212123"))
			elif (x + y * 2) % 3 != 0:
				page.set_pixel(x, y, Color("868188"))
	var paper := MeshInstance3D.new()
	paper.mesh = PlaneMesh.new()
	paper.mesh.size = Vector2(0.62, 0.62)
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = ImageTexture.create_from_image(page)
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	paper.material_override = paint
	add_child(paper)
	paper.global_position = Vector3(-49.95, 0.575, 107.55)
	paper.rotation.y = 0.35


# ---- 1. off the train -------------------------------------------------------------------

func _gets_off() -> void:
	_lock(true)
	train_doors.seconds = 0.01
	train_doors.open("S")
	player.set_physics_process(false)
	player.global_position = IN_THE_DOOR
	player.face(Vector3(0, 0, -1))
	camera.snap()
	await _wait(0.2)
	train_doors.seconds = 1.2
	Sound.hush(1.0, 0.0)
	_ui.fade(0.0, 0.8)
	player.is_moving = true
	var step := create_tween()
	step.tween_property(player, "global_position", OUTSIDE_IT, 1.0)
	await step.finished
	player.is_moving = false
	player.set_physics_process(true)
	await _wait(1.6)   # nobody else does

	Sound.play("door_beeps")
	await _wait(1.9)
	train_doors.close("S")
	Sound.play("train_door")
	await _wait(1.7)
	Sound.play("train_away")
	_train_going = true
	await _wait(1.2)
	player.face(Vector3(-1, 0, 1))      # he watches it go
	await _wait(LEAVING_SECONDS - 5.2)
	player.face(Vector3(0, 0, -1))
	await _wait(4.0)
	await _say(_lines.thought_alone)
	_ui.close()
	Sound.ambience("amb_station", 4.0)
	await _wait(0.5)
	await _show_the_town()
	_lock(false)


## All of it at once, small and pretty.
func _show_the_town() -> void:
	var shadows := sun.directional_shadow_max_distance
	sun.directional_shadow_max_distance = 1000.0
	# (The haze is set for the usual camera, which isn't a seventh as far off.)
	var haze := clock.world.environment.fog_density
	clock.world.environment.fog_density = haze * camera.distance / town_camera.distance
	_use_camera(town_camera)
	# Nothing moves in it, and it's a lot to draw: once is enough.
	var view := get_viewport() as SubViewport
	await _wait(0.4)
	if view:
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	await _wait(TOWN_SECONDS)
	if view:
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sun.directional_shadow_max_distance = shadows
	clock.world.environment.fog_density = haze
	_use_camera(camera)


func _use_camera(which: Camera3D) -> void:
	which.make_current()
	var game := get_tree().get_first_node_in_group("game")
	if game:
		game.camera_changed()
	which.snap()


# ---- 2. the kiosk -------------------------------------------------------------------------

func _put_in_seller() -> void:
	var looks := RandomNumberGenerator.new()
	looks.seed = 12
	var recipe := Palette.random_recipe(looks, 1, 1)
	recipe.merge(SELLER_LOOK, true)
	_seller = Sprite3D.new()
	_seller.texture = Builder.actions_texture(recipe)
	_seller.region_enabled = true
	_seller.pixel_size = 1.0 / 16.0
	_seller.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_seller.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_seller.offset = Vector2(0, SELLER_ROWS / 2.0)
	add_child(_seller)
	_seller.global_position = SELLER_IN
	_show_seller()

	_kiosk = Interactable.new()
	_kiosk.prompt = "Talk"
	_kiosk.reach = 1.5
	_kiosk.priority = 5
	_kiosk.interacted.connect(_at_the_counter)
	add_child(_kiosk)
	_kiosk.global_position = COUNTER


## Only the top of the picture: the counter's in front of the rest. (Talking is
## the first two columns of the actions sheet; the second is hands still.)
func _show_seller() -> void:
	var column := int(Time.get_ticks_msec() / 250.0) % 2 if _seller_talks else 1
	_seller.region_rect = Rect2(column * 16.0, 0.0, 16.0, SELLER_ROWS)


signal _asked

func _at_the_counter() -> void:
	if _has_map:
		_lock(true)
		await _lean(true)
		await _seller_says(_lines.kiosk_again)
		_ui.close()
		_lean(false)
		_lock(false)
	else:
		_asked.emit()


func _lean(out: bool) -> void:
	var lean := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	lean.tween_property(_seller, "global_position", SELLER_OUT if out else SELLER_IN, 0.3)
	await lean.finished


func _seller_says(lines: Array) -> void:
	for line in lines:
		_seller_talks = line[0] == "seller"
		await _say([line])
	_seller_talks = false


func _buy_a_map() -> void:
	_town_things.hud.put_away(false)
	_ui.set_objective(_lines.objectives.buy_map)
	_mark([[_kiosk, 2.6]])
	if _ui._fade.color.a > 0.0:   # from a save
		_ui.fade(0.0, 1.0)
	await _asked
	_lock(true)
	_mark([])
	await _lean(true)
	var lines: Array = _lines.kiosk
	await _seller_says(lines)
	_ui.close()
	_town_things.buy_map()
	_ui.set_objective("[x] " + _lines.objectives.buy_map)
	_lean(false)
	await _wait(0.5)
	Sound.play("paper")
	await _wait(1.6)   # (a look at it in the corner first)


# ---- 3. the map -----------------------------------------------------------------------------

## From here on what to do is on the pause menu's Objective page, not on the
## screen, and there are no arrows.
func _find_the_motel() -> void:
	_lock(true)
	_has_map = true
	if _ui._fade.color.a > 0.0:   # from a save
		_ui.fade(0.0, 0.8)
	_map = _town_things.open_map()
	_ui.set_objective("")
	await _wait(0.6)
	_town_things.job("find_motel")
	await _say(_lines.thought_motel)
	_ui.close()
	while is_instance_valid(_map) and not _map.is_queued_for_deletion():
		await _tick()
	# It took him a while. The day goes on.
	if clock.time_of_day == "morning":
		clock.skip_to("midday")
	set_flag("mission_3_done")


# ---- 4. off he goes -------------------------------------------------------------------------

func _on_his_way() -> void:
	_open_the_town()
	if _ui._fade.color.a > 0.0:   # from a save
		_ui.fade(0.0, 1.0)
	_lock(false)
	await _wait(2.4)   # ("Saved" is up there first)
	if not _ui.on_touch():   # (there it has its own button)
		_ui.show_note([[Keys.of("map").to_upper(), _lines.map_again]], 8.0)
	await _goes_in
	_into_the_motel()


## Out of the motel again, or from a save there.
func _back_in_town() -> void:
	_open_the_town()
	_ui.fade(0.0, 0.6)
	_lock(false)
	await _goes_in
	_into_the_motel()


signal _goes_in
var _straight_in := false   # to Room 3

func _open_the_town() -> void:
	if _open:
		return
	_open = true
	_has_map = true
	_town_things.next_job()
	walls.queue_free()
	player.floor_max_angle = deg_to_rad(STEPS_UP)
	player.floor_snap_length = 0.25
	town.open_up(player)
	walkers.start(player)
	var door := Interactable.new()
	door.prompt = "Go in"
	door.kind = "door"
	door.reach = 1.5
	door.priority = 5
	door.interacted.connect(_goes_in.emit)
	add_child(door)
	door.global_position = OnTheTown.MOTEL + Vector3(0, 0.2, 0)
	var room_3 := Interactable.new()
	room_3.prompt = "Open the door"
	room_3.kind = "door"
	room_3.reach = 1.2
	room_3.priority = 5
	room_3.interacted.connect(_at_room_3)
	add_child(room_3)
	room_3.global_position = ROOM_3
	var sign_ := Interactable.new()
	sign_.prompt = "Look at the sign"
	sign_.kind = "look"
	sign_.lines_key = "motel_sign"
	sign_.reach = 2.2
	add_child(sign_)
	sign_.global_position = MOTEL_SIGN
	_hayes.start()


## Its door is on the street, so with the key he can go straight in.
func _at_room_3() -> void:
	if not flags.has("room_3_key"):
		_talk(_lines.room_3_locked)
		return
	_straight_in = true
	_goes_in.emit()


func _into_the_motel() -> void:
	_lock(true)
	Sound.play("door_open")
	await _ui.fade(1.0, 0.4)
	_town_things.keep()
	Save.place = {"level": "motel", "beat": "key", "at": IN_ROOM_3, "facing": Vector3(0, 0, 1)} if _straight_in else {}
	_change_level(MOTEL_LEVEL)


## Some of what people say is for the day, some for after it.
func _suiting(entries: Array, speaker: Node) -> Array:
	var now := "day" if clock.time_of_day in ["first_light", "morning", "midday"] else "late"
	return super(entries.filter(func(entry: Variant) -> bool:
		return entry is Array or not entry.has("if") or now in entry["if"]).map(func(entry: Variant) -> Variant:
			return entry.lines if entry is Dictionary and entry.has("if") else entry), speaker)


## Walking off the station: not without a map.
func _physics_process(delta: float) -> void:
	if _open or _ui == null or _ui.busy or not player.controls_enabled:
		_pushing = 0.0
		return
	var at := player.global_position
	var out := not STATION.has_point(Vector2(at.x, at.z)) and at.z < PLATFORM_BACK
	var push := Input.get_vector("move_left", "move_right", "move_up", "move_down").length() > 0.4
	if not out:
		_edge_said = false
	_pushing = _pushing + delta if out and push else 0.0
	if _pushing < 0.2 or _edge_said:
		return
	_edge_said = true
	if not _has_map:
		_talk(_lines.no_map)
