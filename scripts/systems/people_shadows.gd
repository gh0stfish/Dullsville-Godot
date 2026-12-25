extends Node
## Gives everyone in a level a shadow: Todd and every other person drawn by
## character_sprite.gd, whether they're there from the start or come in later.
##
## How a level uses it: add a Node with this script anywhere in it. Outdoors set
## `sun` to the light the day clock moves (day_clock.gd). Indoors leave it empty:
## everybody just gets a soft patch under their feet.
##
## The shadow. People are flat pictures that face the camera, so their own
## shadow would shrink to a line with the sun at their side. Instead an unseen
## copy of the picture, in the same pose, stands with them facing the
## sun, and only its shadow is drawn. It's an ordinary shadow otherwise: it goes
## over kerbs and up walls, is lost in the shade of a building, and fades,
## turns and stretches with the sun or the moon.
##
## The patch is drawn at the low-res picture's own pixels. It's faint while there
## are shadows, and at its darkest when there are none (dusk, first light, indoors).

const LIT := preload("res://assets/materials/lit_person.gdshader")
## The patch, in pixels: as wide as this, and half as many tall, since the
## camera sees the ground at a slant.
const PATCH_SIZE := 18
## How dark the patch is with no shadows about, and with them.
const PATCH_DARK := 0.5
const PATCH_FAINT := 0.25
## A frame's height in metres. (The pictures are stretched to look right from
## above; a shadow comes from the true height.)
const TALL := 2.0
## The copy stands this far nearer to the sun, straight along its light (metres).
## The shadow falls in the same place, but without this it would only start half
## a metre from the feet: close to what casts it, a shadow isn't drawn.
## STEP in lit_person.gdshader has to be bigger.
const LIFT := 0.6

## People this far outside the picture (metres) are left alone: a long evening
## shadow can still reach in from there.
const REACH := 8.0

## The light people's shadows come from. Empty = indoors.
@export var sun: DirectionalLight3D
@export var enabled := true

static var _patch_picture: ImageTexture   # the same for everyone

var _people := {}   # their sprite: {copy, patch, paint, lit}


func _ready() -> void:
	# After the sprites have picked their frame and their place.
	process_priority = 10
	for sprite in get_tree().get_nodes_in_group("character_sprites"):
		_meet(sprite)
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is Sprite3D:
		# Once it's ready, and has joined the group.
		_meet.call_deferred(node)


func _meet(node: Variant) -> void:
	if not is_instance_valid(node):
		return
	var sprite := node as Sprite3D
	if sprite == null or not sprite.is_in_group("character_sprites") or _people.has(sprite) \
			or sprite.get_viewport() != get_viewport():
		return
	var person := {"patch": _new_patch(), "copy": null,
			"lit": null, "picture": null, "to_sun": Vector3.ZERO, "dark": -1.0}
	if sun:
		var copy := Sprite3D.new()
		copy.name = "ShadowCopy"
		copy.top_level = true
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		copy.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		copy.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		copy.set_meta("unlit", true)   # nothing for street_setup.gd to light
		sprite.add_child(copy)
		person.copy = copy
		sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite.add_child(person.patch)
	_people[sprite] = person
	sprite.tree_exiting.connect(_forget.bind(sprite), CONNECT_ONE_SHOT)


func _forget(sprite: Sprite3D) -> void:
	_people.erase(sprite)


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var shown := 0.0   # how much of a shadow the sun or moon gives now, 0 to 1
	var to_sun := Vector3.ZERO
	if sun and sun.is_visible_in_tree() and sun.shadow_enabled:
		shown = sun.shadow_opacity * clampf(sun.light_energy / 0.16, 0.0, 1.0)
		to_sun = sun.global_basis.z
	# The copy faces the sun, with its left and right the way the camera sees them.
	var flat := Vector3(to_sun.x, 0.0, to_sun.z).normalized()
	var facing := Basis.IDENTITY
	if flat != Vector3.ZERO:
		var right := Vector3.UP.cross(flat)
		if right.dot(cam.global_basis.x) < 0.0:
			right = -right
		facing = Basis(right, Vector3.UP, right.cross(Vector3.UP))
	var turned := Basis(Vector3.UP, cam.global_rotation.y)
	var middle := cam.global_position
	var half := get_viewport().get_visible_rect().size / 2.0
	half = half * cam.size / (half.y * 2.0) + Vector2(REACH, REACH)
	var ortho := cam.projection == Camera3D.PROJECTION_ORTHOGONAL
	for sprite: Sprite3D in _people:
		var person: Dictionary = _people[sprite]
		var off := sprite.global_position - middle
		# Someone on the CCTV tape is watched by another camera.
		var taped: bool = is_instance_valid(sprite.view_camera)
		if ortho and not taped and (absf(off.dot(cam.global_basis.x)) > half.x or absf(off.dot(cam.global_basis.y)) > half.y):
			if person.copy:
				person.copy.visible = false
			continue
		var seen := sprite.modulate.a if enabled and sprite.is_visible_in_tree() else 0.0
		if person.copy:
			_copy(sprite, person.copy, facing, to_sun, shown > 0.01 and seen > 0.5)
			_light(sprite, person, to_sun)
		_lay_patch(sprite, person, sprite.view_camera if taped else cam,
				Basis(Vector3.UP, sprite.view_camera.global_rotation.y) if taped else turned,
				lerpf(PATCH_DARK, PATCH_FAINT, shown) * seen)


## The same picture, in the same pose, on the same spot as far as the sun can tell.
func _copy(sprite: Sprite3D, copy: Sprite3D, facing: Basis, to_sun: Vector3, on: bool) -> void:
	copy.visible = on
	if not on:
		return
	if copy.texture != sprite.texture:
		copy.frame = 0   # so the new grid can't be too small for it
		copy.texture = sprite.texture
		copy.hframes = sprite.hframes
		copy.vframes = sprite.vframes
		copy.flip_h = sprite.flip_h
		copy.layers = sprite.layers
		copy.offset = sprite.offset
		copy.pixel_size = TALL / (sprite.offset.y * 2.0) if sprite.offset.y > 0.0 else sprite.pixel_size
	if copy.frame != sprite.frame:
		copy.frame = sprite.frame
	copy.global_transform = Transform3D(facing, sprite.body.global_position + to_sun * LIFT)


## In the sun, a person is lit as if they stood a step nearer to it. Otherwise
## half of them would be in the shadow of their own copy.
func _light(sprite: Sprite3D, person: Dictionary, to_sun: Vector3) -> void:
	if not sprite.shaded:
		sprite.material_override = null
		return
	if person.lit == null:
		person.lit = ShaderMaterial.new()
		person.lit.shader = LIT
	if sprite.material_override != person.lit:
		sprite.material_override = person.lit
	if person.picture != sprite.texture:
		person.picture = sprite.texture
		person.lit.set_shader_parameter("picture", sprite.texture)
	if person.to_sun != to_sun:
		person.to_sun = to_sun
		person.lit.set_shader_parameter("to_sun", to_sun)


## Flat on the ground under the feet, on the same pixels as the sprite.
func _lay_patch(sprite: Sprite3D, person: Dictionary, cam: Camera3D, turned: Basis, dark: float) -> void:
	var patch: MeshInstance3D = person.patch
	patch.visible = dark > 0.01
	if not patch.visible:
		return
	# From where the sprite is, along the way the camera looks, down to the ground.
	var back := cam.global_basis.z
	var ground: float = sprite.body.global_position.y + 0.02
	var at := sprite.global_position
	at += back * ((ground - at.y) / back.y)
	patch.global_transform = Transform3D(turned, at)
	if absf(person.dark - dark) > 0.002:
		person.dark = dark
		patch.layers = sprite.layers
		patch.material_override.albedo_color.a = dark


func _new_patch() -> MeshInstance3D:
	var patch := MeshInstance3D.new()
	patch.name = "ShadowPatch"
	patch.top_level = true
	var size := PATCH_SIZE / 16.0
	patch.mesh = PlaneMesh.new()
	patch.mesh.size = Vector2(size, size)
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	paint.albedo_texture = _picture_of_patch()
	paint.albedo_color = Color(0.05, 0.05, 0.1)
	paint.render_priority = -1   # under everybody, whoever's in front
	patch.material_override = paint
	return patch


## An oval, solid in the middle and half as dark round the edge.
static func _picture_of_patch() -> ImageTexture:
	if _patch_picture == null:
		var size := Vector2i(PATCH_SIZE, PATCH_SIZE / 2)
		var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		for y in size.y:
			for x in size.x:
				var out := ((Vector2(x, y) + Vector2(0.5, 0.5)) / Vector2(size) * 2.0 - Vector2.ONE).length()
				var solid := 1.0 if out < 0.66 else (0.5 if out < 1.0 else 0.0)
				image.set_pixel(x, y, Color(1, 1, 1, solid))
		_patch_picture = ImageTexture.create_from_image(image)
	return _patch_picture
