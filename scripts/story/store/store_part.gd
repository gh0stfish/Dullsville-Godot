extends "res://scripts/story/story_part.gd"
## What the parts of the store's story share: short names for the people and
## things of prologue_store_sequence.gd.

var rookie: CharacterBody3D:
	get: return story.rookie
var till: Node3D:
	get: return story.till
var door: Node3D:
	get: return story.door
var staff_room: Node3D:
	get: return story.staff_room
var refund_kettle: Node3D:
	get: return story.refund_kettle


## Where one of the StoryPoints markers is.
func _point(marker: String) -> Vector3:
	return story._point(marker)


func _spawn(look: Dictionary, look_seed: int, gender: int, build: int) -> CharacterBody3D:
	return story._spawn(look, look_seed, gender, build)


## Walks someone out of the shop.
func _send_out(npc: CharacterBody3D) -> void:
	await _walk(npc, door.inside_point())
	if is_instance_valid(npc):
		await _walk(npc, door.door_point())
	if is_instance_valid(npc):
		npc.fade_away()


## The rookie and Todd turn to each other.
func _face_the_rookie() -> void:
	rookie.face(player.global_position - rookie.global_position)
	player.face(rookie.global_position - player.global_position)
