extends Node
## Works the till: goes to the cashier spot behind the counter and stays,
## facing the customers. The till (shop_till.gd) plays the scanning pose.

var npc: CharacterBody3D
var _till: Node3D


func start(owner_npc: CharacterBody3D) -> void:
	npc = owner_npc
	_till = npc.get_tree().get_first_node_in_group("shop_till")
	npc.arrived.connect(_at_post)


func tick(_delta: float) -> void:
	if _till == null or npc.is_walking():
		return
	var post: Vector3 = _till.cashier_spot.global_position
	if npc.flat_distance_to(post) > 0.3:
		npc.walk_to(post)
	else:
		_at_post()


func _at_post() -> void:
	if _till:
		npc.face(-_till.facing_for(npc))
