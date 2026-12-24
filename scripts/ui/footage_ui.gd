extends CanvasLayer
## The CCTV footage viewer: real live renders from the store's security
## cameras, played back with a "ghost" of the recorded person walking the path
## they took earlier. Todd scrubs the tape and marks the moment something
## happens.
##
##   Space play / pause     A / D or Left / Right (hold) rewind / fast-forward
##   1 / 2 pick a camera    E mark the moment
## (the cctv_* actions in the Input Map; on touch screens, buttons under the
## tape press the same actions).
##
## Marking freezes the tape and draws a red box round the person on it, for as
## long as Todd is thinking out loud about it. Nobody in shot: round the whole
## picture.
##
## Emits `marked(time, camera_index)`; the story script decides whether that
## was the right moment and camera, and calls `finish()` when it's solved.

signal marked(time: float, camera_index: int)

const FEED_SHADER := preload("res://assets/materials/cctv_feed.gdshader")
const Sound := preload("res://scripts/systems/sound.gd")
const UI := preload("res://scripts/ui/story_ui.gd")
const Keys := preload("res://scripts/ui/key_names.gd")
const DIR := "res://assets/ui/cctv/"
const MINT := Color(0.82, 1.0, 0.88)
const FAST := 6.0
const MARK_RED := Color(1.0, 0.13, 0.1)
## The touch notes: what each one says, how wide it is and the action it presses.
## (Rewind and fast-forward have a picture instead.)
const TOUCH_BUTTONS := [["<<", 34, "cctv_rewind"], ["Play", 46, "cctv_play"], [">>", 34, "cctv_forward"],
	["Camera 1", 62, "cctv_camera_1"], ["Camera 2", 62, "cctv_camera_2"], ["Mark", 48, "cctv_mark"]]
const TouchNote := preload("res://scripts/ui/touch_note.gd")
## The line about the keys, under the tape.
const HELP := "{cctv_play}  play / pause    {cctv_rewind} / {cctv_forward}  rewind / fast-forward    {cctv_camera_1} / {cctv_camera_2}  switch camera    {cctv_mark}  mark the moment"
## The feed is shown at 1x UI pixels (so 2x or 3x on screen, like the rest of the UI).
const FEED_SIZE := Vector2(320, 240)

## Recorded frames: Array of {t, pos: Vector3, facing: Vector3, moving: bool, act: bool}.
var recording: Array = []
## Cameras: Array of {name: String, from: Vector3, to: Vector3}.
var cameras: Array = []
## The stand-in that replays the recording (an NPC with the same look).
var ghost: Node3D
## Shown once the tape passes `prop_time` (e.g. the box he left behind).
var prop: Node3D
var prop_time := INF
## Shown as the time of day at the start of the tape (hours, minutes, seconds).
var clock_start := Vector3i(16, 42, 10)
## While true the tape doesn't move (Todd is thinking out loud).
var paused_by_story := false

var _world: World3D
var _viewport: SubViewport
var _camera: Camera3D
var _t := 0.0
var _playing := true
var _camera_index := 0
var _root: Control
var _screen: TextureRect
var _brackets: Panel
var _cam_plate: PanelContainer
var _cam_label: Label
var _rec_row: HBoxContainer
var _rec_dot: TextureRect
var _rec_frames: Array[Texture2D] = []
var _time_label: Label
var _state_icon: TextureRect
var _icon_frames: Array[Texture2D] = []
var _tape_row: HBoxContainer
var _tape_label: Label
var _bar: Panel
var _fill: Panel
var _head: TextureRect
var _help: Label
var _help_on_pad := false   # it's a gamepad's buttons it names
var _time := 0.0
var _mark_shown_until := -1.0
var _mark_box: Panel
var _marking := false
var _story_ui: Node
var _touch_row: HBoxContainer   # only on touch screens
var _fingers := {}   # finger index -> the action it's holding


## world: the World3D the store lives in (the game view's).
func setup(world: World3D) -> void:
	_world = world


func duration() -> float:
	return recording[-1].t if not recording.is_empty() else 0.0


## Closes the viewer. It lets go of the ghost and the prop first, so it can't
## move or hide them again in its last frame.
func finish() -> void:
	ghost = null
	prop = null
	set_process(false)
	queue_free()


func _exit_tree() -> void:
	for finger in _fingers:
		Input.action_release(_fingers[finger])


func _ready() -> void:
	layer = 5   # under the dialogue box (layer 10)
	add_to_group("cctv")
	_story_ui = get_tree().get_first_node_in_group("story_ui")
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(320, 240)
	_viewport.world_3d = _world
	_viewport.msaa_3d = Viewport.MSAA_DISABLED
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	_camera = Camera3D.new()
	_camera.fov = 62.0
	_camera.current = true
	_viewport.add_child(_camera)
	_build_ui()
	_use_camera(0)
	# The ghost faces the way he walked as seen from this camera, not the game's.
	if ghost and ghost.has_node("Sprite"):
		var sprite := ghost.get_node("Sprite")
		sprite.view_camera = _camera
		sprite.fidget_after = Vector2(INF, INF)   # only what's on the tape


func _process(delta: float) -> void:
	_time += delta
	if _help_on_pad != Keys.pad:
		_help_on_pad = Keys.pad
		_help.text = Keys.fill(HELP)
	var speed := 0.0
	if not paused_by_story:
		_marking = false
		# (Space and E move Todd's thoughts on too: that press isn't for the tape.)
		if not (_story_ui and _story_ui.recently_closed()):
			_read_buttons()
	if not paused_by_story and not _marking:
		if Input.is_action_pressed("cctv_forward"):
			speed = FAST
		elif Input.is_action_pressed("cctv_rewind"):
			speed = -FAST
		elif _playing:
			speed = 1.0
	_t = clampf(_t + delta * speed, 0.0, duration())
	if _t >= duration():
		_playing = false
	_show_frame()
	_show_mark_box()
	var secs := clock_start.x * 3600 + clock_start.y * 60 + clock_start.z + int(_t)
	_time_label.text = "%02d:%02d:%02d" % [secs / 3600, (secs / 60) % 60, secs % 60]
	# REC blinks while the tape runs.
	_rec_dot.texture = _rec_frames[0 if speed != 0.0 and int(_time * 2.0) % 2 == 0 else 1]
	var icon := 1   # pause
	if _time < _mark_shown_until:
		icon = 5
	elif speed >= FAST:
		icon = 3
	elif speed < 0.0:
		icon = 2
	elif speed > 0.0:
		icon = 0
	elif _t >= duration():
		icon = 4
	_state_icon.texture = _icon_frames[icon]
	if _touch_row:
		_touch_row.get_child(1).word = "Pause" if _playing else "Play"
	# The timeline.
	var played := _t / maxf(duration(), 0.01)
	_fill.size.x = maxf(roundf(_bar.size.x * played), 4.0)
	_fill.visible = played > 0.0
	_head.position.x = roundf(_bar.position.x + _bar.size.x * played - _head.size.x / 2.0)


## Is there a keyboard to talk about? (Not on phones and tablets.)
func shows_keys() -> bool:
	return _help.visible


func _read_buttons() -> void:
	if Input.is_action_just_pressed("cctv_play"):
		if _t >= duration():
			_t = 0.0
		_playing = not _playing
		Sound.play("cctv_click")
	if Input.is_action_just_pressed("cctv_forward") or Input.is_action_just_pressed("cctv_rewind"):
		Sound.play("cctv_rewind")   # the tape's motor
	for i in cameras.size():
		var action := "cctv_camera_%d" % (i + 1)
		if InputMap.has_action(action) and Input.is_action_just_pressed(action):
			_use_camera(i)
			Sound.play("cctv_click")
			Sound.play("cctv_static")
	# (The press that closed Todd's last line isn't a mark.)
	if Input.is_action_just_pressed("cctv_mark"):
		_playing = false
		_marking = true
		_mark_time = _time
		Sound.play("cctv_mark")
		marked.emit(_t, _camera_index)


## Paused with a finger on a button: let go of it.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		for finger in _fingers.keys():
			_let_go(finger)


func _let_go(finger: int) -> void:
	Input.action_release(_fingers[finger])
	_fingers.erase(finger)
	for i in _touch_row.get_child_count():
		_touch_row.get_child(i).pressed = TOUCH_BUTTONS[i][2] in _fingers.values()


## Touch screens: the notes under the tape hold down their action. (While Todd's
## thinking, his card is over them.)
func _input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch == null or _touch_row == null:
		return
	if touch.pressed:
		if paused_by_story:
			return
		for i in _touch_row.get_child_count():
			var note: TouchNote = _touch_row.get_child(i)
			var area := Rect2(_touch_row.position + note.position, note.size).grow(3.0)
			if area.has_point(touch.position / _root.scale.x):
				_fingers[touch.index] = TOUCH_BUTTONS[i][2]
				note.pressed = true
				Input.action_press(_fingers[touch.index])
				return
	elif _fingers.has(touch.index):
		_let_go(touch.index)


# ---- the red box -------------------------------------------------------------

var _mark_time := 0.0
var _frame_bounds := {}   # [texture, frame] -> the drawn part of that sprite frame


## The red box while a mark is being looked at: pulses a few times, then stays
## until the tape is Todd's again.
func _show_mark_box() -> void:
	_mark_box.visible = _marking
	if not _marking:
		return
	var box := _marked_area()
	_mark_box.position = _screen.position + box.position
	_mark_box.size = box.size
	var t := _time - _mark_time
	_mark_box.modulate.a = 1.0 if t > 2.2 else lerpf(0.3, 1.0, absf(cos(t * PI / 0.44)))


## What's being marked, in feed pixels: the person on the tape (with the box
## he's swapping, while he's at it), or the whole picture if he isn't in shot.
func _marked_area() -> Rect2:
	var feed := Rect2(Vector2.ZERO, FEED_SIZE)
	var whole := feed.grow(-3.0)
	if ghost == null or not ghost.visible or not ghost.has_node("Sprite") or not _in_sight():
		return whole
	var points: Array[Vector3] = _sprite_corners(ghost.get_node("Sprite"))
	if prop and prop.visible and ghost.is_interacting and prop.has_method("get_aabb"):
		var box: AABB = prop.get_aabb()
		for i in 8:
			points.append(prop.global_transform * box.get_endpoint(i))
	var area := Rect2()
	for i in points.size():
		if _camera.is_position_behind(points[i]):
			return whole
		var at := _camera.unproject_position(points[i])
		area = Rect2(at, Vector2.ZERO) if i == 0 else area.expand(at)
	area = Rect2(area.position.floor(), area.size.ceil()).grow(2.0)
	if not feed.intersects(area):
		return whole
	return area.intersection(feed.grow(-1.0))


## Can the camera see him, or is a shelf in the way?
func _in_sight() -> bool:
	for height in [1.6, 1.1]:
		var query := PhysicsRayQueryParameters3D.create(_camera.global_position,
				ghost.global_position + Vector3.UP * height, 1)
		if _world.direct_space_state.intersect_ray(query).is_empty():
			return true
	return false


## The corners, in the world, of what's drawn of a standing sprite's frame.
func _sprite_corners(sprite: Sprite3D) -> Array[Vector3]:
	var key := [sprite.texture, sprite.frame]
	var w := sprite.texture.get_width() / sprite.hframes
	var h := sprite.texture.get_height() / sprite.vframes
	if not _frame_bounds.has(key):
		var image := sprite.texture.get_image()
		_frame_bounds[key] = image.get_region(Rect2i(sprite.frame % sprite.hframes * w,
				sprite.frame / sprite.hframes * h, w, h)).get_used_rect()
	var drawn: Rect2i = _frame_bounds[key]
	var right := _camera.global_basis.x
	right.y = 0.0
	right = right.normalized() * sprite.pixel_size
	var up := Vector3.UP * sprite.pixel_size
	var corners: Array[Vector3] = []
	for corner in [drawn.position, Vector2i(drawn.end.x, drawn.position.y), drawn.end, Vector2i(drawn.position.x, drawn.end.y)]:
		corners.append(sprite.global_position + right * (corner.x - w / 2.0) + up * (h - corner.y))
	return corners


func _use_camera(index: int) -> void:
	_camera_index = index
	var cam: Dictionary = cameras[index]
	_camera.global_position = cam.from
	_camera.look_at(cam.to, Vector3.UP)
	_cam_label.text = "CAM %d  %s" % [index + 1, cam.name]
	if _tape_label:
		_tape_label.text = "TAPE %d" % (index + 1)


## Puts the ghost where the person was at the tape's current time.
func _show_frame() -> void:
	if ghost == null or recording.is_empty():
		return
	var i := 0
	while i < recording.size() - 2 and recording[i + 1].t < _t:
		i += 1
	var a: Dictionary = recording[i]
	var b: Dictionary = recording[mini(i + 1, recording.size() - 1)]
	var f := 0.0 if b.t <= a.t else clampf((_t - a.t) / (b.t - a.t), 0.0, 1.0)
	ghost.global_position = a.pos.lerp(b.pos, f)
	ghost.facing = a.facing
	ghost.is_moving = a.moving and absf(_t - a.t) < 1.0
	ghost.is_interacting = a.act
	# The swap plays from the moment it started on the tape, so scrubbing
	# shows the right frame.
	ghost.action = "swap" if a.act else ""
	ghost.action_time = _t - _act_start() if a.act else -1.0
	ghost.visible = _t > 0.05 and _t < duration() - 0.05
	if prop:
		prop.visible = _t >= prop_time


## When the current "using something" stretch of the tape began.
func _act_start() -> float:
	var i := 0
	while i < recording.size() - 1 and recording[i + 1].t <= _t:
		i += 1
	while i > 0 and recording[i - 1].act:
		i -= 1
	return recording[i].t


## A flag on the timeline where Todd marked a moment.
func _add_mark_flag(time: float) -> void:
	_mark_shown_until = _time + 0.6
	var flag := TextureRect.new()
	flag.texture = load(DIR + "mark_flag.png")
	flag.position = Vector2(roundf(_bar.position.x + _bar.size.x * time / maxf(duration(), 0.01) - 3.0), _bar.position.y - 12.0)
	_root.add_child(flag)


func _layout() -> void:
	if not is_inside_tree():
		return   # on its way out (quitting to the menu)
	var window := get_viewport().get_visible_rect().size
	var s := UI.ui_scale(window.y)
	_root.scale = Vector2(s, s)
	_root.size = (window / s).ceil()
	var w := _root.size.x
	var feed := Rect2(roundf((w - FEED_SIZE.x) / 2.0), 16, FEED_SIZE.x, FEED_SIZE.y)
	_screen.position = feed.position
	_screen.size = feed.size
	_brackets.position = feed.position + Vector2(4, 4)
	_brackets.size = feed.size - Vector2(8, 8)
	_cam_plate.position = feed.position + Vector2(10, 10)
	_rec_row.position = feed.position + Vector2(feed.size.x - 10 - _rec_row.get_combined_minimum_size().x, 11)
	var below := feed.end.y + 12
	_tape_row.position = Vector2(feed.position.x, below - 2)
	var label_width := _tape_row.get_combined_minimum_size().x + 6.0
	_bar.position = Vector2(feed.position.x + label_width, below)
	_bar.size = Vector2(feed.size.x - label_width, 5)
	_fill.position = _bar.position
	_fill.size.y = 5
	_head.position.y = _bar.position.y - 3
	_help.position = Vector2(0, below + 16)
	_help.size.x = w
	if _touch_row:
		_touch_row.reset_size()
		_touch_row.position = Vector2(roundf((w - _touch_row.size.x) / 2.0), below + (34 if shows_keys() else 12))


func _build_ui() -> void:
	_root = Control.new()
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.05, 0.05)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)

	_screen = TextureRect.new()
	_screen.texture = _viewport.get_texture()
	_screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_screen.stretch_mode = TextureRect.STRETCH_SCALE
	var material := ShaderMaterial.new()
	material.shader = FEED_SHADER
	_screen.material = material
	_root.add_child(_screen)

	# The red box round what's been marked.
	_mark_box = Panel.new()
	var red := StyleBoxFlat.new()
	red.draw_center = false
	red.border_color = MARK_RED
	red.set_border_width_all(1)
	red.anti_aliasing = false
	_mark_box.add_theme_stylebox_override("panel", red)
	_mark_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mark_box.visible = false
	_root.add_child(_mark_box)

	# Viewfinder corners over the feed.
	_brackets = Panel.new()
	_brackets.add_theme_stylebox_override("panel", UI.nine_slice("cctv/corner_brackets.png", 8))
	_brackets.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_brackets)

	_cam_plate = PanelContainer.new()
	_cam_plate.add_theme_stylebox_override("panel", UI.nine_slice("cctv/cam_plate.png", 3, 3))
	_root.add_child(_cam_plate)
	_cam_label = _label()
	_cam_plate.add_child(_cam_label)

	# REC dot, the time and what the tape is doing, top right of the feed.
	_rec_row = HBoxContainer.new()
	_rec_row.add_theme_constant_override("separation", 3)
	_root.add_child(_rec_row)
	var rec_tex: Texture2D = load(DIR + "rec_dot.png")
	_rec_frames = [UI.frame_of(rec_tex, 2, 0), UI.frame_of(rec_tex, 2, 1)]
	_rec_dot = TextureRect.new()
	_rec_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_rec_row.add_child(_rec_dot)
	var rec := _label()
	rec.text = "REC"
	_rec_row.add_child(rec)
	_time_label = _label()
	_time_label.text = "00:00:00"
	_rec_row.add_child(_time_label)
	var icons: Texture2D = load(DIR + "icons.png")
	for i in 6:
		_icon_frames.append(UI.frame_of(icons, 6, i))
	_state_icon = TextureRect.new()
	_state_icon.texture = _icon_frames[0]
	_state_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_rec_row.add_child(_state_icon)

	# The tape and its timeline.
	_tape_row = HBoxContainer.new()
	_tape_row.add_theme_constant_override("separation", 3)
	_root.add_child(_tape_row)
	var tape := TextureRect.new()
	tape.texture = load(DIR + "tape_icon.png")
	_tape_row.add_child(tape)
	_tape_label = _label()
	_tape_label.text = "TAPE 1"
	_tape_row.add_child(_tape_label)
	_bar = Panel.new()
	_bar.add_theme_stylebox_override("panel", UI.nine_slice("cctv/scrub_bar.png", 2))
	_root.add_child(_bar)
	_fill = Panel.new()
	_fill.add_theme_stylebox_override("panel", UI.nine_slice("cctv/scrub_fill.png", 2))
	_root.add_child(_fill)
	_head = TextureRect.new()
	_head.texture = load(DIR + "playhead.png")
	_root.add_child(_head)

	_help_on_pad = Keys.pad
	_help = UI.make_label(Keys.fill(HELP), UI.font_regular, UI.FONT_SIZE, MINT)
	_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_help)
	if DisplayServer.is_touchscreen_available() or OS.has_feature("mobile"):
		_help.visible = not (OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"))
		_touch_row = HBoxContainer.new()
		_touch_row.add_theme_constant_override("separation", 6)
		_root.add_child(_touch_row)
		for entry in TOUCH_BUTTONS:
			# (Shorter with a keyboard, to fit under the line about the keys.)
			var note := TouchNote.new(entry[0], Vector2(entry[1], 19 if shows_keys() else 30),
					UI.INK_RED if entry[0] == "Mark" else UI.INK)
			if entry[0] in ["<<", ">>"]:
				note.picture = load("res://assets/ui/touch/rewind.png")
				note.flip_picture = entry[0] == ">>"
			_touch_row.add_child(note)
	get_viewport().size_changed.connect(_layout)
	_layout.call_deferred()


func _label() -> Label:
	return UI.make_label("", UI.font_small, UI.SMALL_SIZE * 2, MINT)
