class_name Intrigue
extends Node3D
## Suspense de la campagne : filer quelqu'un sans se faire voir (en voiture ou a pied), semer une voiture de la bande, chercher des indices a pied, ecouter de loin.
## Etapes : ["file", {quoi, qui, b, ...}]  ["semer", {...}]  ["fouille", lieu, {l, ...}]  ["ecoute", lieu, {qui, l, ...}]  ["cortege", {b, ...}] (suivre un cortege de mariage)
const ETAPES := ["file", "semer", "fouille", "ecoute", "cortege"]
const NOIRES := ["passat", "golf4", "skoda", "toyota", "tipo", "logan", "symbol"]      # la bande roule en noir
const VITE := [0.74, 0.82, 0.90, 0.97, 1.0]      # part de la vitesse de la moto du joueur, selon le chapitre
var h: Node; var g: Node; var S: Array = []; var o := {}; var t := 0.0; var sus := 0.0; var perdu := 0.0; var fini := false
var c = null; var q := {}; var L := PackedVector2Array(); var s := 0.0; var lg := 0.0; var R := Vector2.ZERO; var v := 0.0; var att := 0.0; var coince := 0.0      # voiture filee ou poursuivante
var n: Pnj = null; var n2: Pnj = null; var fini_file := false; var k := 0; var guet := 6.0; var tourne := 0.0; var av := 0.0; var M: Array = []; var li := 0; var loin_t := 0.0; var pris := 0.0
func setup(H: Node) -> void: h = H; g = H.game
func actif() -> bool: return not S.is_empty()
## ---- debut et fin ----
func debut(E: Array) -> void:
	fin(); S = E; o = E[-1]; t = 0.0; sus = 0.0; perdu = 0.0; fini = false; loin_t = 0.0; pris = 0.0; li = 0; k = 0; guet = 10.0; tourne = 0.0; av = 0.0; coince = 0.0
	h.game.target = null; g.beacon.visible = false; g.route = PackedVector3Array(); g.route_node.mesh = null
	match str(S[0]):
		"file":
			if o.get("quoi", "auto") == "pied": _ombre()
			else: _voiture()
		"cortege": _cortege()
		"semer": pass      # la voiture surgit une fois la moto lancee
		"fouille": h._cible(h.lieu(S[1])); _indices()
		"ecoute": h._cible(h.lieu(S[1])); _bavards()
func _libere(z) -> void: z.fix = false; z.chase = false; z.sir = false; g.life.rejoin(z)
var garee = null; var garee_t := 0.0      # apres une filature, la voiture reste un moment ou elle s'est arretee
func _process(dt: float) -> void:
	if garee != null: garee_t -= dt; if garee_t <= 0.0: _libere(garee); garee = null
func fin() -> void:
	for z in noces: _libere(z.c)
	noces.clear()
	if garee != null: _libere(garee); garee = null
	if c != null:
		if fini_file: garee = c; garee_t = 16.0; c.v = 0.0
		else: _libere(c)
		c = null
	fini_file = false
	g.garde.bande.clear(); q = {}
	for z in M: if is_instance_valid(z.n): z.n.queue_free()
	M.clear(); S = []; n = null; n2 = null
func _sort_auto() -> bool:      # une voiture de la circulation, hors de vue, devient celle de la bande
	for kd in NOIRES:
		for z in g.life.cars:
			if z.kind != kd or z.fix or z.chase or z.rem != null or z.tire != null: continue
			if z.e >= 0 and z.pos.distance_to(g.bike.position) < 90.0: continue
			g.life._out(z); g.life._calm(z); z.col = Color(0.010, 0.010, 0.012); z.e = -3; z.fix = true; z.chase = true; z.sir = false; z.muet = true; c = z; return true
	return false
## ---- filer une voiture ----
func _trace(a: Vector3, b: Vector3, dec: float) -> PackedVector2Array:      # trajet du plan, decale a droite, coins adoucis, un point tous les deux metres
	var f: Vector3 = g.bike.fwd(); var P: PackedVector2Array = h.K.route(Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(f.x, f.z), a.y); var Q := PackedVector2Array()
	for i in P.size():
		var d := (P[mini(i + 1, P.size() - 1)] - P[maxi(i - 1, 0)]).normalized(); Q.append(P[i] + Vector2(-d.y, d.x) * dec)
	for p_ in 2:
		if Q.size() < 3: break
		var W := PackedVector2Array([Q[0]])
		for i in Q.size() - 1: W.append(Q[i].lerp(Q[i + 1], 0.25)); W.append(Q[i].lerp(Q[i + 1], 0.75))
		W.append(Q[-1]); Q = W
	var O := PackedVector2Array(); var r := 0.0
	for i in Q.size() - 1:
		var l := Q[i].distance_to(Q[i + 1]); while r < l: O.append(Q[i].lerp(Q[i + 1], r / l)); r += 2.0
		r -= l
	return O
func _a(x: float) -> Vector2: var i := clampi(int(x / 2.0), 0, L.size() - 1); return L[i].lerp(L[mini(i + 1, L.size() - 1)], clampf(x / 2.0 - i, 0.0, 1.0))
func _voiture() -> void:
	L = _trace(g.bike.position, h.lieu(o.b).pos, 2.0); lg = maxf(0.0, (L.size() - 1) * 2.0); if L.size() < 20 or not _sort_auto(): fini = true; return
	s = minf(float(o.get("av", 32.0)), lg * 0.4); v = 0.0; att = 2.2; var F := _a(s); var d := (_a(s + 2.0) - F).normalized(); R = F - d * (c.zf + c.za); c.fp = F; c.rp = R; c.pos = Vector3(F.x, g.city.ground_y(Vector3(F.x, g.bike.position.y + 1.0, F.y)), F.y); g.life._pose(c, F, d); c.v = 0.0
func _roule(dt: float, vt: float) -> void:
	var F := _a(s); var d0 := (_a(s + 2.0) - F).normalized(); var d1 := (_a(s + 11.0) - _a(s + 8.0)).normalized(); var vx := vt * clampf(1.15 - absf(d0.angle_to(d1)) * 1.1, 0.30, 1.0); if s > lg - 16.0: vx = minf(vx, maxf(0.0, (lg - s) * 0.5))
	for z in g.life._near(c.pos):      # derriere la circulation, comme tout le monde ; bloquee trop longtemps, elle passe
		if is_same(z, c) or coince > 4.0: continue
		var e: Vector3 = z.pos - c.pos; var f: float = e.dot(c.dir); if f < 0.5 or f > 16.0 or absf(e.cross(c.dir).y) > 1.7 or absf(e.y) > 2.0: continue
		vx = minf(vx, maxf(0.0, z.v + (f - c.hl - z.hl - 2.2) * 0.9))
	coince = coince + dt if vx < 0.4 and att <= 0.0 else maxf(0.0, coince - dt * 0.5); v = move_toward(v, vx if att <= 0.0 else 0.0, dt * (2.4 if vx > v else 6.0)); att -= dt
	s = minf(s + v * dt, lg); F = _a(s); R = F + (R - F).normalized() * (c.zf + c.za); c.fp = F; c.rp = R; c.v = v; g.life._pose(c, F, (F - R).normalized()); c.spin = fposmod(float(c.get("spin", 0.0)) + v * dt / 0.31, TAU); c.fre = 1.0 if vx < v - 0.5 else 0.0
func _file_auto(dt: float) -> void:
	if g.vis != null and s < float(o.get("av", 32.0)) + 4.0: att = maxf(att, 1.5)      # elle ne part qu'une fois le joueur en selle
	_roule(dt, float(o.get("v", 11.0)) * (0.92 if h.rang() == 0 else 1.0)); var d: float = h.loin(c.pos); var P: Array = Dosage.PERDU[h.rang()]
	if d < 17.0 and v > 1.0: sus += dt * (0.30 if d < 11.0 else 0.15)
	elif d < 9.0: sus += dt * 0.12
	else: sus = maxf(0.0, sus - dt * 0.05)
	if g.hon_on and d < 45.0: sus += dt * 0.8
	perdu = perdu + dt if d > float(P[0]) * 0.8 else maxf(0.0, perdu - dt)
	if sus > 0.55 and av <= 0.0: av = 6.0; g.hud.say("بعّد شوية! راح يشك فيك", Color(1, 0.65, 0.4), 2.0)
	av -= dt; if sus >= 1.0: h.rate(o.get("vu", "شافك في المراية! هرب"), o.get("vu_fr", "Il t’a vu dans le rétroviseur ! Il s’est enfui")); return
	if perdu > float(P[1]) * 0.7: h.rate("ضيّعتو!", "Tu l’as perdu de vue"); return
	if s >= lg - 3.0 and d < 75.0: fini = true; fini_file = true
## ---- le cortege de mariage : les voitures roulent ensemble, klaxon ouvert, et la moto reste avec elles ----
var noces: Array = []; var joie := 0.0; var hon_t := 0.0
func _cortege() -> void:
	L = _trace(g.bike.position, h.lieu(o.b).pos, 2.0); lg = minf(maxf(0.0, (L.size() - 1) * 2.0), float(o.get("long", 620.0))); joie = 0.3; hon_t = 1.0; if L.size() < 40: fini = true; return
	var x := minf(64.0, lg * 0.4)
	for z in g.life.cars:
		if noces.size() >= int(o.get("nb", 4)): break
		if z.fix or z.chase or z.rem != null or z.tire != null or z.hl > 2.7 or z.sir or z.e >= 0 and z.pos.distance_to(g.bike.position) < 80.0: continue
		if z.kind in Life.POLICE or str(z.kind) in ["ambu", "bus", "taxi", "van", "camion"]: continue
		noces.append({c = z, s = x}); x -= z.hl * 2.0 + 5.0; if x < 9.0: break
	if noces.is_empty(): fini = true; return
	for m in noces:
		var z = m.c; g.life._out(z); g.life._calm(z); z.e = -3; z.fix = true; z.chase = true; z.sir = false; z.v = 0.0; var F := _a(m.s); var d := (_a(m.s + 2.0) - F).normalized(); m.r = F - d * (z.zf + z.za); z.pos = Vector3(F.x, g.city.ground_y(Vector3(F.x, g.bike.position.y + 1.0, F.y)), F.y); z.fp = F; z.rp = m.r; g.life._pose(z, F, d)
	noces[0].c.col = Color(0.90, 0.90, 0.88); v = 0.0; att = 3.0
func _cortege_suit(dt: float) -> void:
	var m0: Dictionary = noces[0]; var d0 := (_a(m0.s + 2.0) - _a(m0.s)).normalized(); var d1 := (_a(m0.s + 11.0) - _a(m0.s + 8.0)).normalized(); var vx := float(o.get("v", 8.5)) * clampf(1.15 - absf(d0.angle_to(d1)) * 1.1, 0.35, 1.0); if m0.s > lg - 16.0: vx = minf(vx, maxf(0.0, (lg - m0.s) * 0.5))
	var der = noces[-1].c; var d: float = h.loin(der.pos); if g.vis != null and m0.s < 70.0: att = 1.5
	if d > 55.0: vx = minf(vx, 3.0)      # le cortege ralentit pour attendre
	for z in g.life._near(m0.c.pos):
		if coince > 4.0 or noces.any(func(q_): return is_same(q_.c, z)): continue
		var e: Vector3 = z.pos - m0.c.pos; var f: float = e.dot(m0.c.dir); if f < 0.5 or f > 16.0 or absf(e.cross(m0.c.dir).y) > 1.7 or absf(e.y) > 2.0: continue
		vx = minf(vx, maxf(0.0, z.v + (f - m0.c.hl - z.hl - 2.2) * 0.9))
	coince = coince + dt if vx < 0.4 and att <= 0.0 else maxf(0.0, coince - dt * 0.5); att -= dt
	for i in noces.size():
		var m: Dictionary = noces[i]; var z = m.c; var vb: float = vx if i == 0 else clampf(noces[i - 1].c.v + (noces[i - 1].s - m.s - noces[i - 1].c.hl - z.hl - 4.0) * 0.8, 0.0, 14.0)
		var v0: float = z.v; z.v = move_toward(v0, vb if att <= 0.0 else 0.0, dt * (2.4 if vb > v0 else 6.0)); m.s = minf(m.s + z.v * dt, lg); var F := _a(m.s); m.r = F + (m.r - F).normalized() * (z.zf + z.za); z.fp = F; z.rp = m.r; g.life._pose(z, F, (F - m.r).normalized()); z.spin = fposmod(float(z.get("spin", 0.0)) + z.v * dt / 0.31, TAU); z.fre = 1.0 if vb < v0 - 0.5 else 0.0
	hon_t -= dt; if hon_t < 0.0 and att <= 0.0: hon_t = randf_range(0.5, 2.2); g.life.klaxon.emit(noces[randi() % noces.size()].c.pos)
	joie = clampf(joie + dt * (0.05 if d < 26.0 else -0.02) + (dt * 0.12 if g.hon_on and d < 40.0 else 0.0), 0.0, 1.0); perdu = perdu + dt if d > 95.0 else maxf(0.0, perdu - dt)
	if perdu > 10.0: h.rate("ضيّعت الموكب", "Tu as perdu le cortège"); return
	if m0.s >= lg - 3.0 and d < 60.0: fini = true; h._effets({cash = int(joie * 50.0) * 10, mot = "بروڤة العرس", mot_fr = "Pourboire du cortège"})
## ---- filer quelqu'un a pied ----
var W: Array = []
func _ombre() -> void:
	var a: Vector3 = h.trottoir(g.vis.pos if g.vis != null else g.bike.position)[0]; var P := _trace(a, h.lieu(o.b).pos, 0.0); W.clear(); var mx := float(o.get("long", 130.0))
	for i in range(0, mini(P.size(), int(mx / 2.0)), 4):      # il marche sur le trottoir de droite
		var A: Array = h.K.nearest(P[i], [], a.y); if A.is_empty(): continue
		var d: Vector2 = (P[mini(i + 1, P.size() - 1)] - P[maxi(i - 1, 0)]).normalized(); var z: Vector2 = (A[3] as Vector2) + Vector2(-d.y, d.x) * (h.K.half(A[0]) + 0.85); W.append(Vector3(z.x, a.y, z.y))
	if W.size() < 6: fini = true; return
	k = 2; var la: Pnj = h._pnj(o.qui)
	if la != null and la.position.distance_to(W[0]) < 30.0:      # il est deja la : il s'en va d'ou il se tient
		n = la; var m := 1e9
		for i in mini(8, W.size() - 3): var e: float = W[i].distance_to(n.position); if e < m: m = e; k = i + 1
	else: h._enleve(o.qui); n = h.amene(o.qui, W[1])
	n.geste = ""; n.maison = Vector3.INF; n.va(W[k], 1.5)
func _file_pied(dt: float) -> void:
	if not is_instance_valid(n): fini = true; return
	var d: float = h.loin(n.position); var moi: float = g.vis.al if g.vis is Balade else absf(g.bike.v); guet -= dt
	if tourne > 0.0:      # il s'arrete et se retourne
		tourne -= dt; n.regard = h.lui(); if moi > 0.4 and d < 32.0 and tourne < 2.3: sus += dt * 0.75
		if tourne <= 0.0: n.regard = Vector3.INF; n.va(W[k], 1.5); guet = randf_range(8.0, 13.0)
	elif guet < 0.0: tourne = 3.0; n.but = Vector3.INF; n.chemin = []; n.arrive = true; g.hud.say("حبّس! راه يدور وراه", Color(1, 0.55, 0.35), 2.2)
	elif n.arrive:
		k += 1
		if k < W.size(): n.va(W[k], 1.5)
		else: k = W.size() - 1; fini = d < 45.0
	if t < 6.0: pass
	elif d < 5.0: sus += dt * 0.40
	elif d < 13.0 and moi > 2.4: sus += dt * 0.25
	elif tourne <= 0.0: sus = maxf(0.0, sus - dt * 0.06)
	perdu = perdu + dt if d > 48.0 else maxf(0.0, perdu - dt)
	if sus >= 1.0: h.rate(o.get("vu", "شافك! دخل في الزحمة وهرب"), o.get("vu_fr", "Il t’a repéré et s’est perdu dans la foule")); return
	if perdu > 9.0: h.rate("ضيّعتو!", "Tu l’as perdu de vue")
## ---- semer la voiture noire ----
func _poursuivant() -> void:
	var G: Garde = g.garde; var T: PackedVector3Array = G.trail; if T.is_empty() or not _sort_auto(): fini = true; return
	var i := -1; var l := 0.0
	for j in range(T.size() - 1, 0, -1):
		l += T[j].distance_to(T[j - 1]); if l > 46.0: i = j - 1; break
	var P: Vector3; var d: Vector3
	if i >= 0: P = T[i]; d = (T[i + 1] - T[i]).normalized()
	else:      # il vient de s'arreter : elle arrive par la rue, derriere
		i = 0; P = T[0]; d = g.bike.fwd(); var e: Array = g.life._along(-60.0)
		if not e.is_empty():
			var pf: Vector3 = g.life.pfw; P = g._sur(e[0], e[1], e[2]); g.life.pfw = pf; var N := PackedVector3Array(); var nb := maxi(2, int(T[0].distance_to(P) / 2.0))
			for m in nb: N.append(P.lerp(T[0], m / float(nb)))
			N.append_array(T); G.trail = N; d = (N[1] - N[0]).normalized()
	var fw := Vector2(d.x, d.z).normalized(); c.v = maxf(7.0, absf(g.bike.v) * 0.7); c.pos = P; c.fp = Vector2(P.x, P.z); c.rp = c.fp - fw * (c.zf + c.za); g.life._pose(c, c.fp, fw)
	q = {c = c, i = i, u = 0.0, o = 0.0, w = 0.0, rang = 0, p = null}; G.bande.append(q); g.hud.say(o.get("cri", "طوموبيل كحلة وراك! اهرب!"), Color(1.0, 0.42, 0.32), 3.5)
func _semer(dt: float) -> void:
	if c == null:
		t = 0.0
		if g.vis == null and absf(g.bike.v) > 3.0: _poursuivant()
		elif g.hud.msg_t <= 0.0: g.hud.say("اركب وازرب! راهم جايين", Color(1, 0.65, 0.4), 1.5)
		return
	c.v = minf(c.v, maxf(9.0, g.bike.VMAX * float(VITE[h.rang()]))); g.garde.conduit(q, dt, 7.0, false); var d: float = h.loin(c.pos)
	loin_t = loin_t + dt if d > 95.0 else maxf(0.0, loin_t - dt); pris = pris + dt if d < 10.5 and absf(g.bike.v) < 2.5 and t > 5.0 else maxf(0.0, pris - dt * 2.0)
	for b in g.garde.posts: if b.pos.distance_to(g.bike.position) < 42.0 and t > 4.0: fini = true; g.hud.say("شافو الحاجز وولاّو! نجيت", Color(0.6, 1.0, 0.7), 3.0); return
	if loin_t > 4.0 or t > 80.0 and d > 38.0: fini = true; g.hud.say("ضيّعتهم!", Color(0.6, 1.0, 0.7), 2.5); return
	if pris > 2.2: h.rate(o.get("pris", "لحقو بيك وسدّو عليك الطريق"), o.get("pris_fr", "Ils t’ont rattrapé et barré la route"))
## ---- chercher des indices a pied ----
func _repere(p: Vector3) -> Node3D:
	var x := Node3D.new(); add_child(x); x.global_position = p; var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(0.863, 1.0, 0.439)
	var a := MeshInstance3D.new(); var t1 := TorusMesh.new(); t1.inner_radius = 0.26; t1.outer_radius = 0.32; t1.rings = 24; t1.ring_segments = 6; a.mesh = t1; a.material_override = m; a.position.y = 0.03; a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; x.add_child(a)
	var b := MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = 0.055; sp.height = 0.11; sp.radial_segments = 12; sp.rings = 6; b.mesh = sp; b.material_override = m; b.position.y = 0.55; b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; x.add_child(b); return x
func _indices() -> void:
	var l: Dictionary = h.lieu(S[1]); var T: Array = h.trottoir(l.pos); var d := Vector3(T[1].z, 0, -T[1].x); var D := [-8.0, 6.0, 15.0, -17.0, 23.0]
	for i in o.l.size():
		var p: Vector3 = T[0] + d * float(D[i % D.size()]) + T[1] * (0.55 if i % 2 == 0 else -0.15); if g.city.blocked(Vector2(T[0].x, T[0].z), Vector2(p.x, p.z)): p = T[0] + d * float(D[i % D.size()]) * 0.4
		p.y = g.city.ground_y(p + Vector3.UP * 0.6); M.append({n = _repere(p), p = p, l = o.l[i], vu = false})
func _fouille(dt: float) -> void:
	var w: Vector3 = h.lui(); var pied: bool = g.vis is Balade; var reste := 0
	if h.game.target != null and h.loin(h.game.target.pos) < 26.0: h.game.target = null; g.beacon.visible = false; g.route = PackedVector3Array(); g.route_node.mesh = null
	for z in M:
		if z.vu: continue
		reste += 1; z.n.rotation.y += dt * 2.0; z.n.get_child(1).position.y = 0.55 + 0.07 * sin(t * 3.0)
		if pied and g.vis.et == "libre" and Vector2(w.x - z.p.x, w.z - z.p.z).length() < 1.35 and not h.recit.parle(): z.vu = true; z.n.visible = false; h.recit.dit("moi", z.l[0], z.l[1]); h._effets({xp = 5}); return
	if not pied and h.game.target == null and h.arrete() and g.hud.msg_t <= 0.0: g.hud.say("اهبط وحوّس على رجليك" + ("   (F)" if g.hud.desk else ""), Color.WHITE, 1.0)
	if reste == 0 and not h.recit.parle(): fini = true
## ---- ecouter sans se montrer ----
func _bavards() -> void:
	var l: Dictionary = h.lieu(S[1]); var T: Array = h.trottoir(l.pos); for z in o.qui: h._enleve(z)
	var d := Vector3(T[1].z, 0, -T[1].x); var ou: Vector3 = l.pos
	if h.loin(T[0]) < 15.0:      # il est deja sur place : ils parlent plus loin sur le trottoir, pas sous son nez
		for s_: float in [19.0, -19.0, 25.0, -25.0]:
			var q: Vector3 = T[0] + d * s_; var T2: Array = h.trottoir(q); if h.loin(T2[0]) > 14.0 and h.loin(T2[0]) < 32.0 and absf(T2[0].y - T[0].y) < 3.0: ou = q; T = T2; d = Vector3(T[1].z, 0, -T[1].x); break
	n = h.amene(o.qui[0], ou); n.cap = atan2(-d.x, -d.z); n2 = null; if o.qui.size() < 2: n.geste = "tel"; n.regard = Vector3.INF; return      # seul, au telephone
	var p: Vector3 = n.position + d * 1.35; p.y = g.city.ground_y(p + Vector3.UP * 0.5); n2 = h.amene(o.qui[1], p); n2.position = p; n2.but = Vector3.INF; n2.maison = p; n.cap = atan2(-d.x, -d.z); n2.cap = atan2(d.x, d.z); n.regard = p; n2.regard = n.position
func _ecoute(dt: float) -> void:
	var seul: bool = o.qui.size() < 2; if not is_instance_valid(n) or not seul and not is_instance_valid(n2): fini = true; return
	var d: float = h.loin(n.position); var moi: float = g.vis.al if g.vis is Balade else absf(g.bike.v); if not seul: n.regard = n2.position; n2.regard = n.position
	if d < 24.0 and h.game.target != null: h.game.target = null; g.beacon.visible = false; g.route = PackedVector3Array(); g.route_node.mesh = null
	if d < 6.0 and t < 8.0 and moi < 4.0:      # le temps de s'ecarter
		if g.hud.msg_t <= 0.0: g.hud.say("بعّد شوية باش ما يشوفوكش", Color(1, 0.8, 0.45), 1.2)
	elif d < 6.0 or d < 13.0 and moi > 4.0: sus += dt * 0.45
	else: sus = maxf(0.0, sus - dt * 0.08)
	if g.hon_on and d < 30.0: sus = 1.0
	if sus >= 1.0: h.rate(o.get("vu", "شافوك! سكتو وراحو"), o.get("vu_fr", "Ils t’ont vu et se sont tus")); return
	if seul and h.recit.parle(): n.geste = "tel"; return
	if h.recit.parle(): n.geste = "parle" if h.recit.qui == n.qui else ""; n2.geste = "parle" if h.recit.qui == n2.qui else ""; return
	if d < 17.0 and moi < 2.2:
		if li >= o.l.size():
			n.geste = ""; fini = true; if not seul: n2.geste = ""
			return
		h.recit.dit(o.l[li][0], o.l[li][1], o.l[li][2]); li += 1
	elif d < 30.0 and g.hud.msg_t <= 0.0: g.hud.say("قرّب شوية باش تسمع، بصح ما يشوفوكش", Color.WHITE, 1.4)
## ---- chaque image ----
func tick(dt: float) -> void:
	if S.is_empty(): return
	t += dt
	if not fini:
		match str(S[0]):
			"file":
				if o.get("quoi", "auto") == "pied": _file_pied(dt)
				else: _file_auto(dt)
			"semer": _semer(dt)
			"cortege": _cortege_suit(dt)
			"fouille": _fouille(dt)
			"ecoute": _ecoute(dt)
	if fini and not h.echec: fini = false; h.suite_intrigue()
func texte() -> Dictionary:
	if S.is_empty(): return {ar = "", fr = ""}
	var x := {ar = o.get("ar", ""), fr = o.get("fr", ""), barres = []}
	match str(S[0]):
		"file":
			if x.ar == "": x.ar = "اتبعو من بعيد"; x.fr = "Suis-le de loin, sans te faire voir"
			x.barres = [["الشك", clampf(sus, 0.0, 1.0), Dessin.ROUGE if sus > 0.5 else Dessin.OR]]; x.dist = "%d م" % int(h.loin(c.pos) if c != null else h.loin(n.position) if is_instance_valid(n) else 0.0)
		"semer":
			if x.ar == "": x.ar = "ضيّع الطوموبيل الكحلة"; x.fr = "Sème la voiture noire"
		"fouille":
			if x.ar == "": x.ar = "حوّس على الأثر"; x.fr = "Cherche des indices"
		"ecoute":
			if x.ar == "": x.ar = "اسمعهم من بعيد"; x.fr = "Écoute-les de loin"
	if S[0] == "cortege" and not noces.is_empty():
		if x.ar == "": x.ar = "ابقى مع الموكب وكلاكسوني"; x.fr = "Reste avec le cortège et klaxonne"
		x.dist = "%d م" % int(h.loin(noces[-1].c.pos)); x.barres = [["الفرحة", joie, Dessin.VERT]]
	if S[0] == "semer" and c != null: x.dist = "%d م" % int(h.loin(c.pos)); x.barres = [["بعّد عليهم", clampf(h.loin(c.pos) / 95.0, 0.0, 1.0), Dessin.VERT if h.loin(c.pos) > 50.0 else Dessin.ROUGE]]
	if S[0] == "fouille": var vus := M.filter(func(z): return z.vu).size(); x.barres = [["لقيت %d من %d" % [vus, M.size()], vus / maxf(1.0, M.size()), Dessin.VERT]]
	if S[0] == "ecoute" and h.game.target == null: x.barres = [["الشك", clampf(sus, 0.0, 1.0), Dessin.ROUGE if sus > 0.5 else Dessin.OR]]
	return x
