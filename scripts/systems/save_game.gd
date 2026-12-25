extends RefCounted
## The saved game: one place in the story, kept by itself as the story moves on
## (story_director.gd, _play_beats), and picked up from "Continue" on the
## opening screen. In the user's own folder (user://), never in the project.
##
##   Save.exists()        is there a place to carry on from?
##   Save.pick_up()       read it: the next level to open starts from there
##   Save.start_over()    a new game: forget what's in memory (the old save stays
##                        on disk until the new game first saves)
##
## What's in it: the place (level, beat, where Todd stood, and anything the
## level needs, like the CCTV tape) and the story flags. Flags carry on from
## level to level, and stay after the story so far is finished, so Chapter 1
## can ask how the prologue went.
##
## If beats are renamed or taken out, give the old names in the level's
## _renamed_beats() (story_director.gd), and older saves carry on. Raising VERSION
## makes the game ignore them all.

const PATH := "user://save.dat"
const PART := "user://save.part"
const VERSION := 1
## The levels a save can name. Add new ones here.
const LEVELS := {
	"store": "res://scenes/interiors/store.tscn",
	"street": "res://scenes/exteriors/street.tscn",
	"apartment": "res://scenes/interiors/apartment.tscn",
	"trailer": "res://scenes/cutscenes/chapter_1_intro.tscn",
	"train": "res://scenes/interiors/train.tscn",
	"last_night": "res://scenes/interiors/last_night.tscn",
	"arrival": "res://scenes/interiors/arrival.tscn",
	"station": "res://scenes/exteriors/station.tscn",
	"motel": "res://scenes/interiors/motel.tscn",
}
## The game opens here, so there's nothing to keep at the start of it.
const FIRST_LEVEL := "store"

## The story flags so far. Every level's `flags` is this same dictionary.
static var flags := {}
## Where the next level to open picks up from; {} = from its beginning.
static var place := {}
## This game has been saved, so Continue would carry on with it.
static var kept := false
## Trying out one level (see try_level): nothing is saved.
static var trying := false
static var _tried := false


static func exists() -> bool:
	return not _read().get("place", {}).is_empty()


## Loads the save. Returns the level's scene file, or "" if there isn't one.
static func pick_up() -> String:
	var data := _read()
	trying = false
	place = data.get("place", {})
	flags = data.get("flags", {})
	kept = not place.is_empty()
	return level_path()


## The scene to open for `place`, or "" for the start of the game.
static func level_path() -> String:
	return LEVELS.get(place.get("level", ""), "")


static func start_over() -> void:
	flags = {}
	place = {}
	kept = false
	trying = false


## For testing: opens the game straight at one level, leaving the saved game alone.
##   godot res://scenes/main/game.tscn -- --level=train
static func try_level() -> void:
	if not OS.is_debug_build() or _tried or not place.is_empty() or kept:
		return
	_tried = true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--level=") and LEVELS.has(arg.trim_prefix("--level=")):
			place = {"level": arg.trim_prefix("--level=")}
			trying = true


## Keeps this place. Returns false if it couldn't be written.
static func keep(here: Dictionary) -> bool:
	if trying:
		return false
	var done := _write({"version": VERSION, "place": here, "flags": flags})
	kept = kept or done
	return done


## The story so far is over: there's nothing to continue, but how it went is kept.
static func finish() -> void:
	if trying:
		return
	_write({"version": VERSION, "place": {}, "flags": flags})


## Written to one side first, then swapped in, so a crash or a flat battery
## half-way can't leave a broken save.
static func _write(data: Dictionary) -> bool:
	var file := FileAccess.open(PART, FileAccess.WRITE)
	if file == null:
		push_warning("Couldn't save the game: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_var(data)
	var error := file.get_error()
	file.close()
	if error == OK:
		error = DirAccess.rename_absolute(PART, PATH)
	if error != OK:
		push_warning("Couldn't save the game: %s" % error_string(error))
	return error == OK


## The save, or {} if there isn't one that can be used.
static func _read() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return {}
	var file := FileAccess.open(PATH, FileAccess.READ)
	if file == null or file.get_length() < 8:
		return {}
	var data: Variant = file.get_var()
	if not data is Dictionary or data.get("version") != VERSION \
			or not data.get("place") is Dictionary or not data.get("flags") is Dictionary:
		return {}
	if not data.place.is_empty() and not LEVELS.has(data.place.get("level", "")):
		return {}
	return data
