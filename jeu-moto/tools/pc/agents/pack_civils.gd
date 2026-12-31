extends SceneTree
# policiers avec squelette, sans textures (le jeu met les siennes) : un seul fichier par personnage
func _init() -> void:
	for q in [["m02", "Male_Adult_02.fbx"], ["m05", "Male_Adult_05.fbx"], ["m07", "Male_Adult_07.fbx"], ["m08", "Male_Adult_08.fbx"], ["m10", "Male_Adult_10.fbx"], ["m13", "Male_Adult_13.fbx"], ["m15", "Male_Adult_15.fbx"], ["m20", "Male_Adult_20.fbx"], ["b07", "Business_Male_07.fbx"], ["f06", "Female_Adult_06.fbx"], ["f09", "Female_Adult_09.fbx"], ["f10", "Female_Adult_10.fbx"], ["f14", "Female_Adult_14.fbx"], ["bf1", "Business_Female_01.fbx"]]:
		var s: Node = (load("res://a/" + q[1]) as PackedScene).instantiate(); var sk: Skeleton3D = s.find_children("*", "Skeleton3D", true, false)[0]; var mi: MeshInstance3D = s.find_children("*", "MeshInstance3D", true, false)[0]
		var root := Node3D.new(); root.name = "Agent"; var k := Skeleton3D.new(); k.name = "Os"; root.add_child(k); k.owner = root
		for i in sk.get_bone_count(): k.add_bone(sk.get_bone_name(i)); k.set_bone_parent(i, sk.get_bone_parent(i)); k.set_bone_rest(i, sk.get_bone_rest(i)); k.set_bone_pose(i, sk.get_bone_rest(i))
		var m := ArrayMesh.new(); var src: ArrayMesh = mi.mesh
		for i in src.get_surface_count():
			var a := src.surface_get_arrays(i); a[Mesh.ARRAY_COLOR] = null; a[Mesh.ARRAY_TEX_UV2] = null; m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, src.surface_get_format(i) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS); var t := StandardMaterial3D.new(); t.resource_name = src.surface_get_material(i).resource_name; m.surface_set_material(i, t)
		var n := MeshInstance3D.new(); n.name = "Corps"; n.mesh = m; n.skin = mi.skin; k.add_child(n); n.owner = root; n.skeleton = NodePath(".."); print(q[0], " ", mi.transform, " ", mi.skin != null, " binds ", mi.skin.get_bind_count(), " ", mi.skin.get_bind_name(0))
		var ps := PackedScene.new(); ps.pack(root); print(ResourceSaver.save(ps, "/home/claude/pc/models/agents/%s.scn" % q[0], ResourceSaver.FLAG_COMPRESS))
	quit()
