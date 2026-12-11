extends Node
## Strolls around near where the NPC was placed, pausing now and then.

var npc: CharacterBody3D
var _home := Vector3.ZERO
var _pause := 0.0


func start(owner_npc: CharacterBody3D) -> void:
	npc = owner_npc
	_home = npc.global_position
	_pause = randf_range(0.0, 3.0)
	npc.arrived.connect(_rest)
	npc.blocked.connect(_rest)


func tick(delta: float) -> void:
	if npc.is_walking():
		return
	_pause -= delta
	if _pause <= 0.0 and npc.wander_radius > 0.0:
		var angle := randf() * TAU
		var distance := randf_range(npc.wander_radius * 0.3, npc.wander_radius)
		npc.walk_to(_home + Vector3(cos(angle), 0.0, sin(angle)) * distance)


func _rest() -> void:
	npc.stop()
	_pause = randf_range(1.0, 4.0)
