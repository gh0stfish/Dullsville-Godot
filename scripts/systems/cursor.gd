extends Node
## The custom mouse cursors (autoload "Cursor"). Art: assets/ui/cursors/,
## see section 8 of docs/art_manifest.md.
##
##   Cursor.set_cursor("inspect")
##
## pointer (the default), inspect, inspect_active, inspect_blocked, hand_open,
## hand_grab, talk.
##
## Hardware cursors don't scale with the window, so each comes drawn at 1x,
## 2x and 3x; the copy used matches the UI's whole-number scale (story_ui.gd
## ui_scale(), capped at 3) and is picked again when the window is resized.
## Phones and tablets get no cursor at all.
##
## It also tells key_names.gd what was pressed last, keyboard or gamepad.

const DIR := "res://assets/ui/cursors/"
const UI := preload("res://scripts/ui/story_ui.gd")
const Keys := preload("res://scripts/ui/key_names.gd")
## The click point of each cursor, at 1x.
const HOTSPOTS := {
	"pointer": Vector2(0, 0), "inspect": Vector2(6, 6), "inspect_active": Vector2(6, 6),
	"inspect_blocked": Vector2(6, 6), "hand_open": Vector2(8, 7), "hand_grab": Vector2(8, 8),
	"talk": Vector2(3, 3),
}

## The cursor showing now.
var current := "pointer"

var _enabled := true
var _scale := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # the pause menu names keys too
	# Touch-only devices (phones, tablets) have nothing to point with.
	_enabled = not (DisplayServer.is_touchscreen_available() and _is_handheld())
	if not _enabled:
		return
	get_window().size_changed.connect(_apply)
	set_cursor("pointer")


func _input(event: InputEvent) -> void:
	Keys.notice(event)


## Shows a cursor by name (see HOTSPOTS). Does nothing if it's already showing.
func set_cursor(cursor_name: String) -> void:
	if not _enabled:
		return
	if not HOTSPOTS.has(cursor_name):
		push_warning("No cursor called '%s'" % cursor_name)
		return
	if cursor_name == current and _scale == _window_scale():
		return
	current = cursor_name
	_apply()


func _apply() -> void:
	_scale = _window_scale()
	var file := current if _scale == 1 else "%s_%dx" % [current, _scale]
	var texture: Texture2D = load(DIR + file + ".png")
	Input.set_custom_mouse_cursor(texture, Input.CURSOR_ARROW, HOTSPOTS[current] * _scale)


## The UI's scale for this window, as far as the cursor art goes (3x).
func _window_scale() -> int:
	return clampi(UI.ui_scale(get_window().size.y), 1, 3)


static func _is_handheld() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
