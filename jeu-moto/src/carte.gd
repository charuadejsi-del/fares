class_name Carte
extends RefCounted
## Plan de la ville : relief, rues, lieux et itineraires. Donnees preparees par tools/carte (Alger) et tools/cst (Constantine).
static var VILLE := 0                    # 0 : Alger ; 1 : Constantine
static var DIR := "res://carte/"
static var X0 := -4480.0
static var Z0 := -3200.0
static var X1 := 5280.0
static var Z1 := 3200.0
const T := 160.0
static var G := 8.0
static var NX := 1221
static var NZ := 801
static var TX := 61
static var TZ := 40
const PAUSE := true      # Constantine en pause : cachee du menu et absente des telechargements (DZ_VILLE=1 pour y travailler)
static func dispo(v: int) -> bool: return v == 0 or (v == 1 and (not PAUSE or OS.get_environment("DZ_VILLE") == "1") and FileAccess.file_exists("res://carte/cst/reseau.bin"))
static func choisir(v: int) -> void:
	VILLE = v if dispo(v) else 0
	if VILLE == 1: DIR = "res://carte/cst/"; X0 = -1280.0; Z0 = -1600.0; X1 = 1280.0; Z1 = 2400.0; G = 4.0; NX = 641; NZ = 1001; TX = 16; TZ = 25
	else: DIR = "res://carte/"; X0 = -4480.0; Z0 = -3200.0; X1 = 5280.0; Z1 = 3200.0; G = 8.0; NX = 1221; NZ = 801; TX = 61; TZ = 40
var ys := PackedFloat32Array()            # hauteur de la chaussee en chaque point de rue (Constantine)
var sens := PackedInt32Array()            # rue -> 0 double sens, 1 sens des points, -1 sens inverse
var vit := PackedInt32Array()             # rue -> vitesse permise (Constantine)
var tgrid := {}                           # case de 8 m -> [tablier, segment, ...]
var cercle := {}                          # rue de giratoire -> numero du giratoire
var cercle_l := PackedFloat32Array()      # longueur de chaque giratoire
var by_dir := {}                          # carrefour a * 100000 + b -> rue, dans le sens autorise
var tab: Array = []                       # tabliers de ponts : [demi-largeur, points (x, y, z), emprise]
var J: Dictionary
var nodes: PackedVector2Array            # carrefours
var en: PackedInt32Array                 # rue -> 2 carrefours
var ea: PackedFloat32Array               # rue -> largeur entre facades, demi-chaussee, trottoir, type
var eo: PackedInt32Array                 # rue -> premier point
var pts: PackedVector2Array
var elen := PackedFloat32Array()
var adj: Array = []                      # carrefour -> rues
var hill: PackedFloat32Array             # montee du Maqam : x, z, y, talus g, talus d, abscisse
var axe: PackedFloat32Array              # rocade : x, z, dx, dz tous les 16 m
var hp: PackedFloat32Array               # relief (conduite)
var hv: PackedFloat32Array               # relief (image) : abaisse sous les dalles et la montee
var grid := {}
var ouvertes := false                    # vrai : nearest() ne rend que les rues ouvertes du secteur
var by_pair := {}
var nav := AStar2D.new()
var feux := {}
var voies: PackedFloat32Array            # rue -> ecarts des voies a l'axe (aller 1, 2, retour 1, 2), largeur libre, nombre de voies (carte/voies.bin)

static func unpack(path: String) -> PackedByteArray:
	var f := FileAccess.open(path, FileAccess.READ); f.get_32(); var n := f.get_32(); return f.get_buffer(f.get_length() - 8).decompress(n, FileAccess.COMPRESSION_ZSTD)

func _init() -> void:
	var b := unpack(DIR + "reseau.bin"); var nj := b.decode_u32(0); J = JSON.parse_string(b.slice(4, 4 + nj).get_string_from_utf8()); var o := 4 + nj; var P: Array = []
	for n in J.parts: P.append(b.slice(o, o + int(n))); o += int(n)
	nodes = P[0].to_vector2_array(); en = P[1].to_int32_array(); ea = P[2].to_float32_array(); eo = P[3].to_int32_array(); pts = P[4].to_vector2_array(); hill = P[5].to_float32_array(); axe = P[6].to_float32_array(); hp = P[7].to_float32_array(); hv = P[8].to_float32_array()
	if P.size() > 10: ys = P[9].to_float32_array(); sens = P[10].to_int32_array(); vit = P[11].to_int32_array()
	for d in J.get("tabliers", []):
		var a: Array = d.p; var Q := PackedVector3Array(); var r := Rect2(Vector2(a[0], a[1]), Vector2.ZERO)
		for i in a.size() / 3: Q.append(Vector3(a[i * 3], a[i * 3 + 2], a[i * 3 + 1])); r = r.expand(Vector2(a[i * 3], a[i * 3 + 1]))
		var h := float(d.h); var ti := tab.size(); tab.append([h, Q, r.grow(h + 1.0), int(d.get("e", -1)), int(d.get("g", 0)) == 1])
		for i in Q.size() - 1:
			var lo := Vector2(minf(Q[i].x, Q[i + 1].x), minf(Q[i].z, Q[i + 1].z)) - Vector2(h, h); var hi := Vector2(maxf(Q[i].x, Q[i + 1].x), maxf(Q[i].z, Q[i + 1].z)) + Vector2(h, h)
			for x in range(floori(lo.x / 8.0), floori(hi.x / 8.0) + 1):
				for z in range(floori(lo.y / 8.0), floori(hi.y / 8.0) + 1):
					var k := x * 100000 + z; if not tgrid.has(k): tgrid[k] = PackedInt32Array()
					tgrid[k].append(ti); tgrid[k].append(i)
	adj.resize(nodes.size()); for i in nodes.size(): adj[i] = PackedInt32Array()
	nav.reserve_space(nodes.size())
	for i in nodes.size(): nav.add_point(i, nodes[i], 1.35)
	for e in en.size() / 2:
		var a := en[e * 2]; var c := en[e * 2 + 1]; adj[a].append(e); adj[c].append(e); var L := 0.0
		for i in range(eo[e], eo[e + 1] - 1):
			var p := pts[i]; var q := pts[i + 1]; L += p.distance_to(q)
			for x in range(floori(minf(p.x, q.x) / 64.0), floori(maxf(p.x, q.x) / 64.0) + 1):
				for z in range(floori(minf(p.y, q.y) / 64.0), floori(maxf(p.y, q.y) / 64.0) + 1):
					var k := x * 100000 + z; if not grid.has(k): grid[k] = PackedInt32Array()
					if grid[k].is_empty() or grid[k][grid[k].size() - 1] != e: grid[k].append(e)
		elen.append(L); var sn := sens[e] if not sens.is_empty() else 0
		if a != c and sn == 0: nav.connect_points(a, c)
		elif a != c and absi(sn) == 1: nav.connect_points(a if sn > 0 else c, c if sn > 0 else a, false)
		if absi(sn) > 1: continue      # rue fermee aux voitures
		if sn >= 0: var kd := a * 100000 + c; if not by_dir.has(kd) or elen[by_dir[kd]] > L: by_dir[kd] = e
		if sn <= 0: var kd := c * 100000 + a; if not by_dir.has(kd) or elen[by_dir[kd]] > L: by_dir[kd] = e
		var pk := mini(a, c) * 100000 + maxi(a, c); if not by_pair.has(pk) or elen[by_pair[pk]] > L: by_pair[pk] = e
		if ea[e * 4 + 3] in [1.0, 2.0, 6.0]: nav.set_point_weight_scale(a, 1.0); nav.set_point_weight_scale(c, 1.0)
	for n in J.feux: feux[int(n)] = true
	voies = FileAccess.get_file_as_bytes(DIR + "voies.bin").to_float32_array(); Centre.regle(self)
	if not sens.is_empty():
		for e in en.size() / 2:
			if cercle.has(e) or not (drapeau(e, false) & 4 or drapeau(e, true) & 4): continue
			var g := cercle_l.size(); cercle_l.append(0.0); var F := [e]
			while not F.is_empty():
				var x: int = F.pop_back(); if cercle.has(x): continue
				cercle[x] = g; cercle_l[g] += elen[x]
				for k in 2: for z in adj[en[x * 2 + k]]: if not cercle.has(z) and (drapeau(z, false) & 4 or drapeau(z, true) & 4): F.append(z)

func etype(e: int) -> int: return int(ea[e * 4 + 3])
func half(e: int) -> float: return ea[e * 4 + 1]
## voies par sens, ecart d'une voie a l'axe (a droite du sens de marche), largeur libre entre voitures garees
func nlanes(e: int) -> int: return 3 if etype(e) == 1 else maxi(1, int(voies[e * 8 + 5]))
func lane(e: int, rev: bool, ln: int) -> float:
	if etype(e) == 1: return [3.65, 7.75, 11.85][ln % 3]
	if voies[e * 8 + 5] < 0.5: return clampf(half(e) * 0.5, 1.3, 2.2)
	return voies[e * 8 + (2 if rev else 0) + (ln % 2 if nlanes(e) > 1 else 0)]
func drapeau(e: int, rev: bool) -> int: return int(voies[e * 8 + (7 if rev else 6)])      # 1 : sans issue ; 2 : praticable par un bus
func wide(e: int) -> float: return voies[e * 8 + 4]

func height(x: float, z: float, g: PackedFloat32Array = hp) -> float:
	if VILLE == 0 and x > 2950.0 and x < 3180.0 and z > 2030.0 and z < 2660.0: for p in J.ponts: if x > p[0] - 6.0 and x < p[2] + 6.0 and z < p[1] and z > p[5]: return 0.03
	var a := clampf((x - X0) / G, 0.0, NX - 1.001); var b := clampf((z - Z0) / G, 0.0, NZ - 1.001); var i := int(a); var j := int(b); var u := a - i; var v := b - j; var k := j * NX + i
	var h0 := g[k]; var h2 := g[k + NX + 1]
	if u >= v: var h1 := g[k + 1]; return h0 + (h1 - h0) * u + (h2 - h1) * v
	var h3 := g[k + NX]; return h0 + (h2 - h3) * u + (h3 - h0) * v

## tablier de pont a cet endroit, si l'on roule dessus (y au-dessus de la dalle, ou a moins de 2,2 m dessous) : [hauteur, ecart a l'axe, demi-largeur, normale] ou []
func tablier(x: float, y: float, z: float, tol := 0.8, rues := []) -> Array:      # rues : tabliers de ces rues seulement (voitures)
	var cs = tgrid.get(floori(x / 8.0) * 100000 + floori(z / 8.0)); if cs == null: return []
	var best := []; var p := Vector2(x, z)
	for kc in range(0, cs.size(), 2):
			var t: Array = tab[cs[kc]]; if not rues.is_empty() and not t[3] in rues: continue
			if t[4] and rues.is_empty() and y > t[1][0].y + 5.5 + absf(t[1][-1].y - t[1][0].y): continue      # au-dessus d'une galerie : on est sur la colline
			var Q: PackedVector3Array = t[1]; var i: int = cs[kc + 1]
			var a := Vector2(Q[i].x, Q[i].z); var ab := Vector2(Q[i + 1].x, Q[i + 1].z) - a; var u := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0); var c := a + ab * u; if p.distance_to(c) > t[0]: continue
			var h := lerpf(Q[i].y, Q[i + 1].y, u); if y < h - tol: continue
			if best.is_empty() or absf(y - h) < absf(y - best[0]): var n := Vector2(-ab.y, ab.x).normalized(); best = [h, (p - c).dot(n), t[0], n, minf(c.distance_to(Vector2(Q[0].x, Q[0].z)), c.distance_to(Vector2(Q[Q.size() - 1].x, Q[Q.size() - 1].z)))]      # dernier : distance au bout le plus proche
	return best

## rue la plus proche : [rue, segment, t, point, distance, cote (+ a droite), direction]
## hauteur de la chaussee a l'abscisse s de la rue e (points regulierement espaces)
func prof(e: int, s: float) -> float:
	if ys.is_empty():
		var q := edge_pts(e); var r := s
		for i in q.size() - 1:
			var L := q[i].distance_to(q[i + 1])
			if r <= L or i == q.size() - 2: var z := q[i].lerp(q[i + 1], clampf(r / maxf(L, 0.01), 0.0, 1.0)); return height(z.x, z.y)
			r -= L
	var n := eo[e + 1] - eo[e]; var f := clampf(s / maxf(elen[e], 0.1), 0.0, 1.0) * (n - 1); var i := mini(int(f), n - 2); return lerpf(ys[eo[e] + i], ys[eo[e] + i + 1], f - i)
## la rue peut-elle etre prise dans ce sens ? (sens unique, bout de carte)
func permis(e: int, rev: bool) -> bool: return drapeau(e, rev) & 9 == 0
func rond(e: int, rev: bool) -> bool: return drapeau(e, rev) & 4 != 0
func _seg(a: int, b: int) -> int: return by_dir[a * 100000 + b] if by_dir.has(a * 100000 + b) else by_pair[mini(a, b) * 100000 + maxi(a, b)]
## y : altitude de celui qui cherche ; une rue d'un autre etage (pont, ravin) n'est pas retenue
func nearest(p: Vector2, types := [], y := INF) -> Array:
	var best := []; var bd := 1e18; var cx := floori(p.x / 64.0); var cz := floori(p.y / 64.0); var seen := {}
	for r in 9:
		for x in range(cx - r, cx + r + 1):
			for z in range(cz - r, cz + r + 1):
				if maxi(absi(x - cx), absi(z - cz)) != r: continue
				for e in grid.get(x * 100000 + z, PackedInt32Array()):
					if seen.has(e): continue
					seen[e] = true
					if not types.is_empty() and not etype(e) in types or ouvertes and Centre.libre[e] == 0: continue
					for i in range(eo[e], eo[e + 1] - 1):
						var a := pts[i]; var d := pts[i + 1] - a; var t := clampf((p - a).dot(d) / maxf(d.length_squared(), 0.0001), 0.0, 1.0); var q := a + d * t; var m := p.distance_squared_to(q)
						if m < bd and (y == INF or ys.is_empty() or absf(lerpf(ys[i], ys[i + 1], t) - y) < 3.6): bd = m; best = [e, i - eo[e], t, q, 0.0, 0.0, d]
		if not best.is_empty() and sqrt(bd) < r * 64.0: break
	if best.is_empty(): return best
	best[4] = sqrt(bd); var f: Vector2 = best[6].normalized(); best[6] = f; best[5] = (p - best[3]).dot(Vector2(-f.y, f.x)); return best

## ce point est-il sur une chaussee, quelle que soit la rue ? marge : metres ajoutes de chaque cote (negatif : vraiment dedans)
func sur_chaussee(p: Vector2, marge := 0.0, y := INF) -> bool:
	var cx := floori(p.x / 64.0); var cz := floori(p.y / 64.0)
	for x in range(cx - 1, cx + 2):
		for z in range(cz - 1, cz + 2):
			for e in grid.get(x * 100000 + z, PackedInt32Array()):
				var h := half(e) + marge
				for i in range(eo[e], eo[e + 1] - 1):
					if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1])) < h * h and (y == INF or ys.is_empty() or absf(ys[i] - y) < 3.6): return true
	return false
func edge_pts(e: int, rev := false) -> PackedVector2Array:
	var o := pts.slice(eo[e], eo[e + 1]); if rev: o.reverse()
	return o

## la rocade a deux chaussees : le trajet suit celle de droite
func shifted(o: PackedVector2Array, off: float) -> PackedVector2Array:
	var r := PackedVector2Array(); var n := o.size()
	for i in n: var d := (o[mini(i + 1, n - 1)] - o[maxi(i - 1, 0)]).normalized(); r.append(o[i] + Vector2(-d.y, d.x) * off)
	return r

func route(from: Vector2, to: Vector2, fwd := Vector2.ZERO, y := INF) -> PackedVector2Array:
	var A := nearest(from, [1, 2], y); if A.is_empty() or A[4] > half(A[0]) + 1.5: A = nearest(from, [], y)
	if A.is_empty(): A = nearest(from)      # depart sur la grande voie ou l'on roule, pas sur la bretelle voisine
	var B := nearest(to); if A.is_empty() or B.is_empty(): return PackedVector2Array([from, to])
	var ea_: int = A[0]; var eb: int = B[0]; var pa := edge_pts(ea_); var pb := edge_pts(eb); var out := PackedVector2Array()
	if ea_ == eb and not (etype(ea_) == 1):
		out.append(A[3]); var i0: int = A[1]; var i1: int = B[1]
		if i0 < i1: for i in range(i0 + 1, i1 + 1): out.append(pa[i])
		elif i0 > i1: for i in range(i0, i1, -1): out.append(pa[i])
		out.append(B[3]); return out
	var sa := 0.0; for i in A[1]: sa += pa[i].distance_to(pa[i + 1])
	sa += pa[A[1]].distance_to(A[3]); var sb := 0.0; for i in B[1]: sb += pb[i].distance_to(pb[i + 1])
	sb += pb[B[1]].distance_to(B[3]); var best := 1e18; var bi := PackedInt64Array(); var ends := []
	for u in 2:
		var na := en[ea_ * 2 + u]; var ca := sa if u == 0 else elen[ea_] - sa; var dir: Vector2 = (-A[6] if u == 0 else A[6])
		if fwd != Vector2.ZERO and dir.dot(fwd) < -0.3: ca += 40.0 if etype(ea_) != 1 else 900.0
		for v in 2:
			var nb := en[eb * 2 + v]; var cb := sb if v == 0 else elen[eb] - sb; if etype(eb) == 1 and v == (0 if B[5] > 0.0 else 1) and false: cb += 500.0
			var ids := nav.get_id_path(na, nb); if ids.is_empty(): continue
			var L := ca + cb; for i in ids.size() - 1: L += elen[_seg(ids[i], ids[i + 1])]
			if not sens.is_empty(): L += (600.0 if drapeau(ea_, u == 0) & 8 else 0.0) + (600.0 if drapeau(eb, v == 1) & 8 else 0.0)      # contresens
			if L < best: best = L; bi = ids; ends = [u, v]
	if ends.is_empty(): return PackedVector2Array([from, to])
	# pas d'aller-retour sur la meme rue : on part directement du bon cote, et on arrive sans depasser
	if bi.size() > 1 and etype(ea_) != 1 and _seg(bi[0], bi[1]) == ea_: bi.remove_at(0); ends[0] = 1 - ends[0]
	if bi.size() > 1 and etype(eb) != 1 and _seg(bi[-2], bi[-1]) == eb: bi.remove_at(bi.size() - 1); ends[1] = 1 - ends[1]
	var add := func(o: PackedVector2Array, ty: int): out.append_array(shifted(o, 7.75) if ty == 1 else o)
	var h := PackedVector2Array([A[3]])
	if ends[0] == 0: for i in range(A[1], -1, -1): h.append(pa[i])
	else: for i in range(A[1] + 1, pa.size()): h.append(pa[i])
	add.call(h, etype(ea_))
	for i in bi.size() - 1:
		var e: int = _seg(bi[i], bi[i + 1]); add.call(edge_pts(e, en[e * 2] != bi[i]), etype(e))
	h = PackedVector2Array()
	if ends[1] == 0: for i in B[1] + 1: h.append(pb[i])
	else: for i in range(pb.size() - 1, B[1], -1): h.append(pb[i])
	h.append(B[3]); add.call(h, etype(eb))
	var k := 1
	while k < out.size() - 1:      # efface les pointes : un point ou la ligne revient exactement sur ses pas
		var u := out[k] - out[k - 1]; var w := out[k + 1] - out[k]
		if u.length() < 0.05 or (w.length() > 0.05 and u.normalized().dot(w.normalized()) < -0.94): out.remove_at(k); k = maxi(1, k - 1)
		else: k += 1
	return out

## point de la rocade a l'abscisse s, decale de v (+ vers la ville) : [position, direction]
func rocade(s: float, v: float) -> Array:
	var f := clampf((s + 64.0) / 16.0, 0.0, axe.size() / 4 - 1.001); var i := int(f); var t := f - i; var k := i * 4
	var p := Vector2(axe[k], axe[k + 1]).lerp(Vector2(axe[k + 4], axe[k + 5]), t); var d := Vector2(axe[k + 2], axe[k + 3]).lerp(Vector2(axe[k + 6], axe[k + 7]), t).normalized(); return [p + Vector2(-d.y, d.x) * v, d]
