extends CanvasLayer
## A little job for Todd: the junction box, close up. Five wires go into a
## terminal strip, and one of them isn't held any more. He pulls at them till he
## finds it, undoes its screw, puts the wire back and does the screw up again.
## Nothing in it can go wrong. (Sharp eyes see the soot on the bad one first.)
##
##   mouse or finger        click a wire to pull it; hold on a screw to turn it;
##                          drag the wire back in
##   left / right, interact the same with keys or a gamepad (hold it for a screw)
##   Esc, back              leave it for now
##
## It's drawn small, in a viewport of its own, so that everything in it, the
## wires that move too, is made of the same pixels. Says `closed(done)`.

signal closed(done: bool)

enum {FIND, LOOSEN, SEAT, TIGHTEN, WAIT}

const UI := preload("res://scripts/ui/story_ui.gd")
const Sound := preload("res://scripts/systems/sound.gd")
const Keys := preload("res://scripts/ui/key_names.gd")
const PaperLabel := preload("res://scripts/ui/paper_label.gd")

const CANVAS := Vector2(360.0, 264.0)
const BOX := Rect2(24.0, 18.0, 316.0, 228.0)
const INSIDE := Rect2(34.0, 28.0, 296.0, 208.0)
const STRIP := Rect2(80.0, 126.0, 204.0, 52.0)
const FIRST := 102.0       # the middle of the first terminal
const STEP := 40.0
const SCREW_Y := 152.0
const SPLIT := 56.0        # where the cable's sheath ends, and the wires come out
const JOIN := 212.0        # and where they go back into one
const MIDDLE := 182.0
const NEAR := 13.0         # to a wire, to pull it
const CATCH := 20.0        # to its terminal, to go in
const TURNS := 2.5
const SCREW_SECONDS := 1.5
const DRIVER_LONG := 104.0
const DRIVER_WAY := Vector2(0.66, 0.75)
const RESTS := Vector2(96.0, 229.0)

const WIRES: Array[Color] = [Color("8f5636"), Color("4a7fb5"), Color("6b9a4c"), Color("4b4852"), Color("b9534b")]
const STRIPE := Color("e0c04c")   # on the green one
const LIT := Color(0.949, 0.941, 0.898)
const METAL := Color("6a7078")
const METAL_LIT := Color("949ba3")
const METAL_DARK := Color("434851")
const BACK := Color("4c515a")
const RUST := Color("8a5638")
const SHEATH := Color("a3a19a")
const CREAM := Color("d9cfb4")
const CREAM_LIT := Color("efe8d2")
const CREAM_DARK := Color("a89c80")
const BRASS := Color("c99a45")
const BRASS_LIT := Color("f0d080")
const BRASS_DARK := Color("7d5a28")
const COPPER := Color("d98a50")
const SOOT := Color("2b2522")
const HANDLE := Color("c8612f")

var _phase := FIND
var _loose := 0
var _pick := 0             # the wire the keys or the mouse are on (-1 = none)
var _pulls := {}           # wire -> seconds since it was pulled
var _out := false          # the loose one is out of its terminal
var _end := Vector2.ZERO   # and where its end is then
var _dragging := false
var _down := false         # the mouse button, or a finger
var _ready_to_hold := false   # it's been let go since the last step
var _undone := 0.0         # its screw: 0 = tight, 1 = undone
var _last_tick := 0
var _driver := 0.0         # 0 = lying in the box, 1 = on the screw
var _shake := 0.0
var _dust: Array[Dictionary] = []

var _pointing := true      # keys, not the mouse
var _finished := false
var _opened_frame := 0
var _on_pad := false
var _on_touch := false
var _scale := 2.0
var _root: Control
var _box: TextureRect
var _wires := Control.new()
var _top := Control.new()
var _backdrop: ShaderMaterial
var _help: PaperLabel
var _story_ui: Node


func _ready() -> void:
	layer = 6   # over the game, under the dialogue
	add_to_group("inspect_view")
	_opened_frame = Engine.get_process_frames()
	_story_ui = get_tree().get_first_node_in_group("story_ui")
	if _story_ui:
		_story_ui.put_list_away(true)
	_on_touch = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	_pointing = not _on_touch
	_loose = randi_range(1, WIRES.size() - 1)   # (never the one the keys start on)
	_end = _hole(_loose)
	_root = Control.new()
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_backdrop = ShaderMaterial.new()
	_backdrop.shader = load("res://assets/materials/ui_lamp.gdshader")
	var dim := ColorRect.new()
	dim.material = _backdrop
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)
	var view := SubViewport.new()
	view.size = Vector2i(CANVAS)
	view.transparent_bg = true
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var back := Control.new()
	back.draw.connect(_draw_back.bind(back))
	var strip := Control.new()
	strip.draw.connect(_draw_strip.bind(strip))
	_wires.draw.connect(_draw_wires)
	_top.draw.connect(_draw_top)
	for sheet: Control in [back, _wires, strip, _top]:
		view.add_child(sheet)
	_box = TextureRect.new()
	_box.texture = view.get_texture()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_box)
	_help = PaperLabel.new(true)
	_root.add_child(_help)
	get_viewport().size_changed.connect(_layout)
	_layout()


## Is Esc for putting this away right now? (pause_menu.gd asks.)
func takes_esc() -> bool:
	return true


func _finish(done: bool) -> void:
	if _finished:
		return
	_finished = true
	if done:
		await get_tree().create_timer(0.5).timeout
	if is_instance_valid(_story_ui) and _story_ui.is_inside_tree():
		_story_ui.put_list_away(false)
	closed.emit(done)
	queue_free()


# ---- the job ----------------------------------------------------------------------------

func _process(delta: float) -> void:
	for wire: int in _pulls.keys():
		_pulls[wire] += delta
		if _pulls[wire] > 0.5:
			_pulls.erase(wire)
	for speck in _dust:
		speck.at += speck.way * delta
		speck.way.y += 60.0 * delta
		speck.left -= delta
	_dust = _dust.filter(func(speck: Dictionary) -> bool: return speck.left > 0.0)
	_shake = move_toward(_shake, 0.0, delta * 4.0)
	_wires.queue_redraw()
	_top.queue_redraw()
	if _on_pad != Keys.pad:
		_write_help()
	if _finished or Engine.get_process_frames() <= _opened_frame + 1:
		return
	if Input.is_action_just_pressed("ui_cancel"):
		_finish(false)
		return
	var use := Input.is_action_just_pressed("interact")
	var step := int(Input.is_action_just_pressed("move_right")) - int(Input.is_action_just_pressed("move_left"))
	if (use or step != 0) and not _pointing:
		_pointing = true
		_pick = maxi(_pick, 0)
		_write_help()
	match _phase:
		FIND:
			if step != 0:
				_pick = posmod(_pick + step, WIRES.size())
				Sound.play("ui_move")
			elif use:
				_pull(_pick)
		SEAT:
			if use and not _dragging:
				_put_back()
		LOOSEN, TIGHTEN:
			_turn_screw(delta)


func _pull(wire: int) -> void:
	_pulls[wire] = 0.0
	Sound.play("wire_pick")
	if wire != _loose:
		return
	_phase = WAIT
	await get_tree().create_timer(0.16).timeout
	_out = true
	Sound.play("wire_wrong")
	for i in 14:
		_dust.append({"at": _hole(wire) + Vector2(randf_range(-6, 6), 0), "way": Vector2(randf_range(-26, 26), randf_range(-46, -6)),
				"left": randf_range(0.3, 0.8)})
	await _slide_to(_hangs(), 0.4, Tween.TRANS_BACK)
	await _move_driver(1.0)
	_next(LOOSEN)


## Held down: round it goes. It takes a moment at the end, as they do.
func _turn_screw(delta: float) -> void:
	var held := Input.is_action_pressed("interact") or _down
	if not held:
		_ready_to_hold = true
	if not held or not _ready_to_hold:
		return
	var undoing := _phase == LOOSEN
	var stiff := 0.45 if _undone < 0.15 else 1.0
	_undone = clampf(_undone + delta / SCREW_SECONDS * stiff * (1.0 if undoing else -1.0), 0.0, 1.0)
	var tick := int(_undone * TURNS * 2.0)
	if tick != _last_tick:
		_last_tick = tick
		Sound.play("screw_turn")
	if undoing and _undone >= 1.0:
		_phase = WAIT
		await _move_driver(0.0)
		_next(SEAT)
	elif not undoing and _undone <= 0.0:
		_phase = WAIT
		_shake = 1.0
		Sound.play("screw_bite")
		await get_tree().create_timer(0.35).timeout
		await _move_driver(0.0)
		_pulls[_loose] = 0.0   # he makes sure
		Sound.play("wire_pick")
		_finish(true)


func _put_back() -> void:
	_phase = WAIT
	_dragging = false
	await _slide_to(_hole(_loose) - Vector2(0, 14), 0.16, Tween.TRANS_SINE)
	await _slide_to(_hole(_loose), 0.1, Tween.TRANS_SINE)
	_out = false
	Sound.play("wire_join")
	await _move_driver(1.0)
	_next(TIGHTEN)


func _next(phase: int) -> void:
	_phase = phase
	_ready_to_hold = false
	_write_help()


func _slide_to(to: Vector2, seconds: float, how: Tween.TransitionType) -> void:
	var slide := create_tween()
	slide.tween_property(self, "_end", to, seconds).set_trans(how).set_ease(Tween.EASE_OUT)
	await slide.finished


func _move_driver(to: float) -> void:
	var move := create_tween()
	move.tween_property(self, "_driver", to, 0.3).set_trans(Tween.TRANS_SINE)
	await move.finished


func _input(event: InputEvent) -> void:
	var mouse := event as InputEventMouse
	if mouse == null or _finished:
		return   # (a finger comes as a mouse as well)
	var at := mouse.position / _scale - _box.position
	var button := mouse as InputEventMouseButton
	if button and button.button_index == MOUSE_BUTTON_LEFT:
		_use_mouse()
		_down = button.pressed and Rect2(Vector2.ZERO, CANVAS).has_point(at)
		if button.pressed and _phase == FIND:
			_pick = _wire_at(at)
			if _pick >= 0:
				_pull(_pick)
		elif button.pressed and _phase == SEAT and at.distance_to(_end) < 34.0:
			_dragging = true
			_end = at
			Sound.play("wire_pick")
		elif not button.pressed and _dragging:
			_dragging = false
			if at.distance_to(_hole(_loose)) < CATCH:
				_put_back()
			else:
				_slide_to(_hangs(), 0.25, Tween.TRANS_BACK)
		get_viewport().set_input_as_handled()
	elif mouse is InputEventMouseMotion and mouse.relative != Vector2.ZERO:
		_use_mouse()
		if _dragging:
			_end = at.clamp(INSIDE.position + Vector2(6, 40), INSIDE.end - Vector2(6, 6))
			if _end.distance_to(_hole(_loose)) < CATCH * 0.5:
				_put_back()
		elif _phase == FIND:
			_pick = _wire_at(at)


func _use_mouse() -> void:
	if _pointing:
		_pointing = false
		_write_help()


# ---- where things are ---------------------------------------------------------------------

func _hole(wire: int) -> Vector2:
	return Vector2(FIRST + wire * STEP, STRIP.position.y + 2.0)


## Where the loose one hangs, out of its terminal.
func _hangs() -> Vector2:
	return _hole(_loose) + Vector2(15.0 if _loose < 2 else -15.0, -24.0)


func _wire_at(at: Vector2) -> int:
	var best := -1
	var nearest := NEAR
	for wire in WIRES.size():
		var away := NEAR
		if at.y > STRIP.position.y and at.y < STRIP.end.y + 8.0:
			away = absf(at.x - _hole(wire).x) * 0.6
		for point in _path(wire):
			away = minf(away, at.distance_to(point))
		if away < nearest:
			nearest = away
			best = wire
	return best


## From the cable down to its terminal.
func _path(wire: int) -> PackedVector2Array:
	var from := Vector2(MIDDLE - 10.0 + wire * 5.0, SPLIT)
	var to := _hole(wire)
	var bend := Vector2.ZERO
	if wire == _loose:
		to = _end
		bend.x = 3.0
	if _pulls.has(wire):
		var gone: float = _pulls[wire] / 0.5
		bend += Vector2(sin(gone * 26.0) * 5.0, -5.0) * (1.0 - gone)
		if wire == _loose and not _out:
			to.y -= 5.0 * sin(minf(gone * 3.0, 1.0) * PI / 2.0)
	return _curve(from, from + Vector2(0, 34) + bend, to - Vector2(0, 36) + bend, to)


func _curve(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	var steps := maxi(4, int(a.distance_to(d) / 1.6))
	for i in steps + 1:
		points.append(a.bezier_interpolate(b, c, d, float(i) / steps).round())
	return points


# ---- drawing: what never moves --------------------------------------------------------------

## A rectangle with a lit edge at the top left and a dark one at the bottom right.
func _slab(on: Control, r: Rect2, base: Color, light: Color, dark: Color) -> void:
	on.draw_rect(r.grow(1.0), UI.INK)
	on.draw_rect(r, dark)
	on.draw_rect(Rect2(r.position, r.size - Vector2(1, 1)), light)
	on.draw_rect(Rect2(r.position + Vector2(1, 1), r.size - Vector2(2, 2)), base)


## Specks of a colour here and there: `many` of them.
func _speckle(on: Control, dice: RandomNumberGenerator, r: Rect2, colour: Color, many: int, longest := 2) -> void:
	for i in many:
		var at := (r.position + Vector2(dice.randf(), dice.randf()) * r.size).floor()
		on.draw_rect(Rect2(at, Vector2(dice.randi_range(1, longest), 1)).intersection(r), colour)


func _cross_screw(on: Control, at: Vector2) -> void:
	on.draw_circle(at, 4.0, UI.INK)
	on.draw_circle(at, 3.0, METAL_LIT)
	on.draw_rect(Rect2(at - Vector2(2, 1), Vector2(4, 1)), METAL_DARK)
	on.draw_rect(Rect2(at - Vector2(1, 2), Vector2(1, 4)), METAL_DARK)


func _draw_back(on: Control) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 3
	# The pipes it's fed by.
	for pipe: Rect2 in [Rect2(MIDDLE - 13, 0, 26, 20), Rect2(MIDDLE - 13, 244, 26, 20)]:
		on.draw_rect(pipe.grow_individual(1, 0, 1, 0), UI.INK)
		for x in 26:
			var round_ := sin((x + 2.0) / 28.0 * PI)
			on.draw_rect(Rect2(pipe.position.x + x, pipe.position.y, 1, pipe.size.y), METAL_DARK.lerp(METAL_LIT, round_ if x < 12 else round_ * 0.75))
	# The lid, swung open: seen from the edge.
	on.draw_colored_polygon(PackedVector2Array([Vector2(24, 18), Vector2(6, 6), Vector2(6, 258), Vector2(24, 246)]), UI.INK)
	on.draw_colored_polygon(PackedVector2Array([Vector2(23, 20), Vector2(8, 9), Vector2(8, 255), Vector2(23, 244)]), METAL_DARK)
	on.draw_colored_polygon(PackedVector2Array([Vector2(20, 26), Vector2(12, 20), Vector2(12, 244), Vector2(20, 238)]), BACK.darkened(0.2))
	on.draw_rect(Rect2(8, 9, 1, 246), METAL_LIT)
	for hinge: float in [48.0, 200.0]:
		_slab(on, Rect2(20, hinge, 7, 16), METAL, METAL_LIT, METAL_DARK)
	# The box: old paint, with rust where it's come off.
	_slab(on, BOX, METAL, METAL_LIT, METAL_DARK)
	for y in range(int(BOX.position.y) + 2, int(BOX.end.y) - 2, 3):
		on.draw_rect(Rect2(BOX.position.x + 2, y, BOX.size.x - 4, 1), Color(METAL_LIT, 0.08))
	_speckle(on, dice, BOX.grow(-1), METAL_DARK, 260, 3)
	for spot: Vector2 in [Vector2(31, 238), Vector2(333, 25), Vector2(330, 232), Vector2(60, 22)]:
		for i in 46:
			var off := Vector2(dice.randfn(0.0, 6.0), dice.randfn(0.0, 3.0)).round()
			if BOX.grow(-1).has_point(spot + off):
				on.draw_rect(Rect2(spot + off, Vector2(2, 1)), RUST if i % 3 else RUST.darkened(0.35))
	# Inside it.
	on.draw_rect(INSIDE.grow(1.0), UI.INK)
	on.draw_rect(INSIDE, BACK)
	for x in range(int(INSIDE.position.x), int(INSIDE.end.x)):
		on.draw_rect(Rect2(x, INSIDE.position.y, 1, INSIDE.size.y), Color(METAL_LIT if dice.randf() < 0.5 else UI.INK, dice.randf() * 0.09))
	_speckle(on, dice, INSIDE, METAL_DARK, 180)
	for deep in 9:   # the edge of the box throws a shadow
		on.draw_rect(Rect2(INSIDE.position + Vector2(0, deep), Vector2(INSIDE.size.x, 1)), Color(0.05, 0.05, 0.08, 0.6 - deep * 0.065))
		on.draw_rect(Rect2(INSIDE.position + Vector2(deep, 0), Vector2(1, INSIDE.size.y)), Color(0.05, 0.05, 0.08, 0.6 - deep * 0.065))
	# Round pieces to knock out for more pipes, and what it's screwed on with.
	for at: Vector2 in [Vector2(52, 82), Vector2(312, 82), Vector2(52, 196), Vector2(312, 196)]:
		on.draw_circle(at, 9.0, METAL_DARK)
		on.draw_circle(at, 8.0, BACK.lightened(0.07))
		on.draw_arc(at, 5.0, PI * 0.9, PI * 1.7, 12, METAL_LIT, 1.0)
	for at: Vector2 in [Vector2(46, 40), Vector2(318, 40), Vector2(46, 224), Vector2(318, 224)]:
		_cross_screw(on, at)
	# A warning, older than the teenager. And what it's for, on a bit of tape.
	var tip := Vector2(296, 44)
	on.draw_colored_polygon(PackedVector2Array([tip + Vector2(0, -9), tip + Vector2(13, 14), tip + Vector2(-13, 14)]), UI.INK)
	on.draw_colored_polygon(PackedVector2Array([tip + Vector2(0, -6), tip + Vector2(10, 12), tip + Vector2(-10, 12)]), Color("d9ae3e"))
	on.draw_polyline(PackedVector2Array([tip + Vector2(2, -1), tip + Vector2(-2, 5), tip + Vector2(2, 5), tip + Vector2(-1, 11)]), UI.INK, 1.5)
	on.draw_rect(Rect2(63, 38, 54, 15), Color(0, 0, 0, 0.35))
	on.draw_rect(Rect2(61, 36, 54, 15), CREAM_LIT)
	on.draw_rect(Rect2(61, 49, 54, 2), CREAM)
	for y in range(36, 51, 2):
		on.draw_rect(Rect2(60, y, 1, 1), CREAM_LIT)
		on.draw_rect(Rect2(115, y, 1, 1), CREAM_LIT)
	on.draw_string(UI.font_type, Vector2(88.0 - UI.text_width("ROOM 3") / 2.0, 39.0 + UI.font_type.get_ascent(UI.FONT_SIZE)).floor(),
			"ROOM 3", HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FONT_SIZE, UI.INK)
	# Nobody's been in here for a while: a cobweb, and dust along the bottom.
	var corner := Vector2(INSIDE.end.x, INSIDE.end.y - 40)
	for i in 5:
		on.draw_line(Vector2(INSIDE.end.x, INSIDE.end.y), corner + Vector2(-i * 9.0, i * 9.5), Color(LIT, 0.2), 1.0)
	for ring in [14.0, 23.0, 32.0]:
		on.draw_arc(INSIDE.end, ring, PI, PI * 1.5, 7, Color(LIT, 0.2), 1.0)
	for i in 420:
		on.draw_rect(Rect2(dice.randf_range(INSIDE.position.x, INSIDE.end.x - 2.0), INSIDE.end.y - 1.0 - absf(dice.randfn(0.0, 2.4)), 1, 1).abs(),
				Color(CREAM, 0.35))
	# The cable, in at the top and out at the bottom, each under a clamp.
	for ends: Vector2 in [Vector2(20, SPLIT + 2), Vector2(JOIN - 2, 246)]:
		on.draw_rect(Rect2(MIDDLE - 12 + 4, ends.x, 26, ends.y - ends.x), Color(0.05, 0.05, 0.08, 0.35))
		on.draw_rect(Rect2(MIDDLE - 14, ends.x, 28, ends.y - ends.x), UI.INK)
		for x in 26:
			on.draw_rect(Rect2(MIDDLE - 13 + x, ends.x, 1, ends.y - ends.x), SHEATH.darkened(0.45 * absf(x - 9.0) / 17.0))
	for y: float in [38.0, 222.0]:
		_slab(on, Rect2(MIDDLE - 24, y, 48, 8), METAL, METAL_LIT, METAL_DARK)
		_cross_screw(on, Vector2(MIDDLE - 19, y + 4))
		_cross_screw(on, Vector2(MIDDLE + 19, y + 4))
	for wire in WIRES.size():
		var from := Vector2(_hole(wire).x, STRIP.end.y - 2.0)
		var to := Vector2(MIDDLE - 10.0 + wire * 5.0, JOIN)
		_draw_wire(on, _curve(from, from + Vector2(0, 24), to - Vector2(0, 22), to), wire, false)


## The terminal strip.
func _draw_strip(on: Control) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 8
	on.draw_rect(Rect2(STRIP.position + Vector2(3, 5), STRIP.size), Color(0.05, 0.05, 0.08, 0.45))
	on.draw_rect(STRIP.grow(1.0), UI.INK)
	for wire in WIRES.size():
		var x := _hole(wire).x
		var part := Rect2(x - 19, STRIP.position.y, 38, STRIP.size.y)
		on.draw_rect(part, CREAM)
		on.draw_rect(Rect2(part.position, Vector2(38, 2)), CREAM_LIT)
		on.draw_rect(Rect2(part.position, Vector2(2, part.size.y)), CREAM_LIT)
		on.draw_rect(Rect2(part.end - Vector2(38, 3), Vector2(38, 3)), CREAM_DARK)
		on.draw_rect(Rect2(part.end - Vector2(2, part.size.y), Vector2(2, part.size.y)), CREAM_DARK)
		_speckle(on, dice, part.grow(-2), CREAM_DARK, 16)
		for y: float in [part.position.y, part.end.y - 7]:   # where the wires go in
			on.draw_rect(Rect2(x - 7, y, 14, 7), UI.INK)
			on.draw_rect(Rect2(x - 6, y + 1, 12, 5), BRASS_DARK)
			on.draw_rect(Rect2(x - 4, y + 1, 8, 5), SOOT)
		on.draw_circle(Vector2(x, SCREW_Y), 14.0, CREAM_DARK)   # the well its screw is in
		on.draw_circle(Vector2(x + 1, SCREW_Y + 1), 13.0, Color("8d8166"))
		on.draw_circle(Vector2(x, SCREW_Y), 11.0, UI.INK)
		if wire == _loose:   # it's been hot
			for i in 90:
				var away := Vector2(dice.randfn(0.0, 7.0), absf(dice.randfn(0.0, 7.0)))
				var at := (Vector2(x, part.position.y) + away).round()
				if part.has_point(at):
					on.draw_rect(Rect2(at, Vector2(1, 1)), Color(SOOT, 0.55))


# ---- drawing: what does ------------------------------------------------------------------------

func _draw_wires() -> void:
	for wire in WIRES.size():
		if wire != _loose:
			_draw_wire(_wires, _path(wire), wire, true)
	if not _out:
		_draw_wire(_wires, _path(_loose), _loose, true)


func _draw_wire(on: Control, points: PackedVector2Array, wire: int, picks: bool) -> void:
	var colour := WIRES[wire]
	var on_it := picks and _phase == FIND and wire == _pick and not _finished
	for point in points:
		on.draw_rect(Rect2(point + Vector2(0, 2), Vector2(5, 5)), Color(0.05, 0.05, 0.08, 0.12))
	var edge := LIT if on_it else UI.INK
	for point in points:
		on.draw_rect(Rect2(point - Vector2(3, 4), Vector2(7, 8)), edge)
		on.draw_rect(Rect2(point - Vector2(4, 3), Vector2(9, 6)), edge)
	for point in points:
		on.draw_rect(Rect2(point - Vector2(3, 3), Vector2(7, 6)), colour.darkened(0.35))
	for i in points.size():
		var shade := STRIPE if wire == 2 and posmod(i, 9) < 4 else colour
		on.draw_rect(Rect2(points[i] - Vector2(3, 3), Vector2(5, 5)), shade)
	for i in points.size():
		if posmod(i, 13) < 10:
			on.draw_rect(Rect2(points[i] - Vector2(2, 2), Vector2(1, 1)), colour.lightened(0.45))


func _draw_top() -> void:
	if _out:   # in front of the strip
		_draw_wire(_top, _path(_loose), _loose, false)
		for strand: Vector2 in [Vector2(-3, 9), Vector2(0, 11), Vector2(3, 8)]:
			_top.draw_line(_end + Vector2(strand.x, 1), _end + Vector2(strand.x * 1.4, strand.y), UI.INK, 3.0)
		for strand: Vector2 in [Vector2(-3, 8), Vector2(0, 10), Vector2(3, 7)]:
			_top.draw_line(_end + Vector2(strand.x, 1), _end + Vector2(strand.x * 1.4, strand.y), COPPER, 1.0)
			_top.draw_rect(Rect2((_end + Vector2(strand.x * 1.4, strand.y - 1)).floor(), Vector2(1, 2)), SOOT)
	for wire in WIRES.size():
		_draw_screw(wire)
	for speck in _dust:
		_top.draw_rect(Rect2(speck.at.floor(), Vector2(2, 2)), Color(SOOT if speck.left > 0.3 else METAL_LIT, 0.8))
	if _phase == SEAT:   # where it goes
		var bob := roundf(sin(Time.get_ticks_msec() / 160.0) * 1.5)
		var at := _hole(_loose) + Vector2(0, -8 + bob)
		_top.draw_colored_polygon(PackedVector2Array([at + Vector2(-6, -7), at + Vector2(6, -7), at + Vector2(0, 1)]), UI.INK)
		_top.draw_colored_polygon(PackedVector2Array([at + Vector2(-4, -6), at + Vector2(4, -6), at + Vector2(0, -1)]), LIT)
	_draw_driver()


func _screw_turn(wire: int) -> float:
	var turned := -_undone * TURNS * TAU if wire == _loose else 0.0
	return [0.4, 1.1, -0.5, 0.15, 0.8][wire] + turned


## Brass, with a slot. The higher it's come up, the bigger and the longer its shadow.
func _draw_screw(wire: int) -> void:
	var up := _undone if wire == _loose else 0.0
	var at := Vector2(_hole(wire).x, SCREW_Y)
	_top.draw_circle(at + Vector2(1, 1) * (1.0 + up * 3.0), 9.0, Color(0.05, 0.05, 0.08, 0.5))
	at -= Vector2(0, roundf(up * 2.0))
	_top.draw_circle(at, 9.0 + up, UI.INK)
	_top.draw_circle(at, 8.0 + up, BRASS_DARK)
	_top.draw_circle(at - Vector2(0.5, 0.5), 7.0 + up, BRASS)
	_top.draw_arc(at, 6.0 + up, PI, PI * 1.55, 9, BRASS_LIT, 1.0)
	var slot := Vector2.from_angle(_screw_turn(wire)) * (6.5 + up)
	_top.draw_line(at - slot, at + slot, UI.INK, 3.0)
	_top.draw_line(at - slot + Vector2(0, 2), at + slot + Vector2(0, 2), Color(BRASS_LIT, 0.5), 1.0)


## Out of the toolbox: steel, and a handle that's seen some work. It lies in the
## bottom of the box till it's wanted.
func _draw_driver() -> void:
	var tip := RESTS.lerp(Vector2(_hole(_loose).x, SCREW_Y - roundf(_undone * 2.0)), _driver)
	if _shake > 0.0:
		tip += Vector2(sin(_shake * 50.0), 0).round()
	var way := Vector2(1.0, 0.0).slerp(DRIVER_WAY.normalized(), _driver)
	var side := way.orthogonal()
	var neck := tip + way * 50.0
	var end := tip + way * DRIVER_LONG
	var shadow := Vector2(5, 7) * maxf(_driver, 0.4)
	_top.draw_line(tip + shadow * 0.3, neck + shadow, Color(0.05, 0.05, 0.08, 0.35), 5.0)
	_top.draw_line(neck + shadow, end + shadow, Color(0.05, 0.05, 0.08, 0.35), 16.0)
	_top.draw_line(tip, neck, UI.INK, 7.0)
	_top.draw_line(tip + way, neck, METAL_LIT, 5.0)
	_top.draw_line(tip + way + side * 1.5, neck + side * 1.5, LIT, 1.0)
	_top.draw_line(tip + way - side * 1.5, neck - side * 1.5, METAL_DARK, 1.0)
	# The handle: a collar, ridges that go round as it turns, a round end.
	_top.draw_line(neck - way * 2.0, neck + way * 5.0, UI.INK, 13.0)
	_top.draw_line(neck - way, neck + way * 4.0, BRASS, 11.0)
	_top.draw_line(neck + way * 4.0, end, UI.INK, 19.0)
	_top.draw_circle(end, 9.0, UI.INK)
	_top.draw_line(neck + way * 5.0, end - way, HANDLE, 17.0)
	_top.draw_circle(end - way, 8.0, HANDLE)
	for ridge in 6:
		var turn := _screw_turn(_loose) * _driver + ridge * TAU / 6.0
		if cos(turn) > 0.0:
			var off := side * roundf(sin(turn) * 7.5)
			_top.draw_line(neck + way * 9.0 + off, end - way * 5.0 + off, HANDLE.darkened(0.42), 2.0)
	_top.draw_line(neck + way * 7.0 + side * 4.0, end - way * 4.0 + side * 4.0, HANDLE.lightened(0.45), 1.0)


# ---- the note under it, and fitting the window ------------------------------------------------

func _write_help() -> void:
	_on_pad = Keys.pad
	var keys := not _on_touch and (_pointing or _on_pad)
	var use := Keys.of("interact").to_upper()
	var hints: Array = []
	match _phase:
		FIND, WAIT:
			hints = [["LEFT STICK" if _on_pad else "A D", "pick a wire"], [use, "pull it"]] if keys else [["", "Pull the wires"]]
		LOOSEN:
			hints = [[use, "hold: undo the screw"]] if keys else [["", "Hold to undo the screw"]]
		SEAT:
			hints = [[use, "put the wire back"]] if keys else [["", "Drag the wire back in"]]
		TIGHTEN:
			hints = [[use, "hold: tighten the screw"]] if keys else [["", "Hold to tighten the screw"]]
	hints.append(["BACK" if _on_touch else Keys.of("ui_cancel").to_upper(), "leave it"])
	_help.write(hints)
	_help.position = Vector2(floorf((_root.size.x - _help.size.x) / 2.0), _box.position.y + CANVAS.y + 8.0)


func _layout() -> void:
	if not is_inside_tree():
		return
	var window := get_viewport().get_visible_rect().size
	_scale = UI.ui_scale(window.y)
	_root.scale = Vector2(_scale, _scale)
	_root.size = (window / _scale).ceil()
	_backdrop.set_shader_parameter("size", _root.size)
	_box.position = ((_root.size - CANVAS) / 2.0 - Vector2(0, 14)).floor()
	_write_help()
