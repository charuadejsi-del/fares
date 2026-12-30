extends SceneTree
func _init() -> void:
	var s: Node3D = load("res://models/rider/rider.fbx").instantiate(); var sk: Skeleton3D = s.find_children("*", "Skeleton3D", true, false)[0]
	print("SK xform ", sk.transform, " parent ", sk.get_parent().name, " ", (sk.get_parent() as Node3D).transform)
	for i in sk.get_bone_count(): var g := sk.get_bone_global_rest(i); print(i, " ", sk.get_bone_name(i), " p=", sk.get_bone_parent(i), " o=", g.origin.snapped(Vector3.ONE * 0.001), " x=", g.basis.x.snapped(Vector3.ONE * 0.01), " y=", g.basis.y.snapped(Vector3.ONE * 0.01))
	for m in s.find_children("*", "MeshInstance3D", true, false): print(m.name, " ", m.mesh.get_surface_count(), " ", m.get_aabb(), " ", m.transform, [m.mesh.surface_get_material(0).resource_name, m.mesh.surface_get_material(m.mesh.get_surface_count() - 1).resource_name])
	quit()
