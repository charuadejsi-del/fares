class_name Perso
extends RefCounted
## Preparation au garage : jantes, peinture, echappement, vitres fumees, hauteur de caisse. Un choix par vehicule, garde d'une partie a l'autre.
## Formes des jantes et des freins : carte/jantes.bin (tools/pc/jantes.py). Version PC seulement : le telephone garde les voitures d'origine.
const JANTES := [["", "أصلية", "Origine"], ["sport", "سبور", "Sport"], ["course", "ريسينغ", "Racing"], ["igrek", "ديزاين Y", "Design Y"], ["turbine", "توربين", "Turbine"], ["fond", "ديب", "Deep dish"], ["multi", "مولتي", "Multi"]]
const COUL_J := [["فضي", Color(0.66, 0.67, 0.69), 0], ["أنتراسيت", Color(0.16, 0.165, 0.18), 0], ["أكحل لامع", Color(0.035, 0.035, 0.04), 0], ["أكحل مات", Color(0.045, 0.045, 0.05), 1], ["برونز", Color(0.42, 0.25, 0.11), 0], ["ذهبي", Color(0.78, 0.55, 0.17), 0], ["أبيض", Color(0.90, 0.90, 0.89), 0], ["أحمر", Color(0.62, 0.03, 0.03), 0], ["كروم", Color(0.86, 0.87, 0.89), 3], ["وجه ديامون", Color(0.05, 0.05, 0.055), 2]]
const ETRIERS := [["أحمر", Color(0.72, 0.03, 0.03)], ["أصفر", Color(0.88, 0.62, 0.02)], ["أزرق", Color(0.02, 0.16, 0.66)], ["أكحل", Color(0.05, 0.05, 0.055)], ["أخضر", Color(0.42, 0.72, 0.03)]]
const VITRES := [["صافي", 0.0], ["خفيف 50%", 0.45], ["مفيمي 20%", 0.74], ["ليموزين 5%", 0.95]]
const POTS := [["أصلية", "Origine"], ["كروم دوبل", "Double chrome"], ["تيتان", "Titane"], ["كاربون", "Carbone"], ["ريسينغ", "Racing"]]
const HAUTEURS := [["عادي", 0.0], ["سبور -2.5", 0.025], ["لاصق -4.5", 0.045]]
const FINIS := [["لامع", 0.0, 0.0, 0.0], ["ميتاليك", 1.0, 0.0, 0.0], ["مات", 0.3, 1.0, 0.0], ["لؤلؤي", 0.6, 0.0, 1.0]]      # paillettes, mat, nacre
## couleurs proposees a toutes les voitures et motos peintes, apres celles d'origine
const PLUS := [Color(0.72, 0.02, 0.02), Color(0.90, 0.24, 0.01), Color(0.86, 0.62, 0.02), Color(0.10, 0.34, 0.06), Color(0.01, 0.26, 0.36), Color(0.02, 0.10, 0.62), Color(0.17, 0.03, 0.42), Color(0.55, 0.05, 0.25), Color(0.34, 0.35, 0.36), Color(0.015, 0.015, 0.018), Color(0.86, 0.86, 0.84)]
## place des roues sur chaque modele (tools/pc/jantes.py, mesures prises sur les pneus) : rayon, avant, arriere, plan exterieur avant et arriere, rayon interieur du pneu, disque d'origine visible
const ROUES := {clio5 = [0.311, -1.203, 1.370, 0.849, 0.849, 0.234, false], p208 = [0.313, -1.201, 1.351, 0.859, 0.859, 0.230, false], symbol = [0.307, -1.351, 1.311, 0.860, 0.858, 0.217, false], golf2 = [0.290, -1.186, 1.280, 0.815, 0.836, 0.204, false], golfr = [0.328, -1.262, 1.366, 0.877, 0.861, 0.259, false], rs5 = [0.345, -1.491, 1.361, 0.932, 0.932, 0.272, true]}
## sorties d'echappement : boite de l'origine a effacer (coin bas, coin haut, 1 des deux cotes ou 2 un seul), puis centres x, hauteur, bout
const SORTIES := {clio5 = [Vector3(-0.475, 0.225, 1.68), Vector3(-0.300, 0.330, 2.1), 2.0, [-0.388], 0.281, 1.998], p208 = [Vector3(0.212, 0.235, 1.53), Vector3(0.500, 0.388, 2.1), 2.0, [0.357], 0.303, 1.996], symbol = [Vector3.ZERO, Vector3.ZERO, 0.0, [-0.43], 0.338, 2.115],
	golf2 = [Vector3(-0.520, 0.240, 1.66), Vector3(-0.355, 0.340, 2.1), 2.0, [-0.475], 0.281, 1.950], golfr = [Vector3(0.250, 0.255, 1.74), Vector3(0.620, 0.366, 2.2), 1.0, [-0.440, 0.440], 0.311, 2.120], rs5 = [Vector3(0.485, 0.235, 2.03), Vector3(0.735, 0.445, 2.4), 1.0, [-0.609, 0.609], 0.325, 2.335]}
static var C := {}      # vehicule -> {j, jc, e, v, p, h, f}
static func lit(veh: String, q: String) -> int: return int((C.get(veh, {}) as Dictionary).get(q, 0))
static func met(veh: String, q: String, n: int) -> void:
	if not C.has(veh): C[veh] = {}
	C[veh][q] = n
static func possible(b: Bike) -> bool: return Gfx.PC and (b.auto == null or not b.auto.hd.is_empty())
static func palette(D: Dictionary) -> Array: return D.paints if D.paints.size() < 2 or not Gfx.PC else D.paints + PLUS
## --- formes ---
static var _F := {}
static func formes() -> Dictionary:
	if _F.is_empty():
		_F.vide = null; var f := FileAccess.open("res://carte/jantes.bin", FileAccess.READ)
		if f != null and f.get_buffer(4).get_string_from_ascii() == "DZJT":
			for q in f.get_32():
				var nom := f.get_buffer(8).get_string_from_ascii().strip_edges(); var nv := f.get_32(); var ni := f.get_32(); var V := f.get_buffer(nv * 12).to_vector3_array(); var N := f.get_buffer(nv * 12).to_vector3_array(); var U := f.get_buffer(nv * 8).to_vector2_array(); _F[nom] = [V, N, U, f.get_buffer(ni * 4).to_int32_array()]
	return _F
## ajoute une forme : sx profondeur, s rayon, cote, demi-tour (etrier arriere), centre et reperes de roue
static func _pose(A: Dictionary, F: Array, sx: float, s: float, cote: float, tour: bool, c: Vector3, u2: Vector2) -> void:
	var k := -1.0 if tour else 1.0; var B := Basis(Vector3(sx * cote, 0, 0), Vector3(0, s * k, 0), Vector3(0, 0, s * k)); var Bn := Basis(Vector3(cote / sx, 0, 0), Vector3(0, k / s, 0), Vector3(0, 0, k / s))
	var base: int = A.v.size(); A.v.append_array(Transform3D(B, c) * (F[0] as PackedVector3Array)); A.n.append_array(Transform3D(Bn, Vector3.ZERO) * (F[1] as PackedVector3Array)); A.u.append_array(F[2]); var w := PackedVector2Array(); w.resize((F[0] as PackedVector3Array).size()); w.fill(u2); A.w.append_array(w)
	var I: PackedInt32Array = (F[3] as PackedInt32Array).duplicate(); if cote < 0.0: I.reverse()
	for i in I.size(): I[i] += base
	A.i.append_array(I)
## tube de revolution le long de z : profil [recul depuis le bout, rayon, matiere], angle du bout taille en biais
static func _tube(A: Dictionary, c: Vector3, P: Array, biais := 0.0, ov := 1.0) -> void:
	var n := 40
	for s in P.size() - 1:
		var p: Array = P[s]; var q: Array = P[s + 1]; if p[2] != q[2] and p[0] == q[0] and p[1] == q[1]: continue
		var base: int = A.v.size(); var d := Vector2(float(q[0]) - float(p[0]), float(q[1]) - float(p[1])); var nr := Vector2(-d.x, d.y).normalized()      # normale : (rayon, z)
		for z: Array in [p, q]:
			for i in n + 1:
				var a := TAU * i / n; var e := Vector3(cos(a) * ov, sin(a), 0); var r: float = z[1]; A.v.append(c + Vector3(e.x * r, e.y * r, -float(z[0]) - biais * (e.y * r + r) * (1.0 if float(z[0]) < 0.06 else 0.0))); A.n.append(Vector3(cos(a) * nr.x, sin(a) * nr.x, nr.y).normalized()); A.u.append(Vector2(float(q[2]), 0.35 if int(q[2]) == 9 else 1.0)); A.w.append(Vector2(0.0, float(z[0])))
		for i in n: A.i.append_array(PackedInt32Array([base + i, base + i + 1, base + n + 1 + i, base + i + 1, base + n + 2 + i, base + n + 1 + i]))
static func _sortie(A: Dictionary, style: int, c: Vector3, quatre: bool) -> void:
	var tip := func(x: float, y: float, r: float, m: int, biais: float, ov := 1.0, dz := 0.0) -> void:      # dehors, levre roulee, dedans sombre
		_tube(A, c + Vector3(x, y, dz), [[0.26, r * 0.90, m], [0.10, r, m], [0.012, r, m], [0.004, r * 0.985, m], [0.0, r * 0.95, m], [0.003, r * 0.90, m], [0.014, r * 0.875, m], [0.050, r * 0.86, m], [0.052, r * 0.84, 9], [0.20, r * 0.80, 9], [0.20, 0.001, 9]], biais, ov)
	match style:
		1:
			for s in [-1.0, 1.0]: tip.call(s * (0.056 if quatre else 0.043), 0.0, 0.050 if quatre else 0.0395, 8, 0.0)
		2: tip.call(0.0, 0.0, 0.060, 10, 0.22, 1.12)
		3:
			var D := [-0.056, 0.056] if quatre else [0.0]
			for x: float in D: tip.call(x, 0.0, 0.050 if quatre else 0.057, 11, 0.0); _tube(A, c + Vector3(x, 0, 0.004), [[0.018, (0.050 if quatre else 0.057) * 0.985, 10], [0.0, (0.050 if quatre else 0.057) * 0.97, 10], [0.006, (0.050 if quatre else 0.057) * 0.90, 10]])
		4: tip.call(0.0, 0.004, 0.068, 12, -0.10, 1.0, 0.03)
## maillage des pieces montees sur la voiture ; null si tout est d'origine
static func maillage(veh: String) -> ArrayMesh:
	var j := clampi(lit(veh, "j"), 0, JANTES.size() - 1); var p := clampi(lit(veh, "p"), 0, POTS.size() - 1); if j == 0 and p == 0 or not ROUES.has(veh): return null
	var A := {v = PackedVector3Array(), n = PackedVector3Array(), u = PackedVector2Array(), w = PackedVector2Array(), i = PackedInt32Array()}
	if j > 0:
		var F := formes(); var R: Array = ROUES[veh]; var nom: String = JANTES[j][0]; if not F.has(nom): return null
		var s: float = R[5] + 0.003; var sx := 0.205
		for av in [true, false]:
			var z: float = R[1] if av else R[2]; var xo: float = (R[3] if av else R[4]) - 0.003
			for c: float in [-1.0, 1.0]:
				var o := Vector3(xo * c, R[0], z); _pose(A, F[nom], sx, s, c, false, o, Vector2(R[0], z))
				if not R[6]: _pose(A, F.disque, sx, s, c, false, o, Vector2(R[0], z))
				_pose(A, F.etrier, sx, s, c, not av, o, Vector2(R[0] + 10.0, z))
	if p > 0: var S: Array = SORTIES[veh]; for x: float in S[3]: _sortie(A, p, Vector3(x, S[4], S[5] + 0.012), veh in ["golfr", "rs5"])
	var T := []; T.resize(Mesh.ARRAY_MAX); T[Mesh.ARRAY_VERTEX] = A.v; T[Mesh.ARRAY_NORMAL] = A.n; T[Mesh.ARRAY_TEX_UV] = A.u; T[Mesh.ARRAY_TEX_UV2] = A.w; T[Mesh.ARRAY_INDEX] = A.i
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, T); m.surface_set_material(0, matiere(veh)); return m
static var _mats := {}
static func matiere(veh: String) -> ShaderMaterial:
	if not _mats.has(veh): var n_ := ShaderMaterial.new(); n_.shader = load("res://shaders/jante.gdshader"); _mats[veh] = n_
	var _mat: ShaderMaterial = _mats[veh]
	var q: Array = COUL_J[clampi(lit(veh, "jc"), 0, COUL_J.size() - 1)]; _mat.set_shader_parameter("teinte", q[1]); _mat.set_shader_parameter("fini", q[2]); _mat.set_shader_parameter("pince", ETRIERS[clampi(lit(veh, "e"), 0, ETRIERS.size() - 1)][1]); _mat.set_shader_parameter("bord_poli", 1.0 if JANTES[clampi(lit(veh, "j"), 0, JANTES.size() - 1)][0] == "fond" else 0.0); return _mat
## --- motos : ce que la piece a de particulier dans le modele (rugosite et metal), mesure par tools/pc/motos_pieces.py ---
const JANTE_M := {tmax = Vector4(0.10, 0.0, 0.42, 0.1), vmax = Vector4(0.10, 0.0, 0.42, 0.1), cuxi = Vector4(0.30, 0.8, 0.28, 0.85), r3 = Vector4(0.24, 0.35, 0.24, 0.35), r15 = Vector4(0.25, 0.2, 0.25, 0.2), s1000 = Vector4.ZERO}
const POT_M := {tmax = [Vector3(0.10, 0.22, 0.42), Vector3(0.32, 0.62, 1.15), Vector4(0.10, 0.0, 0.14, 0.95), Vector4(0.30, 0.8, 0.28, 0.85)], vmax = [Vector3(-0.40, 0.10, -0.30), Vector3(0.40, 0.68, 1.05), Vector4(0.14, 0.95, 0.14, 0.95), Vector4(0.30, 0.7, 0.30, 0.7)], cuxi = [Vector3(0.08, 0.10, 0.50), Vector3(0.26, 0.46, 0.95), Vector4(0.10, 0.0, 0.42, 0.1), Vector4(0.30, 0.7, 0.30, 0.8)],
	r3 = [Vector3(0.06, 0.20, 0.10), Vector3(0.30, 0.55, 0.72), Vector4(0.34, 0.55, 0.34, 0.55), Vector4(-9, -9, -9, -9)], r15 = [Vector3(0.11, 0.14, 0.14), Vector3(0.33, 0.50, 0.74), Vector4(0.46, 0.0, 0.38, 0.75), Vector4(-9, -9, -9, -9)], s1000 = [Vector3(-1, -1, -1), Vector3(1, 1.2, 1.3), Vector4.ZERO, Vector4.ZERO]}
static func moto(b: Bike) -> void:      # jantes, echappement et bulle d'une moto
	if not Gfx.PC or b.auto != null: return
	var k := b.modele; var jc := clampi(lit(k, "jc"), 0, COUL_J.size()); var p := clampi(lit(k, "p"), 0, POTS.size() - 1); var v := clampi(lit(k, "v"), 0, VITRES.size() - 1)
	var f := lit(k, "f")
	for n: String in b.mats_n:
		for m in b.mats_n[n]:
			if not m is ShaderMaterial: continue
			var nom: String = m.get_meta("nom", "")
			if nom == "pt" and not n.begins_with("roue"): m.set_shader_parameter("coat", 0.0 if f == 2 else 1.0)
			if n == "bulle" and nom == "gl": m.set_shader_parameter("teinte", Color(0.05, 0.058, 0.07, {tmax = 0.50, r3 = 0.42, r15 = 0.38}.get(k, 0.30)) if v == 0 else Color(0.012, 0.014, 0.018, [0.0, 0.68, 0.86, 0.97][v]))
			if n in ["roue_av", "roue_ar"] and (nom == "op" and k not in ["r15"] or nom == "pt" or nom == "t_jante"):
				m.set_shader_parameter("jt", 1.0 if jc > 0 else 0.0)
				if jc > 0: m.set_shader_parameter("jc", COUL_J[jc - 1][1]); m.set_shader_parameter("jf", COUL_J[jc - 1][2]); m.set_shader_parameter("sj", JANTE_M.get(k, Vector4.ZERO))
			if n == "corps" and (nom == "op" and POT_M.has(k) or nom == "t_pot"): var q: Array = POT_M[k]; m.set_shader_parameter("pot", p); m.set_shader_parameter("pa", q[0]); m.set_shader_parameter("pb", q[1]); m.set_shader_parameter("sp", q[2]); m.set_shader_parameter("sp2", q[3])
## ce que l'echappement change au son : volume, graves, grain, petarades au lacher de gaz
const VOIX := [[1.0, 0.0, 0.0, 0.0], [1.12, 2.0, 0.03, 0.15], [1.22, 3.5, 0.08, 0.45], [1.20, 4.5, 0.06, 0.35], [1.48, 6.0, 0.16, 0.95]]
static func voix(b: Bike) -> Array: return VOIX[clampi(lit(b.modele, "p"), 0, VOIX.size() - 1)] if Gfx.PC else VOIX[0]
## --- choix offerts : [cle, nom, nombre] ---
static func categories(b: Bike) -> Array:
	var k := b.modele; var L := []
	if b.auto != null: L = [["j", "جنوط", JANTES.size()]] + ([["jc", "لون الجنوط", COUL_J.size()], ["e", "الفرانات", ETRIERS.size()]] if lit(k, "j") > 0 else []) + [["c", "اللون", palette(b.D).size()], ["f", "الفينيسيون", FINIS.size()], ["v", "زجاج مفيمي", VITRES.size()], ["p", "الشكمة", POTS.size()], ["h", "الهبطة", HAUTEURS.size()]]
	else:
		L = [["jc", "لون الجنوط", COUL_J.size() + 1]]; if b.D.paints.size() > 1: L += [["c", "اللون", palette(b.D).size()], ["f", "الفينيسيون", 2]]
		L += [["p", "الشكمة", POTS.size()]]; if b.noeuds.has("bulle"): L.append(["v", "البارابريز", VITRES.size()])
	return L
## indice affiche <-> valeur gardee (motos : deux finitions seulement)
static func valeur(b: Bike, q: String) -> int: return int(b.teintes.get(b.modele, 0)) % palette(b.D).size() if q == "c" else (1 if lit(b.modele, "f") == 2 else 0) if q == "f" and b.auto == null else lit(b.modele, q)
static func nom_de(b: Bike, q: String, i: int) -> String:
	match q:
		"j": return JANTES[i][1]
		"jc": return COUL_J[i][0] if b.auto != null else "أصلي" if i == 0 else COUL_J[i - 1][0]
		"e": return ETRIERS[i][0]
		"f": return FINIS[i][0] if b.auto != null else ["لامع", "مات"][i]
		"v": return VITRES[i][0]
		"p": return POTS[i][0]
		"h": return HAUTEURS[i][0]
	return ""
## applique un choix tout de suite sur le vehicule
static func choisit(b: Bike, q: String, i: int) -> void:
	if q == "c": b.repeindre(i); return
	met(b.modele, q, 2 if q == "f" and b.auto == null and i == 1 else i)
	if b.auto != null: b.auto.prepare()
	else: moto(b)
