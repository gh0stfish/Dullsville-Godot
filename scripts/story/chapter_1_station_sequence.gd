extends "res://scripts/story/story_director.gd"
## Chapter 1, mission 3, second half: Dullsville station (from the train:
## chapter_1_arrival_sequence.gd).
##   1. He's the only one who gets off. The doors shut, the train goes, and it
##      stays on him until there's nothing left to hear of it. Then the town.
##   2. The kiosk, and a map. Without one he won't leave the station.
##   3. The map (map_ui.gd): find the motel, and the pencil goes round it.
##   4. He can look at the map again whenever he likes, and go.
##
## All the words come from data/dialogue/chapter_1_station.json.

const DIALOGUE := "res://data/dialogue/chapter_1_station.json"
const MapUI := preload("res://scripts/ui/map_ui.gd")
const Curtain := preload("res://scripts/ui/curtain.gd")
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
const SLIP_SECONDS := 7.0
const SLIP_LEAST := 1.0

@export var train: Node3D
@export var train_doors: TrainDoors
@export var camera: Camera3D
## Sees the whole town at once.
@export var town_camera: Camera3D
@export var sun: DirectionalLight3D

var _train_speed := 0.0
var _train_going := false
var _kiosk: Node3D        # the interactable
var _seller: Sprite3D
var _seller_talks := false
var _map: CanvasLayer
var _has_map := false
var _pushing := 0.0
var _edge_said := false


func _ready() -> void:
	Sound.surface = "pavement"
	level_name = "station"
	dialogue_path = DIALOGUE
	await _setup_story()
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
	return [["", _gets_off], ["kiosk", _buy_a_map], ["find", _find_the_motel], ["go", _on_his_way]]


func _process(delta: float) -> void:
	if _train_going:
		_train_speed = minf(_train_speed + TRAIN_PULLS * delta, TRAIN_TOP)
		train.position.x -= _train_speed * delta
		if train.position.x < TRAIN_GONE:
			_train_going = false
			train.visible = false
	if _seller:
		_show_seller()
	if _has_map and not is_instance_valid(_map) and player.controls_enabled and not _ui.busy \
			and not _ui.recently_closed() and Input.is_action_just_pressed("map"):
		_look_at_map()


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
	_ui.set_objective(_lines.objectives.buy_map)
	_mark([[_kiosk, 2.6]])
	if _ui._fade.color.a > 0.0:   # from a save
		_ui.fade(0.0, 1.0)
	await _asked
	_lock(true)
	_mark([])
	_ui.dims_scene = false   # there's somebody to look at
	await _lean(true)
	var lines: Array = _lines.kiosk
	await _seller_says(lines)
	_ui.close()
	Sound.play("coins")
	await _wait(0.5)
	_ui.dims_scene = true
	Sound.play("paper")
	_ui.set_objective("[x] " + _lines.objectives.buy_map)
	_lean(false)
	_has_map = true
	await _wait(0.7)


# ---- 3. the map -----------------------------------------------------------------------------

func _open_map() -> void:
	_map = MapUI.new()
	_map.circled = "motel" if flags.has("motel_found") else ""
	_map.start_at = "station"
	_map.may_close = flags.has("motel_found")
	_map.picked.connect(_on_picked)
	get_tree().root.add_child(_map)


func _find_the_motel() -> void:
	_lock(true)
	_has_map = true
	if _ui._fade.color.a > 0.0:   # from a save
		_ui.fade(0.0, 0.8)
	_open_map()
	await _wait(0.6)
	await _say(_lines.thought_motel)
	_ui.close()
	_ui.set_objective(_lines.objectives.find_motel)
	while not flags.has("motel_found"):
		await _tick()
	while is_instance_valid(_map) and not _map.is_queued_for_deletion():
		await _tick()
	set_flag("mission_3_done")


func _on_picked(place: String) -> void:
	if place == "motel":
		if not flags.has("motel_found"):
			await _map.circle("motel")
			_ui.set_objective("[x] " + _lines.objectives.find_motel)
			set_flag("motel_found")
			_map.may_close = true
		return
	await _say(_lines.map_places[place])
	_ui.close()


func _look_at_map() -> void:
	_lock(true)
	_open_map()
	await _map.closed
	await _tick()
	await _tick()
	_lock(false)


# ---- 4. off he goes -------------------------------------------------------------------------

func _on_his_way() -> void:
	_has_map = true
	_ui.has_map = true
	if _ui._fade.color.a > 0.0:   # from a save
		_ui.fade(0.0, 1.0)
	_lock(false)
	_ui.set_objective(_lines.objectives.go_to_motel)
	await _wait(2.4)   # ("Saved" is up there first)
	if not _ui.on_touch():   # (there it has its own button)
		_ui.show_note([[Keys.of("map").to_upper(), _lines.map_again]], 8.0)
	await _leaves
	await _not_built_yet()


signal _leaves

## Walking off the station: not without a map.
func _physics_process(delta: float) -> void:
	if _ui == null or _ui.busy or not player.controls_enabled:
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
	if flags.has("mission_3_done"):
		_leaves.emit()
	elif not _has_map:
		_talk(_lines.no_map)


## Mission 4 is the way there. Until that's built: a slip, and the opening screen.
func _not_built_yet() -> void:
	_lock(true)
	Sound.ambience("", 2.0)
	await _ui.fade(1.0, 1.2)
	_ui.set_objective("")
	_ui.show_card(_lines.to_be_continued)
	var up := 0.0
	while up < SLIP_SECONDS:
		await _tick()
		up += get_physics_process_delta_time()
		if up > SLIP_LEAST and (StoryUI.next_pressed() or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
			break
	Curtain.to_title(get_tree())
