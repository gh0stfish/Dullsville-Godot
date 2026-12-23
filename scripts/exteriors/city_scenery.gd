extends Node3D
## The city around the playable area, so nothing outside it is blank: the road
## and pavements carry on, side streets cross at both ends, there are low
## buildings, yards and a back lane across the road, and full-size buildings
## further back. Scenery only: Todd can't reach any of it (the scene's
## PlayerWalls stop him).
##
## Laid out in the street's coordinates: x along the road, z across it (0 = the
## middle of the road, 8 = the shop fronts), y 0 = the road.
##
## Kept light for phones: the ground, low buildings and fences are one mesh,
## nothing here casts shadows, and the lamps have no real lights (their pools
## of light are painted onto the ground).
##
## The camera looks from -x and -z, so whatever stands on those sides of Todd
## has to stay low (LOW_BLOCKS), or it would hide him. The full-size buildings
## (TALL_*) are only on the far sides.
##
## Buildings, cars, lamps and paint are the ones from the .glb files in
## assets/environment/street/, so the scenery matches them.

const STREET := preload("res://assets/environment/street/street.glb")
const BUILDINGS := preload("res://assets/environment/street/buildings.glb")
const CARS := preload("res://assets/environment/street/cars.glb")
const TREE := preload("res://scenes/props/street_tree.tscn")

const PAVE_Y := 0.15
## The side streets: the road between these x, a 4 m pavement either side.
const WEST := [-52.0, -44.0]
const EAST := [44.0, 52.0]

## Low buildings on the camera's side: [x0, z0, x1, z1, height, wall paint].
const LOW_BLOCKS := [
	# Across the road.
	[-39.0, -21.0, -29.0, -12.5, 3.2, "WallBrickBrown"], [-26.5, -20.0, -16.5, -12.5, 2.9, "WallStucco"],
	[-5.5, -21.0, 4.5, -12.5, 3.4, "WallBrownstone"], [6.5, -20.0, 14.5, -12.5, 2.9, "WallBrickTan"],
	[23.5, -21.0, 32.5, -12.5, 3.3, "WallBrickRed"], [34.0, -20.0, 39.5, -12.5, 2.8, "WallConcrete"],
	# Behind them, over the back lane.
	[-39.5, -37.0, -25.0, -27.5, 3.8, "WallConcrete"], [-22.0, -37.0, -9.0, -27.5, 4.6, "WallBrickRed"],
	[-6.0, -37.0, 9.0, -27.5, 3.8, "WallBrickBrown"], [12.0, -37.0, 25.0, -27.5, 4.8, "WallBrownstoneDark"],
	[28.0, -37.0, 39.5, -27.5, 3.8, "WallStucco"],
	# Past the side street at the shop's end.
	[-70.0, 8.5, -57.0, 18.0, 3.6, "WallBrickRed"], [-69.0, 21.0, -57.0, 31.0, 3.1, "WallConcrete"],
	[-70.0, 34.0, -57.0, 44.0, 3.8, "WallBrickBrown"], [-69.0, 47.0, -57.0, 57.0, 3.2, "WallStucco"],
	[-70.0, -21.0, -57.0, -9.0, 3.2, "WallBrickTan"], [-70.0, -37.0, -57.0, -24.5, 3.8, "WallBrownstone"],
	# Past the side street at the far end.
	[57.0, -21.0, 69.0, -12.5, 3.2, "WallBrownstone"], [57.0, -37.0, 70.0, -25.0, 4.2, "WallBrickBrown"],
]
## Full-size buildings: [model, x, z of the front's middle, quarter turns, paint].
## No turns = facing the road (-z); one turn = facing the side street (-x).
const TALL := [
	["Building_Laundromat", 56.0, 12.4, 1, Color(0.8, 0.86, 1.0)],
	["Building_WalkUp", 56.0, 21.4, 1, Color(1, 0.94, 0.9)],
	["Building_TownhouseA", 56.0, 28.9, 1, Color(0.9, 1.0, 0.95)],
	["Building_Home", 56.0, 36.9, 1, Color(0.75, 0.8, 0.95)],
	["Building_Laundromat", -40.0, 30.5, 1, Color(0.95, 0.85, 0.85)],
	["Building_WalkUp", -40.0, 39.5, 1, Color(0.8, 0.85, 0.95)],
	["Building_WalkUp", 11.0, 44.0, 0, Color(0.8, 0.8, 0.9)],
	["Building_Laundromat", 20.0, 40.0, 0, Color(0.85, 0.85, 1.0)],
	["Building_WalkUp", 29.0, 42.0, 0, Color(0.75, 0.85, 0.95)],
]
## Parked cars: [model, x, z, quarter turns].
const PARKED := [
	["Parked_saloon_blue_01", -13.4, -10.8, 1], ["Parked_hatchback_red_01", -10.4, -10.8, 1],
	["Parked_van_cream_01", 17.2, -10.9, 1], ["Parked_hatchback_cyan_01", 20.6, -10.8, 1],
	["Parked_saloon_cream_01", -33.0, -22.6, 0], ["Parked_hatchback_cyan_01", -20.0, -22.6, 0],
	["Parked_van_cream_01", -1.0, -22.6, 0], ["Parked_hatchback_red_01", 12.0, -22.6, 0],
	["Parked_saloon_blue_01", 30.0, -22.6, 0],
	["Parked_hatchback_red_01", -50.9, 13.0, 1], ["Parked_saloon_cream_01", -50.9, 20.0, 1],
	["Parked_van_cream_01", -45.1, 16.0, 3], ["Parked_saloon_blue_01", -45.1, 26.5, 3],
	["Parked_hatchback_cyan_01", -50.9, 33.0, 1], ["Parked_saloon_blue_01", -50.9, -13.0, 1],
	["Parked_hatchback_cyan_01", -45.1, -18.0, 3], ["Parked_saloon_cream_01", -61.0, -2.9, 0],
	["Parked_saloon_cream_01", 50.9, 13.0, 1], ["Parked_hatchback_red_01", 50.9, 20.0, 1],
	["Parked_van_cream_01", 45.1, -13.0, 3], ["Parked_saloon_blue_01", 50.9, -19.0, 1],
	["Parked_hatchback_red_01", 60.0, -2.9, 0], ["Parked_saloon_blue_01", 66.5, 2.9, 2],
]
## Streetlights: [x, z, quarter turns, is it on?]. No turns = the arm reaches
## towards -z.
const LAMPS := [
	[-35.0, -4.7, 2, true], [-15.0, -4.7, 2, true], [2.0, -4.7, 2, true], [16.0, -4.7, 2, true], [37.0, -4.7, 2, true],
	[-52.7, 10.0, 3, false], [-43.3, 13.0, 1, true], [-43.3, 31.0, 1, true], [-52.7, 25.0, 3, false],
	[-43.3, -14.0, 1, true], [43.3, -12.0, 1, true], [52.7, 9.5, 3, true], [52.7, 25.0, 3, true],
	[-28.0, -21.6, 0, true], [5.5, -21.6, 0, true], [33.2, -21.6, 0, true],
	[-62.0, 4.7, 0, true], [62.0, 4.7, 0, true],
]
## Trees: [x, z, kind]. In the yards and car parks across the road.
const TREES := [[-15.2, -17.5, 1], [-8.0, -18.0, 2], [15.8, -18.0, 2], [21.8, -17.0, 1],
	[-27.8, -14.0, 0], [5.5, -13.8, 0], [33.2, -14.5, 0], [-54.2, 19.5, 0], [54.2, 17.0, 0], [-43.2, 22.0, 0]]
## Low walls and railings: [x0, z0, x1, z1, paint].
const FENCES := [
	[-16.4, -20.5, -6.0, -20.5, "Wood"], [14.8, -20.0, 23.3, -20.0, "Wood"],
	[-29.0, -12.6, -26.5, -12.6, "IronBlack"], [4.5, -12.6, 6.5, -12.6, "IronBlack"], [32.5, -12.6, 34.0, -12.6, "IronBlack"],
	[-57.2, 18.0, -57.2, 21.0, "Wood"], [-57.2, 31.0, -57.2, 34.0, "IronBlack"],
	[-40.2, 24.2, -40.2, 26.2, "Wood"],
]

@export var tree_tint := Color(0.5, 0.54, 0.66)
## The painted pools of light under the lamps.
@export var lamp_colour := Color(1.0, 0.82, 0.55)
@export var lamp_strength := 0.3
@export var lamp_radius := 5.0

var _stock := {}      # name -> mesh from the .glb files
var _paints := {}     # material name -> material from the .glb files
var _mixed := {}      # [material, tint] -> darkened copy
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 1986   # the same city every time
	for scene in [STREET, BUILDINGS, CARS]:
		var model: Node = scene.instantiate()
		for part in model.get_children():
			if part is MeshInstance3D:
				_stock[String(part.name)] = part.mesh
				for i in part.mesh.get_surface_count():
					var material: Material = part.mesh.surface_get_material(i)
					_paints[material.resource_name.trim_prefix("Dull_")] = material
		model.free()
	var ground := Batch.new()
	_lay_ground(ground)
	for b in LOW_BLOCKS:
		_low_block(ground, b)
	for f in FENCES:
		_fence(ground, f)
	_finish(ground, "Ground")
	for t in TALL:
		_put(t[0], Vector3(t[1], 0, t[2]), t[3], t[4])
	for car in PARKED:
		_put(car[0], Vector3(car[1], 0.0 if _on_road(car[1], car[2]) else PAVE_Y, car[2]), car[3])
	for lamp in LAMPS:
		_put("Streetlight_01", Vector3(lamp[0], PAVE_Y, lamp[1]), lamp[2])
	_paint_lamplight()
	for t in TREES:
		_tree(t)


# ---- the ground ------------------------------------------------------------

func _lay_ground(b: Batch) -> void:
	# The road carries on past both ends, and the side streets cross it.
	for x in [[-76.0, -40.0], [40.0, 76.0]]:
		_flat(b, "Asphalt", x[0], -4.0, x[1], 4.0, 0.0)
	for side in [WEST, EAST]:
		_flat(b, "Asphalt", side[0], 4.0, side[1], 62.0, 0.0)
		_flat(b, "Asphalt", side[0], -40.0, side[1], -4.0, 0.0)
		# Broken white line down the middle of each, and give-way lines at the junction.
		var middle: float = (side[0] + side[1]) / 2.0
		for z in range(-38, 60, 4):
			if absf(z + 1.0) > 7.0:
				_flat(b, "LineWhite", middle - 0.06, z, middle + 0.06, z + 2.0, 0.012)
		for i in 8:
			_flat(b, "LineWhite", side[0] + i + 0.2, 4.2, side[0] + i + 0.8, 4.4, 0.012)
			_flat(b, "LineWhite", side[0] + i + 0.2, -4.4, side[0] + i + 0.8, -4.2, 0.012)
	for x in [-72, -68, -64, -60, -56, 54, 58, 62, 66, 70]:
		_flat(b, "LineWhite", x, -0.06, x + 2.0, 0.06, 0.012)
	# Pavements: round the corners and along the side streets.
	for corner in [[-44.0, -40.0], [-56.0, -52.0], [40.0, 44.0], [52.0, 56.0]]:
		_pave(b, corner[0], 4.0, corner[1], 60.0)
		_pave(b, corner[0], -40.0, corner[1], -4.0)
	for x in [[-76.0, -56.0], [56.0, 76.0]]:
		_pave(b, x[0], 4.0, x[1], 8.0)
		_pave(b, x[0], -8.0, x[1], -4.0)
	# Everything behind the pavements: tarmac yards, car parks and the back lane.
	for x in [[-76.0, -56.0], [-40.0, 40.0], [56.0, 76.0]]:
		_flat(b, "Asphalt", x[0], -40.0, x[1], -8.0, PAVE_Y - 0.004)
	for x in [[-76.0, -56.0], [56.0, 76.0]]:
		_flat(b, "Asphalt", x[0], 8.0, x[1], 60.0, PAVE_Y - 0.004)
	_flat(b, "Asphalt", -40.0, 20.4, 40.0, 60.0, PAVE_Y - 0.02)
	# Parking bays across the road.
	for x in [-15.0, -12.0, -9.0, 15.5, 19.0, 22.5]:
		_flat(b, "LineWhite", x - 0.05, -13.2, x + 0.05, -8.3, PAVE_Y + 0.005)
	# People come and go round these two corners (street_walkers.gd).
	_solid(-44.0, 4.0, -40.0, 38.0)
	_solid(40.0, 4.0, 44.0, 38.0)


## Something to walk on, for people (Todd can't get here).
func _solid(x0: float, z0: float, x1: float, z1: float) -> void:
	var body := StaticBody3D.new()
	body.name = "Corner"
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(x1 - x0, 0.4, z1 - z0)
	body.add_child(shape)
	add_child(body, true)
	body.position = Vector3((x0 + x1) / 2.0, PAVE_Y - 0.2, (z0 + z1) / 2.0)


## Paving slabs with a kerb round the edge, like the Blender pavements.
func _pave(b: Batch, x0: float, z0: float, x1: float, z1: float) -> void:
	b.box("Kerb", Vector3(x0, 0.0, z0), Vector3(x1, PAVE_Y - 0.004, z1))
	_flat(b, "PavementGrout", x0 + 0.18, z0 + 0.18, x1 - 0.18, z1 - 0.18, PAVE_Y - 0.002)
	var row := 0
	var z := z0 + 0.2
	while z < z1 - 0.25:
		var x := x0 + 0.2 - (0.45 if row % 2 else 0.0)
		while x < x1 - 0.25:
			_flat(b, "PavementSlabNew" if _rng.randf() < 0.03 else "PavementSlab", maxf(x, x0 + 0.2), z,
					minf(x + 0.86, x1 - 0.2), minf(z + 0.56, z1 - 0.2), PAVE_Y)
			x += 0.9
		z += 0.6
		row += 1


func _flat(b: Batch, paint_name: String, x0: float, z0: float, x1: float, z1: float, y: float) -> void:
	b.top(paint_name, Vector3(x0, y, z0), Vector3(x1, y, z1))


func _on_road(x: float, z: float) -> bool:
	return absf(z) < 4.0 or (x > WEST[0] and x < WEST[1]) or (x > EAST[0] and x < EAST[1])


# ---- buildings and street furniture ----------------------------------------

## A flat-roofed one-storey building seen from behind and above: windows and a
## back door on the two sides that face the camera, clutter on the roof.
func _low_block(b: Batch, data: Array) -> void:
	var from := Vector3(data[0], 0.0, data[1])
	var to := Vector3(data[2], data[4], data[3])
	var wall: String = data[5]
	b.box(wall, from, to)
	# Roof, sunk behind a parapet with a coping stone.
	var up: float = to.y
	var t := 0.3
	for edge in [[from.x, from.z, to.x, from.z + t], [from.x, to.z - t, to.x, to.z],
			[from.x, from.z, from.x + t, to.z], [to.x - t, from.z, to.x, to.z]]:
		b.box(wall, Vector3(edge[0], up, edge[1]), Vector3(edge[2], up + 0.4, edge[3]))
		b.box("TrimGrey", Vector3(edge[0], up + 0.4, edge[1]), Vector3(edge[2], up + 0.5, edge[3]))
	b.top("RoofFelt", Vector3(from.x + t, up + 0.01, from.z + t), Vector3(to.x - t, up + 0.01, to.z - t))
	_roof_clutter(b, from, to, wall)

	# Back wall (-z): a door, then windows.
	var x := from.x + 0.9
	var door_at := _rng.randi_range(0, 2)
	var i := 0
	while x + 1.3 < to.x - 0.3:
		if i == door_at:
			b.box("TrimSlate", Vector3(x - 0.1, 0, from.z - 0.06), Vector3(x + 1.1, 2.3, from.z))
			b.box(["PaintNavy", "PaintTeal", "WoodDark"][_rng.randi() % 3],
					Vector3(x, 0, from.z - 0.1), Vector3(x + 1.0, 2.15, from.z))
			b.box("Bulb", Vector3(x + 0.38, 2.45, from.z - 0.22), Vector3(x + 0.62, 2.6, from.z))
		else:
			_window(b, Vector3(x, 0.95, from.z), Vector3(1.2, 1.2, 0))
		x += _rng.randf_range(1.9, 2.8)
		i += 1
	# Side wall (-x).
	var z := from.z + 1.2
	while z + 1.2 < to.z - 0.5:
		_window(b, Vector3(from.x, 0.95, z), Vector3(0, 1.2, 1.2))
		z += _rng.randf_range(2.4, 3.6)
	# Drainpipe down the corner.
	b.box("IronBlack", Vector3(to.x - 0.45, 0, from.z - 0.12), Vector3(to.x - 0.33, up + 0.3, from.z))


## A window on a wall that faces -z (size.x wide) or -x (size.z wide).
func _window(b: Batch, corner: Vector3, size: Vector3) -> void:
	var out := Vector3(0, 0, -0.05) if size.x > 0.0 else Vector3(-0.05, 0, 0)
	var frame := Vector3(0.1, 0.1, 0.0) if size.x > 0.0 else Vector3(0.0, 0.1, 0.1)
	b.box("TrimCream", corner - frame + out, corner + size + frame)
	var roll := _rng.randf()
	var glass := "WindowLitWarm" if roll < 0.28 else ("WindowLit" if roll < 0.4 else "GlassDark")
	b.box(glass, corner + out * 1.6, corner + size)
	var sill := corner - frame * 1.6 + out * 3.0
	b.box("TrimGrey", Vector3(sill.x, corner.y - 0.18, sill.z), Vector3(corner.x + size.x + frame.x * 1.6, corner.y - 0.08, corner.z + size.z + frame.z * 1.6))


func _roof_clutter(b: Batch, from: Vector3, to: Vector3, wall: String) -> void:
	var up := to.y
	var kinds := ["fan", "skylight", "chimney", "hatch", "fan", "pipe", "skylight"]
	var count := maxi(3, int((to.x - from.x) * (to.z - from.z) / 22.0))
	var columns := maxi(1, int((to.x - from.x) / 3.4))
	for n in count:
		var x := from.x + 1.1 + (n % columns + _rng.randf_range(0.1, 0.4)) * (to.x - from.x - 2.0) / columns
		var z := from.z + 1.0 + (float(n / columns) + _rng.randf_range(0.0, 0.4)) * 3.0
		if z > to.z - 2.0:
			break
		match kinds[_rng.randi() % kinds.size()]:
			"fan":
				b.box("SteelSilver", Vector3(x, up, z), Vector3(x + 1.2, up + 0.85, z + 1.0))
				b.box("IronBlack", Vector3(x + 0.2, up + 0.85, z + 0.15), Vector3(x + 0.95, up + 0.9, z + 0.85))
			"skylight":
				b.box("TrimGreyDark", Vector3(x, up, z), Vector3(x + 1.7, up + 0.25, z + 1.2))
				b.top("WindowLitWarm" if _rng.randf() < 0.45 else "GlassDark",
						Vector3(x + 0.12, up + 0.26, z + 0.12), Vector3(x + 1.58, up + 0.26, z + 1.08))
			"chimney":
				b.box(wall, Vector3(x, up, z), Vector3(x + 0.9, up + 1.3, z + 0.6))
				b.box("TrimGrey", Vector3(x - 0.08, up + 1.3, z - 0.08), Vector3(x + 0.98, up + 1.42, z + 0.68))
			"hatch":
				b.box("TrimGreyDark", Vector3(x, up, z), Vector3(x + 0.9, up + 0.45, z + 0.9))
			"pipe":
				b.box("SteelSilver", Vector3(x, up, z), Vector3(x + 0.25, up + 1.1, z + 0.25))
				b.box("SteelSilver", Vector3(x - 0.1, up + 1.1, z - 0.1), Vector3(x + 0.35, up + 1.2, z + 0.35))


func _fence(b: Batch, f: Array) -> void:
	var from := Vector3(f[0], PAVE_Y, f[1])
	var to := Vector3(f[2], PAVE_Y, f[3])
	var along := (to - from).normalized()
	var thick := Vector3(along.z, 0, along.x).abs() * 0.05
	var solid: bool = f[4] == "Wood"
	for y in ([0.1] if solid else [0.2, 0.95]):
		b.box(f[4], from - thick + Vector3.UP * y, to + thick + Vector3.UP * (1.25 if solid else y + 0.08))
	var at := 0.0
	while at <= from.distance_to(to):
		var p := from + along * at
		b.box(f[4], p - thick * 1.6 - along.abs() * 0.05, p + thick * 1.6 + along.abs() * 0.05 + Vector3.UP * (1.4 if solid else 1.1))
		at += 1.5 if solid else 0.5


## A soft warm pool on the ground under each lit lamp: one see-through mesh for
## all of them, instead of a real light each.
func _paint_lamplight() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box: AABB = _stock["Streetlight_01"].get_aabb()
	for lamp in LAMPS:
		if not lamp[3]:
			continue
		var reach := Vector3(0, 0, box.position.z * 0.85).rotated(Vector3.UP, lamp[2] * PI / 2.0)
		var at := Vector3(lamp[0], PAVE_Y + 0.02, lamp[1]) + reach
		for corner in [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]]:
			st.set_uv(Vector2(corner[0] + 1, corner[1] + 1) / 2.0)
			st.add_vertex(at + Vector3(corner[0], 0, corner[1]) * lamp_radius)
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	fade.colors = PackedColorArray([Color.WHITE, Color(0.55, 0.55, 0.55), Color(0.14, 0.14, 0.14), Color.BLACK])
	var disc := GradientTexture2D.new()
	disc.gradient = fade
	disc.width = 64
	disc.height = 64
	disc.fill = GradientTexture2D.FILL_RADIAL
	disc.fill_from = Vector2(0.5, 0.5)
	disc.fill_to = Vector2(1.0, 0.5)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	paint.albedo_texture = disc
	paint.albedo_color = lamp_colour * lamp_strength
	st.set_material(paint)
	var pools := MeshInstance3D.new()
	pools.name = "Lamplight"
	pools.mesh = st.commit()
	pools.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pools)


func _tree(data: Array) -> void:
	var tree: Node3D = TREE.instantiate()
	tree.kind = data[2]
	tree.flip = _rng.randf() < 0.5
	tree.pit = 2   # no pit tile
	add_child(tree)
	tree.position = Vector3(data[0], PAVE_Y, data[1])
	tree.get_node("Sprite").modulate = tree_tint


# ---- meshes and paint ------------------------------------------------------

## Puts down one of the .glb models (its mesh is shared), tinted.
func _put(model: String, at: Vector3, turns := 0, tint := Color.WHITE) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = model
	piece.mesh = _stock[model]
	_dress(piece, tint)
	add_child(piece, true)
	piece.position = at
	piece.rotation.y = turns * PI / 2.0
	return piece


func _finish(b: Batch, label: String) -> void:
	var piece := MeshInstance3D.new()
	piece.name = label
	piece.mesh = b.commit(_paints)
	_dress(piece, Color.WHITE)
	add_child(piece, true)


func _dress(piece: MeshInstance3D, tint: Color) -> void:
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if tint == Color.WHITE:
		return
	for i in piece.mesh.get_surface_count():
		piece.set_surface_override_material(i, _mix(piece.mesh.surface_get_material(i), tint))


func _mix(source: BaseMaterial3D, tint: Color) -> Material:
	var key := [source, tint]
	if not _mixed.has(key):
		var copy: BaseMaterial3D = source.duplicate()
		copy.albedo_color = source.albedo_color * tint
		_mixed[key] = copy
	return _mixed[key]


## Collects boxes and flat pieces into one mesh, a surface per paint.
class Batch:
	var _tools := {}   # paint name -> SurfaceTool

	func _tool(paint_name: String) -> SurfaceTool:
		if not _tools.has(paint_name):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			_tools[paint_name] = st
		return _tools[paint_name]

	func _quad(st: SurfaceTool, normal: Vector3, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
		st.set_normal(normal)
		for p in [a, b, c, a, c, d]:
			st.add_vertex(p)

	## An upward-facing rectangle at from.y.
	func top(paint_name: String, from: Vector3, to: Vector3) -> void:
		var y := from.y
		_quad(_tool(paint_name), Vector3.UP, Vector3(from.x, y, from.z), Vector3(to.x, y, from.z),
				Vector3(to.x, y, to.z), Vector3(from.x, y, to.z))

	## A box between two corners (no underside).
	func box(paint_name: String, from: Vector3, to: Vector3) -> void:
		var a := from.min(to)
		var b := from.max(to)
		var st := _tool(paint_name)
		top(paint_name, Vector3(a.x, b.y, a.z), b)
		_quad(st, Vector3.FORWARD, Vector3(b.x, a.y, a.z), Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z), Vector3(a.x, a.y, a.z))
		_quad(st, Vector3.BACK, Vector3(a.x, a.y, b.z), Vector3(a.x, b.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, a.y, b.z))
		_quad(st, Vector3.LEFT, Vector3(a.x, a.y, a.z), Vector3(a.x, b.y, a.z), Vector3(a.x, b.y, b.z), Vector3(a.x, a.y, b.z))
		_quad(st, Vector3.RIGHT, Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, a.z), Vector3(b.x, a.y, a.z))

	func commit(paints: Dictionary) -> ArrayMesh:
		var mesh := ArrayMesh.new()
		for paint_name in _tools:
			var st: SurfaceTool = _tools[paint_name]
			st.index()
			st.set_material(paints[paint_name])
			st.commit(mesh)
		return mesh
