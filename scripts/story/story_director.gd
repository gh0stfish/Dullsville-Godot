extends Node
## What every level's story script shares: the dialogue file, talking (with
## close-up portraits), objective markers, story flags, and the look-at lines
## and small talk that interactables play between story beats.
##
## A level's story script extends this, sets `dialogue_path`, and calls
## `await _setup_story()` in its _ready before running its beats.
##
## The beats: a level lists them in _beats(), each with a name, and plays them
## with _play_beats(). The game is saved as each one starts, and "Continue"
## starts the level again from that one; _pick_up() in the level puts its things
## the way they were by then. A long level can keep its beats in parts
## (story_part.gd), as the store does.
##
## The dialogue file holds "speakers" (id -> shown name) and line lists. A line
## is [speaker, text] or [speaker, text, mood]; the mood picks the portrait.
## Story progress is kept in `flags`, which is saved with the game (save_game.gd)
## and carries on from level to level.

signal flag_changed(flag: String, value: Variant)

const StoryUI := preload("res://scripts/ui/story_ui.gd")
const Marker := preload("res://scripts/systems/objective_marker.gd")
const Interactable := preload("res://scripts/systems/interactable.gd")
const InspectMode := preload("res://scripts/systems/inspect_mode.gd")
const Sound := preload("res://scripts/systems/sound.gd")
const Save := preload("res://scripts/systems/save_game.gd")
const TODD_PORTRAITS := "res://assets/characters/todd/todd_portrait_%s%s.png"
const PORTRAITS := "res://assets/characters/portraits/%s_%s.png"
## How close Todd must be for someone to talk to him (metres).
const EARSHOT := 6.0

@export var player: CharacterBody3D
## Which of Todd's outfits his portraits show: "uniform" (the store) or "coat".
@export_enum("uniform", "coat") var todd_outfit := "uniform"

var flags: Dictionary = Save.flags
var dialogue_path := ""
## This level's name in save_game.gd, LEVELS. Without one it isn't saved.
var level_name := ""
## Who says the lines of each speaker id ("rookie" -> the rookie's NPC), so
## they play their talk animation while their line is up. Todd is added
## automatically; the level adds the others as they appear.
var speakers := {}

var _ui: Node
var _lines := {}
var _names := {}
var _portrait_cache := {}
## Continuing a saved game: the beat to start from ("" = the first), and what
## was kept with it.
var _from := ""
var _saved := {}
var _markers: Array = []
## The person Todd is making small talk with (speaks any line whose speaker
## isn't in `speakers`, like "customer" or "passerby").
var _talker: Node3D


## Loads the lines, finds (or makes) the dialogue box and hooks up every
## interactable's lines, including ones added later (shoppers, passers-by).
func _setup_story() -> void:
	_lines = JSON.parse_string(FileAccess.get_file_as_string(dialogue_path))
	_names = _lines.get("speakers", {})
	# There are no keys to press on a touch screen: a job that names one has
	# another way of putting it there.
	if DisplayServer.is_touchscreen_available() or OS.has_feature("mobile"):
		var jobs: Dictionary = _lines.get("objectives", {})
		for job in jobs.keys():
			jobs[job] = jobs.get(job + "_touch", jobs[job])
	_ui = get_tree().get_first_node_in_group("story_ui")
	if _ui == null:   # running the level scene on its own
		_ui = StoryUI.new()
		get_tree().root.add_child.call_deferred(_ui)
	if not _ui.is_node_ready():   # (or this is the first level the game opens)
		await _ui.ready
	for it in get_tree().get_nodes_in_group("interactables"):
		_connect_lines(it)
	get_tree().node_added.connect(_on_node_added)
	# The inspect button works in every level.
	add_child(InspectMode.new())
	_read_place()


## Swaps this level for the next one (the game keeps the dialogue box and the
## pixel view). A level run on its own just changes scene.
func _change_level(path: String) -> void:
	var game := get_tree().get_first_node_in_group("game")
	if game:
		game.change_level(load(path))
	else:
		get_tree().change_scene_to_file(path)


# ---- beats and saving -------------------------------------------------------------

## The level's beats in order, each [name, what happens]. The first is called "",
## the others by a short name that goes in the save. Levels list their own.
func _beats() -> Array:
	return []


## Beats that are gone or have another name now: {what an older save calls it: the
## beat to go on from}. So nobody loses their place.
func _renamed_beats() -> Dictionary:
	return {}


## What a level needs to keep with a beat, on top of the flags and where Todd is.
func _to_save(_beat: String) -> Dictionary:
	return {}


## Plays the level, from the beat it's being continued from, saving on the way.
func _play_beats() -> void:
	var beats := _beats()
	var first := 0
	for i in beats.size():
		if beats[i][0] == _from:
			first = i
	for i in range(first, beats.size()):
		# (Not where it's only just been loaded, nor at the very start of the game.)
		if i > first or (_saved.is_empty() and level_name != Save.FIRST_LEVEL):
			_keep_place(beats[i][0])
		await (beats[i][1] as Callable).call()


## Saves the game, if this is the game: not a level run on its own (F6).
func _keep_place(beat: String) -> void:
	if level_name == "" or get_tree().get_first_node_in_group("game") == null:
		return
	var here := {"level": level_name, "beat": beat, "at": player.global_position, "facing": player.facing}
	here.merge(_to_save(beat))
	if Save.keep(here):
		_ui.show_saved()


## If this level is being continued: where from, and Todd where he was.
func _read_place() -> void:
	var here: Dictionary = Save.place
	Save.place = {}
	if level_name == "" or here.get("level", "") != level_name or not here.has("beat"):
		return   # (no beat: Save.try_level, from its beginning)
	here.beat = _renamed_beats().get(here.beat, here.beat)
	if not _beats().any(func(b: Array) -> bool: return b[0] == here.get("beat")):
		push_warning("The save names a beat that isn't there any more: starting the level again.")
		flags.clear()
		return
	_saved = here
	_from = here.beat
	player.global_position = here.at
	player.face(here.facing)
	_show_room(false)


## Puts a part of the story in the level (story_part.gd).
func _add_part(script: GDScript) -> Node:
	var part: Node = script.new()
	part.story = self
	add_child(part)
	return part


# ---- moving people about ------------------------------------------------------------

## Through a door: fade out, move Todd, put the camera on him, fade in. Small
## rooms are seen from closer up.
func _go_to(where: Vector3, close_up := false) -> void:
	_lock(true)
	Sound.play("door_open")
	await _ui.fade(1.0, 0.35)
	player.global_position = where + Vector3(0, 0.05, 0)
	player.velocity = Vector3.ZERO
	_show_room(close_up)
	await _tick()
	await _ui.fade(0.0, 0.35)
	_lock(false)


## Todd has just been put somewhere: the camera goes straight to him.
func _show_room(close_up: bool) -> void:
	var cam := player.get_viewport().get_camera_3d()
	var game := get_tree().get_first_node_in_group("game")
	if game:
		game.set_close_up(close_up or (cam != null and cam.get("close_up") == true))
	if cam and cam.has_method("snap"):
		cam.snap()


## Walks an NPC to a point; keeps trying if it gets pushed off course. Gives
## up if `keep_going` (optional) says to stop, or the level has been left.
func _walk(npc: CharacterBody3D, point: Vector3, keep_going := Callable()) -> void:
	if not is_instance_valid(npc):
		return
	npc.walk_to(point)
	while is_inside_tree() and is_instance_valid(npc) and npc.flat_distance_to(point) > 0.25 \
			and (not keep_going.is_valid() or keep_going.call()):
		await _tick()
		if is_instance_valid(npc) and not npc.is_walking() and not npc.held and npc.flat_distance_to(point) > 0.25:
			npc.walk_to(point)


## Someone speaking up when there's a gap in the conversation, but only if
## Todd is close enough to hear (nobody talks to an empty room).
func _bark(lines: Array, speaker: Node3D) -> void:
	while is_inside_tree() and (_ui.busy or not player.controls_enabled):
		await _tick()
	if is_inside_tree() and is_instance_valid(speaker) \
			and speaker.global_position.distance_to(player.global_position) <= EARSHOT * 1.5:
		await _talk(lines)


## Seconds of game time: none pass while it's paused.
func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


## The next physics frame, not counting any while the game is paused. For
## loops that wait for something.
func _tick() -> void:
	var tree := get_tree()
	await tree.physics_frame
	while tree.paused:
		await tree.physics_frame


func set_flag(flag: String, value: Variant = true) -> void:
	flags[flag] = value
	flag_changed.emit(flag, value)


# ---- dialogue -------------------------------------------------------------------

## Shows lines, keeping the box open (for conversations with choices).
func _say(lines: Array) -> void:
	var focus := ""
	for line in lines:
		# A close-up for this line? (the dialogue file's "line_focus" table)
		var wanted: String = _lines.get("line_focus", {}).get(line[1], "")
		if wanted != focus:
			if focus != "":
				_end_focus(focus)
			if wanted != "":
				_start_focus(wanted)
			focus = wanted
		await _say_line(line)
	if focus != "":
		_end_focus(focus)


## Shows one line with its speaker's portrait and talk animation.
func _say_line(line: Array) -> void:
	var speaker: String = line[0]
	var mood: String = line[2] if line.size() > 2 else "normal"
	var portrait := _portrait(speaker, mood)
	if speaker == "thought":
		await _ui.say("", line[1], true, portrait)
		return
	# They talk with their hands, unless they're busy with something
	# (mopping, carrying, paying...).
	var who := _speaker_node(speaker)
	if who and who.action == "":
		who.action = "talk"
	else:
		who = null
	await _ui.say(_names.get(speaker, speaker), line[1], false, portrait)
	if is_instance_valid(who) and who.action == "talk":
		who.action = ""


## Close-ups. The dialogue file can name a focus for any line in its
## "line_focus" table (line text -> focus name, so the lines themselves stay
## as they are). The focus starts as the line appears and ends when a line
## without it comes up. Levels say what each focus shows; nothing by default.
func _start_focus(_focus: String) -> void:
	pass


func _end_focus(_focus: String) -> void:
	pass


## The character saying a speaker's lines, or null.
func _speaker_node(speaker: String) -> Node3D:
	var known: Variant = player if speaker == "todd" else speakers.get(speaker)
	if not is_instance_valid(known) and speaker != "todd":
		known = _talker   # nobody by that name, or they've left (a served customer)
	var who: Node3D = known if is_instance_valid(known) else null
	if who == null or not is_instance_valid(who) or not "action" in who:
		return null
	return who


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


## Waits until Todd is within `distance` of someone.
func _wait_until_near(who: Node3D, distance: float) -> void:
	while is_instance_valid(who) and who.global_position.distance_to(player.global_position) > distance:
		await _tick()


## Puts objective markers over these [node, height] pairs (and removes the old ones).
func _mark(targets: Array) -> void:
	for m in _markers:
		if is_instance_valid(m):
			m.queue_free()
	_markers.clear()
	for t in targets:
		if t[0] == null or not is_instance_valid(t[0]):
			continue
		var m: Node3D = Marker.new()
		m.height = t[1]
		t[0].add_child(m)
		_markers.append(m)


## The first Interactable child of a node.
func _interactable(node: Node) -> Node3D:
	for child in node.get_children():
		if child.get_script() == Interactable:
			return child
	return null


# ---- look-at lines and small talk -------------------------------------------------

func _on_node_added(node: Node) -> void:
	if node.get_script() == Interactable:
		_connect_lines.call_deferred(node)


func _connect_lines(it: Node) -> void:
	if not is_instance_valid(it) or (it.lines_key == "" and it.action == "") \
			or it.interacted.is_connected(_play_lines):
		return
	it.interacted.connect(_play_lines.bind(it))


## Look-at things, small talk and little actions (not the main story):
## do the interactable's action, then play its lines.
func _play_lines(it: Node3D) -> void:
	if _ui.busy or not _before_lines(it):
		return
	var lines := _lines_for(it)
	it.uses += 1
	if lines.is_empty():
		return
	var npc := it.get_parent() as CharacterBody3D
	var holding := npc != null and "held" in npc
	if holding:
		npc.held = true
		npc.face(player.global_position - npc.global_position)
		_talker = npc
	await _talk(lines)
	_talker = null
	if holding and is_instance_valid(npc):
		npc.held = false


## Runs before an interactable's lines; return false to skip them.
## Levels override it to let the story take over an interactable.
func _before_lines(it: Node3D) -> bool:
	if it.action != "":
		_do_action(it.action)
	return true


## A level's little actions (blinds, lights...). Nothing by default.
func _do_action(_action: String) -> void:
	pass


## Which entry of the dialogue file an interactable plays. Levels override it
## when the answer depends on the story (blinds up or down).
func _lines_key(it: Node3D) -> String:
	return it.lines_key


## Which lines an interactable plays this time.
##   plain: the same lines every time
##   cycle: the next entry each visit, then the last one again and again
##   pick_one: a random entry; for people, one "personality" they keep, and
##     after the first chat a brush-off from "<key>_again" if there is one.
##     An entry can say who or when it suits (see _suits):
##       {"who": "headphones", "lines": [...]}   only someone wearing them
##       {"if": ["walking"], "lines": [...]}     only while they're walking
##       {"unless": ["queueing"], "lines": [...]}  not in the queue
func _lines_for(it: Node3D) -> Array:
	var key := _lines_key(it)
	if not _lines.has(key):
		return []
	var entry: Array = _lines[key]
	if it.cycle:
		return entry[mini(it.uses, entry.size() - 1)]
	if it.pick_one:
		var again: bool = it.uses > 0 and _lines.has(key + "_again")
		var options := _suiting(_lines[key + "_again"] if again else entry, it.get_parent())
		if options.is_empty():
			return []
		if again:
			return options.pick_random()
		# The one they said before, as long as it still suits.
		if not it.has_meta("persona") or it.get_meta("persona") not in options:
			it.set_meta("persona", options.pick_random())
		return it.get_meta("persona")
	return entry


## The entries that suit whoever is talking, as plain lists of lines. Lines
## written for the way they look ("who") come before the ones anyone can say.
func _suiting(entries: Array, speaker: Node) -> Array:
	var traits: Array = speaker.traits() if speaker and speaker.has_method("traits") else []
	var theirs: Array = []
	var anyones: Array = []
	for entry in entries:
		if entry is Array:
			anyones.append(entry)
			continue
		if entry.get("if", []).any(func(t: String) -> bool: return t not in traits) \
				or entry.get("unless", []).any(func(t: String) -> bool: return t in traits):
			continue
		if not entry.has("who"):
			anyones.append(entry.lines)
		elif entry.who in traits:
			theirs.append(entry.lines)
	return theirs if not theirs.is_empty() else anyones
