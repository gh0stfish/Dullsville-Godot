extends Node
## Between the prologue and Chapter 1: the Chapter 1 trailer, then the train. The
## screen is black when this opens and black when it ends.
##
## Any button brings up a note saying how to skip; pressing again skips. Esc
## pauses, once the prologue has brought the pause menu.

const TRAIN := "res://scenes/interiors/train.tscn"
const TRAILER := preload("res://assets/video/chapter_1_trailer.ogv")
const UI := preload("res://scripts/ui/story_ui.gd")
const Sound := preload("res://scripts/systems/sound.gd")
const Keys := preload("res://scripts/ui/key_names.gd")
const PaperLabel := preload("res://scripts/ui/paper_label.gd")
const NOTE_SECONDS := 3.0
const FADE := 0.8

var _screen: CanvasLayer
var _picture: VideoStreamPlayer
var _black: ColorRect
var _corner: Control   # holds the note, in 1x pixels
var _note: PaperLabel
var _note_left := 0.0
var _ending := false


func _ready() -> void:
	Sound.music("", 0.0)   # (which also makes sure there's a music volume to follow)
	Sound.ambience("", 0.0)
	_build()
	# The window's own presses: taps and clicks don't get into the low-res picture.
	get_tree().root.window_input.connect(_on_press)
	get_tree().root.size_changed.connect(_layout)
	_picture.finished.connect(_go_on)
	await _picture.ready
	_picture.play()
	if not _picture.is_playing():
		_go_on()   # never leave the player looking at nothing


func _exit_tree() -> void:
	if is_instance_valid(_screen):
		_screen.queue_free()


func _process(delta: float) -> void:
	if _ending:
		return
	_note_left -= delta
	_note.visible = _note_left > 0.0


func _on_press(event: InputEvent) -> void:
	var button := event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton
	if not button or not event.is_pressed() or event.is_echo() or _ending or get_tree().paused:
		return
	if event.is_action("pause") and get_tree().get_first_node_in_group("pause_menu"):
		return   # Esc pauses it, as it does everywhere
	if _note_left > 0.0:
		_go_on()
		return
	var press := "TAP" if event.device == InputEvent.DEVICE_ID_EMULATION else Keys.of("interact").to_upper()
	_note.write([[press, "skip"]])
	_note_left = NOTE_SECONDS
	_layout()


## To the train, through black.
func _go_on() -> void:
	if _ending:
		return
	_ending = true
	_note.visible = false
	var out := create_tween().set_parallel()
	out.tween_property(_black, "color:a", 1.0, FADE)
	out.tween_property(_picture, "volume_db", -60.0, FADE)
	await out.finished
	_picture.stop()
	var game := get_tree().get_first_node_in_group("game")
	if game:
		game.change_level(load(TRAIN))
	else:
		get_tree().change_scene_to_file(TRAIN)


## In the window itself, not the game's low-res picture. The trailer is already
## pixel art, so it's never smoothed.
func _build() -> void:
	_screen = CanvasLayer.new()
	_screen.layer = 15
	get_tree().root.add_child.call_deferred(_screen)
	var behind := ColorRect.new()
	behind.color = Color.BLACK
	behind.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(behind)
	var shape := AspectRatioContainer.new()
	shape.ratio = 16.0 / 9.0
	shape.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(shape)
	_picture = VideoStreamPlayer.new()
	_picture.stream = TRAILER
	_picture.expand = true
	_picture.bus = "MusicVolume"
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shape.add_child(_picture)
	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 0)
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(_black)
	_corner = Control.new()
	_corner.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_screen.add_child(_corner)
	_note = PaperLabel.new(true)
	_note.visible = false
	_corner.add_child(_note)


func _layout() -> void:
	var window := Vector2(get_tree().root.size)
	var s := UI.ui_scale(window.y)
	_corner.scale = Vector2(s, s)
	_note.position = (window / s - _note.size - Vector2(12, 12)).floor()
