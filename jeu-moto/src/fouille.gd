class_name Fouille
extends RefCounted
## Fouille a un barrage BRI : le pilote descend de la moto, leve les bras, un agent le palpe de la tete aux pieds, son collegue ouvre la caisse,
## puis le pilote remonte en selle. Memes personnages, memes mains, aucun fondu : chaque etape attend que la precedente soit vraiment finie.
const ETAPES := ["ordre", "descend", "recule", "approche", "palpe", "coffre", "verdict", "revient", "enfourche"]
## points palpes [hauteur, ecart, avant, flexion de l'agent]
const PALPE := [[1.42, 0.20, 0.02, 0.0], [1.30, 0.22, 0.05, 0.05], [1.16, 0.20, 0.10, 0.10], [1.04, 0.17, 0.12, 0.18], [0.94, 0.20, 0.02, 0.30], [0.90, 0.15, -0.10, 0.34], [0.72, 0.15, 0.04, 0.62], [0.50, 0.14, 0.05, 0.92], [0.28, 0.13, 0.05, 1.15], [0.16, 0.13, 0.06, 1.25]]
var g: Garde; var b: Bike; var r: Rider; var m: Releve; var po: Dictionary; var A: Dictionary; var C: Dictionary; var et := ""; var n := -1; var te := 0.0; var s := 1.0; var fini := false; var yaw := 0.0; var bras := 0.0; var pos := Vector3.ZERO; var dit := {}; var tps := 0.0; var couv := 0.0; var charge := ""; var trouve := 0
func _init(garde: Garde, poste: Dictionary) -> void:
	g = garde; b = g.bike; r = b.rider; po = poste; A = po.ag[0]; C = po.ag[1]; A.tenu = true; C.tenu = true
	# du cote du trottoir s'il y a la place de tenir debout
	s = 1.0
	for z: float in [1.0, -1.0]:
		var p := b.position + b.fwd().cross(Vector3.UP) * z * 1.5; if not g.mur(b.position, p) and not g.voiture_a(p, null): s = z; break
	m = Releve.new(b, Vector3.ZERO); m.et = "fouille"; b.fall_dir = s; m.k_moto = 0.0; _entre()
func _parle(t: String, d: float, qui := "BRI") -> void: g.game.hud.dit(qui, t, d); g.repliques.append(t)
func _entre() -> void:
	n += 1; te = 0.0; if n >= ETAPES.size(): _fin(); return
	et = ETAPES[n]
	match et:
		"ordre": A.geste = "montre"; _parle("طفّي الموتور وانزل من فضلك، تفتيش", 2.6)
		"descend":
			r.reparent(b, true); m.pos = m._sol(b.position + Basis(Vector3.UP, b.yaw) * Vector3(s * 1.30, 0, -0.05)); m.yw = b.yaw + s * PI * 0.5; m.P = m._prises(); m.T0 = Transform3D(Basis(Vector3.UP, m.yw), m.pos); m.Pa = m._dans_moto(); r.fige(); r.fondu_k = 0.0; m.fond = 0.35
		"recule": r.global_transform = m.T0; r.fige(); r.fondu_k = 0.0; m.fond = 0.5; m.P = m._prises(); yaw = m.yw; pos = m.pos; _parle("ارفع يديك خويا، دقيقة برك", 2.4)
		"approche": A.geste = ""; C.geste = ""
		"palpe": A.n.geste = ""; A.n.regard = Vector3.INF; _parle("عندك كاش حاجة في جيوبك؟", 2.2)
		"coffre":
			A.n.main_d = Vector3.INF; A.n.main_g = Vector3.INF; A.n.penche = 0.0; charge = g.game.charge_nom()
			_parle("واش كاين في الكاصة؟" if b.box_case.visible else "نشوفو تحت السلة", 2.2)
		"verdict":
			if charge != "": _parle("%s؟ مليح، بصحتك الخدمة" % charge, 2.8)
			else: _parle("كلش نقي. سامحنا على التعطيل", 2.6)
			A.n.geste = "salut"
		"revient": r.fige(); r.fondu_k = 0.0; m.fond = 0.5; A.n.geste = "va"; _parle("تقدر تكمّل طريقك", 2.2)
		"enfourche": m.T0 = r.global_transform; m.P = m._prises(); m.Pa = m._dans_moto(); r.fige(); r.fondu_k = 0.0; m.fond = 0.3
## deplacement d'un agent : vrai quand il est en place, tourne vers « vers »
func _va(a: Dictionary, p: Vector3, vers: Vector3, dt: float, v := 1.35) -> bool:
	var q: Agent = a.n; var d := p - q.global_position; d.y = 0.0; var L := d.length(); var vv := 0.0; var c := vers - q.global_position
	if L > 0.06: vv = minf(v, 0.25 + L * 2.2); c = d if L > 0.45 else c
	var ec := wrapf(atan2(-c.x, -c.z) - q.rotation.y, -PI, PI); q.rotation = Vector3(0, q.rotation.y + clampf(ec, -dt * 4.5, dt * 4.5), 0); if absf(ec) > 0.9 and L > 0.45: vv *= 0.25
	var z := q.global_position + d.normalized() * minf(vv * dt, L); z.y = lerpf(z.y, g.city.ground_y(z + Vector3.UP * 0.5), 1.0 - exp(-dt * 14.0)); q.global_position = z; q.anime(dt, vv); if q.arme != null: q.arme.visible = false
	return L <= 0.08 and absf(ec) < 0.16
func _corps() -> Transform3D: return Transform3D(Basis(Vector3.UP, yaw), pos)
## pose debout ; bras : 0 le long du corps, 1 leves a l'horizontale, coudes souples
func _debout(dt: float) -> void:
	var D: Dictionary = Releve.DEBOUT; var h := []
	for i in 2:
		var q := -1.0 if i == 0 else 1.0; var bas: Array = D.h[i]; var y := 1.43 + 0.012 * sin(tps * 2.1 + i)
		h.append([(bas[0] as Vector3).lerp(Vector3(0.66 * q, y, -0.06), bras), (bas[1] as Vector3).normalized().lerp(Vector3(q, 0.10, -0.05), bras), (bas[2] as Vector3).normalized().lerp(Vector3(0, -1, 0.05), bras), lerpf(0.45, 0.06, bras)])
	m.P = {hip = D.hip + Vector3(0.010 * sin(tps * 0.9), 0.0, 0.0), tilt = D.tilt, h = h, f = [[Vector3(-0.17, 0.10, 0.02), 0.0], [Vector3(0.17, 0.10, -0.02), 0.0]], reg = 0.04, pole = Vector3(0.20, 0.35, 0.9)}
	r.fondu_k = minf(1.0, r.fondu_k + dt / m.fond); m._pose(_corps())
func tick(dt: float) -> bool:
	if fini: return true
	if A.n == null or C.n == null: _fin(); return true
	if b.in_gas > 0.5: dt *= 1.8      # gaz : on abrege
	te += dt; tps += dt; b.v = 0.0; bras = move_toward(bras, 1.0 if et in ["approche", "palpe"] or et == "recule" and te > 0.9 else 0.0, dt * 1.6)
	var cote := b.fwd().cross(Vector3.UP) * s; var ligne := pos if n >= 2 else b.position + cote * 1.6; var arr := b.position - b.fwd() * (absf(b.D.box.z) + 0.95 if b.D.has("box") else 1.5)
	var face := ligne + cote * 0.02 - Basis(Vector3.UP, yaw).z * 0.60 if n >= 2 else ligne + b.fwd() * 1.5; var ok := true
	match et:
		"ordre": _va(A, b.position + b.fwd() * 1.9 + cote * 1.5, b.position, dt); _va(C, arr - b.fwd() * 0.9, b.position, dt); ok = te > 2.2
		"descend":
			_va(A, b.position + b.fwd() * 2.0 + cote * 1.9, r.global_position, dt); _va(C, arr, b.position, dt); m.te = 1.18 * (1.0 - clampf(te / 1.35, 0.0, 1.0)); r.fondu_k = minf(1.0, r.fondu_k + dt / m.fond); m.enjambe(); ok = te >= 1.35
		"recule":      # il lache la moto, recule d'un pas et se tourne vers l'agent
			var x := smoothstep(0.0, 1.0, te / 1.5); pos = m.pos + cote * 0.45 * x; pos.y = g.city.ground_y(pos + Vector3.UP * 0.5); yaw = lerp_angle(m.yw, b.yaw, x); _debout(dt); _va(A, pos + b.fwd() * 1.5, pos, dt); _va(C, arr, b.position, dt); ok = te > 1.7
		"approche": _debout(dt); ok = _va(A, face, pos, dt) or te > 6.0; _va(C, arr, b.position, dt)
		"palpe":
			_debout(dt); _va(A, face, pos, dt); _va(C, arr, b.position, dt); var u := clampf(te / 6.2, 0.0, 1.0) * (PALPE.size() - 1); var i := mini(int(u), PALPE.size() - 2); var f := smoothstep(0.0, 1.0, u - i); var q := []
			for k in 4: q.append(lerpf(PALPE[i][k], PALPE[i + 1][k], f))
			var T := _corps(); var tap := 0.018 * sin(te * 9.0); A.n.penche = move_toward(A.n.penche, q[3], dt * 1.6); A.n.main_d = T * Vector3(-float(q[1]) - tap, q[0], -float(q[2])); A.n.main_g = T * Vector3(float(q[1]) + tap, q[0], -float(q[2])); ok = te > 6.5
		"coffre":
			_debout(dt); _va(A, pos + b.fwd() * 1.25, pos, dt); var X := b.chassis.global_transform; var c: Vector3 = X * (b.D.box + Vector3(0, 0.20, 0.16)) if b.box_case.visible else X * Vector3(0, 0.80, 0.62)
			_va(C, arr, b.position, dt); couv = move_toward(couv, 1.0 if te > 0.6 and te < 3.2 else 0.0, dt * 1.7); b.couvercle(couv); C.n.regard = c; C.n.penche = move_toward(C.n.penche, 0.35 if te > 0.3 and te < 3.4 else 0.0, dt); var o := Vector3(0, 0.10 * couv, 0.05)
			C.n.main_d = c + X.basis * (o + Vector3(0.13, 0, 0)) if te < 3.5 else Vector3.INF; C.n.main_g = c + X.basis * (o + Vector3(-0.13, 0, 0)) if te < 3.5 else Vector3.INF; ok = te > 4.1
		"verdict": _debout(dt); _va(A, pos + b.fwd() * 1.35, pos, dt); _va(C, C.x0, b.position, dt); ok = te > 2.7
		"revient":
			var x := smoothstep(0.0, 1.0, te / 1.4); var z := b.position + Basis(Vector3.UP, b.yaw) * Vector3(s * 1.30, 0, -0.05); pos = pos.lerp(z, minf(1.0, dt * 4.0 * x + 0.001)) if te < 1.4 else z; pos.y = g.city.ground_y(pos + Vector3.UP * 0.5); yaw = lerp_angle(yaw, b.yaw + s * PI * 0.5, minf(1.0, dt * 5.0)); m.pos = pos; m.yw = yaw
			if te < 1.0: _debout(dt)
			else:
				if te - dt < 1.0: r.fige(); r.fondu_k = 0.0; m.fond = 0.5
				m.P = m._prises(); r.fondu_k = minf(1.0, r.fondu_k + dt / m.fond); m._pose(_corps())
			_va(A, A.x0, b.position, dt); _va(C, C.x0, b.position, dt); ok = te > 1.7
		"enfourche":
			if te - dt <= 0.0: m.T0 = _corps(); m.P = m._prises(); m.Pa = m._dans_moto()
			m.te = minf(te, 1.18); r.fondu_k = minf(1.0, r.fondu_k + dt / m.fond); m.enjambe(); _va(A, A.x0, b.position, dt); _va(C, C.x0, b.position, dt); ok = te >= 1.25
	if ok: _entre()
	return fini
func _fin() -> void:
	fini = true; et = ""
	for a in [A, C]: a.tenu = false; a.but = a.x0; a.geste = "va" if is_same(a, A) else ""; if a.n != null: a.n.main_d = Vector3.INF; a.n.main_g = Vector3.INF; a.n.penche = 0.0
	b.couvercle(0.0); b.reset_to(b.position, b.yaw); g.game.life.clear_near(b.position, 1.0) if false else null
func foyer() -> Vector3: return (pos if n >= 2 else b.position) + Vector3.UP * 1.05 if et != "coffre" else b.chassis.global_transform * (b.D.box as Vector3) + Vector3.UP * 0.35
