extends SceneTree
# transforme les donnees brutes des passants en ressources Godot compressees
func _init() -> void:
	for f in DirAccess.get_files_at("/home/claude/work/pedraw"):
		if not f.ends_with(".bin") or not f.get_basename() in OS.get_environment("DZ_K").split(" "): continue
		var fa := FileAccess.open("/home/claude/work/pedraw/" + f, FileAccess.READ); var h := fa.get_buffer(24).to_int32_array(); var nv := h[0]
		var v := fa.get_buffer(nv * 12).to_vector3_array(); var n := fa.get_buffer(nv * 12).to_vector3_array(); var u := fa.get_buffer(nv * 8).to_vector2_array(); var i0 := fa.get_buffer(h[1] * 12).to_int32_array(); var i1 := fa.get_buffer(h[2] * 12).to_int32_array()
		var nf := h[4] + h[5]; var ip := Image.create_from_data(1024, h[3] * nf, false, Image.FORMAT_RGBAH, fa.get_buffer(1024 * h[3] * nf * 8)); var im := Image.create_from_data(1024, h[3] * nf, false, Image.FORMAT_RGB8, fa.get_buffer(1024 * h[3] * nf * 3))
		var u2 := PackedVector2Array(); for i in nv: u2.append(Vector2(i % 1024, i / 1024))
		var m := ArrayMesh.new()
		for ix in [i0, i1]:
			if ix.size() == 0: continue
			var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_TEX_UV] = u; a[Mesh.ARRAY_TEX_UV2] = u2
			for t in range(0, ix.size(), 3): var q: int = ix[t + 1]; ix[t + 1] = ix[t + 2]; ix[t + 2] = q
			a[Mesh.ARRAY_INDEX] = ix; var st := SurfaceTool.new(); st.create_from_arrays(a); st.generate_tangents(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays()); m.surface_set_name(m.get_surface_count() - 1, "corps" if m.get_surface_count() == 1 else "cheveux")
		m.set_meta("pos", ImageTexture.create_from_image(ip)); m.set_meta("nrm", ImageTexture.create_from_image(im)); m.set_meta("rows", h[3]); m.set_meta("walk", h[4]); m.set_meta("idle", h[5])
		var e := ResourceSaver.save(m, "res://models/peds/" + f.replace(".bin", ".res"), ResourceSaver.FLAG_COMPRESS); print(f, " ", nv, " ", e)
	quit()
