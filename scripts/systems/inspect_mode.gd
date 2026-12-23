extends CanvasLayer
## Inspect mode, the detective-vision button (F, gamepad Y, or the magnifier
## on touch screens). Press it and the view cools to a blue tint, a scan ring
## sweeps out from Todd, and anything nearby worth a closer look
## (inspectable.gd) glows and gets a blue marker; walk up to it and press
## interact to inspect it. It switches itself off after `duration` seconds,
## or press the button again.
##
## The story director adds one to each level.

const Marker := preload("res://scripts/systems/objective_marker.gd")
const HIGHLIGHT := preload("res://assets/materials/inspect_highlight.gdshader")
const TINT := Color(0.18, 0.42, 0.62, 0.22)
const RING := Color(0.55, 0.88, 1.0)

## How far from Todd things are found (metres).
@export var radius := 9.0
## Seconds it stays on.
@export var duration := 10.0

var active := false

var _time_left := 0.0
var _ring_time := -1.0
var _tint: ColorRect
var _ring: Control
var _highlighted: Array = []   # [inspectable, marker, [[mesh, old overlay]...]]
var _material: ShaderMaterial


func _ready() -> void:
	layer = 4   # over the game, under the CCTV, inspect view and dialogue
	add_to_group("inspect_mode")
	_material = ShaderMaterial.new()
	_material.shader = HIGHLIGHT
	_tint = ColorRect.new()
	_tint.color = TINT
	_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint.visible = false
	add_child(_tint)
	_ring = Control.new()
	_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.draw.connect(_draw_ring)
	add_child(_ring)


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("inspect") and _can_toggle():
		set_active(not active)
	if active:
		_time_left -= delta
		if _time_left <= 0.0:
			set_active(false)
	if _ring_time >= 0.0:
		_ring_time += delta
		if _ring_time > 0.8:
			_ring_time = -1.0
		_ring.queue_redraw()


func set_active(on: bool) -> void:
	if on == active:
		return
	active = on
	_tint.visible = on
	if on:
		_time_left = duration
		_ring_time = 0.0
		_light_up()
	else:
		_clear()
	_ring.queue_redraw()


## Only when Todd could act anyway: not mid-dialogue or in a cutscene.
func _can_toggle() -> bool:
	var player := get_tree().get_first_node_in_group("player")
	var ui := get_tree().get_first_node_in_group("story_ui")
	if player == null or not player.controls_enabled:
		return false
	return ui == null or not (ui.busy or ui.recently_closed())


func _light_up() -> void:
	var player: Node3D = get_tree().get_first_node_in_group("player")
	for it in get_tree().get_nodes_in_group("inspectables"):
		if not it.is_visible_in_tree() or it.inspect_scene == null or not it.needs_inspect_mode:
			continue
		if player and it.global_position.distance_to(player.global_position) > radius:
			continue
		it.enabled = true
		var marker: Node3D = Marker.new()
		marker.height = it.marker_height
		marker.tint = RING
		marker.edge_arrow = false
		it.add_child(marker)
		var overlays := []
		for mesh in it.highlight_root().find_children("*", "GeometryInstance3D", true, false):
			if mesh is MeshInstance3D or mesh is CSGShape3D:
				overlays.append([mesh, mesh.material_overlay])
				mesh.material_overlay = _material
		_highlighted.append([it, marker, overlays])


func _clear() -> void:
	for entry in _highlighted:
		if is_instance_valid(entry[0]):
			entry[0].enabled = false
		if is_instance_valid(entry[1]):
			entry[1].queue_free()
		for pair in entry[2]:
			if is_instance_valid(pair[0]):
				pair[0].material_overlay = pair[1]
	_highlighted.clear()


## The scan ring: a circle growing out from Todd, fading as it goes.
func _draw_ring() -> void:
	if _ring_time < 0.0:
		return
	var player: Node3D = get_tree().get_first_node_in_group("player")
	var cam := player.get_viewport().get_camera_3d() if player else null
	if cam == null:
		return
	# Todd is in the low-res game view; the ring is drawn over the window.
	var game := get_tree().get_first_node_in_group("game")
	var at := cam.unproject_position(player.global_position + Vector3.UP)
	var scale := 1.0
	var offset := Vector2.ZERO
	if game and game.has_node("View"):
		var view: Control = game.get_node("View")
		scale = view.scale.x
		offset = view.position
	var centre := offset + at * scale
	var t := _ring_time / 0.8
	var radius_px := t * get_viewport().get_visible_rect().size.y * 0.9
	var colour := RING
	colour.a = 1.0 - t
	_ring.draw_arc(centre, radius_px, 0.0, TAU, 64, colour, 2.0 * scale)
