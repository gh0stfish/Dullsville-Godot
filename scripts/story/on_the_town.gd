extends "res://scripts/story/story_part.gd"
## What Todd has on him all over Dullsville, whichever level he's in: his money,
## the time, his town map, and the corners of the screen that show them
## (town_hud.gd). A level makes it with _add_part() before _setup_story(), sets
## what's below, and calls start() after.
##
## His money ("money"), and the time ("clock"), are kept in the story flags, so
## they're saved with the game and carry on from level to level.

const Hud := preload("res://scripts/ui/town_hud.gd")
const MapUI := preload("res://scripts/ui/map_ui.gd")
const DayClock := preload("res://scripts/systems/day_clock.gd")
const MONEY := 500
const JOBS := "res://data/dialogue/chapter_1_jobs.json"
const MAP_COSTS := 5
## A new game's first morning in town.
const FIRST_TIME := {"time": "morning", "through": 0.4, "nights": 0, "held": false}
## When each time of day begins, in hours, and how long it is.
const HOURS := {
	"morning": [7.0, 5.0], "midday": [12.0, 4.0], "evening": [16.0, 4.0],
	"dusk": [20.0, 2.0], "night": [22.0, 7.0], "first_light": [5.0, 2.0],
}
const MINUTES := 10   # the clock on the screen goes in steps of this
const MOTEL := Vector3(54.0, 0.0, 55.0)

var clock: DayClock
var hud: Hud
## Where this level is in the town: add this to a place in it.
var place := Vector3.ZERO
## The map opens with the pencil here.
var map_starts_at := "station"
var has_map := false:
	set(value):
		has_map = value
		_ui.has_map = value
		hud.has_map = value

var _map: CanvasLayer


func start(shown: bool) -> void:
	if not flags.has("money"):
		flags.money = MONEY - (MAP_COSTS if flags.has("motel_found") else 0)
	clock.from_save(flags.get("clock", FIRST_TIME))
	hud = Hud.new()
	get_tree().root.add_child(hud)
	hud.set_money(flags.money)
	hud.put_away(not shown)
	has_map = flags.has("has_map") or flags.has("motel_found")


## Goes with the level.
func _exit_tree() -> void:
	if _ui:
		_ui.has_map = false
	if is_instance_valid(hud):
		hud.queue_free()


## Before the game is saved, or the level left.
func keep() -> void:
	flags.clock = clock.to_save()


func pay(pounds: int) -> void:
	flags.money -= pounds
	Sound.play("coins")
	hud.spend(pounds)


## The map, for his money: it's in the corner from that moment.
func buy_map() -> void:
	pay(MAP_COSTS)
	set_flag("has_map")
	has_map = true
	hud.unfold()


func _process(_delta: float) -> void:
	if hud == null:
		return
	hud.at = player.global_position + place
	hud.facing = player.facing
	hud.time = _time()
	# Only what he's circled himself, and not once he's been there.
	hud.goal = MOTEL if flags.has("motel_found") and not flags.has("been_in_motel") else Vector3.INF
	if has_map and not is_instance_valid(_map) and player.controls_enabled \
			and not _ui.busy and not _ui.recently_closed() and get_tree().get_first_node_in_group("inspect_view") == null \
			and Input.is_action_just_pressed("map"):
		_look_at_map()


func _time() -> String:
	var now := clock.to_save()
	if not HOURS.has(now.get("time", "")):
		return ""
	var minutes := int((HOURS[now.time][0] + HOURS[now.time][1] * now.through) * 60.0) / MINUTES * MINUTES
	return "%02d:%02d" % [minutes / 60 % 24, minutes % 60]


func open_map() -> CanvasLayer:
	_map = MapUI.new()
	_map.circled = "motel" if flags.has("motel_found") else ""
	_map.start_at = map_starts_at
	_map.picked.connect(_picked)
	get_tree().root.add_child(_map)
	return _map


## What he's doing now: on the pause menu's Objective page, with hints. Nothing
## says so on the screen.
func job(called: String) -> void:
	_ui.list_in_pause = true
	var words: Array = [""] if called == "" else JSON.parse_string(FileAccess.get_file_as_string(JOBS))[called]
	_ui.set_objective(words[0])
	if _ui.hints != words.slice(1):   # (the same job can have got further)
		_ui.hints = words.slice(1)
		_ui.hints_shown = 0


## The one that comes next, by what he's done.
func next_job() -> void:
	for step: Array in [["room_3_key", "room"], ["motel_power", "desk"], ["wire_fixed", "breaker_again"], ["screwdriver", "wire"],
			["box_seen", "screwdriver"], ["breaker_tripped", "box"], ["motel_job", "breaker"], ["been_in_motel", "ask"]]:
		if flags.has(step[0]):
			job(step[1])
			return
	job("go_to_motel")


## Whenever he likes.
func _look_at_map() -> void:
	_lock(true)
	open_map()
	await _map.closed
	await _tick()
	await _tick()
	_lock(false)


## He reads out what he points at. The motel gets a pencil circle.
func _picked(where: String) -> void:
	if where == "motel":
		if not flags.has("motel_found"):
			set_flag("motel_found")
			await _map.circle("motel")
	elif _lines.has("map_places") and _lines.map_places.has(where):
		await _say(_lines.map_places[where])
		_ui.close()
