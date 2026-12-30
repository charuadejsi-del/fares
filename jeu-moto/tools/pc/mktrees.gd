extends SceneTree
func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://models/trees")
	for f in DirAccess.get_files_at("/home/claude/work/trees"):
		if not f.ends_with(".out"): continue
		var fa := FileAccess.open("/home/claude/work/trees/" + f, FileAccess.READ); var h := fa.get_buffer(16).to_int32_array(); var m := ArrayMesh.new()
		for k in 2:
			var n := h[k * 2]; var d := fa.get_buffer(n * 32).to_float32_array(); var ao := PackedFloat32Array()
			if k == 1: ao = fa.get_buffer(n * 4).to_float32_array()
			var ix := fa.get_buffer(h[k * 2 + 1] * 4).to_int32_array(); var v := PackedVector3Array(); var nn := PackedVector3Array(); var u := PackedVector2Array(); var u2 := PackedVector2Array(); var c := PackedColorArray()
			for i in n: v.append(Vector3(d[i * 8], d[i * 8 + 1], d[i * 8 + 2])); nn.append(Vector3(d[i * 8 + 3], d[i * 8 + 4], d[i * 8 + 5])); u.append(Vector2(d[i * 8 + 6], 1.0 - d[i * 8 + 7])); u2.append(Vector2(0.8 if k == 1 else 0.0, 0)); var a: float = ao[i] if k == 1 else lerpf(0.75, 1.0, clampf(v[i].y / 2.0, 0, 1)); c.append(Color(a, a, a))
			for t in range(0, ix.size(), 3): var q: int = ix[t + 1]; ix[t + 1] = ix[t + 2]; ix[t + 2] = q
			var a2 := []; a2.resize(Mesh.ARRAY_MAX); a2[Mesh.ARRAY_VERTEX] = v; a2[Mesh.ARRAY_NORMAL] = nn; a2[Mesh.ARRAY_TEX_UV] = u; a2[Mesh.ARRAY_TEX_UV2] = u2; a2[Mesh.ARRAY_COLOR] = c; a2[Mesh.ARRAY_INDEX] = ix
			var st := SurfaceTool.new(); st.create_from_arrays(a2); st.generate_tangents(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
		print(f, " ", ResourceSaver.save(m, "res://models/trees/" + f.replace(".out", ".res"), ResourceSaver.FLAG_COMPRESS))
	quit()
