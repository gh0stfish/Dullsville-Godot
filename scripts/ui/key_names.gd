extends RefCounted
## What to call the keys and buttons, so nobody holding a gamepad is told to
## press E. Always the names of whatever was pressed last, taken from the Input
## Map, so they're never out of date.
##
##   Keys.of("interact")                      "E", or "A" on a gamepad
##   Keys.fill("Press {interact} to talk")    the same, inside a sentence
##
## The Cursor autoload passes every key and button press to notice(). UI that
## shows a name keeps an eye on `pad` and writes it again when that changes.

const BUTTONS := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "Back", JOY_BUTTON_START: "Start",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
}
const TRIGGERS := {JOY_AXIS_TRIGGER_LEFT: "LT", JOY_AXIS_TRIGGER_RIGHT: "RT"}
## The same ones on a PlayStation pad.
const PLAYSTATION := {
	"A": "Cross", "B": "Circle", "X": "Square", "Y": "Triangle", "Back": "Share", "Start": "Options",
	"LB": "L1", "RB": "R1", "LT": "L2", "RT": "R2",
}

## Is Todd being played on a gamepad right now?
static var pad := false
static var _playstation := false


static func notice(event: InputEvent) -> void:
	var stick := event as InputEventJoypadMotion
	if event is InputEventJoypadButton or (stick and absf(stick.axis_value) > 0.5):
		pad = true
		_playstation = is_playstation(Input.get_joy_name(event.device))
	elif event is InputEventKey or event is InputEventMouseButton:
		pad = false


static func is_playstation(joy_name: String) -> bool:
	for word in ["ps3", "ps4", "ps5", "playstation", "dualshock", "dualsense"]:
		if joy_name.to_lower().contains(word):
			return true
	return false


## The names of the first `most` keys (or gamepad buttons) an action is on.
static func of(action: String, most := 1) -> String:
	var names: Array[String] = []
	for event in InputMap.action_get_events(action):
		var called := _button(event) if pad else _key(event)
		if called != "" and names.size() < most:
			names.append(called)
	return " / ".join(names)


## Puts the names in where the text says {interact}, {inspect} and so on.
static func fill(text: String) -> String:
	if text.contains("{"):
		for action in InputMap.get_actions():
			text = text.replace("{%s}" % action, of(action))
	return text


## A key, as it's labelled on this keyboard.
static func _key(event: InputEvent) -> String:
	var key := event as InputEventKey
	if key == null:
		return ""
	var code := key.keycode
	if code == KEY_NONE:
		code = DisplayServer.keyboard_get_keycode_from_physical(key.physical_keycode)
	return OS.get_keycode_string(code).replace("Escape", "Esc")


static func _button(event: InputEvent) -> String:
	var called := ""
	if event is InputEventJoypadButton:
		called = BUTTONS.get(event.button_index, "")
	elif event is InputEventJoypadMotion:
		called = TRIGGERS.get(event.axis, "")
	return PLAYSTATION.get(called, called) if _playstation else called
