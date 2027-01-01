extends SceneTree
## Allege les modeles de la copie du site et du telephone, juste apres l'import :
##   godot --headless --path <copie> --script <projet>/tools/allege.gd
## Le programme PC n'est pas concerne : il est exporte depuis le projet complet.
## Chaque maillage est reduit (triangles), ses sommets inutiles ou doubles sont retires, puis le fichier importe est remplace.
const BUTS := [["models/m_*_1.glb", 0], ["models/ch_*_1.glb", 3000], ["models/station/station.glb", 20000], ["carte/mosquee.glb", 24000], ["carte/poste.glb", 0], ["models/maqam_1.glb", 9000], ["models/phone_1.glb", 1600], ["models/worker_1.glb", 4000],
	["models/*_1.glb", 0], ["models/*_2.glb", 0], ["models/peds/*.res", 3600]]      # 0 : on garde tous les triangles (la reduction automatique perce les carrosseries), on ne retire que le poids inutile
func _init() -> void:
	var L: Array = []; for d in ["models", "models/station", "models/peds", "carte"]: for f in DirAccess.get_files_at("res://" + d): if f.ends_with(".glb") or (d == "models/peds" and f.ends_with(".res")): L.append(d + "/" + f)
	var av := 0; var ap := 0; var oa := 0; var ob := 0; var nb := 0
	for f in L:
		var but := -1; for b in BUTS: if f.match(b[0]): but = b[1]; break
		if but < 0: continue
		var veh: bool = f.match("models/*_1.glb") or f.match("models/*_2.glb"); if but == 0: but = 1 << 30
		var p: String = "res://" + f; var cible := p; var r: Resource = load(p); if r == null: printerr("illisible ", f); continue
		if f.ends_with(".glb"): var c := ConfigFile.new(); c.load(p + ".import"); cible = str(c.get_value("remap", "path", ""))
		if cible == "": continue
		var o0 := FileAccess.get_file_as_bytes(cible).size(); var t := [0, 0]
		if r is PackedScene:
			var sc: Node = r.instantiate(); var N: Array = []; for n in [sc] + sc.find_children("*", "MeshInstance3D", true, false): if n is MeshInstance3D and n.mesh is ArrayMesh: N.append(n)
			var tot := 0; var vus := {}; for n in N: if not vus.has(n.mesh): vus[n.mesh] = null; tot += _tri(n.mesh)
			for n in N:
				if vus[n.mesh] == null: vus[n.mesh] = reduit(n.mesh, minf(1.0, float(but) / maxf(1.0, tot)), veh)
				n.mesh = vus[n.mesh]
			var N_: Array = []; if f.contains("station"): for n in N: N_.append([n.mesh, _pose(n, sc)])
			for m in vus: t[0] += _tri(m); t[1] += _tri(vus[m])
			if f.contains("station"): sc.free(); sc = _reunit(N_)
			var ps := PackedScene.new(); ps.pack(sc); sc.free(); if ResourceSaver.save(ps, cible, ResourceSaver.FLAG_COMPRESS) != OK: printerr("echec ", f); quit(1); return
			var md := cible.get_basename() + ".md5"; var cf := ConfigFile.new()      # sinon Godot croit le fichier abime et reimporte l'original
			if cf.load(md) == OK: cf.set_value("", "dest_md5", FileAccess.get_md5(cible)); cf.save(md)
		elif r is ArrayMesh:
			t[0] = _tri(r); var m := reduit(r, minf(1.0, float(but) / maxf(1.0, t[0]))); for k in r.get_meta_list(): m.set_meta(k, r.get_meta(k))
			if m.has_meta("pos"): _tasse(m)
			t[1] = _tri(m); if ResourceSaver.save(m, cible, ResourceSaver.FLAG_COMPRESS) != OK: printerr("echec ", f); quit(1); return
		else: continue
		nb += 1; av += t[0]; ap += t[1]; var o1 := FileAccess.get_file_as_bytes(cible).size(); oa += o0; ob += o1
		if OS.get_environment("DETAIL") != "": print("%-30s %6d -> %6d triangles, %5d -> %5d Ko" % [f, t[0], t[1], o0 / 1024, o1 / 1024])
	_carte("res://carte/ville.bin")
	print("modeles alleges : %d, triangles %d -> %d, %d -> %d Ko" % [nb, av, ap, oa / 1024, ob / 1024]); quit()
## passants : une colonne de texture par sommet et une bande par image de la marche ; on ne garde que les sommets encore utilises
static func _tasse(m: ArrayMesh) -> void:
	var rows: int = m.get_meta("rows"); var nf: int = int(m.get_meta("walk")) + int(m.get_meta("idle")); var P: Image = m.get_meta("pos").get_image(); var N: Image = m.get_meta("nrm").get_image(); var w := P.get_width(); var id := {}; var L: Array = []
	var S: Array = []; for i in m.get_surface_count(): S.append([m.surface_get_arrays(i), m.surface_get_material(i), m.surface_get_format(i) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES])
	for s in S:
		var u: PackedVector2Array = s[0][Mesh.ARRAY_TEX_UV2]
		for i in u.size():
			var k := int(u[i].y + 0.5) * w + int(u[i].x + 0.5); if not id.has(k): id[k] = L.size(); L.append(k)
			u[i] = Vector2(id[k] % w, id[k] / w)
		s[0][Mesh.ARRAY_TEX_UV2] = u
	var r2 := ceili(L.size() / float(w)); if r2 >= rows: return
	for q in [["pos", P], ["nrm", N]]:
		var a: Image = q[1]; var px: int = a.get_data().size() / (a.get_width() * a.get_height()); var d := a.get_data(); var o := PackedByteArray(); o.resize(w * r2 * nf * px)
		for f in nf:
			for j in L.size():
				var de: int = ((f * rows + L[j] / w) * w + L[j] % w) * px; var ve: int = ((f * r2 + j / w) * w + j % w) * px
				for z in px: o[ve + z] = d[de + z]
		m.set_meta(q[0], ImageTexture.create_from_image(Image.create_from_data(w, r2 * nf, false, a.get_format(), o)))
	m.set_meta("rows", r2); m.clear_surfaces(); for s in S: m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s[0], [], {}, s[2]); m.surface_set_material(m.get_surface_count() - 1, s[1])
## carte : nombres arrondis au 1/65000e (moins d'un centimetre) et compression plus forte
static func _carte(f: String) -> void:
	var b := FileAccess.get_file_as_bytes(f); var h := b.slice(0, 16).to_int32_array(); var nt := h[1] * h[2]; var ix := b.slice(16, 16 + nt * 12).to_int32_array(); var nc := h[3]; var o := PackedByteArray(); var pos := 16 + nt * 12
	for k in nt:
		if ix[k * 3] == 0: continue
		var x := b.slice(ix[k * 3], ix[k * 3] + ix[k * 3 + 1]).decompress(ix[k * 3 + 2], FileAccess.COMPRESSION_ZSTD); var u := x.to_int32_array(); var v := x.to_float32_array()
		for i in range(nc, u.size()): if v[i] != floorf(v[i]): u[i] = (u[i] + 64) & ~127
		var z := u.to_byte_array().compress(FileAccess.COMPRESSION_ZSTD); ix[k * 3] = pos; ix[k * 3 + 1] = z.size(); pos += z.size(); o.append_array(z)
	var w := FileAccess.open(f, FileAccess.WRITE); w.store_buffer(b.slice(0, 16)); w.store_buffer(ix.to_byte_array()); w.store_buffer(o); w.close(); print("carte : %d -> %d Ko" % [b.size() / 1024, FileAccess.get_file_as_bytes(f).size() / 1024])
static func _pose(n: Node3D, r: Node) -> Transform3D:
	var t := n.transform; var q := n.get_parent(); while q != null and q != r:
		if q is Node3D: t = q.transform * t
		q = q.get_parent()
	return t
## 78 objets separes deviennent un seul, une surface par matiere
static func _reunit(L: Array) -> Node:
	var P := {}
	for q in L: for i in q[0].get_surface_count():
		var m: Material = q[0].surface_get_material(i); if not P.has(m): P[m] = SurfaceTool.new(); P[m].begin(Mesh.PRIMITIVE_TRIANGLES)
		(P[m] as SurfaceTool).append_from(q[0], i, q[1])
	var o := ArrayMesh.new(); for m in P: P[m].commit(o); o.surface_set_material(o.get_surface_count() - 1, m)
	var r := Node3D.new(); r.name = "station"; var mi := MeshInstance3D.new(); mi.name = "tout"; mi.mesh = o; r.add_child(mi); mi.owner = r; return r
static func _tri(m: ArrayMesh) -> int:
	var n := 0; for i in m.get_surface_count(): n += (m.surface_get_array_index_len(i) if m.surface_get_array_index_len(i) > 0 else m.surface_get_array_len(i)) / 3
	return n
static func reduit(src: ArrayMesh, k: float, veh := false) -> ArrayMesh:
	var o := ArrayMesh.new()
	for i in src.get_surface_count():
		var a := src.surface_get_arrays(i); var ix = a[Mesh.ARRAY_INDEX]; var I: PackedInt32Array = ix if ix != null else PackedInt32Array(range(a[Mesh.ARRAY_VERTEX].size()))
		if veh: a[Mesh.ARRAY_TEX_UV2] = null      # inutilise par les matieres des vehicules
		a = _serre(a, I); I = a[Mesh.ARRAY_INDEX]
		if k < 0.95 and I.size() > 240:
			var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a); im.generate_lods(60.0, 25.0, []); var but := maxf(I.size() * k, 240.0); var best := absf(log(I.size() / but))
			for l in im.get_surface_lod_count(0):
				var q := im.get_surface_lod_indices(0, l); if q.size() < 3: continue
				var e := absf(log(q.size() / but)); if e < best: best = e; I = q
			if I.size() > but * 2.0:      # maillage que l'importateur ne sait pas reduire
				var st := SurfaceTool.new(); st.create_from_arrays(a); var q := st.generate_lod(0.35, int(but)); if q.size() >= 3 and q.size() < I.size(): I = q
		o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _serre(a, I), [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES if veh else src.surface_get_format(i) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		o.surface_set_material(i, src.surface_get_material(i)); o.surface_set_name(i, src.surface_get_name(i))
	return o
## retire les sommets inutilises et reunit ceux qui sont identiques (position, dessin, couleur, normale a quelques degres pres)
static func _serre(a: Array, I: PackedInt32Array) -> Array:
	var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var N = a[Mesh.ARRAY_NORMAL]; var U = a[Mesh.ARRAY_TEX_UV]; var W = a[Mesh.ARRAY_TEX_UV2]; var C = a[Mesh.ARRAY_COLOR]; var T = a[Mesh.ARRAY_TANGENT]
	var vu := {}; var nv := PackedInt32Array(); nv.resize(V.size()); nv.fill(-1); var S := PackedInt32Array(); var J := PackedInt32Array()
	for i in I:
		if nv[i] < 0:
			var c := [V[i].snapped(Vector3.ONE * 0.0002), N[i].snapped(Vector3.ONE * 0.12) if N != null else 0, U[i].snapped(Vector2.ONE * 0.0002) if U != null else 0, W[i].snapped(Vector2.ONE * 0.0005) if W != null else 0, C[i] if C != null else 0, T[i * 4 + 3] if T != null else 0]
			var j: int = vu.get(c, -1); if j < 0: j = S.size(); vu[c] = j; S.append(i)
			nv[i] = j
		J.append(nv[i])
	var o := []; o.resize(Mesh.ARRAY_MAX); o[Mesh.ARRAY_INDEX] = J; var q := S.size()
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR]:
		if a[k] == null: continue
		var s = a[k]; var d = s.duplicate(); d.resize(q); for i in q: d[i] = s[S[i]]
		o[k] = d
	if T != null:
		var d := PackedFloat32Array(); d.resize(q * 4); for i in q: for z in 4: d[i * 4 + z] = T[S[i] * 4 + z]
		o[Mesh.ARRAY_TANGENT] = d
	return o
