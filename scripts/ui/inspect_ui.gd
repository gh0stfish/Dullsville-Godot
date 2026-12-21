extends CanvasLayer
## The inspect view: an object floats over the dimmed game and the player
## turns it over, zooms in and clicks its parts, to find what's wrong with it.
##
##   drag (mouse / finger), move keys, left stick   turn it
##   mouse wheel, + / -                             closer / further
##   click / tap a part, or interact (E)            use it (open a lid...),
##                                                  and turn the view to it
##   Esc, back, or the Done button                  put it down
##
## Clue spots glow faintly until they're found, in any order. Clicking one
## zooms in with the clue framed; the story plays its line, then the view
## eases back to where it was.
##
## The object is a copy in its own little 3D world, so the real one in the
## level isn't touched. Its script provides make_inspectable(), use_part(part)
## (returns a clue name or ""), part_centre(part), glow_targets(found clues),
## clue_shot(clue, eye) and PART_NAMES for the hover label: see refund_kettle.gd.
##
## Mouse cursors (the Cursor autoload): a magnifier over clue spots (greyed
## out while a clue is being shown), an open hand over the rest of the object
## (it can be turned), a closed hand while dragging, the gold magnifier while
## clicking or zooming in on a clue, and the arrow again once it's put down.
##
## Emits `found(clue)` each time a clue is looked at (once the zoom is in;
## the story plays the matching line, and the view waits while it's up) and
## `closed` when done.

signal found(clue: String)
signal closed

const UI := preload("res://scripts/ui/story_ui.gd")
const TURN_PER_PIXEL := 0.5     # degrees per 1x pixel dragged
const TURN_SPEED := 120.0       # degrees per second with keys / stick
const DRAG_THRESHOLD := 3.0     # 1x pixels: less than this is a click
const ZOOM_SECONDS := 0.45      # into a clue and back out
const VIEW_OFFSET := -0.06      # the object sits a little high, clear of the dialogue box
const HIGHLIGHT := preload("res://assets/materials/inspect_highlight.gdshader")

## The object to inspect (a scene whose root has the inspect functions).
var object_scene: PackedScene
## The finished copy, once the view is up.
var object: Node3D
## Clues found so far.
var clues: Array[String] = []
## Distance limits for the camera (metres).
var near_distance := 0.28
var far_distance := 1.4

var _root: Control
var _viewport: SubViewport
var _screen: TextureRect
var _camera: Camera3D
var _label: Label
var _help: Label
var _band: ColorRect
var _done: Control   # the Done button
var _scale := 2
var _yaw := -35.0
var _pitch := -25.0
var _distance := 0.95
var _pivot := Vector3.ZERO
var _pivot_goal := Vector3.ZERO
var _dragging := false
var _drag_moved := 0.0
var _click_at := Vector2(-1, -1)   # a click waiting for the next physics frame
var _mouse_at := Vector2(-1, -1)   # window pixels, from the mouse events
var _hover_part := ""     # what the mouse is over now
var _press_part := ""     # what it was over when the button went down
var _story_ui: Node
var _finished := false
var _opened_frame := 0
# Zooming onto a clue: the shot ([position, look at]), how far in (0-1), and
# where it's at: "in" (zooming), "talking" (the line is up), "out" (back).
var _shot: Array = []
var _shot_clue := ""
var _shot_blend := 0.0
var _shot_state := ""
var _shot_wait := 0.0
# The faint glow on clue spots: [mesh, surface, what was there before].
var _glow_material: ShaderMaterial
var _glowing: Array = []


func _ready() -> void:
	layer = 6   # over the game and the CCTV view, under the dialogue box
	_opened_frame = Engine.get_process_frames()
	_story_ui = get_tree().get_first_node_in_group("story_ui")
	_build()
	object = object_scene.instantiate()
	_viewport.add_child(object)
	object.make_inspectable()
	_glow_material = ShaderMaterial.new()
	_glow_material.shader = HIGHLIGHT
	_glow_material.set_shader_parameter("colour", Color(1.0, 0.86, 0.45))
	_glow_material.set_shader_parameter("strength", 0.3)
	_refresh_glow()
	_pivot = _centre_of_object()
	_pivot_goal = _pivot
	get_viewport().size_changed.connect(_layout)
	_layout()
	_layout.call_deferred()   # again, once the Done button has its size


## Puts it down: emits `closed` and goes away.
func finish() -> void:
	if _finished:
		return
	_finished = true
	_set_cursor("pointer")
	closed.emit()
	queue_free()


func _process(delta: float) -> void:
	_update_shot(delta)
	_place_camera()
	if _busy():
		return
	var turn := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_yaw -= turn.x * TURN_SPEED * delta
	_pitch = clampf(_pitch - turn.y * TURN_SPEED * delta, -85.0, 60.0)
	_pivot = _pivot.lerp(_pivot_goal, 1.0 - exp(-8.0 * delta))
	# The interact press that opened the view isn't a click on the object.
	if Input.is_action_just_pressed("interact") and Engine.get_process_frames() > _opened_frame + 1:
		var inside := _mouse_at.x >= 0.0 and Rect2(Vector2.ZERO, _screen.size).has_point(_to_view(_mouse_at))
		_click_at = _to_view(_mouse_at) if inside else _screen.size / 2.0


func _physics_process(_delta: float) -> void:
	# Ray casts into the object's world, once its physics has the latest pose.
	# What's under the mouse is checked every frame, as the object turns too.
	_hover_part = "" if _mouse_at.x < 0.0 or _hit(_done, _mouse_at) else _part_at(_to_view(_mouse_at))
	_label.text = object.PART_NAMES.get(_hover_part, "") if _hover_part != "" and _shot_state == "" else ""
	_update_cursor()
	if _click_at.x >= 0.0:
		var part := _part_at(_click_at)
		_click_at = Vector2(-1, -1)
		if part != "" and object.part_cursor(part) == "inspect_blocked":
			part = ""   # can't be looked at yet
		if part != "":
			_use(part)


func _input(event: InputEvent) -> void:
	if _finished:
		return
	if event is InputEventMouse:
		_mouse_at = (event as InputEventMouse).position
	if _busy():
		return
	var button := event as InputEventMouseButton
	if button:
		if button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed:
				if _hit(_done, button.position):
					finish()
					return
				_dragging = true
				_drag_moved = 0.0
				_press_part = _hover_part
			elif _dragging:
				_dragging = false
				_press_part = ""
				if _drag_moved < DRAG_THRESHOLD:
					_click_at = _to_view(button.position)
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance = maxf(near_distance, _distance - 0.06)
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = minf(far_distance, _distance + 0.06)
		get_viewport().set_input_as_handled()
		return
	var motion := event as InputEventMouseMotion
	if motion:
		if _dragging:
			var d := motion.relative / _scale
			_drag_moved += d.length()
			_yaw -= d.x * TURN_PER_PIXEL
			_pitch = clampf(_pitch - d.y * TURN_PER_PIXEL, -85.0, 60.0)
		return
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		match key.keycode:
			KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
				_distance = maxf(near_distance, _distance - 0.08)
			KEY_MINUS, KEY_KP_SUBTRACT:
				_distance = minf(far_distance, _distance + 0.08)
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		finish()
		get_viewport().set_input_as_handled()


## Clicks a part: it does its thing (the lid opens) and the view turns to it;
## if it gives a clue away, the view zooms in on that.
func _use(part: String) -> void:
	_pivot_goal = object.part_centre(part)
	_distance = minf(_distance, 0.5)
	var clue: String = object.use_part(part)
	if clue != "":
		_look_at_clue(clue)
	_refresh_glow()


## Starts the zoom onto a clue; `found` goes out once it's framed.
func _look_at_clue(clue: String) -> void:
	_shot = object.clue_shot(clue, _camera.global_position)
	if _shot.is_empty():
		return
	_shot_clue = clue
	_shot_state = "in"
	_label.text = ""


## Runs the zoom: in, wait for the line, back out.
func _update_shot(delta: float) -> void:
	var step := delta / ZOOM_SECONDS
	match _shot_state:
		"in":
			_shot_blend = minf(1.0, _shot_blend + step)
			if _shot_blend >= 1.0:
				_shot_state = "talking"
				_shot_wait = 0.0
				if _shot_clue not in clues:
					clues.append(_shot_clue)
				_refresh_glow()
				found.emit(_shot_clue)
		"talking":
			# Hold until the line has come up and been read (or none comes).
			_shot_wait += delta
			var talking: bool = _story_ui != null and (_story_ui.busy or _story_ui.recently_closed())
			if not talking and (_shot_wait > 0.6 or _story_ui == null):
				_shot_state = "out"
		"out":
			_shot_blend = maxf(0.0, _shot_blend - step)
			if _shot_blend <= 0.0:
				_shot_state = ""
				_shot = []


## The faint glow: on whatever spots the object says still hide a clue.
func _refresh_glow() -> void:
	for g in _glowing:
		if not is_instance_valid(g[0]):
			continue
		if g[1] < 0:
			g[0].material_overlay = g[2]
		else:
			g[0].set_surface_override_material(g[1], g[2])
	_glowing.clear()
	for spot in object.glow_targets(clues):
		var mesh: MeshInstance3D = spot[0]
		var surface: int = spot[1]
		if surface < 0:
			_glowing.append([mesh, -1, mesh.material_overlay])
			mesh.material_overlay = _glow_material
		else:
			var before := mesh.get_surface_override_material(surface)
			var glowing := (before if before else mesh.mesh.surface_get_material(surface)).duplicate() as Material
			glowing.next_pass = _glow_material
			_glowing.append([mesh, surface, before])
			mesh.set_surface_override_material(surface, glowing)


func _part_at(at: Vector2) -> String:
	var from := _camera.project_ray_origin(at)
	var query := PhysicsRayQueryParameters3D.create(from, from + _camera.project_ray_normal(at) * 5.0)
	# The view has its own world (own_world_3d), which world_3d doesn't return.
	var hit := _viewport.find_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or not hit.collider.has_meta("part"):
		return ""
	return hit.collider.get_meta("part")


## The cursor for what the mouse is doing.
func _update_cursor() -> void:
	var cursor := "pointer"
	if _dragging and _drag_moved >= DRAG_THRESHOLD:
		cursor = "hand_grab"
	elif _shot_state == "in":
		cursor = "inspect_active"   # zooming in on a clue
	elif _hover_part != "":
		cursor = object.part_cursor(_hover_part)
		if cursor == "inspect" and _busy():
			cursor = "inspect_blocked"   # a clue's being shown: wait
		elif cursor == "inspect" and _dragging and _press_part == _hover_part:
			cursor = "inspect_active"    # button held on it
	_set_cursor(cursor)


func _set_cursor(cursor: String) -> void:
	var cursors := get_node_or_null("/root/Cursor")
	if cursors:
		cursors.set_cursor(cursor)


func _exit_tree() -> void:
	_set_cursor("pointer")


## Zooming onto a clue, or dialogue is up (its line): leave everything alone
## until it's done.
func _busy() -> bool:
	return _shot_state != "" or (_story_ui != null and (_story_ui.busy or _story_ui.recently_closed()))


## The camera circles the pivot; on a clue it blends over to the clue's shot.
func _place_camera() -> void:
	var dir := Basis.from_euler(Vector3(deg_to_rad(_pitch), deg_to_rad(_yaw), 0.0)) * Vector3(0, 0, 1)
	var eye := _pivot + dir * _distance
	var target := _pivot
	# Up close the clue is centred: the offset that keeps the object clear of
	# the dialogue box would push it half out of frame.
	_camera.v_offset = VIEW_OFFSET
	if not _shot.is_empty():
		var t := smoothstep(0.0, 1.0, _shot_blend)
		eye = eye.lerp(_shot[0], t)
		target = target.lerp(_shot[1], t)
		# Lifted just enough to sit above the dialogue box.
		var lift: float = -0.1 * _shot[0].distance_to(_shot[1])
		_camera.v_offset = lerpf(VIEW_OFFSET, lift, t)
	_camera.global_position = eye
	if not eye.is_equal_approx(target):
		_camera.look_at(target, Vector3.UP)


func _centre_of_object() -> Vector3:
	var box := AABB()
	var first := true
	for mesh in object.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = mesh.global_transform * mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box.get_center()


## From window pixels to the low-res view's pixels.
func _to_view(window_pos: Vector2) -> Vector2:
	return (window_pos / _scale - _screen.position)


func _hit(control: Control, window_pos: Vector2) -> bool:
	return Rect2(control.position, control.size).grow(4.0).has_point(window_pos / _scale)


func _layout() -> void:
	var window := get_viewport().get_visible_rect().size
	_scale = UI.ui_scale(window.y)
	_root.scale = Vector2(_scale, _scale)
	_root.size = (window / _scale).ceil()
	# The 3D view at the game's own pixel size (1x UI pixels), filling the screen.
	_viewport.size = Vector2i(_root.size)
	_screen.position = Vector2.ZERO
	_screen.size = _root.size
	# Along the bottom, above where the dialogue box goes: the help, the name
	# of what's under the cursor, and Done (the objective has the top right).
	_help.position = Vector2(0, _root.size.y - 104)
	_help.size.x = _root.size.x
	_band.position = Vector2(0, _root.size.y - 106)
	_band.size = Vector2(_root.size.x, 10)
	_label.position = Vector2(0, _root.size.y - 120)
	_label.size.x = _root.size.x
	_done.position = Vector2(_root.size.x - _done.size.x - 12, _root.size.y - 124)


func _build() -> void:
	_root = Control.new()
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.04, 0.06, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)

	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_DISABLED
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.78, 0.85)
	env.environment.ambient_light_energy = 0.55
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_viewport.add_child(env)
	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-50, -30, 0)
	key_light.light_energy = 1.1
	key_light.shadow_enabled = true
	_viewport.add_child(key_light)
	_camera = Camera3D.new()
	_camera.fov = 35.0
	_camera.near = 0.01
	_camera.far = 20.0
	_camera.current = true
	_camera.v_offset = VIEW_OFFSET
	_viewport.add_child(_camera)

	_screen = TextureRect.new()
	_screen.texture = _viewport.get_texture()
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_screen)

	_label = UI.make_label("", UI.font_regular_outline, UI.FONT_SIZE, UI.NAME)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_label)
	_band = ColorRect.new()   # keeps the help readable over the object
	_band.color = Color(0.04, 0.04, 0.06, 0.7)
	_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_band)
	_help = UI.make_label("Drag or move keys: turn it    Wheel or + / -: closer    Click: use or look closer    Esc: put it down",
			UI.font_small_outline, UI.SMALL_SIZE, UI.TEXT)
	_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_help)
	_done = PanelContainer.new()
	_done.add_theme_stylebox_override("panel", UI.nine_slice("prompts/prompt_panel.png", 4, 3))
	_done.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_done)
	_done.add_child(UI.make_label(" Done ", UI.font_regular_outline, UI.FONT_SIZE, UI.TEXT))
