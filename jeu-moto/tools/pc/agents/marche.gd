extends SceneTree
# deplacements du joueur a pied (Microsoft Rocketbox, licence MIT) : repos, demarrages, arrets, marche, course, demi-tours
# a lancer depuis un projet qui contient a/*.fbx ; ecrit /tmp/marche.bin
const Q := {marche = "m_walk_neutral_01", vite = "m_walk_fast_01", trot = "m_run_slow_01", court = "m_run_neutral_01", part = "m_walk_start", arrete = "m_walk_stop", part_c = "m_run_start", arrete_c = "m_run_stop", accelere = "m_walk_to_run", ralentit = "m_run_to_walk",
	g60 = "m_turn_left_60", d60 = "m_turn_right_60", g90 = "m_turn_left_90", d90 = "m_turn_right_90", g180 = "m_turn_left_180", d180 = "m_turn_right_180", repos = "m_idle_neutral_01", repos2 = "m_idle_neutral_02"}
const MIROIR := ["arrete", "arrete_c"]      # arrets dans l'autre sens : on s'arrete sur le pied voulu
func _init() -> void:
	var out := {}
	for nom in Q:
		var s: Node = (load("res://a/" + Q[nom] + ".max.fbx") as PackedScene).instantiate(); var a: Animation = null
		for p in s.find_children("*", "AnimationPlayer", true, false): a = p.get_animation(p.get_animation_list()[0])
		var n := int(a.length * 30.0 + 0.01) + 1; var c := {fps = 30.0, n = n, os = {}, pos = PackedVector3Array()}
		for t in a.get_track_count():
			var b := str(a.track_get_path(t)).get_slice(":", 1).replace("Bip01 ", "").replace("Bip01", "Racine")
			if a.track_get_type(t) == Animation.TYPE_POSITION_3D and b == "Racine": for i in n: c.pos.append(a.position_track_interpolate(t, i / 30.0))
			if a.track_get_type(t) != Animation.TYPE_ROTATION_3D: continue
			var bad := b.contains("/") or b == "MotionExtractionHelper"; for w in ["Eye", "Lip", "lip", "Mouth", "Cheek", "Jaw", "Tongue", "Nose", "Caninus", "Masseter", "brow", "Nub"]: bad = bad or b.contains(w)
			if bad: continue
			var r := PackedFloat32Array(); for i in n: var k := a.rotation_track_interpolate(t, i / 30.0); r.append_array([k.x, k.y, k.z, k.w])
			c.os[b] = r
		# chevilles et pointes dans le repere du clip, pour connaitre les appuis
		var sk: Skeleton3D = s.find_children("*", "Skeleton3D", true, false)[0]; var F := [sk.find_bone("Bip01 L Foot"), sk.find_bone("Bip01 R Foot"), sk.find_bone("Bip01 L Toe0"), sk.find_bone("Bip01 R Toe0")]; var T := [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]; var cap := PackedFloat32Array()
		for i in n:
			var G := []
			for z in sk.get_bone_count():
				var nm := sk.get_bone_name(z).replace("Bip01 ", "").replace("Bip01", "Racine"); var q := sk.get_bone_rest(z).basis.get_rotation_quaternion()
				if c.os.has(nm): var w: PackedFloat32Array = c.os[nm]; q = Quaternion(w[i * 4], w[i * 4 + 1], w[i * 4 + 2], w[i * 4 + 3])
				var lo := Transform3D(Basis(q), c.pos[i] if nm == "Racine" else sk.get_bone_rest(z).origin); G.append(lo if sk.get_bone_parent(z) < 0 else G[sk.get_bone_parent(z)] * lo)
			for z in 4: T[z].append(G[F[z]].origin)
			var hd: Vector3 = G[sk.find_bone("Bip01 L Thigh")].origin - G[sk.find_bone("Bip01 R Thigh")].origin; cap.append(atan2(-hd.z, hd.x))      # cap du bassin (il regarde +Z)
		c.pieds = T; c.cap = cap; out[nom] = c; if nom in MIROIR: out[nom + "_m"] = _miroir(c, sk)
		print("CL ", nom, " n ", n, " dep ", c.pos[-1] - c.pos[0], " y ", snappedf(c.pos[0].y, 0.001), "..", snappedf(c.pos[-1].y, 0.001), " cap ", snappedf(rad_to_deg(cap[0]), 1), " -> ", snappedf(rad_to_deg(wrapf(cap[-1] - cap[0], -PI, PI)), 1), " os ", c.os.size())
		s.free()
	for nom in out:      # doigts : au repos seulement
		if not nom.begins_with("repos"): for b in out[nom].os.keys(): if b.contains("Finger"): out[nom].os.erase(b)
	var f := FileAccess.open("/tmp/marche.bin", FileAccess.WRITE); var by := var_to_bytes(out); f.store_32(by.size()); f.store_buffer(by.compress(FileAccess.COMPRESSION_ZSTD)); f.close(); print("octets ", by.size()); quit()
## image dans un miroir : gauche et droite echangees, par rapport a la pose de repos qui est symetrique
func _nom(z: int, sk: Skeleton3D) -> String: return sk.get_bone_name(z).replace("Bip01 ", "").replace("Bip01", "Racine")
func _miroir(c: Dictionary, sk: Skeleton3D) -> Dictionary:
	var o := {fps = 30.0, n = c.n, os = {}, pos = PackedVector3Array(), pieds = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()], cap = PackedFloat32Array()}; var N := sk.get_bone_count(); var idx := {}; for z in N: idx[_nom(z, sk)] = z
	var autre := PackedInt32Array(); var R := []
	for z in N:
		var nm := _nom(z, sk); autre.append(idx.get("R " + nm.substr(2) if nm.begins_with("L ") else "L " + nm.substr(2) if nm.begins_with("R ") else nm, z)); R.append(sk.get_bone_global_rest(z).basis.orthonormalized())
	var av: Skeleton3D = (load("res://a/Male_Adult_02.fbx") as PackedScene).instantiate().find_children("*", "Skeleton3D", true, false)[0]      # pose de liaison d'un personnage : les fichiers d'animation n'ont que leur premiere image
	for z in N: var v := av.find_bone(sk.get_bone_name(z)); if v >= 0: R[z] = av.get_bone_global_rest(v).basis.orthonormalized()
	print("CL symetrie ", [idx["L Thigh"], idx["L Foot"], idx["L UpperArm"]].map(func(z): return snappedf((Basis.from_scale(Vector3(-1, 1, 1)) * (av.get_bone_global_rest(av.find_bone(sk.get_bone_name(z))).origin) + Vector3.ZERO).distance_to(av.get_bone_global_rest(av.find_bone(sk.get_bone_name(autre[z]))).origin), 0.001) if false else snappedf((av.get_bone_global_rest(av.find_bone(sk.get_bone_name(z))).origin * Vector3(-1, 1, 1)).distance_to(av.get_bone_global_rest(av.find_bone(sk.get_bone_name(autre[z]))).origin), 0.001)))
	var S := Basis.from_scale(Vector3(-1, 1, 1)); for b in c.os: o.os[_nom(autre[idx[b]], sk)] = PackedFloat32Array()
	for i in c.n:
		var G := []; var M := []; M.resize(N)
		for z in N:
			var nm := _nom(z, sk); var q := sk.get_bone_rest(z).basis.get_rotation_quaternion(); if c.os.has(nm): var w: PackedFloat32Array = c.os[nm]; q = Quaternion(w[i * 4], w[i * 4 + 1], w[i * 4 + 2], w[i * 4 + 3])
			var lo := Basis(q.normalized()); G.append(lo if sk.get_bone_parent(z) < 0 else G[sk.get_bone_parent(z)] * lo)
		for z in N: M[autre[z]] = S * (G[z] * R[z].inverse()) * S * R[autre[z]]
		for b in o.os: var z: int = idx[b]; var pa := sk.get_bone_parent(z); var q: Quaternion = (M[z] if pa < 0 else M[pa].inverse() * M[z]).orthonormalized().get_rotation_quaternion(); o.os[b].append_array([q.x, q.y, q.z, q.w])
		o.pos.append(c.pos[i] * Vector3(-1, 1, 1)); o.cap.append(-c.cap[i]); for k in 4: o.pieds[k].append(c.pieds[[1, 0, 3, 2][k]][i] * Vector3(-1, 1, 1))
	# controle : les chevilles recalculees doivent tomber sur l'image des originales
	var e := 0.0
	for i in [0, c.n / 2, c.n - 1]:
		var G := []
		for z in N:
			var nm := _nom(z, sk); var q := sk.get_bone_rest(z).basis.get_rotation_quaternion(); if o.os.has(nm): var w: PackedFloat32Array = o.os[nm]; q = Quaternion(w[i * 4], w[i * 4 + 1], w[i * 4 + 2], w[i * 4 + 3])
			var lo := Transform3D(Basis(q.normalized()), o.pos[i] if nm == "Racine" else sk.get_bone_rest(z).origin); G.append(lo if sk.get_bone_parent(z) < 0 else G[sk.get_bone_parent(z)] * lo)
		for k in 2: e = maxf(e, G[idx[["L Foot", "R Foot"][k]]].origin.distance_to(o.pieds[k][i]))
	print("CL miroir ecart cheville ", e); return o
