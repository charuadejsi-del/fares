extends SceneTree
# clips du pilote : relever (CMU), marche blessee, marche, course, epoussette (Rocketbox, MIT)
func _init() -> void:
	var out := {}
	for n in ["dos", "ventre"]:
		var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("/tmp/clip_%s.json" % n)); var c := {fps = float(j.fps), n = int(j.n), os = {}, pos = PackedVector3Array(), tete = float(j.tete)}
		for i in c.n: c.pos.append(Vector3(j.pos[i * 3], j.pos[i * 3 + 1], j.pos[i * 3 + 2]))
		for b in j.os: c.os[b] = PackedFloat32Array(j.os[b])
		out[n] = c
	for q in [["boite", "m_walk_bruised"], ["marche", "m_walk_neutral_01"], ["court", "m_run_slow_01"]]:
		var s: Node = (load("res://a/" + q[1] + ".max.fbx") as PackedScene).instantiate(); var a: Animation = null
		for p in s.find_children("*", "AnimationPlayer", true, false): a = p.get_animation(p.get_animation_list()[0])
		var n := int(a.length * 30.0) + 1; var c := {fps = 30.0, n = n, os = {}, pos = PackedVector3Array(), L = 0.0}
		for t in a.get_track_count():
			var b := str(a.track_get_path(t)).get_slice(":", 1).replace("Bip01 ", "").replace("Bip01", "Racine")
			if a.track_get_type(t) == Animation.TYPE_POSITION_3D and b == "Racine": for i in n: c.pos.append(a.position_track_interpolate(t, i / 30.0))
			if a.track_get_type(t) != Animation.TYPE_ROTATION_3D: continue
			var bad := false; for w in ["Eye", "Lip", "lip", "Mouth", "Cheek", "Jaw", "Tongue", "Nose", "Caninus", "Masseter", "brow", "Nub"]: bad = bad or b.contains(w)
			if bad: continue
			var r := PackedFloat32Array(); for i in n: var k := a.rotation_track_interpolate(t, i / 30.0); r.append_array([k.x, k.y, k.z, k.w])
			c.os[b] = r
		var sk: Skeleton3D = s.find_children("*", "Skeleton3D", true, false)[0]; var fl := sk.find_bone("Bip01 L Foot"); var fr := sk.find_bone("Bip01 R Foot"); var bd := -9.0; var P := []
		for i in n:
			for z in sk.get_bone_count():
				var nm := sk.get_bone_name(z).replace("Bip01 ", "").replace("Bip01", "Racine"); if c.os.has(nm): var w: PackedFloat32Array = c.os[nm]; sk.set_bone_pose_rotation(z, Quaternion(w[i * 4], w[i * 4 + 1], w[i * 4 + 2], w[i * 4 + 3]))
			var G := []; for z in sk.get_bone_count(): var lo := Transform3D(Basis(sk.get_bone_pose_rotation(z)), sk.get_bone_rest(z).origin); G.append(lo if sk.get_bone_parent(z) < 0 else G[sk.get_bone_parent(z)] * lo)
			var e: float = G[fl].origin.z - G[fr].origin.z; P.append(snappedf(e, 0.01)); if e > bd: bd = e; c.ph = float(i) / (n - 1)
		print("phase ", c.ph, " ", P)
		var d: Vector3 = c.pos[-1] - c.pos[0]; out[q[0]] = c; print(q[0], " duree ", a.length, " images ", n, " os ", c.os.size(), " deplacement ", d, " debut ", c.pos[0]); s.free()
	var f := FileAccess.open("/tmp/chute.bin", FileAccess.WRITE); var by := var_to_bytes(out); f.store_32(by.size()); f.store_buffer(by.compress(FileAccess.COMPRESSION_ZSTD)); f.close(); print("octets ", f)
	quit()
