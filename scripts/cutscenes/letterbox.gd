extends CanvasLayer
## Black bars across the top and bottom of the game's low-res picture, for a shot
## that's only watched.

const HEIGHT := 18.0


func _ready() -> void:
	for bottom in [false, true]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE if bottom else Control.PRESET_TOP_WIDE)
		if bottom:
			bar.offset_top = -HEIGHT
		else:
			bar.offset_bottom = HEIGHT
		add_child(bar)
