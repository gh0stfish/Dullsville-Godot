extends Node
## The phone's own Back button, or the swipe that does the same (autoload
## "BackButton"). It's Esc by another name: it puts down what Todd's looking at,
## closes a page, and otherwise pauses. So whatever listens for Esc ("pause" and
## "ui_cancel" in the Input Map) needs to know nothing about phones.
##
## On the opening screen's menu there's nowhere further back to go, so there it
## closes the game (title_screen.gd).
##
## Left to itself, Godot closes the game whenever Back is pressed. That's turned
## off in the project settings: Application > Config > Quit on Go Back.


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_press(true)
		for i in 2:   # held long enough for everything to notice
			await get_tree().process_frame
		_press(false)


func _press(down: bool) -> void:
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = down
	# Not from a real keyboard, so nothing starts telling him which key to press.
	esc.device = InputEvent.DEVICE_ID_EMULATION
	Input.parse_input_event(esc)
