class_name Centre
extends Node3D
## Alger-Centre : le secteur des missions (adresses, cour, station). La ville entiere est ouverte ; « ferme » remet l'ancien perimetre.
## Secteurs confirmes : Grande Poste, Larbi Ben M'Hidi, Emir Abdelkader, Khemisti, jardin de l'Horloge, Didouche, Audin, Agha, quai de Tafourah.
## La carte est stylisee : les noms de rues suivent le trace general, a verifier sur place avant toute publication (SUIVI_REALISME.md).
static var actif := true; static var ferme := false
const PERIM := [Vector2(-3865, -2600), Vector2(-3500, -2596), Vector2(-3200, -2592), Vector2(-2690, -2592), Vector2(-2690, -2300), Vector2(-2778, -2112), Vector2(-2778, -1985), Vector2(-2835, -1840), Vector2(-2890, -1838), Vector2(-2908, -1760), Vector2(-2908, -1726), Vector2(-2796, -1726), Vector2(-2796, -1632), Vector2(-2822, -1632), Vector2(-2822, -1584), Vector2(-2942, -1584), Vector2(-2940, -1500), Vector2(-2958, -1447), Vector2(-2914, -1440), Vector2(-2900, -1235), Vector2(-3715, -1235), Vector2(-3705, -1400), Vector2(-3690, -1600), Vector2(-3675, -1800), Vector2(-3725, -2000), Vector2(-3775, -2200), Vector2(-3830, -2400)]
const COUR := Rect2(-2905, -1722, 106, 88)      # cour fermee du quai : courses, figures, evenements
## clotures la ou aucune facade ne ferme le secteur
const GRILLES := [[Vector2(-2782, -2116), Vector2(-2774, -1980)], [Vector2(-2836, -1842), Vector2(-2890, -1839), Vector2(-2908, -1760), Vector2(-2908, -1726), Vector2(-2796, -1726), Vector2(-2796, -1632), Vector2(-2822, -1632), Vector2(-2822, -1584), Vector2(-2943, -1584), Vector2(-2941, -1500), Vector2(-2960, -1447), Vector2(-2912, -1441)], [Vector2(-2975, -1235), Vector2(-2898, -1235)], [Vector2(-2835, -2592), Vector2(-2688, -2592)]]
const COUR_L := [Vector2(-2890, -1839), Vector2(-2908, -1760), Vector2(-2908, -1726), Vector2(-2796, -1726), Vector2(-2796, -1632), Vector2(-2822, -1632), Vector2(-2822, -1586)]      # ville ouverte : seule la cour garde sa cloture
static var _z := PackedVector2Array()
static func zone() -> PackedVector2Array:
	if _z.is_empty(): _z = PackedVector2Array(PERIM)
	return _z
static func en_cours() -> bool: return actif and Carte.VILLE == 0
static func borne() -> bool: return ferme and en_cours()      # perimetre ferme par des barrieres
static func interieur(p: Vector2) -> bool: return not en_cours() or Geometry2D.is_point_in_polygon(p, zone())
static func dans(p: Vector2) -> bool: return not borne() or interieur(p)
static func dans3(p: Vector3) -> bool: return dans(Vector2(p.x, p.z))

## --- rues : ce qui est ouvert, ce qui mene a une barriere ---
static var libre := PackedByteArray()      # rue -> 1 : ses deux carrefours sont dans le secteur
static var coupees: Array = []             # [rue, carrefour interieur]
static func regle(K: Carte) -> void:
	libre = PackedByteArray(); libre.resize(K.en.size() / 2); libre.fill(1); coupees = []
	for e in libre.size(): if not K.sens.is_empty() and absi(K.sens[e]) > 1: libre[e] = 0
	if not borne(): return
	var N := PackedByteArray(); N.resize(K.nodes.size())
	for i in K.nodes.size(): N[i] = 1 if Geometry2D.is_point_in_polygon(K.nodes[i], zone()) else 0; if N[i] == 0: K.nav.set_point_disabled(i, true)
	for e in libre.size():
		var a := N[K.en[e * 2]]; var b := N[K.en[e * 2 + 1]]
		if a + b == 2: continue
		libre[e] = 0; K.voies[e * 8 + 6] = float(int(K.voies[e * 8 + 6]) | 9); K.voies[e * 8 + 7] = float(int(K.voies[e * 8 + 7]) | 9)
		if a + b == 1: coupees.append([e, K.en[e * 2] if a == 1 else K.en[e * 2 + 1]])
	# sens qui finissent forcement devant une barriere : le trafic ne s'y engage pas (retrait de proche en proche)
	var change := true
	while change:
		change = false
		for e in libre.size():
			if libre[e] == 0: continue
			for r in 2:
				if K.drapeau(e, r == 1) & 9: continue
				var n := K.en[e * 2 + (0 if r == 1 else 1)]; var ok := false; var P := K.edge_pts(e, r == 1); var d0 := (P[-1] - P[-2]).normalized()
				for x in K.adj[n]:
					if x == e or libre[x] == 0 or K.en[x * 2] == K.en[x * 2 + 1]: continue
					var r2 := K.en[x * 2] != n; if K.drapeau(x, r2) & 9: continue
					var Q := K.edge_pts(x, r2); if d0.dot((Q[1] - Q[0]).normalized()) >= -0.75: ok = true; break
				if not ok: K.voies[e * 8 + 6 + r] = float(int(K.voies[e * 8 + 6 + r]) | 1); change = true

const POMPE := Vector3(-2896, 0, -1607)      # entre les deux ilots de la station du quai
## radars supplementaires : [rue, sens inverse, abscisse, limite]. Un second barrage a ete essaye puis retire :
## la voie du front de mer, fermee aux deux bouts, tombait de 15 a 11 km/h de moyenne en dix minutes.
static func radars(K: Carte) -> PackedFloat32Array:
	var o := PackedFloat32Array(); if not en_cours(): return o
	for q in [[12617, true, 150.0, 80.0]]: var z := _pt(K, q[0], q[1], q[2]); var a := _pt(K, q[0], q[1], q[2] - 110.0); var r := Vector2(-z[1].y, z[1].x) * (K.half(q[0]) + 1.4); var ra := Vector2(-a[1].y, a[1].x) * (K.half(q[0]) + 1.2); o.append_array([q[0], 1.0, q[3], z[0].x + r.x, z[0].y + r.y, a[0].x + ra.x, a[0].y + ra.y, z[1].x, z[1].y])
	for q in [[Vector2(-3462, -1660), Vector2(0, 1)], [Vector2(-3200, -2395), Vector2(1, 0.35)], [Vector2(-3240, -2010), Vector2(-1, 0)]]:      # Didouche, Larbi Ben M'Hidi, Pasteur : 40 km/h
		K.ouvertes = true; var A := K.nearest(q[0], [0, 2, 7]); K.ouvertes = false; var d: Vector2 = A[6] * signf((A[6] as Vector2).dot(q[1])); var r := Vector2(-d.y, d.x) * (K.half(A[0]) + 0.55); var z: Vector2 = A[3] + r; var a: Vector2 = A[3] + r - d * 30.0; o.append_array([A[0], 0.0, 40.0, z.x, z.y, a.x, a.y, d.x, d.y])
	return o
static func _pt(K: Carte, e: int, rev: bool, s: float) -> Array:
	var P := K.edge_pts(e, rev)
	for i in P.size() - 1:
		var l := P[i].distance_to(P[i + 1]); if s <= l: return [P[i].lerp(P[i + 1], s / maxf(l, 0.01)), (P[i + 1] - P[i]).normalized()]
		s -= l
	return [P[-1], (P[-1] - P[-2]).normalized()]

## --- noms des grandes rues (trace simplifie) : indications orales, GPS, dialogues ---
const RUES := [
	{n = "شارع ديدوش مراد", f = "rue Didouche-Mourad", p = [Vector2(-3400, -2020), Vector2(-3440, -1880), Vector2(-3468, -1700), Vector2(-3458, -1540), Vector2(-3445, -1350), Vector2(-3420, -1180)]},
	{n = "شارع العربي بن مهيدي", f = "rue Larbi-Ben-M’Hidi", p = [Vector2(-3730, -2560), Vector2(-3330, -2440), Vector2(-3060, -2350), Vector2(-2890, -2270)]},
	{n = "شارع محمد خميستي", f = "boulevard Mohamed-Khemisti", p = [Vector2(-3720, -2175), Vector2(-3470, -2160), Vector2(-3230, -2130), Vector2(-3040, -2075)]},
	{n = "شارع باستور", f = "rue Pasteur", p = [Vector2(-3480, -2040), Vector2(-3200, -2020), Vector2(-3050, -2000), Vector2(-2930, -1990)]},
	{n = "شارع زيغود يوسف", f = "boulevard Zighoud-Youcef", p = [Vector2(-2830, -2580), Vector2(-2865, -2400), Vector2(-2895, -2130)]},
	{n = "شارع العقيد عميروش", f = "boulevard Colonel-Amirouche", p = [Vector2(-2930, -1990), Vector2(-2975, -1800), Vector2(-3020, -1640), Vector2(-3035, -1400), Vector2(-3030, -1220)]},
	{n = "شارع كريم بلقاسم", f = "boulevard Krim-Belkacem", p = [Vector2(-3835, -2600), Vector2(-3770, -2300), Vector2(-3700, -2060), Vector2(-3635, -1790), Vector2(-3655, -1560), Vector2(-3680, -1240)]},
	{n = "شارع عبد الكريم الخطابي", f = "rue Abdelkrim-El-Khettabi", p = [Vector2(-3600, -1770), Vector2(-3430, -1820), Vector2(-3200, -1810), Vector2(-2990, -1800)]},
	{n = "شارع علي بومنجل", f = "rue Ali-Boumendjel", p = [Vector2(-3200, -2590), Vector2(-3290, -2440), Vector2(-3380, -2170)]},
	{n = "ساحة أودان", f = "place Maurice-Audin", p = [Vector2(-3341, -1432), Vector2(-3300, -1380), Vector2(-3040, -1372)]},
	{n = "واجهة البحر", f = "front de mer", p = [Vector2(-2795, -2500), Vector2(-2870, -2100), Vector2(-2945, -1800), Vector2(-2995, -1560), Vector2(-3000, -1300)]}]
static func rue(p: Vector2, r := 34.0) -> Dictionary:
	var b := {}; var bd := r
	for q in RUES: for i in q.p.size() - 1: var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, q.p[i], q.p[i + 1])); if d < bd: bd = d; b = q
	return b

## --- fermetures visibles : chantier sur les grandes rues, barrieres sur les petites, cloture sur le quai ---
var city: City; var K: Carte; var feux: StandardMaterial3D; var t := 0.0
func setup(c: City) -> void:
	city = c; K = c.K; var gba := PackedFloat32Array(); var vau := PackedFloat32Array(); var gri := PackedFloat32Array(); var gros := []
	feux = StandardMaterial3D.new(); feux.albedo_color = Color(0.9, 0.45, 0.02); feux.emission_enabled = true; feux.emission = Color(1.0, 0.5, 0.05); feux.emission_energy_multiplier = 2.0
	for q in coupees:
		var z := _barre(self, q[0], q[1], gba, vau); city.walls.append([z[0], z[1]])
		if z[2]: gros.append([q[1], q[0], z[3]])
	for L in (GRILLES if borne() else [COUR_L]):
		for i in L.size() - 1:
			var a: Vector2 = L[i]; var b: Vector2 = L[i + 1]; city.walls.append([a, b]); var m := ceili(a.distance_to(b) / 2.5); var r := (b - a).normalized()
			for j in m: _tf(gri, a.lerp(b, (j + 0.5) / m), r, Vector2(-r.y, r.x))
	_mm(_gba(), gba, 260.0); _mm(_vauban(), vau, 190.0); _mm(_grille(), gri, 230.0)
	for q in gros: _annonce(q)
	_cour()
## barriere a l'entree de la rue e, cote carrefour n : [bout, bout, grande rue, sens]
func _barre(o: Node3D, e: int, n: int, gba: PackedFloat32Array, vau: PackedFloat32Array) -> Array:
	var P := K.edge_pts(e, K.en[e * 2] != n); var ray := 0.0
	for x in K.adj[n]: if x != e: ray = maxf(ray, K.half(x))
	var s := minf(ray + 4.5, K.elen[e] * 0.5); var A := P[0]; var d := (P[1] - P[0]).normalized()
	for i in P.size() - 1:
		var L := P[i].distance_to(P[i + 1]); if s <= L: A = P[i].lerp(P[i + 1], s / maxf(L, 0.01)); d = (P[i + 1] - P[i]).normalized(); break
		s -= L; A = P[i + 1]
	var w: float = maxf(K.ea[e * 4], K.half(e) * 2.0 + 3.0) * 0.5 + 0.8; var r := Vector2(-d.y, d.x); var big := K.etype(e) in [1, 2, 4, 6, 7]
	var pas := 2.05 if big else 2.3; var nb := ceili(w * 2.0 / pas)
	for i in nb: var z := A + r * (-w + (i + 0.5) * w * 2.0 / nb); _tf(gba if big else vau, z, r, -d)
	_panneau(o, A - d * 0.7, d, big, w); return [A - r * w, A + r * w, big, d]
## travaux : la rue est fermee aux deux bouts, retiree du GPS et du trafic ; rouvre() remet tout en place
func ferme_rue(e: int, life: Life) -> Dictionary:
	var a := K.en[e * 2]; var b := K.en[e * 2 + 1]; var o := {e = e, murs = [], v = [K.voies[e * 8 + 6], K.voies[e * 8 + 7]], n = Node3D.new()}; add_child(o.n); K.nav.disconnect_points(a, b); libre[e] = 0
	for r in 2: K.voies[e * 8 + 6 + r] = float(int(K.voies[e * 8 + 6 + r]) | 9)
	for n in [a, b]:
		var gba := PackedFloat32Array(); var vau := PackedFloat32Array(); var z := _barre(o.n, e, n, gba, vau); o.murs.append(city.mur_ajoute(z[0], z[1])); var bb := AABB(Vector3(z[0].x, K.height(z[0].x, z[0].y), z[0].y), Vector3.ZERO).expand(Vector3(z[1].x, K.height(z[1].x, z[1].y) + 3.0, z[1].y)).grow(2.0)
		if not gba.is_empty(): city.mm_node(o.n, _gba(), gba, false, false, bb, true, 260.0)
		if not vau.is_empty(): city.mm_node(o.n, _vauban(), vau, false, false, bb, true, 190.0)
	for c in life.cars: if c.e == e or c.e >= 0 and c.ne == e: life._out(c)
	return o
func rouvre(o: Dictionary) -> void:
	var e: int = o.e; K.nav.connect_points(K.en[e * 2], K.en[e * 2 + 1]); libre[e] = 1; K.voies[e * 8 + 6] = o.v[0]; K.voies[e * 8 + 7] = o.v[1]
	for w in o.murs: city.mur_retire(w)
	o.n.queue_free()
func _mm(m: ArrayMesh, a: PackedFloat32Array, vue: float) -> void:      # par paves de 64 m : la distance d'affichage se mesure depuis le centre du groupe
	var C := {}
	for i in a.size() / 12:
		var k := Vector2i(floori(a[i * 12 + 3] / 64.0), floori(a[i * 12 + 11] / 64.0)); if not C.has(k): C[k] = PackedFloat32Array()
		C[k].append_array(a.slice(i * 12, i * 12 + 12))
	for k in C: city.mm_node(self, m, C[k], false, false, AABB(Vector3(k.x * 64.0 - 2.0, -6, k.y * 64.0 - 2.0), Vector3(68, 160, 68)), true, vue + 60.0)
func _tf(a: PackedFloat32Array, p: Vector2, r: Vector2, n: Vector2) -> void: a.append_array([r.x, 0.0, n.x, p.x, 0.0, 1.0, 0.0, K.height(p.x, p.y), r.y, 0.0, n.y, p.y])
func _gba() -> ArrayMesh:      # glissiere en beton et planche de chantier
	var g := Geo.new(); var M: Dictionary = city.M; var c := Color(0.52, 0.51, 0.48); g.box(M.beton, Vector3(0, 0.16, 0), Vector3(2.0, 0.32, 0.56), c); g.box(M.beton, Vector3(0, 0.56, 0), Vector3(2.0, 0.50, 0.26), c)
	for x in [-0.8, 0.8]: g.box(M.metal, Vector3(x, 1.02, 0), Vector3(0.05, 0.5, 0.05), Color(0.35, 0.35, 0.36))
	for i in 8: g.box(M.paint, Vector3(-0.875 + i * 0.25, 1.12, 0.035), Vector3(0.25, 0.20, 0.02), Color(0.72, 0.03, 0.03) if i % 2 else Color(0.88, 0.88, 0.86))
	g.box(feux, Vector3(0.0, 1.30, 0), Vector3(0.14, 0.14, 0.10)); return g.mesh()
func _vauban() -> ArrayMesh:      # barriere de police en tubes
	var g := Geo.new(); var M: Dictionary = city.M; var c := Color(0.60, 0.61, 0.62)
	for y in [0.22, 1.06]: g.tube(M.metal, Vector3(-1.08, y, 0), Vector3(1.08, y, 0), 0.019, 0.019, 6, c)
	for x in [-1.08, 1.08]: g.tube(M.metal, Vector3(x, 0.05, 0), Vector3(x, 1.08, 0), 0.019, 0.019, 6, c); g.box(M.metal, Vector3(x * 0.86, 0.02, 0), Vector3(0.05, 0.03, 0.62), c)
	for i in 13: g.tube(M.metal, Vector3(-0.96 + i * 0.16, 0.22, 0), Vector3(-0.96 + i * 0.16, 1.06, 0), 0.008, 0.008, 4, c, Vector2.ONE, false)
	return g.mesh()
func _grille() -> ArrayMesh:      # cloture verte du port sur muret
	var g := Geo.new(); var M: Dictionary = city.M; var v := Color(0.03, 0.14, 0.08); g.box(M.beton, Vector3(0, 0.2, 0), Vector3(2.52, 0.5, 0.22), Color(0.55, 0.53, 0.49)); g.box(M.paint, Vector3(1.25, 1.35, 0), Vector3(0.07, 1.9, 0.07), v)
	for y in [0.62, 1.40, 2.16]: g.box(M.paint, Vector3(0, y, 0), Vector3(2.5, 0.035, 0.03), v)
	for i in 17: g.box(M.paint, Vector3(-1.18 + i * 0.147, 1.42, 0), Vector3(0.016, 1.62, 0.016), v)
	return g.mesh()
func _lettre(p: Node3D, s: String, at: Vector3, fs: int, px: float, c := Color.WHITE) -> void:
	var l := Label3D.new(); l.text = s; l.font = load("res://assets/Tajawal-Bold.ttf"); l.font_size = fs; l.pixel_size = px; l.outline_size = 0; l.position = at; l.shaded = true; l.double_sided = false; l.modulate = c; l.visibility_range_end = 120.0; p.add_child(l)
func _panneau(o: Node3D, p: Vector2, d: Vector2, big: bool, w: float) -> void:      # regarde celui qui arrive de l'interieur
	var n := Node3D.new(); o.add_child(n); n.transform = Transform3D(Basis.looking_at(Vector3(d.x, 0, d.y), Vector3.UP), Vector3(p.x, K.height(p.x, p.y), p.y)); var g := Geo.new(); var M: Dictionary = city.M
	for q in ([-minf(w - 1.0, 3.4), minf(w - 1.0, 3.4)] if big else [0.0]):
		g.tube(M.metal, Vector3(q, 0, 0), Vector3(q, 2.1, 0), 0.03, 0.03, 6, Color(0.4, 0.4, 0.42)); g.tube(M.paint, Vector3(q, 1.95, 0.03), Vector3(q, 1.95, 0.05), 0.36, 0.36, 24, Color(0.72, 0.02, 0.02)); g.box(M.paint, Vector3(q, 1.95, 0.06), Vector3(0.50, 0.12, 0.012), Color(0.92, 0.92, 0.9))
	if big:
		g.box(M.paint, Vector3(0, 1.72, 0.02), Vector3(3.0, 0.86, 0.04), Color(0.80, 0.50, 0.02)); for x in [-1.3, 1.3]: g.tube(M.metal, Vector3(x, 0, 0), Vector3(x, 1.5, 0), 0.03, 0.03, 6, Color(0.4, 0.4, 0.42))
		_lettre(n, "طريق مغلق", Vector3(0, 1.88, 0.05), 96, 0.0040, Color(0.03, 0.03, 0.03)); _lettre(n, "ROUTE BARRÉE  ·  DÉVIATION", Vector3(0, 1.50, 0.05), 48, 0.0034, Color(0.03, 0.03, 0.03))
	g.node(n, true, 170.0)
func _annonce(q: Array) -> void:      # avant le dernier carrefour : la rue en face est fermee
	var n: int = q[0]; var d: Vector2 = q[2]; var b := -1; var bw := 0.55; var br := false
	for x in K.adj[n]:
		if x == q[1] or libre[x] == 0: continue
		var r2 := K.en[x * 2 + 1] != n; var P := K.edge_pts(x, r2); var w := (P[-1] - P[-2]).normalized().dot(d); if w > bw: bw = w; b = x; br = r2
	if b < 0: return
	var P := K.edge_pts(b, br); var L := K.elen[b]; var s := maxf(L - 48.0, L * 0.35); var A := P[0]; var f := d
	for i in P.size() - 1:
		var l := P[i].distance_to(P[i + 1]); if s <= l: A = P[i].lerp(P[i + 1], s / maxf(l, 0.01)); f = (P[i + 1] - P[i]).normalized(); break
		s -= l
	var z := A + Vector2(-f.y, f.x) * (K.half(b) + 0.9); var o := Node3D.new(); add_child(o); o.transform = Transform3D(Basis.looking_at(Vector3(f.x, 0, f.y), Vector3.UP), Vector3(z.x, K.height(z.x, z.y) + City.CURB, z.y)); var g := Geo.new(); var M: Dictionary = city.M
	for x in [-0.6, 0.6]: g.tube(M.metal, Vector3(x, 0, -0.03), Vector3(x, 2.75, -0.03), 0.035, 0.035, 6, Color(0.42, 0.43, 0.44))
	g.box(M.paint, Vector3(0, 2.25, 0), Vector3(1.7, 1.0, 0.04), Color(0.80, 0.50, 0.02)); g.node(o, false, 200.0); _lettre(o, "الطريق مغلق أمامك\nخذ التحويلة", Vector3(0, 2.36, 0.03), 60, 0.0036, Color(0.03, 0.03, 0.03)); _lettre(o, "ROUTE BARRÉE · DÉVIATION", Vector3(0, 1.88, 0.03), 40, 0.0030, Color(0.03, 0.03, 0.03)); city.circles.append(Vector3(z.x, z.y, 0.6))

## cour fermee : enrobe, circuit, pneus et cones. Le trace sert aux courses et aux defis.
static var piste := PackedVector2Array()
static func trace() -> PackedVector2Array:      # boucle dans le sens de la marche, un point tous les 2 m environ
	if not piste.is_empty(): return piste
	var c := COUR.get_center(); var A := [Vector2(-40, 30), Vector2(-42, 8), Vector2(-36, -24), Vector2(-14, -33), Vector2(4, -22), Vector2(10, -4), Vector2(24, -8), Vector2(30, -28), Vector2(43, -26), Vector2(45, 0), Vector2(42, 27), Vector2(22, 33), Vector2(4, 22), Vector2(-16, 26)]
	var n := A.size()
	for i in n:
		for k in 12: piste.append(c + (A[i] as Vector2).cubic_interpolate(A[(i + 1) % n], A[(i - 1 + n) % n], A[(i + 2) % n], k / 12.0))
	return piste
func _cour() -> void:
	var g := Geo.new(); var M: Dictionary = city.M; var y := 0.03; g.top(M.road, COUR.position.x, COUR.position.y, COUR.end.x, COUR.end.y, y, 0.34); g.top(M.road, -2948.0, -1634.0, -2822.5, -1584.5, 0.014, 0.34); var T := trace(); var pn := PackedFloat32Array(); var n := T.size()
	for i in n:
		var a := T[i]; var b := T[(i + 1) % n]; var d := (b - a).normalized(); var r := Vector2(-d.y, d.x)
		if i % 4 < 2: for s in [-4.6, 4.6]: var z: Vector2 = a.lerp(b, 0.5) + r * s; g.quad(M.paint, Vector3(z.x - d.x * 0.7 + r.x * 0.08, y + 0.012, z.y - d.y * 0.7 + r.y * 0.08), Vector3(z.x + d.x * 0.7 + r.x * 0.08, y + 0.012, z.y + d.y * 0.7 + r.y * 0.08), Vector3(z.x + d.x * 0.7 - r.x * 0.08, y + 0.012, z.y + d.y * 0.7 - r.y * 0.08), Vector3(z.x - d.x * 0.7 - r.x * 0.08, y + 0.012, z.y - d.y * 0.7 - r.y * 0.08), Rect2(0, 0, 1, 1), Color(0.75, 0.75, 0.72))
	for q in [[COUR.position, Vector2(COUR.end.x, COUR.position.y)], [Vector2(COUR.end.x, COUR.position.y), COUR.end], [COUR.position, Vector2(COUR.position.x, COUR.end.y)]]:
		var m := int((q[0] as Vector2).distance_to(q[1]) / 3.0)
		for i in m: var z: Vector2 = (q[0] as Vector2).lerp(q[1], (i + 0.5) / m).move_toward(COUR.get_center(), 1.6); _tf(pn, z, Vector2.RIGHT, Vector2.DOWN)
	var s := T[0]; var d0 := (T[1] - T[0]).normalized(); var r0 := Vector2(-d0.y, d0.x)      # ligne de depart en damier
	for i in 12: for j in 2: var z := s + r0 * (-4.4 + i * 0.8) + d0 * (j * 0.5); g.top(M.paint, z.x - 0.36, z.y - 0.22, z.x + 0.36, z.y + 0.22, y + 0.016, 1.0, Color(0.85, 0.85, 0.83) if (i + j) % 2 else Color(0.02, 0.02, 0.02))
	g.node(self, false, 260.0)
	var p := Geo.new(); for i in 3: p.tube(M.paint, Vector3(0, i * 0.21, 0), Vector3(0, i * 0.21 + 0.2, 0), 0.33, 0.33, 12, [Color(0.75, 0.75, 0.73), Color(0.02, 0.02, 0.02), Color(0.60, 0.03, 0.03)][i])
	_mm(p.mesh(), pn, 180.0)
	var o := Node3D.new(); add_child(o); o.position = Vector3(COUR.get_center().x, 0, COUR.end.y - 0.5); _lettre(o, "ساحة الموتو  ·  LA COUR", Vector3(0, 3.0, 0.1), 110, 0.007)
	for q in [Vector2(-2902, -1719), Vector2(-2802, -1719), Vector2(-2902, -1640), Vector2(-2802, -1640)]:
		var l := SpotLight3D.new(); l.position = Vector3(q.x, 9.0, q.y); add_child(l); l.look_at(Vector3(lerpf(q.x, COUR.get_center().x, 0.5), 0, lerpf(q.y, COUR.get_center().y, 0.5))); l.spot_range = 60.0; l.spot_angle = 58.0; l.light_color = Color(1.0, 0.95, 0.86); l.light_energy = 0.0; l.visible = false; l.set_meta("e", 16.0); l.distance_fade_enabled = true; l.distance_fade_begin = 130.0; city.st_lights.append(l)
		var g2 := Geo.new(); g2.tube(M.metal, Vector3(q.x, 0, q.y), Vector3(q.x, 9.0, q.y), 0.10, 0.07, 8, Color(0.42, 0.43, 0.44)); g2.box(M.lamp, Vector3(q.x, 9.05, q.y), Vector3(0.9, 0.25, 0.4), Color(1, 0.96, 0.88)); g2.node(self, true, 300.0); city.circles.append(Vector3(q.x, q.y, 0.25))

## conteneurs, murs et ronds de la carte poses la ou se trouvent maintenant la cour, la station et la superette
const VIDE := [Rect2(-2908, -1726, 113, 96), Rect2(-2914, -1632, 94, 50)]
static func _vide(x: float, z: float) -> bool: return VIDE.any(func(r): return r.has_point(Vector2(x, z)))
static func degage(a: PackedFloat32Array, n: int, ix: int, iz: int, o := Vector3.ZERO) -> PackedFloat32Array:
	if not en_cours() or a.is_empty() or not VIDE.any(func(r): return r.grow(300.0).has_point(Vector2(a[ix] + o.x, a[iz] + o.z))): return a
	var r := PackedFloat32Array()
	for i in a.size() / n: if not _vide(a[i * n + ix] + o.x, a[i * n + iz] + o.z): r.append_array(a.slice(i * n, i * n + n))
	return r

func _process(dt: float) -> void: t += dt; feux.emission_energy_multiplier = 3.0 if fposmod(t, 1.1) < 0.45 else 0.15

## --- adresses du centre : une devanture tous les 90 m environ, toujours au bord d'une rue ouverte ---
const NOMS := [["حانوت عمي صالح", "Épicerie Ammi Salah", "ep"], ["بيتزيريا النخيل", "Pizzeria Les Palmiers", "pz"], ["خبازة لالة الزهرة", "Boulangerie Lalla Zohra", "bl"], ["قهوة الرايس", "Café Raïs", "cf"], ["صيدلية الشفاء", "Pharmacie Ech-Chifa", "ph"], ["زهور البهجة", "Fleurs El Bahdja", "fl"], ["ستوديو وليد للتصوير", "Studio photo Walid", "st"], ["قطع غيار مهدي", "Pièces moto Mehdi", "pm"], ["بيتزيريا فيزوف", "Pizzeria Vésuve", "pz"], ["مكتبة الجيل", "Librairie El Djil", "li"], ["ملابس سارة", "Mode Sarah", "vt"], ["عمارة 14", "Immeuble 14", "im"], ["عمارة الورود", "Résidence des Roses", "im"], ["عمارة 27", "Immeuble 27", "im"], ["خضار بلال", "Primeur Bilal", "fr"], ["مطعم القعدة", "Restaurant El Gaâda", "rs"], ["حلويات سيليا", "Pâtisserie Célia", "pt"], ["مغسلة النظافة", "Station de lavage", "lv"], ["وكالة الأمان", "Assurance El Amane", "as"], ["بنك البهجة", "Banque El Bahdja", "bq"], ["وكالة دار", "Agence immobilière Dar", "ag"], ["قاعة الحفلات اللؤلؤة", "Salle des fêtes La Perle", "sf"], ["جزارة الأصيل", "Boucherie El Assil", "bc"], ["هاتف نبيل", "Téléphonie Nabil", "tl"], ["نظارات النور", "Optique Ennour", "op"], ["عيادة الدكتور فريد", "Cabinet du Dr Farid", "cl"], ["مجوهرات القصبة", "Bijouterie de la Casbah", "bj"], ["خياطة خالتي زهرة", "Couture Khalti Zohra", "ct"], ["عمارة البريد", "Immeuble de la Poste", "im"], ["عمارة 8", "Immeuble 8", "im"], ["مدرسة السياقة", "Auto-école", "ae"], ["مخزن الجملة", "Dépôt de gros", "dp"], ["نادي الموتو", "Club moto", "cb"], ["محل للكراء", "Local à louer", "lc"], ["محل زاوية أودان", "Local d’angle Audin", "lc"], ["كراج قديم", "Ancien atelier", "ga"], ["عمارة الوالدين", "Chez les parents", "im"], ["استوديو للكراء", "Studio à louer", "im"], ["شقة التيليملي", "Appartement Télemly", "im"], ["فورْيان البلدية", "Fourrière communale", "fo"]]
static func _adresse(c: City, k: int, e: int) -> void:
	var K := c.K; var P := K.edge_pts(e); var s := K.elen[e] * 0.5; var A := P[0]; var d := Vector2.RIGHT
	for i in P.size() - 1:
		var l := P[i].distance_to(P[i + 1]); if s <= l: A = P[i].lerp(P[i + 1], s / maxf(l, 0.01)); d = (P[i + 1] - P[i]).normalized(); break
		s -= l
	var q := A + Vector2(-d.y, d.x) * maxf(0.9, K.half(e) - 1.3); var b = null; var bd := 1e9
	for z in c.places: if z.main: var g: float = Vector2(z.pos.x, z.pos.z).distance_to(q); if g < bd: bd = g; b = z
	var ru := rue(q); c.places.append({name = NOMS[k][0], fr = NOMS[k][1], genre = NOMS[k][2], pos = Vector3(q.x, K.height(q.x, q.y), q.y), main = false, quarter = ru.n if not ru.is_empty() else b.name, c = q, r = Vector2(-d.y, d.x), trot = K.half(e), rue = e})
## ville ouverte : les adresses des missions gardent exactement leur place (rue de chaque devanture de NOMS)
const RUES_NOMS := [847, 1034, 685, 772, 1104, 691, 1283, 1223, 1151, 1400, 662, 2096, 660, 825, 2089, 1090, 2120, 1470, 671, 1356, 971, 1385, 1186, 1841, 1819, 1759, 1504, 2098, 909, 1953, 888, 1678, 647, 803, 1585, 1671, 959, 754, 797, 1969]
static func adresses(c: City) -> void:
	if not borne():
		for k in NOMS.size(): _adresse(c, k, RUES_NOMS[k])
		return
	var K := c.K; var L := []; var pris: Array = c.places.map(func(q): return Vector2(q.pos.x, q.pos.z)); var rg := RandomNumberGenerator.new(); rg.seed = 1962
	for e in libre.size(): if libre[e] == 1 and K.etype(e) in [0, 2, 7] and K.elen[e] > 34.0 and K.drapeau(e, false) & 1 == 0: L.append(e)
	for i in range(L.size() - 1, 0, -1): var j := rg.randi() % (i + 1); var x = L[i]; L[i] = L[j]; L[j] = x
	var k := 0; var ec := 135.0
	while k < NOMS.size() and ec > 40.0:
		for e in L:
			if k >= NOMS.size(): break
			var P := K.edge_pts(e); var s := K.elen[e] * 0.5; var A := P[0]; var d := Vector2.RIGHT
			for i in P.size() - 1:
				var l := P[i].distance_to(P[i + 1]); if s <= l: A = P[i].lerp(P[i + 1], s / maxf(l, 0.01)); d = (P[i + 1] - P[i]).normalized(); break
				s -= l
			var q := A + Vector2(-d.y, d.x) * maxf(0.9, K.half(e) - 1.3); if pris.any(func(z): return z.distance_to(q) < ec): continue
			pris.append(q); var b = null; var bd := 1e9
			for z in c.places: if z.main: var g: float = Vector2(z.pos.x, z.pos.z).distance_to(q); if g < bd: bd = g; b = z
			var ru := rue(q); c.places.append({name = NOMS[k][0], fr = NOMS[k][1], genre = NOMS[k][2], pos = Vector3(q.x, K.height(q.x, q.y), q.y), main = false, quarter = ru.n if not ru.is_empty() else b.name, c = q, r = Vector2(-d.y, d.x), trot = K.half(e), rue = e}); k += 1
		ec *= 0.8
