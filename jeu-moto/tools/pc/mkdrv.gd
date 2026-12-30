extends SceneTree
# conducteurs assis (donnees .drv de tools/pc/peds2.py) : deux niveaux de detail, texture du passant du meme nom
# ne garde que les sommets utilises
func _net(m: ArrayMesh) -> ArrayMesh:
	var o := ArrayMesh.new()
	for k in m.get_surface_count():
		var a := m.surface_get_arrays(k); var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var mp := {}; var keep := PackedInt32Array()
		for i in ix.size():
			if not mp.has(ix[i]): mp[ix[i]] = keep.size(); keep.append(ix[i])
			ix[i] = mp[ix[i]]
		var v := PackedVector3Array(); var n := PackedVector3Array(); var u := PackedVector2Array(); var tg := PackedFloat32Array(); var tt: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
		for i in keep: v.append(a[Mesh.ARRAY_VERTEX][i]); n.append(a[Mesh.ARRAY_NORMAL][i]); u.append(a[Mesh.ARRAY_TEX_UV][i]); tg.append_array(tt.slice(i * 4, i * 4 + 4))
		var b := []; b.resize(Mesh.ARRAY_MAX); b[Mesh.ARRAY_VERTEX] = v; b[Mesh.ARRAY_NORMAL] = n; b[Mesh.ARRAY_TEX_UV] = u; b[Mesh.ARRAY_TANGENT] = tg; b[Mesh.ARRAY_INDEX] = ix; o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
	return o
func _init() -> void:
	for f in DirAccess.get_files_at("/home/claude/work/pedraw"):
		if not f.ends_with(".drv"): continue
		var fa := FileAccess.open("/home/claude/work/pedraw/" + f, FileAccess.READ); var h := fa.get_buffer(12).to_int32_array(); var nv := h[0]
		var v := fa.get_buffer(nv * 12).to_vector3_array(); var n := fa.get_buffer(nv * 12).to_vector3_array(); var u := fa.get_buffer(nv * 8).to_vector2_array(); var i0 := fa.get_buffer(h[1] * 12).to_int32_array(); var i1 := fa.get_buffer(h[2] * 12).to_int32_array()
		var m := ArrayMesh.new()
		for ix in [i0, i1]:
			if ix.size() == 0: continue
			for t in range(0, ix.size(), 3): var q: int = ix[t + 1]; ix[t + 1] = ix[t + 2]; ix[t + 2] = q
			var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_TEX_UV] = u; a[Mesh.ARRAY_INDEX] = ix; var st := SurfaceTool.new(); st.create_from_arrays(a); st.generate_tangents(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
		var tot := Geo.tris(m)
		for l in 2:
			var o := Geo.simplify(m, clampf([3600.0, 900.0][l] / tot, 0.02, 1.0)); print(f, " ", l, " ", Geo.tris(o), " ", ResourceSaver.save(_net(o), "res://models/peds/%s_%d.res" % [f.get_basename(), l], ResourceSaver.FLAG_COMPRESS))
	quit()
