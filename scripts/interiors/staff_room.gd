extends Node3D
## The staff room behind the store. It sits in the same world as the store
## (far away from it), so going through the staff door is a quick fade and the
## store keeps running and remembers everything.
##
## Its geometry goes on visual layer 2, which the store's sunlight doesn't
## light (the Sun's cull mask leaves layer 2 out): back here only the room's
## own lamps and the monitor glow light it.

const ROOM_LAYER := 2   # layer 2 = bit value 2

## Where Todd appears when he comes in from the shop.
@onready var arrival: Marker3D = $FromStore


func _ready() -> void:
	# Self-building props (box piles) make their meshes in _ready; wait a frame.
	await get_tree().process_frame
	_put_on_room_layer(self)


func _put_on_room_layer(node: Node) -> void:
	for child in node.get_children():
		if child is GeometryInstance3D and not child is SpriteBase3D:
			(child as GeometryInstance3D).layers = ROOM_LAYER
		_put_on_room_layer(child)
