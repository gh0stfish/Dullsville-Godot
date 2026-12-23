extends CanvasLayer
## Goes from one scene to another through black. It sits in the root, over
## everything, so it's still there when the old scene has gone:
##
##   Curtain.go_to(get_tree(), level)
##   Curtain.to_title(get_tree())        # back to the opening screen
##
## (Levels fade themselves in and out with story_ui.gd fade(). This is for
## getting to the first one from the opening screen, and back again.)

const TITLE := "res://scenes/main/title.tscn"
## What a level puts in the root, outside itself (they're groups): the dialogue
## box with the to-do list and pause menu, the CCTV, and the inspect view.
const LEFT_BEHIND := ["story_ui", "cctv", "inspect_view"]
const DOWN := 0.6   # seconds to black
const UP := 0.9     # and back to light


static func go_to(tree: SceneTree, scene: PackedScene) -> void:
	if tree.get_first_node_in_group("curtain"):
		return   # already on the way somewhere
	var curtain := new()
	tree.root.add_child(curtain)
	curtain._change(scene)


## Leaves the game for the opening screen. It works from the pause menu too: the
## game stays frozen until it's out of sight.
static func to_title(tree: SceneTree) -> void:
	go_to(tree, null)


## `scene` null = the opening screen, which is only loaded once it's dark.
func _change(scene: PackedScene) -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("curtain")
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 0)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	await create_tween().tween_property(black, "color:a", 1.0, DOWN).finished
	# At the start of a frame, Godot frees the old level before the frame is out.
	# Any later and the level is out of the tree for a frame first, where a story
	# waiting for its next tick trips over.
	await get_tree().process_frame
	for group in LEFT_BEHIND:
		for left in get_tree().get_nodes_in_group(group):
			left.get_parent().remove_child(left)   # at once: it may use the level
			left.queue_free()
	get_tree().change_scene_to_packed(scene if scene else load(TITLE))
	get_tree().paused = false
	remove_from_group("curtain")
	# Building the level can take a second: only then start on the light.
	for i in 6:
		await get_tree().process_frame
	await create_tween().tween_property(black, "color:a", 0.0, UP).finished
	queue_free()
