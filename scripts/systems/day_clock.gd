extends Node
## The time of day: a clock that runs through the six times in
## data/day/times_of_day.json (morning, midday, evening, dusk, night,
## first_light), and a sun that moves with it, so every shadow turns and
## changes length. How long each time lasts and what it looks like is all in
## that file.
##
## How a level uses it: add a Node with this script below the level's models
## (and below street_setup.gd's node, if it has one), and set `sun`, `world`
## and `town` in the Inspector.
##
##   time_of_day              "morning", "midday"...
##   time_changed(time)       comes when a new time begins
##   hold("dusk")             a mission keeps it dusk until release()
##   release()                the day goes on from there
##   skip_to("morning")       sleeping: on to the next morning, at once. The
##                            level fades the picture out and in around it.
##                            Does nothing (and says false) while a mission holds.
##   nights_passed            how many nights are over. Never shown to the player.
##   to_save(), from_save()   everything above as a small dictionary. A level
##                            also uses these to carry the time on from the last
##                            level: it isn't kept anywhere else.
##   running = false          stops the clock; the light stays as it is
##   jump_to("dusk")          the middle of that time, at once. For testing: it
##                            counts no nights.
##
## Indoors: leave `sun`, `world` and `town` empty. Time goes on, nothing is lit.
##
## The clock waits by itself while Todd can't walk: when someone talks, in the
## pause menu, or looking closely at something. Anything else that stops him
## (a map) only has to set the player's `controls_enabled`, or pause the game.
##
## The colours are at their purest in the middle of each time and blend across
## the change to the next. The sun rises where first light turns to morning, and
## sets where evening turns to dusk: its shadows fade out before that, and at
## dusk and first light there are none. One light does for both sun and moon. It
## changes places at the start and end of the night, while it gives no light.
##
## The finish is the trailer's: clear colours, a brightness for each time, and a
## soft glow round windows and lamps.
##
## Street lamps click on one after the other as dusk begins, and off as the
## morning does. They're found by name under `town` (LAMPS): a post that has a
## light already keeps it, the others get one. None of them casts a shadow.

signal time_changed(time: String)

const TIMES := "res://data/day/times_of_day.json"
## The light never comes in flatter than this (degrees).
const LOWEST := 6.0
## The sun's shadows start to fade at the first height, and are gone at the second.
const SHADOW_FADE := [17.0, 8.0]
## How far the moon turns, in degrees a second.
const MOON_TURN := 0.1
## The sun moves in small steps: each time the tip of a shadow has this far to
## go, in metres for every metre of height. That is a pixel or two for a lamp
## post, every second or three. Moving it every frame made the edges of all
## shadows boil: each turn of the light draws them a little differently.
const SUN_STEP := 0.02
## Held, a time goes on until this much of it is over, then stands still: later
## than this the next one starts to show.
const HOLD_AT := 0.65
## After skipping ahead, this much of the new time is over already: it looks like
## itself, and most of it is still to come.
const SKIP_LANDS := 0.25
## Lamp posts by the start of their name: the light's place out along the arm,
## its height, its strength.
const LAMPS := {"Streetlight": [1.3, 5.3, 2.6], "LampPost": [0.0, 2.9, 1.8]}
## Lamps shine this much stronger than the level made them: warm pools of light,
## as in the trailer.
const LAMP_POWER := 2.2
## The rings of light round a lamp's bulb, as in the trailer: how wide (metres),
## and how strong each is, from the outside in.
const HALO_WIDE := 2.6
const HALO_RINGS := [0.05, 0.04, 0.09]
## How long the lamps take to all come on, and each one to warm up (seconds).
const LAMPS_SPREAD := 14.0
const LAMP_WARMS := 1.5
## The glow's rings, by level (each twice as wide as the last): how strong.
const GLOW := {1: 1.0, 2: 0.8, 3: 0.4}
## Shown only if the camera ever finds a hole: dark forest, never blue.
const BEHIND := Color("26332f")

@export var sun: DirectionalLight3D
@export var world: WorldEnvironment
## The node that holds the level's models: their windows and lamps are lit by
## the time of day.
@export var town: Node
@export_enum("morning", "midday", "evening", "dusk", "night", "first_light") var start := "morning"
## The same as `distance` in follow_camera.gd. Sets how thick the haze looks,
## and how far off shadows are drawn.
@export var camera_distance := 60.0

## Off: the clock stands still, whatever Todd is doing.
var running := true
## 1 = 30 minutes a day. For testing.
var speed := 1.0
## The time it is now.
var time_of_day := ""
## A mission is holding the time.
var held := false
## A night is over when first light begins.
var nights_passed := 0
## How much of the street lamps' light is on, 0 to 1.
var lamps := 0.0

var _names: Array[String] = []
var _saved := {}                 # from_save() came before the level was ready
var _setups: Array[Dictionary] = []
var _starts: Array[float] = []   # when each time begins (seconds into the day)
var _day := 0.0                  # how long the day is
var _at := 0.0                   # seconds into the day
var _shown := -1.0               # the moment the colours were last set for
var _tip := Vector2(INF, INF)    # where the shadow of a 1 m stick ends, for SUN_STEP
var _glowing := {}               # material: its own strength
var _lamp_paint := {}            # the lamps' own bulbs, the same way
var _lights: Array[Dictionary] = []
var _far_halos: Array[Sprite3D] = []

static var _halo_picture: ImageTexture   # the same for every lamp


func _ready() -> void:
	_read_times()
	if world:
		_prepare_light()
	if town:
		_find_lights()
	jump_to(start)
	if not _saved.is_empty():
		from_save(_saved)


func _prepare_light() -> void:
	# Its own copy, so nothing else that uses this environment changes with it.
	world.environment = world.environment.duplicate()
	var e := world.environment
	e.background_mode = Environment.BG_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.fog_sun_scatter = 0.0
	# Colours as they are painted: the softer curves grey them.
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	# Close round what shines, so it doesn't veil people standing in front.
	e.glow_enabled = true
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	e.glow_bloom = 0.0
	e.glow_strength = 1.0
	for i in 7:
		e.set_glow_level(i, GLOW.get(i, 0.0))
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = camera_distance * 1.45
	sun.directional_shadow_fade_start = 1.0
	# The usual settings leave thin shadows out, and a gap between things and
	# theirs. Softer edges boil less, harder ones show a person's outline better.
	sun.shadow_normal_bias = 1.0
	sun.shadow_bias = 0.1
	sun.shadow_blur = 0.8


## Models share their materials with every other level, so they go back to how
## they were.
func _exit_tree() -> void:
	for paints: Dictionary in [_glowing, _lamp_paint]:
		for mat: BaseMaterial3D in paints:
			mat.emission_energy_multiplier = paints[mat]


func _process(delta: float) -> void:
	if not running or not _can_walk():
		return
	var seconds := delta * speed
	if held:
		var i := _index(_at)
		seconds = minf(seconds, _starts[i] + _length(i) * HOLD_AT - _at)
	if seconds > 0.0:
		_go_on(seconds)


## Can Todd walk about just now? (A paused game stops this node anyway.)
func _can_walk() -> bool:
	var player := get_tree().get_first_node_in_group("player")
	if player and player.get("controls_enabled") == false:
		return false
	var ui := get_tree().get_first_node_in_group("story_ui")
	return ui == null or ui.get("busy") != true


# ---- for missions, the bed and the save -----------------------------------------

## Keeps it this time of day until release(). If it's another time now, it goes
## on to that one at once.
func hold(time: String) -> void:
	if time not in _names:
		push_warning("No such time of day: %s" % time)
		return
	if time != time_of_day:
		_go_on(_until(time))
	held = true


func release() -> void:
	held = false


## On to the next time of that name; the one after this if it's that time now.
func skip_to(time: String) -> bool:
	if held:
		return false
	if time not in _names:
		push_warning("No such time of day: %s" % time)
		return false
	_go_on(_until(time))
	return true


func to_save() -> Dictionary:
	if _names.is_empty():
		return _saved   # not ready yet
	var i := _index(_at)
	return {"time": _names[i], "through": (_at - _starts[i]) / _length(i), "nights": nights_passed, "held": held}


func from_save(data: Dictionary) -> void:
	if _names.is_empty():
		_saved = data
		return
	var i := _names.find(data.get("time", ""))
	if i < 0:
		push_warning("The save has no time of day that's known: keeping %s." % time_of_day)
		return
	nights_passed = int(data.get("nights", 0))
	held = bool(data.get("held", false))
	_shown = -1.0
	_move_to(_starts[i] + _length(i) * clampf(float(data.get("through", 0.5)), 0.0, 0.999))


## Seconds until shortly after that time next begins.
func _until(time: String) -> float:
	var i := _names.find(time)
	var wait := fposmod(_starts[i] + _length(i) * SKIP_LANDS - _at, _day)
	# (Early in that very time, this would only be a few seconds on.)
	return wait + _day if time == time_of_day and wait < _length(i) else wait


## Time passing, and the nights with it.
func _go_on(seconds: float) -> void:
	var to_first_light := _day - fposmod(_at - _starts[_names.find("first_light")], _day)
	if seconds >= to_first_light:
		nights_passed += 1 + int((seconds - to_first_light) / _day)
	if seconds > 1.0:
		_shown = -1.0
	_move_to(_at + seconds)


## The middle of a time, where it looks most like itself.
func jump_to(time: String) -> void:
	var i := _names.find(time)
	if i < 0:
		push_warning("No such time of day: %s" % time)
		return
	_shown = -1.0
	_move_to(_middle(i))


func _move_to(at: float) -> void:
	_at = fposmod(at, _day)
	if world:
		_show()
	var now := _names[_index(_at)]
	if now != time_of_day:
		time_of_day = now
		time_changed.emit(now)


# ---- what the light is like at a moment --------------------------------------

func _show() -> void:
	# The colours change so slowly that ten times a second is plenty.
	if _shown >= 0.0 and absf(_at - _shown) < 0.1:
		return
	_shown = _at
	var i := _index(_at)
	var through := (_at - _starts[i]) / _length(i)   # 0 to 1 in this time
	# The two times it's between, and how far: halfway where one turns to the next.
	var a := i if through >= 0.5 else _before(i)
	var b := _after(a)
	var between := through - 0.5 if through >= 0.5 else through + 0.5
	var blend := smoothstep(0.15, 0.85, between)
	var from := _setups[a]
	var to := _setups[b]

	# The sun is down by the time evening turns to dusk, and first starts to
	# shine as the morning begins.
	var sun_blend := blend
	if _names[b] == "dusk":
		sun_blend = smoothstep(0.1, 0.5, between)
	elif _names[a] == "first_light":
		sun_blend = smoothstep(0.5, 0.9, between)
	var power: float = lerpf(from.sun_power, to.sun_power, sun_blend)
	match _names[i]:
		"dusk": power *= 1.0 - smoothstep(0.6, 1.0, through)
		"night": power *= smoothstep(0.0, 0.25, through) * (1.0 - smoothstep(0.75, 1.0, through))
		"first_light": power *= smoothstep(0.0, 0.4, through)

	var place := _sun_place(i, through)
	var shadow := 1.0 if _names[i] == "night" else smoothstep(SHADOW_FADE[1], SHADOW_FADE[0], place.y)
	sun.light_color = from.sun.lerp(to.sun, sun_blend)
	sun.light_energy = power
	sun.shadow_opacity = shadow
	sun.shadow_enabled = shadow > 0.01 and power > 0.002
	_place_sun(place)

	var e := world.environment
	var ambient: Color = from.ambient.lerp(to.ambient, blend)
	e.background_color = BEHIND * ambient
	e.ambient_light_color = ambient
	e.ambient_light_energy = lerpf(from.ambient_power, to.ambient_power, blend)
	var haze := lerpf(from.haze, to.haze, blend)
	e.fog_enabled = haze > 0.0
	e.fog_light_color = from.sky.lerp(to.sky, blend)
	e.fog_density = -log(1.0 - haze) / camera_distance
	e.tonemap_exposure = lerpf(from.gain, to.gain, blend)
	e.glow_hdr_threshold = lerpf(from.shine_over, to.shine_over, blend)
	e.glow_intensity = lerpf(from.shine, to.shine, blend)
	var glow := lerpf(from.glow, to.glow, blend)
	for mat: BaseMaterial3D in _glowing:
		mat.emission_energy_multiplier = _glowing[mat] * glow
	_light_lamps(lerpf(from.lamps, to.lamps, blend))


## Where the sun (at night the moon) is: x = the way round, y = how high.
func _sun_place(i: int, through: float) -> Vector2:
	if _names[i] == "night":
		var gone := (through - 0.5) * _length(i)
		return Vector2(_setups[i].sun_from + gone * MOON_TURN, _setups[i].sun_height)
	var first := _names.find("first_light")
	# Seconds since first light began, so the sun's day is one piece.
	var at := fposmod(_at - _starts[first], _day)
	var when: Array[float] = []
	var around: Array[float] = []
	var height: Array[float] = []
	for time: String in ["first_light", "morning", "midday", "evening", "dusk"]:
		var k := _names.find(time)
		when.append(fposmod(_middle(k) - _starts[first], _day))
		around.append(_setups[k].sun_from)
		height.append(_setups[k].sun_height)
	return Vector2(_curve(when, around, at), _curve(when, height, at))


## A smooth line through the points that never swings past them.
static func _curve(xs: Array[float], ys: Array[float], x: float) -> float:
	var last := xs.size() - 1
	var slopes: Array[float] = []
	for k in last:
		slopes.append((ys[k + 1] - ys[k]) / (xs[k + 1] - xs[k]))
	var leans: Array[float] = [slopes[0]]
	for k in range(1, last):
		var p := slopes[k - 1]
		var q := slopes[k]
		leans.append(0.0 if p * q <= 0.0 else 2.0 * p * q / (p + q))
	leans.append(slopes[-1])
	if x <= xs[0]:
		return ys[0] + leans[0] * (x - xs[0])
	if x >= xs[last]:
		return ys[last] + leans[last] * (x - xs[last])
	var k := 0
	while x > xs[k + 1]:
		k += 1
	var wide := xs[k + 1] - xs[k]
	var t := (x - xs[k]) / wide
	return ys[k] * (1.0 + 2.0 * t) * (1.0 - t) * (1.0 - t) + leans[k] * wide * t * (1.0 - t) * (1.0 - t) \
			+ ys[k + 1] * t * t * (3.0 - 2.0 * t) + leans[k + 1] * wide * t * t * (t - 1.0)


## In the levels north is +z and east is -x.
func _place_sun(place: Vector2) -> void:
	place.y = maxf(place.y, LOWEST)
	var a := deg_to_rad(place.x)
	var h := deg_to_rad(place.y)
	var tip := Vector2.from_angle(a) / tan(h)
	if tip.distance_to(_tip) < SUN_STEP:
		return
	_tip = tip
	sun.global_basis = Basis.looking_at(-Vector3(-sin(a) * cos(h), sin(h), cos(a) * cos(h)))


# ---- windows and street lamps --------------------------------------------------

func _find_lights() -> void:
	for mesh: MeshInstance3D in town.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		var post := ""
		for kind: String in LAMPS:
			if mesh.name.begins_with(kind):
				post = kind
		for i in mesh.mesh.get_surface_count():
			var mat := mesh.get_active_material(i) as BaseMaterial3D
			# (The town's cars switch their own lights.)
			if mat and mat.emission_enabled and "Vehicle_" not in mat.resource_name:
				var paints := _lamp_paint if post != "" else _glowing
				paints[mat] = mat.emission_energy_multiplier
		# (Posts far off in the scenery, with shadows switched off, get no real light.)
		if post != "" and mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			_add_light(mesh, LAMPS[post])
		elif post != "":
			_far_halos.append(_add_halo(mesh, Vector3(0.0, LAMPS[post][1], -LAMPS[post][0])))


func _add_light(post: Node3D, about: Array) -> void:
	var light: OmniLight3D = null
	for child in post.get_children():
		if child is OmniLight3D:
			light = child
	if light == null:
		light = OmniLight3D.new()
		light.position = Vector3(0.0, about[1], -about[0])
		light.light_color = Color(1.0, 0.8, 0.5)
		light.light_energy = about[2]
		light.omni_range = 9.0
		light.omni_attenuation = 1.2
		light.light_specular = 0.0
		light.distance_fade_enabled = true
		light.distance_fade_begin = camera_distance * 2.0
		light.distance_fade_length = 10.0
		post.add_child(light)
	light.shadow_enabled = false
	# On the light, so it goes out with it when a story flickers one.
	var halo := _add_halo(light, Vector3.ZERO)
	# Each has its own moment to come on, always the same one.
	var wait := fposmod(_lights.size() * 0.618, 1.0) * LAMPS_SPREAD
	_lights.append({"light": light, "full": light.light_energy * LAMP_POWER, "wait": wait, "halo": halo, "on": light.visible})


func _add_halo(to: Node3D, at: Vector3) -> Sprite3D:
	var halo := Sprite3D.new()
	halo.name = "Halo"
	halo.texture = _picture_of_halo()
	halo.pixel_size = 1.0 / 16.0
	halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	halo.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.set_meta("unlit", true)   # nothing for street_setup.gd to light
	halo.position = at
	to.add_child(halo)
	return halo


## Flat rings, lighter towards the middle.
static func _picture_of_halo() -> ImageTexture:
	if _halo_picture == null:
		var size := int(HALO_WIDE * 16.0)
		var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
		for y in size:
			for x in size:
				var out := (Vector2(x, y) + Vector2(0.5, 0.5)).distance_to(Vector2(size, size) / 2.0) / (size / 2.0)
				var light := 0.0
				for ring in HALO_RINGS.size():
					if out < 1.0 - float(ring) / HALO_RINGS.size():
						light += HALO_RINGS[ring]
				image.set_pixel(x, y, Color(1.0, 0.87, 0.62, light))
		_halo_picture = ImageTexture.create_from_image(image)
	return _halo_picture


func _light_lamps(strength: float) -> void:
	var since_dusk := fposmod(_at - _starts[_names.find("dusk")], _day)
	var dark := fposmod(_starts[_names.find("morning")] - _starts[_names.find("dusk")], _day)
	var all := 0.0
	for lamp in _lights:
		var warm := clampf((since_dusk - lamp.wait) / LAMP_WARMS, 0.0, 1.0) \
				* (1.0 - clampf((since_dusk - dark - lamp.wait) / LAMP_WARMS, 0.0, 1.0))
		all += warm
		lamp.light.light_energy = lamp.full * strength * warm
		lamp.halo.modulate.a = warm * strength
		# Only when it changes, so a story can still flicker one.
		if lamp.on != (warm > 0.0):
			lamp.on = warm > 0.0
			lamp.light.visible = lamp.on
	all = all / _lights.size() if not _lights.is_empty() else clampf(since_dusk, 0.0, 1.0) * float(since_dusk < dark)
	lamps = strength * all
	for halo in _far_halos:
		halo.visible = lamps > 0.0
		halo.modulate.a = lamps
	for mat: BaseMaterial3D in _lamp_paint:
		mat.emission_energy_multiplier = _lamp_paint[mat] * all


# ---- the times -------------------------------------------------------------------

func _read_times() -> void:
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TIMES))
	for time: String in file:
		if time.begins_with("_"):
			continue
		var setup: Dictionary = file[time]
		for colour: String in ["sun", "ambient", "sky"]:
			setup[colour] = Color(setup[colour])
		_names.append(time)
		_setups.append(setup)
		_starts.append(_day)
		_day += setup.seconds


func _length(i: int) -> float:
	return _setups[i].seconds


func _middle(i: int) -> float:
	return _starts[i] + _length(i) / 2.0


func _index(at: float) -> int:
	var i := _names.size() - 1
	while i > 0 and at < _starts[i]:
		i -= 1
	return i


func _before(i: int) -> int:
	return posmod(i - 1, _names.size())


func _after(i: int) -> int:
	return posmod(i + 1, _names.size())
