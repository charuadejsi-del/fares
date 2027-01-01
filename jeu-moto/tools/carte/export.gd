extends SceneTree
## Sort le reseau, les trottoirs et les murs de la carte d'origine pour retouches.py :
## DZ_BRUT=1 godot --headless --path . --script tools/carte/export.gd      (ecrit /tmp/carte.json et /tmp/hp.bin)
func _init() -> void: _go()
func _go() -> void:
	var g = load("res://main.tscn").instantiate(); root.add_child(g); await process_frame; g.set_process(false); var K = g.K; var C = g.city; var E := []; var P := []; var M := []; var R := []; var A := []; var S := []
	for e in K.elen.size():
		var a := []; for z in K.edge_pts(e): a.append_array([snappedf(z.x, 0.01), snappedf(z.y, 0.01)])
		E.append({t = K.etype(e), h = snappedf(K.half(e), 0.01), ea = Array(K.ea.slice(e * 4, e * 4 + 4)), a = K.en[e * 2], b = K.en[e * 2 + 1], v = Array(K.voies.slice(e * 8, e * 8 + 8)), p = a})
	for j in Carte.TZ:
		for i in Carte.TX:
			if C._idx[(j * Carte.TX + i) * 3] == 0: continue
			var t = C._tile_open(i, j); if t == null: continue
			var I: PackedFloat32Array = t.arr(14); var p := 0
			while p < I.size():
				var n := int(I[p]); var z := []
				for k in n * 2: z.append(snappedf(I[p + 2 + k], 0.01))
				P.append([int(I[p + 1]), z]); p += 2 + n * 2
			var m: PackedFloat32Array = t.arr(11); for q in m.size() / 6: M.append([snappedf(m[q * 6], 0.01), snappedf(m[q * 6 + 1], 0.01), snappedf(m[q * 6 + 2], 0.01), snappedf(m[q * 6 + 3], 0.01), int(m[q * 6 + 5])])
			var o: PackedFloat32Array = t.arr(12); for q in o.size() / 3: R.append([snappedf(o[q * 3], 0.01), snappedf(o[q * 3 + 1], 0.01), snappedf(o[q * 3 + 2], 0.01)])
			var c: PackedFloat32Array = t.arr(15)      # dalles : triangles
			for q in range(0, c.size() / 4, 3): S.append([int(c[q * 4 + 3]), snappedf(c[q * 4] + t.o.x, 0.01), snappedf(c[q * 4 + 2] + t.o.z, 0.01), snappedf(c[q * 4 + 4] + t.o.x, 0.01), snappedf(c[q * 4 + 6] + t.o.z, 0.01), snappedf(c[q * 4 + 8] + t.o.x, 0.01), snappedf(c[q * 4 + 10] + t.o.z, 0.01)])
			for q in [3, 4, 5, 6]:
				var w: PackedFloat32Array = t.arr(q)
				for k in w.size() / 12: A.append([snappedf(w[k * 12 + 3] + t.o.x, 0.1), snappedf(w[k * 12 + 11] + t.o.z, 0.1)])
			t.node.queue_free()
	var N := []; for n in K.nodes: N.append([n.x, n.y])
	var f := FileAccess.open("/tmp/carte.json", FileAccess.WRITE); f.store_string(JSON.stringify({E = E, P = P, M = M, R = R, S = S, A = A, N = N, feux = K.feux.keys(), tab = K.tab.map(func(t): return [t[0], Array(t[1]).map(func(q): return [q.x, q.z])]), lieux = C.places.map(func(q): return [str(q.name), q.pos.x, q.pos.z])})); f.close()
	f = FileAccess.open("/tmp/hp.bin", FileAccess.WRITE); f.store_buffer(K.hp.to_byte_array()); f.store_buffer(K.hv.to_byte_array()); f.close(); print("EXP rues ", E.size(), " trottoirs ", P.size(), " murs ", M.size(), " arbres ", A.size(), " dalles ", S.size()); quit()
