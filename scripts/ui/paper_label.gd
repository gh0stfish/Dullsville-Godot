extends Control
## A small paper label: a few words, with the key that does it on a dark cap
## in front ("[E] Talk"), or several of those in a row for key hints.
##   label.write([["E", "Talk"]])
## A cap is the key's name, a picture (a 9x9 texture, for touch screens), or ""
## for just the words. Drawn in the UI's 1x pixels; it sizes itself.

const UI := preload("res://scripts/ui/story_ui.gd")
const CAP_HEIGHT := 11.0
const CAP_GAP := 5.0     # between a cap and its words
const HINT_GAP := 14.0   # between one hint and the next

## What it says: [cap, words] pairs.
var hints: Array = []

var _side := 5.0   # paper left of the first cap
var _paper := UI.paper_style("prompts/label.png", 3, 3, 3, 3)
var _shadow := UI.paper_style("prompts/label.png", 3, 3, 3, 3)
var _cap := UI.paper_style("prompts/key_cap.png", 2, 2, 2, 2)


## `roomy` leaves more paper around the words, for a row of hints.
func _init(roomy := false) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shadow.modulate_color = UI.SHADOW
	_side = 10.0 if roomy else 5.0
	size.y = 21.0 if roomy else 17.0


func write(new_hints: Array) -> void:
	hints = new_hints
	var width := 0.0
	for i in hints.size():
		var at := _start() if i == 0 else width + HINT_GAP
		width = at + _cap_room(hints[i][0]) + UI.text_width(hints[i][1])
	size.x = width + maxf(_side, 8.0)
	queue_redraw()


func _draw() -> void:
	draw_style_box(_shadow, Rect2(Vector2(2.0, 3.0), size))
	draw_style_box(_paper, Rect2(Vector2.ZERO, size))
	var x := _start()
	var y := (size.y - CAP_HEIGHT) / 2.0
	for hint in hints:
		if _cap_room(hint[0]) > 0.0:
			draw_style_box(_cap, Rect2(x, y, _cap_room(hint[0]) - CAP_GAP, CAP_HEIGHT))
			if hint[0] is Texture2D:
				draw_texture(hint[0], Vector2(x + 1.0, y + 1.0))
			else:
				draw_string(UI.font_small, Vector2(x + 3.0, y + 3.0 + UI.font_small.get_ascent(UI.SMALL_SIZE)), hint[0],
						HORIZONTAL_ALIGNMENT_LEFT, -1, UI.SMALL_SIZE, UI.TEXT)
			x += _cap_room(hint[0])
		draw_string(UI.font_type, Vector2(x, y + 2.0 + UI.font_type.get_ascent(UI.FONT_SIZE)), hint[1],
				HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FONT_SIZE, UI.INK)
		x += UI.text_width(hint[1]) + HINT_GAP


## Where the first hint starts: words need a little more paper than a cap.
func _start() -> float:
	return _side if not hints.is_empty() and _cap_room(hints[0][0]) > 0.0 else maxf(_side, 8.0)


## How much room a cap takes, with the gap after it.
func _cap_room(cap: Variant) -> float:
	if cap is Texture2D:
		return cap.get_width() + 2.0 + CAP_GAP
	return 0.0 if cap == "" else UI.text_width(cap, UI.font_small, UI.SMALL_SIZE) + 5.0 + CAP_GAP
