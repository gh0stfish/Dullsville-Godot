extends CanvasLayer
## The dream in Chapter 1, mission 2: one drawing (tools/dream_picture.gd), and
## hardly anything in it moves. The light over her face breathes, the two of them
## sway by a pixel, and dust goes up through it. It's in the game's low-res
## picture, at its size, with the middle of the drawing in the middle of it.

const DIR := "res://assets/story/dream/"
const SIZE := Vector2(640, 360)
const HER_FACE := Vector2(317, 121)
const MOTES := 34
const MOTE := Color(0.97, 0.93, 0.82)

var _drawing: Node2D
var _them: Sprite2D
var _glare: Sprite2D
var _dust: Node2D
var _motes: Array[Dictionary] = []
var _time := 0.0


func _ready() -> void:
	layer = 2
	_drawing = Node2D.new()
	add_child(_drawing)
	_picture("light")
	_them = _picture("figures")
	_glare = _picture("glare")
	_glare.centered = true
	_glare.position = HER_FACE
	_dust = Node2D.new()
	_dust.draw.connect(_draw_dust)
	_drawing.add_child(_dust)
	for i in MOTES:
		_motes.append({"at": Vector2(randf_range(110, 530), randf_range(50, 310)),
			"up": randf_range(2.0, 6.0), "phase": randf() * TAU})
	get_viewport().size_changed.connect(_centre)
	_centre()


func _picture(file: String) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = load(DIR + file + ".png")
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = false
	_drawing.add_child(sprite)
	return sprite


## (Bigger only for a window wider than the drawing is.)
func _centre() -> void:
	var view := get_viewport().get_visible_rect().size
	var s := maxf(1.0, maxf(view.x / SIZE.x, view.y / SIZE.y))
	_drawing.scale = Vector2(s, s)
	_drawing.position = ((view - SIZE * s) / 2.0).floor()


func _process(delta: float) -> void:
	_time += delta
	_them.position.y = roundf(sin(_time * 1.4) * 0.8)
	_glare.modulate.a = 0.9 + 0.1 * sin(_time * 1.2)
	_glare.scale = Vector2.ONE * (1.08 + 0.08 * sin(_time * 1.2))
	for mote in _motes:
		mote.at.y -= mote.up * delta
		if mote.at.y < 40.0:
			mote.at.y = 310.0
	_dust.queue_redraw()


func _draw_dust() -> void:
	for mote in _motes:
		var at: Vector2 = mote.at + Vector2(sin(_time * 0.7 + mote.phase) * 3.0, 0.0)
		_dust.draw_rect(Rect2(at.floor(), Vector2.ONE), Color(MOTE, 0.3 + 0.3 * sin(_time * 1.4 + mote.phase)))
