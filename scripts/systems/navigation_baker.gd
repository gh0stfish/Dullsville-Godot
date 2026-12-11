extends NavigationRegion3D
## Bakes the walkable area when the level starts, from the static colliders
## (walls, shelves, counters...) of nodes in the navigation mesh's source
## group ("navigation_source") and their children. Baking at start means it
## always matches the current layout.
##
## Put this node after the level geometry in the scene tree, so the
## self-building props (shelves, fridges) exist when it bakes.

func _ready() -> void:
	# CSG shapes (walls, counter) build their collision a little after they
	# enter the scene, so wait for that before baking.
	for i in 3:
		await get_tree().process_frame
	bake_now()


func bake_now() -> void:
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(navigation_mesh, source, get_parent())
	NavigationServer3D.bake_from_source_geometry_data(navigation_mesh, source)
	# Hand the updated mesh to the navigation server.
	var baked := navigation_mesh
	navigation_mesh = null
	navigation_mesh = baked
	if navigation_mesh.get_polygon_count() == 0:
		push_warning("Navigation bake found no walkable area; NPCs will walk in straight lines.")
