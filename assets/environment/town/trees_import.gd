@tool
extends EditorScenePostImport
## For town_trees3d.glb and town_surround.glb: Import tab > Import Script > Path.
## The light and shade on the leaves is painted, so shadows must not fall on
## them (their own would turn every tree's front dark). They still cast them,
## but for the plain tree tops far out, which are only seen from high up.

func _post_import(scene: Node) -> Object:
	for tree: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for i in tree.mesh.get_surface_count():
			var mat := tree.mesh.surface_get_material(i) as BaseMaterial3D
			if mat and ("Leaves" in mat.resource_name or "Forest_Far" in mat.resource_name):
				mat.disable_receive_shadows = true
				if "Forest_Far" in mat.resource_name:
					tree.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return scene
