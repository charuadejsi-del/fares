class_name Volant
extends RefCounted
## Conduite des voitures de police en poursuite : une vraie voiture (empattement, braquage, adherence), un conducteur qui regarde loin devant,
## choisit le cote libre, freine avant les virages, coupe au plus court quand il voit la moto, fait marche arriere s'il est coince.
## Le trace du joueur ne sert que d'indication : il est ramene sur la chaussee, la voiture ne monte plus sur les trottoirs et ne traverse plus rien.
const ADH := 7.2      # acceleration laterale tenue, m/s2
var g: Garde; var c; var q: Dictionary; var br := 0.0; var coince := 0.0; var recule := 0.0; var essais := 0; var perdu := 0.0; var repos := 0.0; var off := 0.0; var bouche := 99.0; var bv := 0.0; var fr := 0; var direct := false; var dt_ := 0.016; var sens := 1.0; var journal := {}
func _init(garde: Garde, chasse: Dictionary) -> void: g = garde; q = chasse; c = chasse.c; fr = chasse.rang
func note(k: String) -> void: journal[k] = int(journal.get(k, 0)) + 1
static func v2(p: Vector3) -> Vector2: return Vector2(p.x, p.z)
func cap() -> Vector2: var d: Vector2 = c.fp - c.rp; return d.normalized() if d.length_squared() > 0.01 else v2(c.dir)

func tick(dt: float, keep: float, gare: bool) -> void:
	dt_ = dt; fr += 1; var T := g.trail; var n := T.size(); var b := g.bike; var pv := absf(b.v); var pl := 1.0 if b.auto == null else b.auto.hl; keep += pl - 1.0 + (0.0 if gare else 0.20 * pv)      # distance comptee depuis son pare-chocs arriere, et plus grande quand on roule vite
	var F: Vector2 = c.fp; var u := cap(); var r := Vector2(-u.y, u.x); var wb: float = c.zf + c.za
	if n < 2: c.v = move_toward(c.v, 0.0, 8.0 * dt); _roule(dt, 0.0); return
	# ou en est-il sur le trace
	var i0: int = clampi(q.i, 0, n - 2); var bi := i0; var bd := 1e9
	for i in range(maxi(0, i0 - 4), mini(n - 1, i0 + 30)):
		var d := F.distance_squared_to(Geometry2D.get_closest_point_to_segment(F, v2(T[i]), v2(T[i + 1]))); if d < bd: bd = d; bi = i
	q.i = bi; var gap := F.distance_to(v2(T[bi + 1])); for i in range(bi + 1, n - 1): gap += T[i].distance_to(T[i + 1])
	gap += T[-1].distance_to(b.position); var B := v2(b.position); var D := F.distance_to(B); q.u = 0.0
	# il voit la moto plus pres qu'en suivant le trace : il coupe
	if fr % 8 == 0 or direct and fr % 3 == 0: direct = not gare and D < 42.0 and gap > D * 1.35 + 6.0 and absf(b.position.y - c.pos.y) < 2.0 and _libre(F, B)
	if direct: gap = D; q.i = n - 2
	q.ecart = gap - keep
	var la := clampf(4.6 + 0.52 * absf(c.v), 4.6, 19.0); var but := _devant(T, bi, F, la) if not direct else F + (B - F).limit_length(la)
	var want := clampf(pv + (gap - keep) * 0.42, 0.0, 39.0); if gap < keep - 2.0: want = 0.0
	if gare: want = clampf((gap - keep) * 0.75, -1.3, 12.0); if absf(gap - keep) < 0.35: want = 0.0
	# deuxieme voiture : sur une rue large elle remonte a cote puis se rabat devant
	var bf := v2(b.fwd()); var lead := (v2(c.pos) - B).dot(bf)
	if q.rang == 1 and not gare and D < 24.0 and pv > 3.0 and pv < 24.0 and _large(B):
		var s := Vector2(-bf.y, bf.x); if fr % 20 == 0 or not q.has("cote"): q.cote = 1.0 if (v2(c.pos) - B).dot(s) > 0.0 else -1.0
		var av := clampf(lead + la, -4.0, 16.0); but = B + bf * av + s * float(q.cote) * (2.9 if lead < 6.5 else 0.7); want = pv + clampf((7.5 + pl - lead) * 0.55, -7.0, 8.0) if lead < 7.0 + pl else maxf(0.0, pv - 3.5); note("encercle")
	if fr % 4 == 0 and not gare: _evite(F, u, but)
	elif gare: off = 0.0; bouche = 99.0
	q.o = move_toward(float(q.o), off, dt * 3.6); var dir := (but - F).normalized(); but += Vector2(-dir.y, dir.x) * float(q.o)
	if bouche < 60.0: want = minf(want, bv + sqrt(maxf(0.0, bouche - 1.2) * 9.0))
	if not direct and not gare: want = minf(want, _virage(T, bi, F))
	# le joueur juste devant, dans son axe ou la ou il va : il freine a temps et laisse deux metres, quelle que soit sa taille et son orientation
	var z := B - v2(c.pos); var J := _gabarit(u); var urgent := false
	for e_: Vector2 in [u, dir]:
		var fz := z.dot(e_); var sz := absf(z.cross(e_)); if fz <= 0.0 or sz > c.hw + J.y + 0.35: continue
		var vz := maxf(0.0, pv * maxf(0.0, bf.dot(u)) + sqrt(maxf(0.0, fz - c.hl - J.x - 1.7) * 9.5) - 0.5); if vz < want: want = vz; urgent = true
	# il est arrete pour le controle : la seconde voiture attend sur place, elle ne manoeuvre pas autour de lui
	if g.stop_ok and int(q.rang) > 0 and not gare and D < 36.0: want = 0.0; recule = 0.0
	var w := but - F; var al := u.angle_to(w) if w.length() > 0.3 else 0.0
	# demi-tour : la moto est derriere
	if absf(al) > 1.75 and not gare and not g.stop_ok and recule <= 0.0 and absf(c.v) < 6.0 and not _place(F, r * signf(al), 6.5): recule = 1.5; sens = signf(al); note("marche arriere")
	if absf(al) > 1.0: want = minf(want, 6.0 if absf(al) < 1.9 else 4.6)
	if recule > 0.0:
		recule -= dt; want = -3.4; br = move_toward(br, -0.60 * sens, dt * 3.2)
		if not _place(c.rp, -u, c.hl - c.za + 1.0) or _derriere(u, J): recule = 0.0; want = 0.0      # mur, ou le joueur, juste derriere
	else:
		var k := 2.0 * sin(al) / maxf(3.0, w.length()); var km := ADH * (0.72 if b.wet > 0.5 else 1.0) / maxf(4.0, c.v * c.v); k = clampf(k, -km, km); br = move_toward(br, clampf(atan(k * wb), -0.62, 0.62), dt * 2.6)
	var v0: float = c.v; var ac := 6.2 * clampf(1.15 - absf(c.v) / 46.0, 0.25, 1.0) if want > c.v else lerpf(9.2, 5.9, clampf(b.wet, 0.0, 1.0)) * (1.25 if urgent else 1.0); if want < 0.0 and _derriere(u, J): want = 0.0
	c.v = move_toward(c.v, want, ac * dt * (0.55 if gare else 1.0)); c.fre = 0.25 if c.v < v0 - 0.03 or gare and absf(c.v) < 0.1 else maxf(0.0, c.fre - dt)
	g.life._caisse(c, (c.v - v0) / maxf(dt, 0.004), dt); _roule(dt, br); _contacts(dt)
	# coince : marche arriere, puis replace hors de vue
	if want > 3.0 and absf(c.v) < 0.9 and recule <= 0.0 and not gare:
		coince += dt; if coince > 1.5: coince = 0.0; essais += 1; recule = 1.3; sens = signf(al) if absf(al) > 0.1 else (1.0 if essais % 2 else -1.0); note("degage")
	else: coince = maxf(0.0, coince - dt * 0.5)
	if absf(c.v) > 6.0: essais = 0
	perdu = perdu + dt if (essais >= 2 or D > 95.0 or absf(al) > 1.5 and D > 40.0) and not gare else 0.0
	repos -= dt; if perdu > 2.5 and repos <= 0.0 and D < 150.0 and not _vu(): perdu = 0.0; essais = 0; repos = 12.0; _replace()      # au-dela de 150 m, il est vraiment seme : on peut leur echapper
## place que prend le joueur vu dans l'axe u : demi-longueur et demi-largeur (moto ou voiture, de face ou en travers)
func _gabarit(u: Vector2) -> Vector2:
	var b := g.bike; var l := 1.0 if b.auto == null else b.auto.hl; var w := 0.42 if b.auto == null else b.auto.hw; var k := minf(1.0, absf(v2(b.fwd()).dot(u))); var s := sqrt(1.0 - k * k); return Vector2(l * k + w * s, l * s + w * k)
func _derriere(u: Vector2, J: Vector2) -> bool: var z := v2(g.bike.position) - v2(c.pos); return z.dot(u) < 0.0 and -z.dot(u) < c.hl + J.x + 1.2 and absf(z.cross(u)) < c.hw + J.y + 0.25
## point du trace a d metres devant
func _devant(T: PackedVector3Array, i: int, F: Vector2, d: float) -> Vector2:
	var p := Geometry2D.get_closest_point_to_segment(F, v2(T[i]), v2(T[i + 1]))
	for k in range(i + 1, T.size()):
		var z := v2(T[k]); var L := p.distance_to(z); if L >= d: return p.lerp(z, d / L)
		d -= L; p = z
	return p
## vitesse permise par les virages a venir
func _virage(T: PackedVector3Array, i: int, F: Vector2) -> float:
	var vm := 60.0; var s := F.distance_to(v2(T[i + 1])); var k := i + 1; var n := T.size()
	while k + 5 < n and s < 55.0:
		var a := v2(T[k] - T[maxi(0, k - 3)]); var b := v2(T[mini(n - 1, k + 5)] - T[mini(n - 1, k + 2)]); var L := T[maxi(0, k - 3)].distance_to(T[mini(n - 1, k + 5)])
		if a.length() > 0.5 and b.length() > 0.5: var an := absf(a.angle_to(b)); if an > 0.12: var vt := sqrt(ADH * maxf(3.5, L * 0.55 / an)); vm = minf(vm, sqrt(vt * vt + 2.0 * 5.0 * maxf(0.0, s - 4.0)))
		s += T[k].distance_to(T[k + 1]); k += 1
	return maxf(4.5, vm)
func _large(p: Vector2) -> bool: var A := g.K.nearest(p, [], g.bike.position.y); return not A.is_empty() and g.K.half(A[0]) > 4.6
func _libre(a: Vector2, b: Vector2) -> bool:
	var L := a.distance_to(b); var k := ceili(L / 5.0); var r: Vector2 = (b - a).normalized().orthogonal() * (float(c.hw) + 0.1); var y: float = c.pos.y
	for i in k:
		var p := a.lerp(b, float(i) / k); var z := a.lerp(b, float(i + 1) / k)
		for s in [-1.0, 1.0]: if g.mur(Vector3(p.x + r.x * s, y, p.y + r.y * s), Vector3(z.x + r.x * s, y, z.y + r.y * s)): return false
	return true
func _place(p: Vector2, d: Vector2, L: float) -> bool: return _libre(p, p + d.normalized() * L)
func _vu() -> bool:
	if g.game.headless: return false
	var d: Vector3 = c.pos - g.game.cam.position; return d.length() < 26.0 or d.length() < 120.0 and d.normalized().dot(-g.game.cam.global_transform.basis.z) > 0.35
## choisit le decalage lateral le plus degage ; bouche : distance libre devant, bv : vitesse de ce qui bouche
func _evite(F: Vector2, u: Vector2, but: Vector2) -> void:
	var d := (but - F).normalized(); var r := Vector2(-d.y, d.x); var A := []; var port: float = 9.0 + absf(c.v) * 1.7
	for o in g.life._near(c.pos):
		if is_same(o, c): continue
		var z: Vector2 = v2(o.pos) - F; var f := z.dot(d); if f < -o.hl or f > port + o.hl or absf(o.pos.y - c.pos.y) > 2.5: continue
		var co := absf(v2(o.dir).dot(d)); A.append([f - lerpf(o.hw, o.hl, co), z.dot(r), lerpf(o.hl, o.hw, co), o.v * v2(o.dir).dot(d)])
	var best := 1e9; var bo := 0.0; var bb := 99.0; var bw := 0.0; var y: float = c.pos.y
	for s: float in [0.0, 1.3, -1.3, 2.6, -2.6, 3.7, -3.7]:
		var cu := absf(s) * 0.55 + absf(s - off) * 0.45; var ga := 99.0; var gv := 0.0
		for q_ in A:
			if absf(q_[1] - s) > q_[2] + c.hw + 0.35: continue
			var t: float = maxf(0.0, q_[0]) / maxf(1.0, c.v - q_[3]); cu += 14.0 / (0.5 + t) * (1.6 if q_[3] < -1.0 else 1.0); if q_[0] < ga: ga = maxf(0.0, q_[0] - (c.hl - c.zf)); gv = maxf(0.0, q_[3])
		if s != 0.0 and cu < best: var e: Vector2 = F + d * minf(9.0, port * 0.6) + r * (s + signf(s) * (c.hw + 0.25)); if g.mur(Vector3(F.x, y, F.y), Vector3(e.x, y, e.y)): cu += 60.0
		if cu < best: best = cu; bo = s; bb = ga; bw = gv
	if bo != off: note("deborde")
	off = bo; bouche = bb; bv = bw
## modele a deux essieux : l'arriere suit, la voiture ne pivote pas sur place
func _roule(dt: float, a: float) -> void:
	var u := cap(); var wb: float = c.zf + c.za; var ds: float = c.v * dt; var R: Vector2 = c.rp; var th := ds / wb * tan(a); R += u.rotated(th * 0.5) * ds; u = u.rotated(th); c.rp = R; c.fp = R + u * wb; c.sa = lerpf(c.sa, clampf(a, -0.6, 0.6), 0.3); c.spin = fposmod(c.spin - ds / c.r, TAU); g.life._pose(c, c.fp, u)
func _contacts(_dt: float) -> void:
	var u := cap(); var av: float = c.hl - c.hw * 0.95; var M := v2(c.pos); var po := Vector2.ZERO; var tq := 0.0
	for s: float in [1.0, -1.0]:      # un cercle a chaque bout de la caisse
		var p := M + u * av * s
		for w in g.city.cell(p)[0]:
			var z := Geometry2D.get_closest_point_to_segment(p, w[0], w[1]); var d := p - z; var L := d.length(); var lim: float = c.hw + (float(w[2]) if w[3] == 5 else 0.0); if L >= lim or L < 0.001: continue
			var k := d / L * (lim - L); po += k; tq += u.cross(k) * s; p += k
	for o in g.life._near(c.pos):
		if is_same(o, c) or absf(o.pos.y - c.pos.y) > 2.0: continue
		var d: Vector3 = c.pos - o.pos; var od := v2(o.dir); var orr := Vector2(-od.y, od.x)
		for s: float in [1.0, -1.0]:
			var p := M + u * av * s - v2(o.pos); var f := p.dot(od); var l := p.dot(orr); var ex: float = o.hl + c.hw - absf(f); var ey: float = o.hw + c.hw - absf(l); if ex <= 0.0 or ey <= 0.0: continue
			var k: Vector2 = od * signf(f) * ex if ex < ey else orr * signf(l) * ey; var n3 := Vector3(k.x, 0, k.y).normalized(); po += k * 0.7; tq += u.cross(k) * s * 0.7
			var vr: float = (c.dir * c.v - o.dir * o.v).dot(-n3); if vr > 1.4 and not o.chase: g.life.bump(o, -n3 * -1.0, vr, c.pos + c.dir * av * s); c.v *= 0.72; note("touche")
	var z := v2(g.bike.position) - M; var fz := z.dot(u); var sz := z.dot(Vector2(-u.y, u.x)); var J := _gabarit(u); var lx: float = c.hl + J.x + 0.15; if absf(fz) < lx and absf(sz) < c.hw + J.y + 0.05 and g.bike.fall <= 0.0: po -= u * (lx - absf(fz)) * signf(fz) * 0.6; c.v = minf(c.v, maxf(0.0, absf(g.bike.v) - 1.0))
	if po == Vector2.ZERO: return
	po = po.limit_length(0.25); var ro := clampf(tq * 0.10, -0.03, 0.03); var R: Vector2 = c.rp + po; var wb: float = c.zf + c.za; u = u.rotated(ro); c.rp = R; c.fp = R + u * wb; if po.normalized().dot(u) < -0.5: c.v *= 0.86
	g.life._pose(c, c.fp, u)
## hors de vue : il revient par une rue derriere le joueur
func _replace() -> void:
	note("replace"); var k := g.life._along(-(62.0 + 14.0 * q.rang)); if k.is_empty(): return
	var h := g.life.pfw; var p: Vector3 = g.game._sur(k[0], k[1], k[2]); var d: Vector3 = g.life.pfw; g.life.pfw = h; var u := v2(d).normalized(); if u == Vector2.ZERO: return
	for o in g.life._near(p): if not is_same(o, c) and o.pos.distance_to(p) < 7.0: return
	c.pos = p; c.fp = v2(p); c.rp = c.fp - u * (c.zf + c.za); c.v = maxf(7.0, absf(g.bike.v)); g.life._pose(c, c.fp, u); recule = 0.0; coince = 0.0; off = 0.0; q.o = 0.0; br = 0.0
	var T := g.trail; var m := maxi(4, int(T[0].distance_to(p) / 2.5) if T.size() > 0 else 4); var nv := PackedVector3Array(); var j := 0; var bd := 1e9
	for i in T.size(): var z := T[i].distance_to(p); if z < bd: bd = z; j = i
	if bd < 9.0: q.i = j; return
	for i in m: nv.append(p.lerp(T[0], i / float(m)))
	for x in g.chase: x.i += nv.size()
	nv.append_array(T); g.trail = nv; q.i = 0
