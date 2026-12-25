extends CanvasLayer
## What's in the corners of the screen while Todd's about in Dullsville: a small
## round map of what's near him (bottom left; top left on touch screens, where
## the stick is), and his money and the time (top right, over the to-do list).
##
## on_the_town.gd makes it and keeps it up to date. It puts itself away while
## someone's talking, while he's looking closely at something, and in the dark.

const UI := preload("res://scripts/ui/story_ui.gd")
const PICTURE := preload("res://assets/ui/map/town_from_above.png")
const MAP_SHADER := preload("res://assets/materials/ui_minimap.gdshader")
## Of the picture: the same as in tools/town_from_above.gd.
const MIDDLE := Vector2(-8.0, -8.0)
const SIZE := Vector2(512.0, 320.0)
const PER_METRE := 2.0
const MAP_SIZE := 88.0
const METRES := 1.05        # how much ground a pixel of the little map covers
const RIM := 37.0           # to where the paper starts
const EDGE := 8.0
const TAG_HEIGHT := 19.0
const RED := Color(0.78, 0.2, 0.17)
const LIT := Color(0.949, 0.941, 0.898)
const FADE := 6.0
## An arrow pointing up, and one to the top right. The rest are these, turned.
const ARROW := ["...#...", "..###..", "..###..", ".#####.", ".#####.", "###.###", "#.....#"]
const ARROW_ACROSS := [".######", "...####", "..#####", ".######", "###.###", "##...##", "......#"]
## The type font hasn't got one.
const POUND := ["..##.", ".#..#", ".#...", "####.", ".#...", ".#...", "#####"]

## Where he is and which way he looks, in the town's metres.
var at := Vector3.ZERO
var facing := Vector3(0, 0, -1)
## Somewhere to go: a red ring, at the edge of the map if it's far off. INF = nowhere.
var goal := Vector3.INF
var has_map := false:
	set(value):
		has_map = value
		_layout()
var time := "":
	set(value):
		if value != time:
			time = value
			if _tag:
				_fit_tag()

var _money := 0.0           # what's showing, on its way to what he has
var _spent := 0
var _spent_seconds := 0.0
var _hidden := true
var _tag_width := 80.0
var _root: Control
var _tag: Control
var _map: ColorRect
var _paint: ShaderMaterial
var _signs: Control
var _paper := UI.paper_style("prompts/label.png", 3, 3, 3, 3)
var _shadow := UI.paper_style("prompts/label.png", 3, 3, 3, 3)
var _ui: UI
var _on_touch := false


func _ready() -> void:
	layer = 4   # over the game, under everything else
	_on_touch = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	_ui = get_tree().get_first_node_in_group("story_ui")
	_shadow.modulate_color = UI.SHADOW
	_root = Control.new()
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.modulate.a = 0.0
	add_child(_root)
	_map = ColorRect.new()
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.size = Vector2(MAP_SIZE, MAP_SIZE)
	_paint = ShaderMaterial.new()
	_paint.shader = MAP_SHADER
	_paint.set_shader_parameter("picture", PICTURE)
	_paint.set_shader_parameter("size", MAP_SIZE)
	_map.material = _paint
	_root.add_child(_map)
	_signs = Control.new()
	_signs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_signs.size = _map.size
	_signs.draw.connect(_draw_signs)
	_map.add_child(_signs)
	_tag = Control.new()
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag.draw.connect(_draw_tag)
	_root.add_child(_tag)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _exit_tree() -> void:
	if is_instance_valid(_ui):
		_ui.list_top = UI.LIST_EDGE
		_ui.note_left = 0.0


## What he has, without a fuss.
func set_money(pounds: int) -> void:
	_money = pounds
	if _tag:
		_fit_tag()


## It ticks down, with what went next to it.
func spend(pounds: int) -> void:
	_spent = pounds
	_spent_seconds = 3.0
	var down := create_tween()
	down.tween_method(func(now: float) -> void:
		_money = now
		_fit_tag(), _money, _money - pounds, 0.7).set_delay(0.3)


## He's just got the map: it pops up in its corner.
func unfold() -> void:
	_map.pivot_offset = _map.size / 2.0
	_map.scale = Vector2(0.3, 0.3)
	create_tween().tween_property(_map, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Shown or not; `now` = without fading.
func put_away(away: bool, now := false) -> void:
	_hidden = away
	if now:
		_root.modulate.a = 0.0 if away else 1.0


func _process(delta: float) -> void:
	if not is_instance_valid(_ui):
		return
	var looking := get_tree().get_first_node_in_group("inspect_view") != null
	var dark: bool = _ui._fade.color.a > 0.5
	var out := not (_hidden or looking or dark)
	_root.modulate.a = 0.0 if looking or dark else move_toward(_root.modulate.a, float(out), delta * FADE)
	_ui.list_top = UI.LIST_EDGE + TAG_HEIGHT + 6.0 if not _hidden else UI.LIST_EDGE
	_map.modulate.a = move_toward(_map.modulate.a, 0.0 if _ui.busy else 1.0, delta * FADE)
	if _spent_seconds > 0.0:
		_spent_seconds -= delta
		_tag.queue_redraw()
	if _map.visible and out:
		_turn_map()


func _layout() -> void:
	if _root == null or not is_inside_tree():
		return
	var window := get_viewport().get_visible_rect().size
	var scale := UI.ui_scale(window.y)
	_root.scale = Vector2(scale, scale)
	_root.size = (window / scale).ceil()
	_map.visible = has_map
	_map.position = Vector2(EDGE, 40.0) if _on_touch else Vector2(EDGE, _root.size.y - MAP_SIZE - EDGE + 2.0)
	if is_instance_valid(_ui):   # ("Saved" goes next to it)
		_ui.note_left = MAP_SIZE + 6.0 if _on_touch and has_map else 0.0
	_fit_tag()


# ---- the map ----------------------------------------------------------------------------

## The camera's right and up, flat on the ground (x, z).
func _screen_ways() -> Array[Vector2]:
	var game := get_tree().get_first_node_in_group("game")
	var camera: Camera3D = game._camera if game and is_instance_valid(game._camera) else null
	if camera == null:
		return [Vector2(-1, 1).normalized(), Vector2(1, 1).normalized()]
	var right := Vector2(camera.global_basis.x.x, camera.global_basis.x.z).normalized()
	return [right, Vector2(-camera.global_basis.z.x, -camera.global_basis.z.z).normalized()]


## North is up on the picture, and east (-X) to the right.
func _on_picture(way: Vector2) -> Vector2:
	return Vector2(-way.x, -way.y) * PER_METRE


func _turn_map() -> void:
	var ways := _screen_ways()
	var here := Vector2(at.x, at.z)
	# In whole pixels of the little map, or it shimmers as he walks.
	here = ways[0] * snappedf(here.dot(ways[0]), METRES) + ways[1] * snappedf(here.dot(ways[1]), METRES)
	_paint.set_shader_parameter("at", _on_picture(here - MIDDLE) + SIZE)
	_paint.set_shader_parameter("right", _on_picture(ways[0]) * METRES)
	_paint.set_shader_parameter("down", _on_picture(-ways[1]) * METRES)
	_signs.queue_redraw()


func _draw_signs() -> void:
	var ways := _screen_ways()
	var middle := Vector2(MAP_SIZE, MAP_SIZE) / 2.0
	if goal != Vector3.INF:
		var there := Vector2(goal.x - at.x, goal.z - at.z) / METRES
		var on := Vector2(there.dot(ways[0]), -there.dot(ways[1]))
		var far := on.length() > RIM - 5.0
		on = (middle + on.limit_length(RIM - 5.0)).round()
		var wide := 3.0 if far else 6.0 + roundf(sin(Time.get_ticks_msec() / 260.0))
		if far:
			_signs.draw_circle(on, 5.0, UI.INK)
			_signs.draw_circle(on, 4.0, LIT)
			_signs.draw_circle(on, 3.0, RED)
		else:
			_signs.draw_arc(on, wide, 0.0, TAU, 28, LIT, 4.0)
			_signs.draw_arc(on, wide, 0.0, TAU, 28, RED, 2.0)
	# North, on the rim.
	var north := Vector2(ways[0].y, -ways[1].y).normalized()
	var n := (middle + north * (RIM - 1.0)).round()
	_signs.draw_circle(n, 6.0, UI.INK)
	_signs.draw_circle(n, 5.0, LIT)
	_signs.draw_string(UI.font_small, n + Vector2(-2.0, 2.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, UI.SMALL_SIZE, UI.INK)
	# Todd.
	var look := Vector2(facing.x, facing.z)
	var eighth := posmod(roundi(atan2(look.dot(ways[0]), look.dot(ways[1])) / (TAU / 8.0)), 8)   # 0 = up, clockwise
	var dots: Array = ARROW if eighth % 2 == 0 else ARROW_ACROSS
	for edge in [true, false]:
		for y in 7:
			for x in 7:
				if dots[y][x] != "#":
					continue
				var dot := Vector2i(x - 3, y - 3)
				for turn in eighth / 2:
					dot = Vector2i(-dot.y, dot.x)
				var square := Rect2(middle + Vector2(dot), Vector2.ONE)
				_signs.draw_rect(square.grow(1.0) if edge else square, LIT if edge else UI.INK)


# ---- the money and the time -----------------------------------------------------------------

func _fit_tag() -> void:
	_tag_width = 8.0 + 7.0 + UI.text_width(str(roundi(_money))) + 10.0 + UI.text_width(time) + 8.0
	_tag.position = Vector2(_root.size.x - EDGE - _tag_width, EDGE)
	_tag.size = Vector2(_tag_width, TAG_HEIGHT)
	_tag.queue_redraw()


func _draw_tag() -> void:
	var all := Rect2(Vector2.ZERO, _tag.size)
	_tag.draw_style_box(_shadow, Rect2(Vector2(2, 3), all.size))
	_tag.draw_style_box(_paper, all)
	var x := _draw_pounds(Vector2(8.0, 3.0), roundi(_money), UI.INK)
	_tag.draw_rect(Rect2(x + 4.0, 4.0, 1.0, TAG_HEIGHT - 8.0), UI.INK_FADED)
	_write(time, Vector2(x + 10.0, 3.0), UI.INK)
	if _spent_seconds > 0.0:
		var words := UI.text_width("-" + str(_spent)) + 7.0
		var slip := Rect2(-words - 20.0, 0.0, words + 14.0, TAG_HEIGHT)
		var see := clampf(_spent_seconds / 0.5, 0.0, 1.0)
		_tag.draw_set_transform(Vector2.ZERO)
		if see >= 1.0:
			_tag.draw_style_box(_shadow, Rect2(slip.position + Vector2(2, 3), slip.size))
			_tag.draw_style_box(_paper, slip)
			_write("-", slip.position + Vector2(7.0, 3.0), UI.INK_RED)
			_draw_pounds(slip.position + Vector2(7.0 + UI.text_width("-"), 3.0), _spent, UI.INK_RED)


## A pound sign and the number. Returns where it ends.
func _draw_pounds(from: Vector2, pounds: int, ink: Color) -> float:
	for y in POUND.size():
		for x in 5:
			if POUND[y][x] == "#":
				_tag.draw_rect(Rect2(from + Vector2(x, y + 2.0), Vector2.ONE), ink)
	_write(str(pounds), from + Vector2(7.0, 0.0), ink)
	return from.x + 7.0 + UI.text_width(str(pounds))


func _write(words: String, from: Vector2, ink: Color) -> void:
	_tag.draw_string(UI.font_type, from + Vector2(0.0, UI.font_type.get_ascent(UI.FONT_SIZE) + 2.0), words,
			HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FONT_SIZE, ink)
