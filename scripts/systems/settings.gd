extends RefCounted
## What's set on the Settings page (case_page.gd, write_settings): how loud the
## music and the sounds are, and full screen. Kept in the player's own folder
## (user://settings.cfg), apart from the saved game.
##
## The two volumes are audio buses of their own that sound.gd plays into, so
## turning the game down for a moment (Sound.hush) never undoes them.

const PATH := "user://settings.cfg"
const LOUDEST := 10
const BUSES := {"music": "MusicVolume", "sounds": "SoundVolume"}
const SILENT := -80.0

## From 0 (off) to LOUDEST, the way the game was mixed.
static var volumes := {"music": LOUDEST, "sounds": LOUDEST}
static var full_screen := false

static var _read := false


## Reads what was set last time, once, and puts the volumes right.
static func load_up() -> void:
	if not _read:
		_read = true
		var file := ConfigFile.new()
		if file.load(PATH) == OK:
			for what in volumes:
				volumes[what] = clampi(int(file.get_value("volume", what, LOUDEST)), 0, LOUDEST)
			full_screen = bool(file.get_value("window", "full_screen", false))
	for what in volumes:
		_apply_volume(what)


static func set_volume(what: String, level: int) -> void:
	volumes[what] = clampi(level, 0, LOUDEST)
	_apply_volume(what)
	_keep()


## Is there a choice? Phones and tablets always fill the screen.
static func has_window() -> bool:
	return not OS.has_feature("mobile")


static func set_full_screen(on: bool, window: Window) -> void:
	full_screen = on
	apply_window(window)
	_keep()


static func apply_window(window: Window) -> void:
	if not has_window() or Engine.is_embedded_in_editor():
		return   # (in the editor's Game tab it can't leave its panel)
	var filled := window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	if filled != full_screen:
		window.mode = Window.MODE_FULLSCREEN if full_screen else Window.MODE_WINDOWED


## (Squared, so each step sounds like the same amount.)
static func _apply_volume(what: String) -> void:
	var bus := AudioServer.get_bus_index(BUSES[what])
	if bus >= 0:
		var share := float(volumes[what]) / LOUDEST
		AudioServer.set_bus_volume_db(bus, maxf(linear_to_db(share * share), SILENT))
		AudioServer.set_bus_mute(bus, volumes[what] == 0)


static func _keep() -> void:
	var file := ConfigFile.new()
	for what in volumes:
		file.set_value("volume", what, volumes[what])
	file.set_value("window", "full_screen", full_screen)
	var error := file.save(PATH)
	if error != OK:
		push_warning("Couldn't keep the settings: %s" % error_string(error))
