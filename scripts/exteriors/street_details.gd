extends Node3D
## Dresses the street with the small pixel-art extras from
## assets/environment/street_details/ (16 px per metre):
##   wall/    posters, graffiti, the TO LET board and the shop's OPEN neon,
##            flat on the building fronts. Each is placed by casting a ray from
##            the pavement at the wall, so it sits on the real front whatever
##            the building's shape;
##   signs/   pole signs as upright billboards, the pole's foot at the origin;
##   ground/  litter, cigarette ends, gum, leaves, puddles and cracks, flat on
##            the pavement and along the road edge;
##   props/   bin bags and boxes against the walls by doorways, and pigeons.
## It also shuts QUIKSTOP for the night (see `shop_open`).
## The street-name plate goes up blank: no street names are decided yet.
##
## Put it after street_setup.gd's node: the walls need its collision.

const DIR := "res://assets/environment/street_details/"
const PIGEON := preload("res://scripts/props/pigeon.gd")
const PAVEMENT_Y := 0.2
const ROAD_Y := 0.0
## Shop-side pavement: kerb at z = 4, building fronts from about z = 6.
const KERB_Z := 4.0
## How far wall art stands off the wall the rays hit (metres).
const WALL_STANDOFF := 0.12

## Wall art: [file, x, height of its centre]. Rays go from the pavement
## towards +z, so pick x clear of lamp posts, the bus shelter and the bench.
const WALL := [
	["wall/poster_gig.png", -22.8, 1.5],
	["wall/poster_torn.png", -14.2, 1.35],
	["wall/graffiti_a.png", -10.4, 0.75],
	["wall/poster_gig.png", 1.6, 1.45],
	["wall/graffiti_b.png", 3.4, 0.7],
	["wall/poster_torn.png", 12.9, 1.4],
	["wall/to_let_board.png", 21.4, 3.3],
	["wall/graffiti_c.png", 26.4, 0.7],
	["signs/street_name_plate.png", -27.4, 2.6],   # left blank: no street names yet
]
## The OPEN sign in the shop window: [x, height].
const NEON := [-30.6, 1.75]
## The shop's two windows, each side of its doors: [left, right] in the
## building's own metres, and how low and high they go.
const SHOP_WINDOWS := [[-6.0, -1.55], [1.55, 6.0]]
const SHOP_WINDOW_LOW := 0.82
const SHOP_WINDOW_HIGH := 2.88
const BLIND := Color(0.62, 0.61, 0.58)
const BLIND_GAP := Color(0.3, 0.3, 0.33)
## Pole signs: [file, x, z]. Along the kerb.
const SIGNS := [
	["signs/bus_stop.png", -5.8, 4.5],
	["signs/no_parking.png", -21.0, 4.4],
	["signs/speed_limit.png", 7.6, 4.4],
	["signs/one_way.png", 30.8, 4.4],
]
## Bin bags and boxes against the wall: [file, x].
const PROPS := [
	["props/bin_bags.png", -19.3],
	["props/cardboard_boxes.png", -15.6],
	["props/bin_bags.png", 8.2],
	["props/cardboard_boxes.png", 26.0],
	["props/bin_bags.png", 31.6],
]
## Ground bits: [file, frames, x, z, on the road?]. Litter picks a random tile.
const GROUND := [
	["ground/litter.png", 6, -36.0, 5.0, false], ["ground/litter.png", 6, -29.5, 6.6, false],
	["ground/litter.png", 6, -20.4, 4.6, false], ["ground/litter.png", 6, -12.8, 5.9, false],
	["ground/litter.png", 6, -6.2, 5.3, false], ["ground/litter.png", 6, 2.2, 4.8, false],
	["ground/litter.png", 6, 11.6, 5.7, false], ["ground/litter.png", 6, 19.0, 4.7, false],
	["ground/litter.png", 6, 27.4, 6.1, false], ["ground/litter.png", 6, -16.0, 3.6, true],
	["ground/litter.png", 6, 15.5, 3.5, true], ["ground/litter.png", 6, -32.0, 3.6, true],
	["ground/cig_ends.png", 1, -34.6, 6.7, false], ["ground/cig_ends.png", 1, -6.6, 6.0, false],
	["ground/cig_ends.png", 1, 10.0, 6.0, false],
	["ground/gum.png", 1, -26.0, 5.2, false], ["ground/gum.png", 1, -2.0, 5.5, false],
	["ground/gum.png", 1, 22.0, 5.0, false],
	["ground/leaves.png", 1, -24.0, 5.4, false], ["ground/leaves.png", 1, 4.8, 5.5, false],
	["ground/leaves.png", 1, 35.0, 5.6, false], ["ground/leaves.png", 1, 5.6, 3.5, true],
	["ground/puddle_a.png", 1, -18.0, 3.3, true], ["ground/puddle_b.png", 1, -13.5, 5.0, false],
	["ground/puddle_c.png", 1, 1.0, 3.2, true], ["ground/puddle_b.png", 1, 16.0, 3.4, true],
	["ground/cracks.png", 1, -9.6, 5.4, false], ["ground/cracks.png", 1, 18.6, 5.2, false],
	["ground/cracks.png", 1, 29.8, 5.6, false],
]
## Pigeons: [x, z].
const PIGEONS := [[-27.0, 5.3], [-26.2, 5.8], [3.0, 5.0], [24.0, 5.5]]

@export var enabled := true
## The street.glb instance: its plain BusStopSign is swapped for the drawn one.
@export var street_model: Node3D
## The buildings.glb instance, for the shop.
@export var buildings: Node3D
## Off, QUIKSTOP is the way Todd leaves it on his way home: blinds down, lights
## and OPEN sign off. On, it's lit up and open.
@export var shop_open := false

var _neon: Sprite3D
var _neon_timer := 3.0


func _ready() -> void:
	if not enabled:
		return
	# The building collision is made in street_setup.gd's _ready; give the
	# physics a frame to take it in before casting at the walls.
	await get_tree().physics_frame
	await get_tree().physics_frame
	for w in WALL:
		_on_wall(load(DIR + w[0]), w[1], w[2])
	_neon = _on_wall(load(DIR + "wall/neon_open.png"), NEON[0], NEON[1], 2, false)
	if not shop_open:
		_shut_shop()
	if street_model and street_model.has_node("BusStopSign"):
		street_model.get_node("BusStopSign").visible = false
	for s in SIGNS:
		_billboard(load(DIR + s[0]), Vector3(s[1], PAVEMENT_Y, s[2]))
	for p in PROPS:
		var wall := _wall_at(p[1], 0.5)
		if wall:
			_billboard(load(DIR + p[0]), Vector3(p[1], PAVEMENT_Y, wall.position.z - 0.35))
	for g in GROUND:
		_on_ground(load(DIR + g[0]), g[1], Vector3(g[2], ROAD_Y if g[4] else PAVEMENT_Y, g[3]))
	for p in PIGEONS:
		var bird := Sprite3D.new()
		bird.set_script(PIGEON)
		bird.name = "Pigeon"
		add_child(bird)
		bird.global_position = Vector3(p[0], PAVEMENT_Y, p[1])


func _process(delta: float) -> void:
	# Upright signs and props: stretched so a pixel stays a pixel seen from
	# above (as the characters and trees do).
	var cam := get_viewport().get_camera_3d()
	if cam:
		var down := cam.global_basis.z.y
		var stretch := 1.0 / sqrt(maxf(1.0 - down * down, 0.01))
		for child in get_children():
			if child.has_meta("upright"):
				child.scale.y = stretch
	# The neon flickers off now and then.
	if _neon == null or not shop_open:
		return
	_neon_timer -= delta
	if _neon_timer <= 0.0:
		if _neon.frame == 0:
			_neon.frame = 1
			_neon_timer = randf_range(0.05, 0.25)
		else:
			_neon.frame = 0
			_neon_timer = randf_range(0.08, 0.2) if randf() < 0.4 else randf_range(2.0, 7.0)


## Lights off, OPEN sign off, blinds down.
func _shut_shop() -> void:
	if _neon:
		_neon.frame = 1   # the tubes with no light in them
	var shop := buildings.get_node_or_null("Building_Store") as MeshInstance3D if buildings else null
	if shop == null:
		return
	# The glass and the sign over the door are lit from inside in the model.
	for i in shop.mesh.get_surface_count():
		var lit := shop.mesh.surface_get_material(i) as BaseMaterial3D
		if lit and lit.resource_name in ["Dull_ShopGlassLit", "Dull_SignLit"]:
			var dark := lit.duplicate() as BaseMaterial3D
			dark.emission_enabled = false
			shop.set_surface_override_material(i, dark)
	# The blinds hang behind the window frames, in front of the shelves.
	var slats := Image.create(1, 4, false, Image.FORMAT_RGB8)
	slats.fill(BLIND)
	slats.set_pixel(0, 3, BLIND_GAP)
	var height := SHOP_WINDOW_HIGH - SHOP_WINDOW_LOW
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(slats)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.roughness = 0.9
	material.uv1_scale = Vector3(1.0, roundf(height / 0.25), 1.0)   # a slat every 25 cm
	for window in SHOP_WINDOWS:
		var blind := MeshInstance3D.new()
		blind.name = "Blind"
		var quad := QuadMesh.new()
		quad.size = Vector2(window[1] - window[0], height)
		quad.material = material
		blind.mesh = quad
		shop.add_child(blind)
		blind.position = Vector3((window[0] + window[1]) / 2.0, SHOP_WINDOW_LOW + height / 2.0, -0.1)
		blind.rotation.y = PI   # facing the street


## The building front at x, at this height: {position, normal}, or null.
func _wall_at(x: float, height: float) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var from := Vector3(x, PAVEMENT_Y + height, KERB_Z + 0.6)
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 0, 8))
	query.collision_mask = 1
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		push_warning("Street details: no wall at x = %.1f" % x)
	return hit


## A flat picture on the wall at x (centred at `height`), facing the street.
func _on_wall(tex: Texture2D, x: float, height: float, frames := 1, lit := true) -> Sprite3D:
	var hit := _wall_at(x, height)
	if hit.is_empty():
		return null
	var sprite := _sprite(tex, frames, lit)
	add_child(sprite)
	# The fronts all face the street (-z). Hit normals can't be trusted:
	# some faces in the Blender meshes are wound inside out. Window frames,
	# sills and signs stand about 10 cm off the collision wall, so the art
	# stands a little further out (it reads as flat from the game camera).
	sprite.global_position = hit.position + Vector3(0, 0, -WALL_STANDOFF)
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite.global_basis = Basis(Vector3.UP, PI)   # its front (+z) towards the street
	return sprite


## An upright picture that turns to the camera, standing on `feet`.
func _billboard(tex: Texture2D, feet: Vector3) -> Sprite3D:
	var sprite := _sprite(tex, 1, true)
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.offset = Vector2(0, tex.get_height() / 2.0)
	sprite.set_meta("upright", true)
	add_child(sprite)
	sprite.global_position = feet
	return sprite


## Lying flat on the ground, just above it.
func _on_ground(tex: Texture2D, frames: int, at: Vector3) -> Sprite3D:
	var sprite := _sprite(tex, frames, true)
	sprite.frame = randi() % frames
	sprite.rotation = Vector3(-PI / 2.0, randi() % 4 * PI / 2.0, 0)
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sprite)
	sprite.global_position = at + Vector3(0, 0.004, 0)
	return sprite


func _sprite(tex: Texture2D, frames: int, lit: bool) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.texture = tex
	sprite.hframes = frames
	sprite.pixel_size = 1.0 / 16.0
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.shaded = lit
	if not lit:
		sprite.set_meta("unlit", true)   # street_setup.gd leaves it glowing
	return sprite
