extends CanvasLayer
## The inspect view: an object floats over the dimmed game and the player
## turns it over, zooms in and clicks its parts, to find what's wrong with it.
##
##   drag (mouse / finger), move keys, left stick   turn it
##   mouse wheel, + / - (inspect_zoom_in / _out)    closer / further
##   click / tap a part, or interact (E)            use it (open a lid...),
##                                                  and turn the view to it
##   Esc, back, or the Done button                  put it down
##   (`show_done` off: no Done button, for something the story ends on)
##
## Clue spots glow faintly until they're found, in any order. Clicking one
## zooms in with the clue framed; the story plays its line, then the view
## eases back to where it was.
##
## The object is a copy in its own little 3D world, so the real one in the
## level isn't touched. Its script provides make_inspectable(), use_part(part)
## (returns a clue name or ""), part_centre(part), glow_targets(found clues),
## clue_shot(clue, eye) and PART_NAMES (or part_name(part)) for the hover
## label; optionally view_distance(), clue_delay(clue), after_clue(clue) and
## start_like(the real one, `source`), if it's to look the way it was left:
## see refund_kettle.gd, cereal_box.gd, paper_stack.gd.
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

const Sound := preload("res://scripts/systems/sound.gd")
const UI := preload("res://scripts/ui/story_ui.gd")
const Keys := preload("res://scripts/ui/key_names.gd")
const PaperLabel := preload("res://scripts/ui/paper_label.gd")
const TURN_PER_PIXEL := 0.5     # degrees per 1x pixel dragged
const TURN_SPEED := 120.0       # degrees per second with keys / stick
const DRAG_THRESHOLD := 3.0     # 1x pixels: less than this is a click
const ZOOM_SECONDS := 0.45      # into a clue and back out
const VIEW_OFFSET := -0.075     # per metre of distance: the object sits a little high, clear of the dialogue box
const CLUE_HOLD := 1.4          # seconds on a clue that has no line
const HIGHLIGHT := preload("res://assets/materials/inspect_highlight.gdshader")

## The object to inspect (a scene whose root has the inspect functions).
var object_scene: PackedScene
## The real one in the level.
var source: Node
## The finished copy, once the view is up.
var object: Node3D
## Clues found so far.
var clues: Array[String] = []
## The Done button. Off for views that end by themselves.
var show_done := true
## While true the view stays on the clue it's showing, with no key hints: the
## story ends there.
var hold_on_clue := false:
	set(value):
		hold_on_clue = value
		if _help:
			_help.visible = not value
## Distance limits for the camera (metres).
var near_distance := 0.28
var far_distance := 1.4

var _root: Control
var _viewport: SubViewport
var _screen: TextureRect
var _camera: Camera3D
var _backdrop: ShaderMaterial
# Paper labels: the part under the cursor, the key hints, and the Done button.
var _label: PaperLabel
var _help: PaperLabel
var _done: PaperLabel
var _on_touch := false
var _on_pad := false      # the hints are for a gamepad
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
	add_to_group("inspect_view")
	_opened_frame = Engine.get_process_frames()
	_story_ui = get_tree().get_first_node_in_group("story_ui")
	if _story_ui:
		_story_ui.put_list_away(true)
	_build()
	object = object_scene.instantiate()
	_viewport.add_child(object)
	object.make_inspectable()
	if source and object.has_method("start_like"):
		object.start_like(source)
	_glow_material = ShaderMaterial.new()
	_glow_material.shader = HIGHLIGHT
	_glow_material.set_shader_parameter("colour", Color(1.0, 0.86, 0.45))
	_glow_material.set_shader_parameter("strength", 0.3)
	_refresh_glow()
	if object.has_method("view_distance"):
		_distance = object.view_distance()
		near_distance = minf(near_distance, _distance * 0.4)
	_pivot = object.view_centre() if object.has_method("view_centre") else _centre_of_object()
	_pivot_goal = _pivot
	get_viewport().size_changed.connect(_layout)
	_layout()


## Is Esc for putting this down right now? If not (a clue is being looked at),
## it opens the pause screen (pause_menu.gd).
func takes_esc() -> bool:
	return _finished or not _busy()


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
	if _on_pad != Keys.pad:
		_write_help()
		_layout()
	if _busy() or _finished:
		return
	# (Asked here rather than in _input, so the touch buttons count too.)
	if Input.is_action_just_pressed("ui_cancel") or Input.is_action_just_pressed("pause"):
		Sound.play("ui_back")
		finish()
		return
	var turn := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_yaw -= turn.x * TURN_SPEED * delta
	_pitch = clampf(_pitch - turn.y * TURN_SPEED * delta, -85.0, 60.0)
	_pivot = _pivot.lerp(_pivot_goal, 1.0 - exp(-8.0 * delta))
	# The interact press that opened the view isn't a click on the object.
	if Input.is_action_just_pressed("interact") and Engine.get_process_frames() > _opened_frame + 1:
		var inside := _mouse_at.x >= 0.0 and not Keys.pad and Rect2(Vector2.ZERO, _screen.size).has_point(_to_view(_mouse_at))
		_click_at = _to_view(_mouse_at) if inside else _screen.size / 2.0


func _physics_process(_delta: float) -> void:
	# Ray casts into the object's world, once its physics has the latest pose.
	# What's under the mouse is checked every frame, as the object turns too.
	# (A gamepad has no mouse: it looks at the middle of the view.)
	if Keys.pad:
		_hover_part = _part_near_middle()
	else:
		_hover_part = "" if _mouse_at.x < 0.0 or (show_done and _hit(_done, _mouse_at)) else _part_at(_to_view(_mouse_at))
	_show_part(_hover_part if _shot_state == "" else "")
	_update_cursor()
	if _click_at.x >= 0.0:
		var part := _hover_part if Keys.pad else _part_at(_click_at)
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
				if show_done and _hit(_done, button.position):
					Sound.play("ui_back")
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
		elif button.is_action_pressed("inspect_zoom_in"):
			_distance = maxf(near_distance, _distance - 0.06)
		elif button.is_action_pressed("inspect_zoom_out"):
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
	if event.is_action_pressed("inspect_zoom_in"):
		_distance = maxf(near_distance, _distance - 0.08)
	elif event.is_action_pressed("inspect_zoom_out"):
		_distance = minf(far_distance, _distance + 0.08)


## Clicks a part: it does its thing (the lid opens) and the view turns to it;
## if it gives a clue away, the view zooms in on that.
func _use(part: String) -> void:
	_pivot_goal = object.part_centre(part)
	_distance = minf(_distance, 0.5)
	Sound.play("advance")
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
	# Something may happen to it first (a letter unfolding): wait for that.
	_shot_wait = object.clue_delay(clue) if object.has_method("clue_delay") else 0.0
	_shot_state = "wait" if _shot_wait > 0.0 else "in"
	_label.visible = false


## Runs the zoom: in, wait for the line, back out.
func _update_shot(delta: float) -> void:
	var step := delta / ZOOM_SECONDS
	match _shot_state:
		"wait":
			_shot_wait -= delta
			if _shot_wait <= 0.0:
				_shot_state = "in"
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
			# Hold until the line has come up and been read (or, with no line,
			# long enough to see it).
			_shot_wait += delta
			var talking: bool = _story_ui != null and (_story_ui.busy or _story_ui.recently_closed())
			if not talking and not hold_on_clue and (_shot_wait > CLUE_HOLD or _story_ui == null):
				_shot_state = "out"
				if object.has_method("after_clue"):
					object.after_clue(_shot_clue)
				_refresh_glow()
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


## Names the part under the cursor ("" = none), with the key if using it does something.
func _show_part(part: String) -> void:
	var words := _part_name(part) if part != "" else ""
	_label.visible = words != ""
	if words == "":
		return
	var cap: Variant = ""
	if object.part_cursor(part) == "inspect":
		cap = load(UI.UI_DIR + "prompts/icon_look.png") if _on_touch else Keys.of("interact").to_upper()
	if _label.hints != [[cap, words]]:
		_label.write([[cap, words]])
		_label.position = Vector2(floorf((_root.size.x - _label.size.x) / 2.0), _root.size.y - 58.0)


func _part_name(part: String) -> String:
	if object.has_method("part_name"):
		return object.part_name(part)
	return object.PART_NAMES.get(part, "")


func _part_at(at: Vector2) -> String:
	var from := _camera.project_ray_origin(at)
	var query := PhysicsRayQueryParameters3D.create(from, from + _camera.project_ray_normal(at) * 5.0)
	# The view has its own world (own_world_3d), which world_3d doesn't return.
	var hit := _viewport.find_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or not hit.collider.has_meta("part"):
		return ""
	return hit.collider.get_meta("part")


## For a gamepad: what's in the middle of the view, or if that's empty, the
## nearest thing around it, so A always has something to look at.
func _part_near_middle() -> String:
	var middle := _screen.size / 2.0
	var part := _part_at(middle)
	for ring in [0.05, 0.1, 0.15]:
		for i in 8:
			if part != "":
				return part
			part = _part_at(middle + Vector2.from_angle(i * TAU / 8.0) * _screen.size.y * ring)
	return part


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
	if is_instance_valid(_story_ui) and _story_ui.is_inside_tree():
		_story_ui.put_list_away(false)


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
	_camera.v_offset = VIEW_OFFSET * _distance
	if not _shot.is_empty():
		var t := smoothstep(0.0, 1.0, _shot_blend)
		eye = eye.lerp(_shot[0], t)
		target = target.lerp(_shot[1], t)
		# Lifted just enough to sit above the dialogue box.
		var lift: float = -0.1 * _shot[0].distance_to(_shot[1])
		_camera.v_offset = lerpf(VIEW_OFFSET * _distance, lift, t)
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


## The hints along the bottom, for whatever Todd's being played with.
func _write_help() -> void:
	_on_pad = Keys.pad
	var put_down := [Keys.of("ui_cancel").to_upper(), "put it down"]
	if _on_touch:
		_help.write([["DRAG", "turn"], ["TAP", "look"]])
	elif _on_pad:
		_help.write([["STICK", "turn"], [Keys.of("interact").to_upper(), "look"], put_down])
	else:
		_help.write([["DRAG", "turn"], ["WHEEL", "closer"], ["CLICK", "look"], put_down])


func _hit(control: Control, window_pos: Vector2) -> bool:
	return Rect2(control.position, control.size).grow(4.0).has_point(window_pos / _scale)


func _layout() -> void:
	if not is_inside_tree():
		return   # on its way out (quitting to the menu)
	var window := get_viewport().get_visible_rect().size
	_scale = UI.ui_scale(window.y)
	_root.scale = Vector2(_scale, _scale)
	_root.size = (window / _scale).ceil()
	# The 3D view at the game's own pixel size (1x UI pixels), filling the screen.
	_viewport.size = Vector2i(_root.size)
	_screen.position = Vector2.ZERO
	_screen.size = _root.size
	_backdrop.set_shader_parameter("size", _root.size)
	# The key hints and Done go along the bottom, where the dialogue box covers
	# them while Todd's talking. On touch the action button is down there, so
	# Done sits above it.
	_label.hints = []   # placed again when it's next shown
	_help.position = Vector2(floorf((_root.size.x - _help.size.x) / 2.0), _root.size.y - 36.0)
	_done.position = _root.size - _done.size - (Vector2(12.0, 107.0) if _on_touch else Vector2(20.0, 17.0))


func _build() -> void:
	_root = Control.new()
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_on_touch = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	_backdrop = ShaderMaterial.new()
	_backdrop.shader = load("res://assets/materials/ui_lamp.gdshader")
	var dim := ColorRect.new()
	dim.material = _backdrop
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
	_viewport.add_child(_camera)

	_screen = TextureRect.new()
	_screen.texture = _viewport.get_texture()
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_screen)

	_label = PaperLabel.new()
	_label.visible = false
	_root.add_child(_label)
	_help = PaperLabel.new(true)
	_write_help()
	_help.visible = not hold_on_clue
	_root.add_child(_help)
	_done = PaperLabel.new()
	_done.write([["", "Done"]])
	_done.visible = show_done
	_root.add_child(_done)
