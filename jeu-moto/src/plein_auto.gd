class_name PleinAuto
extends Plein
## Le plein en voiture : le conducteur reste assis et baisse sa vitre. Le pompiste met le pistolet dans la trappe, a l'arriere droit, puis vient encaisser a la portiere.
var lx := 0.9; var lz := 2.2; var ct := 1.0; var direct := false
static func lance(jeu: Node, n_: Pnj) -> Plein:
	if not Gfx.PC or n_ == null or n_.a == null or jeu.vis != null or absf(jeu.bike.v) > 1.3 or not jeu.garde.chase.is_empty() or jeu.garde.en_controle(): return null
	var p := Plein.proche(jeu); if p == null: return null
	var v := PleinAuto.new(jeu, n_); v.P = p; var b_: Bike = jeu.bike; v.lx = b_.auto.hw; v.lz = b_.auto.hl; v.prox = jeu.life.cars.filter(func(c_): return c_.pos.distance_squared_to(b_.position) < 400.0); v.pres = jeu.city.distrib.filter(func(z): return z.global_position.distance_squared_to(b_.position) < 200.0)
	v.F = Plein.bouchon(b_); var R := Basis(Vector3.UP, b_.yaw); var nb := p.global_basis.z.normalized(); if nb.dot(b_.position - p.global_position) < 0.0: nb = -nb
	v.Q = v._au_sol(p.global_position + p.global_basis.x.normalized() * (p.rep.origin.x - 0.10) + nb * (p.bord + 0.13)); Plein.raison = "pompiste"; var ok := false
	for dz: float in [0.0, 0.30, -0.35]: v.A = v._au_sol(v.F + R * Vector3(0.58, 0, dz)); if not v._dans_auto(v.A) and not v._chemin(v.Q, v.A).is_empty(): ok = true; break
	if not ok: return null
	Plein.raison = "paiement"; ok = false
	for c: float in [-1.0, 1.0]:      # a la portiere du conducteur, sinon de l'autre cote
		v.ct = c; v.V = v._au_sol(b_.position + R * Vector3(c * (v.lx + 0.50), 0, b_.auto.I.seat.z - 0.22)); if not v._dans_auto(v.V) and not jeu.garde.mur(b_.position, v.V) and not v._chemin(v.A, v.V).is_empty(): ok = true; break
	if not ok: v.V = v.Q; v.direct = true      # portiere inaccessible (voiture collee a l'ilot) : il encaisse a son poste
	v.et = "face"; v.pos = b_.position; v._ouvre(); v.debit = clampf(v.besoin / 14.0, 0.5, 2.6); if v.col != null: v.col.rotation.z = -PI * 0.5
	return v
func _sur_moto(a: Vector3, z: Vector3) -> bool:      # la voiture est une boite : on en fait le tour
	var X_ := Transform3D(Basis(Vector3.UP, b.yaw), b.position).affine_inverse(); var p := X_ * a; var q := X_ * z
	for i in 9: var w := p.lerp(q, i / 8.0); if absf(w.x) < lx + 0.24 and absf(w.z) < lz + 0.20: return true
	return false
func _chemin(a: Vector3, z: Vector3) -> Array:
	if _libre(a, z): return [z]
	var R := Basis(Vector3.UP, b.yaw); var X_ := Transform3D(R, b.position); var C: Array = []; for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]: C.append(_au_sol(X_ * Vector3(q.x * (lx + 0.55), 0, q.y * (lz + 0.55))))
	var best: Array = []; var bl := 1e9
	for i in 4: for sens_: int in [1, -1]: for nb: int in [1, 2, 3]:
		var L: Array = []; for j in nb: L.append(C[posmod(i + sens_ * j, 4)])
		L.append(z); var q := a; var l := 0.0; var ok := true
		for w: Vector3 in L:
			if not _libre(q, w): ok = false; break
			l += q.distance_to(w); q = w
		if ok and l < bl: bl = l; best = L
	return best
func _prise() -> Transform3D:
	var h_ := F - n.position; h_.y = 0.0; var di := (h_.normalized() * 0.93 - Vector3.UP * 0.36).normalized(); var B := Basis.looking_at(di, Vector3.UP); return Transform3D(B, F - B * (Pompe.BEC + Vector3(0, 0, 0.055)))
func repart() -> void: pass
func coupe() -> void: if not fini: _fin()
func tick(dt: float) -> bool:
	if fini: return true
	if not is_instance_valid(n) or not is_instance_valid(P) or b.auto == null: _fin(); return true
	tps += dt; te += dt; b.v = 0.0; F = Plein.bouchon(b); var X_ := b.chassis.global_transform; pos = X_ * (b.auto.I.seat as Vector3); pos.y = b.position.y
	var fen := pe in ["ramene", "raccroche", "encaisse", "paie"] or pe == "fin" and pu < 1.0 or pe == "vient"; b.auto.vitre_but = 1.0 if fen else 0.0; b.vers = n.position + Vector3.UP * 1.55 if fen or pe == "fin" else Vector3.INF
	if pe == "paie" and not X.is_empty(): _argent(dt)
	elif b.main.get("w", 0.0) > 0.0: b.main.w = maxf(0.0, b.main.w - dt * 2.6)
	_pompiste(dt); if ec != null: ec.queue_redraw()
	if pe == "fin" and pu > 2.4: _fin(); return true
	return fini
func _argent(dt: float) -> void:      # les billets passent par la fenetre
	X.t += dt * (1.8 if _presse() else 1.0); var t: float = X.t; var ag: Agent = n.a; var bi: MeshInstance3D = g.garde.pap.billets; var S: Vector3 = b.auto.I.seat
	if bourse <= 0 or direct: bi.visible = false; if t > 1.5: X = {}; _encaisse(); paye = true
	if bourse <= 0 or direct: return
	var k_ := 0 if ct < 0.0 else 1; var ve := Vector3(ct * (lx + 0.06), S.y + 0.56, S.z - 0.30); var q: Vector3 = b.chassis.global_transform * ve
	if b.main.is_empty(): b.main = {k = k_, p = ve, fx = Vector3(ct * 0.9, 0.05, -0.42), fy = Vector3(-0.10 * ct, 0.98, 0.10), serre = 0.45, w = 0.0}
	b.main.p = ve; b.main.w = clampf(b.main.w + dt * (2.4 if t < 1.55 else -2.4), 0.0, 1.0); var qui := "L " if k_ == 0 else "R "
	if t > 0.70 and t < 1.75: ag.main_d = q
	elif t >= 1.75 and t < 2.3: ag.main_d = n.to_global(Vector3(0.21, 0.94, -0.06))
	elif t >= 2.3: ag.main_d = Vector3.INF
	bi.visible = t > 0.30 and t < 2.15; if bi.visible: bi.global_transform = Papiers._main(b.rider if t < 1.38 else ag, qui if t < 1.38 else "R ")
	if t > 1.38 and not paye: _encaisse(); g.hud.dit("عامل المحطة", MERCI[randi() % 3], 2.4)
	if t > 2.5: X = {}
func _fin() -> void:
	if fini: return
	_encaisse(); if is_instance_valid(P) and P.tenu: P.repose()
	for z in [son, ui, col]: if is_instance_valid(z): z.queue_free()
	son = null; ui = null; ec = null; fini = true; et = ""; X = {}; b.main = {}; b.vers = Vector3.INF; if b.auto != null: b.auto.vitre_but = 0.0
	g.garde.pap.billets.visible = false; g.plan = {}; g.cam_pos = Vector3.ZERO
	if is_instance_valid(n) and n != null: n.geste = ""; n.regard = Vector3.INF; if n.a != null: n.a.main_d = Vector3.INF; n.a.penche = 0.0; n.a.parle = false
	g.atelier.rentre()
