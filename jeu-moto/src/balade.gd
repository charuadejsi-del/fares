class_name Balade
extends Visite
## PC : le joueur sort de sa voiture (ou descend de sa moto) quand il veut et marche librement dans la ville : touche F, ou Triangle a la manette.
## La porte s'ouvre vraiment, un pied sort apres l'autre, la tete passe sous le toit. A pied : marche, course, camera libre, murs, voitures et passants solides.
const MARCHE := 1.65; const COURSE := 3.9; const RAYON := 0.30; const LAISSE := 140.0; const OUVERT := 1.12
var auto := false; var lx := 0.5; var lz := 1.1; var P0 := {}; var cy := 0.0; var psi1 := 0.0; var ouv := 0.0; var mv := false; var ec := 1.0; var aide_t := 1.2; var of := Vector3.ZERO; var oc := 3.2; var ferme := false
static func lance(jeu: Node) -> Balade:
	var b_: Bike = jeu.bike; var h_ = jeu.hawma
	if not Gfx.PC or jeu.vis != null or jeu.auto or jeu.hud.mode != "play" or b_.fall > 0.0 or b_.rider == null or not b_.rider.visible: return null
	if absf(b_.v) > 0.8: jeu.hud.say("حبّس باش تهبط", Color(1, 0.8, 0.45), 1.6); return null
	if not jeu.garde.chase.is_empty() or jeu.garde.en_controle() or h_.actif and (h_.fige or h_.cine.on or h_.recit.parle()): return null
	var v := Balade.new(jeu, null); v.auto = b_.auto != null; v.prox = jeu.life.cars.filter(func(c_): return c_.pos.distance_squared_to(b_.position) < 900.0); var ok := false
	if v.auto: v.lx = b_.auto.hw; v.lz = b_.auto.hl; v.s = -1.0; var p := v._dehors(); ok = not v._dans_auto(p) and not jeu.garde.mur(b_.position, p) and absf(p.y - b_.position.y) < 0.6
	else:
		for z: float in [-1.0, 1.0]: v.s = z; var p := v._monte_pt(); if not v._dans_auto(p) and not jeu.garde.mur(b_.position, p): ok = true; break
	if not ok: jeu.hud.say("ما كاش بلاصة باش تهبط هنا", Color(1, 0.8, 0.45), 1.8); return null
	v._commence(); return v
func _base() -> Transform3D: return Transform3D(Basis(Vector3.UP, b.yaw), b.position)
func _dehors() -> Vector3:      # debout a cote de la porte ouverte
	var z: float = b.auto.I.seat.z + 0.44; var p := _base() * Vector3(-lx - 0.64, 0, z); p.y = g.city.ground_y(p + Vector3.UP * 0.6); return p
func _commence() -> void:
	Rider.clips_pilote(); caisse = b.box_case.visible; ch_y = b.chassis.position.y; cy = g.cam_yaw; m = Releve.new(b, Vector3.ZERO); m.et = "visite"; b.fall_dir = s; m.k_moto = 0.0; r.coude = Vector3(0.80, -0.75, -0.25); r.ecart = Vector2.ZERO
	if auto:
		ec = float(b.auto.I.sc); var A: Dictionary = b.auto.der; var X_ := _base().affine_inverse() * b.chassis.global_transform.orthonormalized(); P0 = {hip = X_ * (A.hip * ec), tilt = A.tilt, h = [], f = []}
		for i in 2: P0.h.append([X_ * (A.h[i][0] * ec), X_.basis * (A.h[i][1] as Vector3), X_.basis * (A.h[i][2] as Vector3), A.h[i][3]]); P0.f.append([X_ * (A.f[i][0] * ec), A.f[i][1]])
		r.reparent(b, true); b.auto.dedans = false; pos = _dehors(); psi1 = 0.9; et = "sort"; te = 0.0; _son("choc", -26.0)
	else: file = [["descend"], ["libre"]]; _suivant()
## x : 0 assis au volant, 1 debout dehors
func _portiere(x: float) -> void:
	var Z := _base(); var S: Vector3 = P0.hip; var w := -lx; var out := Z.affine_inverse() * _dehors(); var hinge: Array = b.auto.hd.get("porte", {}).get("ch", [-lx + 0.05, 0.0, S.z - 0.85]); var long: float = b.auto.hd.get("porte", {}).get("L", 1.1)
	var hip: Vector3 = Releve._cle([[0.0, S], [0.22, S + Vector3(-0.12, 0.015, 0.0)], [0.42, Vector3(w + 0.13, S.y + 0.07, S.z - 0.03)], [0.60, Vector3(w - 0.14, 0.80, S.z)], [0.80, Vector3(w - 0.38, 0.895, S.z + 0.16)], [1.0, out + Vector3(0, 0.915, 0)]], x)
	var tl: float = Releve._cle([[0.0, float(P0.tilt)], [0.22, 0.05], [0.42, 0.48], [0.60, 0.60], [0.80, 0.18], [1.0, -0.12]], x); var psi: float = Releve._cle([[0.0, 0.0], [0.30, 0.50], [0.55, 0.72], [0.78, lerpf(0.72, psi1, 0.45)], [1.0, psi1]], x); var k := lerpf(ec, 1.0, smoothstep(0.1, 0.8, x))
	var droit := func(p: Vector3) -> Vector3: var q := Z * p; q.y = g.city.ground_y(q + Vector3.UP * 0.5) + 0.10; return Z.affine_inverse() * q
	var R1 := Basis(Vector3.UP, psi1); var g1: Vector3 = droit.call(Vector3(w - 0.36, 0, S.z - 0.20)); var d1: Vector3 = droit.call(Vector3(w - 0.25, 0, S.z + 0.02)); var g2: Vector3 = droit.call(out + R1 * Vector3(-0.125, 0, 0.03)); var d2: Vector3 = droit.call(out + R1 * Vector3(0.125, 0, -0.03))
	var ug := clampf((x - 0.10) / 0.26, 0.0, 1.0); var ug2 := clampf((x - 0.67) / 0.15, 0.0, 1.0); var ud := clampf((x - 0.38) / 0.26, 0.0, 1.0); var ud2 := clampf((x - 0.81) / 0.15, 0.0, 1.0)
	var fg := Releve._un_pas(P0.f[0][0], g1, ug, 0.30) if ug2 <= 0.0 else Releve._un_pas(g1, g2, ug2, 0.06); var fd := Releve._un_pas(P0.f[1][0], d1, ud, 0.30) if ud2 <= 0.0 else Releve._un_pas(d1, d2, ud2, 0.06)
	var F := [[fg, lerpf(float(P0.f[0][1]), 0.0, ug) + 0.25 * sin(ug * PI) + 0.3 * sin(ug2 * PI), lerpf(psi1 * 0.45 * ug, psi1, ug2) - psi], [fd, lerpf(float(P0.f[1][1]), 0.0, ud) + 0.25 * sin(ud * PI) + 0.3 * sin(ud2 * PI), lerpf(psi1 * 0.35 * ud, psi1, ud2) - psi]]
	# mains : la gauche suit la porte, la droite lache le volant et pousse sur l'assise
	var D := Transform3D(Basis(Vector3.UP, -ouv * OUVERT), Vector3(hinge[0], 0, hinge[2])); var pg := [D * Vector3(0.14, 0.86, long * 0.60), D.basis * Vector3(-0.35, -0.10, 0.9), D.basis * Vector3(-1, 0, 0), 0.55]; var as_ := [Vector3(w + 0.30, S.y - 0.02, S.z + 0.26), Vector3(-0.35, -0.5, -0.8), Vector3(0, -1, 0.1), 0.25]; var rep := [_rel(0), _rel(1)]
	for i in 2: var t: Array = [out + R1 * (rep[i][0] as Vector3), R1 * (rep[i][1] as Vector3), R1 * (rep[i][2] as Vector3), rep[i][3]]; rep[i] = t
	var H_ := [Releve._main(Releve._main(P0.h[0], pg, smoothstep(0.0, 0.08, x)), rep[0], smoothstep(0.56, 0.76, x)), Releve._main(Releve._main(P0.h[1], as_, smoothstep(0.26, 0.44, x)), rep[1], smoothstep(0.62, 0.84, x))]
	if x <= 0.0: H_[0] = Releve._main(P0.h[0], pg, main_p)
	var po := Vector3(0.16, 0.95, 0.30).lerp(Vector3(0.24, 0.75, 0.55), smoothstep(0.05, 0.3, x)).lerp(Vector3(0.20, 0.35, 0.9), smoothstep(0.55, 0.85, x)); var I := Basis(Vector3.UP, -psi)
	for i in 2: F[i][0] = I * (F[i][0] as Vector3) / k; H_[i] = [I * (H_[i][0] as Vector3) / k, I * (H_[i][1] as Vector3), I * (H_[i][2] as Vector3), H_[i][3]]
	m.P = {hip = I * hip / k, tilt = tl, h = H_, f = F, reg = 0.05 + 0.25 * sin(clampf((x - 0.1) / 0.6, 0.0, 1.0) * PI), pole = po}; m._pose(Transform3D(Z.basis * Basis(Vector3.UP, psi).scaled(Vector3.ONE * k), Z.origin)); pos = Z * Vector3(hip.x, 0, hip.z); pos.y = g.city.ground_y(pos + Vector3.UP * 0.6)
var main_p := 0.0
func _rel(i: int) -> Array: return (REPOS[i] as Array).duplicate()
func _droit_pose() -> void: m.P = _droit(); m.pos = pos; m.yw = yaw; m.pl.clear(); r.fondu_k = 1.0; m._pose(_T())
## il revient vers son vehicule et remonte
func rentre() -> void:
	if et != "libre": return
	var z := _dehors() if auto else _monte_pt()
	if not auto and Vector2(pos.x - z.x, pos.z - z.z).length() > Vector2(pos.x - b.position.x, pos.z - b.position.z).length() + 0.1:      # il est de l'autre cote : il monte par la si la place est libre
		s = -s; b.fall_dir = s; var z2 := _monte_pt()
		if g.garde.mur(b.position, z2) or _dans_auto(z2): s = -s; b.fall_dir = s
		else: z = z2
	if Vector2(pos.x - b.position.x, pos.z - b.position.z).length() > 4.6 + lz: g.hud.say("قرّب للطوموبيل باش تركب" if auto else "قرّب للموطو باش تركب", Color(1, 0.8, 0.45), 1.8); return
	prox = g.life.cars.filter(func(c_): return c_.pos.distance_squared_to(pos) < 900.0 and c_.v < 1.0); var L := _chemin(pos, z); if L.is_empty(): L = [z]
	retour = true; file = [["marche", L]]; if not auto: file.append_array([["tourne"], ["remonte"]])
	else: file.append(["entre"])
	mv = false; _suivant()
func repart() -> void: pass      # les missions attendent simplement qu'il remonte
func place() -> bool: return false
func _suivant() -> void:
	if file.is_empty() and et in ["remonte", "entre"]: _fin(); return
	super()
	if et == "libre": mv = false; _raccord(0.2); m.pl.clear()
	elif et == "entre": psi1 = wrapf(yaw - b.yaw, -PI, PI); m.pl.clear(); _raccord(0.3)
func _fin() -> void:
	super(); _porte(0.0)
	if auto and is_instance_valid(r) and b.auto != null: r.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * float(b.auto.I.sc)), Vector3.ZERO); r.fondu_k = 1.0; b.auto.pose(0.0)
func _porte(o: float) -> void: ouv = o; if b.auto != null: b.auto.ouvre_porte(o * OUVERT)
func _sur_moto(a: Vector3, z: Vector3) -> bool:
	if not auto: return super(a, z)
	var X_ := _base().affine_inverse(); var p := X_ * a; var q := X_ * z
	for i in 9: var w := p.lerp(q, i / 8.0); if absf(w.x) < lx + 0.24 and absf(w.z) < lz + 0.20: return true
	return false
func _chemin(a: Vector3, z: Vector3) -> Array:
	if not auto: return super(a, z)
	if _libre(a, z): return [z]
	var C: Array = []; for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]: var p := _base() * Vector3(q.x * (lx + 0.55), 0, q.y * (lz + 0.55)); p.y = g.city.ground_y(p + Vector3.UP * 0.5); C.append(p)
	var best: Array = []; var bl := 1e9
	for i in 4: for sens_: int in [1, -1]: for nb: int in [1, 2, 3]:
		var L: Array = []; for j in nb: L.append(C[posmod(i + sens_ * j, 4)])
		L.append(z); var q := a; var l := 0.0; var ok := true
		for w: Vector3 in L:
			if not _libre(q, w): ok = false; break
			l += q.distance_to(w); q = w
		if ok and l < bl: bl = l; best = L
	return best
func tick(dt: float) -> bool:
	if fini: return true
	if b.fall > 0.0 or not is_instance_valid(r) or r != b.rider or not r.is_inside_tree(): fini = true; _porte(0.0); return true
	te += dt; tps += dt; b.v = 0.0; if auto: b.auto.dedans = false
	else:
		if caisse: b.box_case.visible = true
		_moto(dt)
	var ok := false
	match et:
		"sort":      # la porte d'abord, puis le corps, puis il referme
			if te < 2.75: _porte(smoothstep(0.15, 0.85, te)); main_p = smoothstep(0.0, 0.18, te); _portiere(clampf((te - 0.45) / 2.05, 0.0, 1.0)); yaw = b.yaw + psi1
			else:
				if not ferme: ferme = true; pos = _dehors(); _droit_pose(); _raccord(0.25)
				_porte(1.0 - smoothstep(2.80, 3.35, te)); _debout(dt, REPOS); if te > 3.35: _son("choc", -19.0); file = [["libre"]]; ok = true
		"entre":
			if te < 0.45: _vise(_base() * Vector3(-lx, 0, b.auto.I.seat.z - 0.1), dt, 3.6)
			if te < 0.75: _porte(smoothstep(0.20, 0.75, te)); _debout(dt, REPOS); psi1 = clampf(wrapf(yaw - b.yaw, -PI, PI), -1.2, 1.5)
			elif te < 2.70: _porte(1.0); r.fondu_k = minf(1.0, r.fondu_k + dt / m.fond); _portiere(1.0 - clampf((te - 0.75) / 1.90, 0.0, 1.0))
			else: main_p = 1.0 - smoothstep(3.00, 3.25, te); _porte(1.0 - smoothstep(2.70, 3.10, te)); _portiere(0.0); if te > 3.25: _son("choc", -19.0); ok = true
		"descend":
			xm = 1.0 - clampf((te - 0.44) / 1.80, 0.0, 1.0); m.beq = clampf((te - 0.05) / 0.42, 0.0, 1.0); r.fondu_k = minf(1.0, r.fondu_k + dt / m.fond); m.enjambe(xm); ok = te >= 2.24
			if ok: pos = m.T0.origin; yaw = m.yw; m.beq = 0.0; _droit_pose()
		"remonte": xm = clampf(te / 1.85, 0.0, 1.0); m.beq = clampf((te - 1.74) / 0.40, 0.0, 1.0); r.fondu_k = minf(1.0, r.fondu_k + dt / m.fond); m.enjambe(xm); ok = te >= 2.18
		"tourne":
			var p := b.position + Basis(Vector3.UP, b.yaw) * Vector3(0, 0, -0.05); var e_ := _vise(p, dt, 4.2); m.pos = pos; m.yw = yaw; var mn: Array = m._prises().h; mn[0 if s > 0.0 else 1] = REPOS[0 if s > 0.0 else 1]; _debout(dt, mn if te > 0.25 else REPOS, 0.06 if te > 0.25 else -0.12, -0.1); ok = te > 0.75 and e_ < 0.07 or te > 3.0
		"marche": ok = _marche(dt)
		"libre": _flane(dt)
	if ok: _suivant()
	return fini
## ---- a pied, au clavier ou a la manette ----
func _flane(dt: float) -> void:
	var k := func(a, c_): return 1.0 if Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(c_) else 0.0
	var e := Vector2(k.call(KEY_RIGHT, KEY_D) - k.call(KEY_LEFT, KEY_A) + g._axis(JOY_AXIS_LEFT_X, 0.17), k.call(KEY_UP, KEY_W) - k.call(KEY_DOWN, KEY_S) - g._axis(JOY_AXIS_LEFT_Y, 0.17)) if g.hud.mode == "play" and not g.headless else Vector2.ZERO
	var L := minf(1.0, e.length()); var court: bool = Input.is_physical_key_pressed(KEY_SHIFT) or g._axis(JOY_AXIS_TRIGGER_RIGHT, 0.1) > 0.4; var d := Basis(Vector3.UP, cy + g.orb) * Vector3(e.x, 0, -e.y); var vm := L * (COURSE if court else MARCHE); var y0 := yaw; var al0 := al
	if L > 0.05: var er := wrapf(atan2(-d.x, -d.z) - yaw, -PI, PI); yaw += clampf(er * minf(1.0, dt * 10.0), -7.0 * dt, 7.0 * dt); vm *= clampf(1.25 - absf(er) * 0.8, 0.15, 1.0)
	al = move_toward(al, vm, dt * (4.6 if vm > al else 7.5))
	if al < 0.06 and L <= 0.05:
		if mv: mv = false; m.pl.clear(); _raccord(0.28)
		pos = _bute(pos, pos); _debout(dt, REPOS)
	else:
		if not mv: mv = true; ph = 0.0; _raccord(0.22)
		var q := _bute(pos, pos + Vector3(-sin(yaw), 0, -cos(yaw)) * al * dt); var pa := Vector2(q.x - pos.x, q.z - pos.z).length(); pos = q; if dt > 0.0: al = minf(al, pa / dt + 0.5)      # contre un mur, il ralentit au lieu de patiner
		_sol(dt); var e_ := 1.0 - exp(-dt * 8.0); pen = pen.lerp(Vector2(clampf((al - al0) / maxf(dt, 0.004) * 0.035, -0.12, 0.14) + 0.018 * al, clampf((yaw - y0) / maxf(dt, 0.004) * al / 9.81, -0.16, 0.16)), e_)
		r.global_transform = _T() * Transform3D(Basis(Vector3.RIGHT, -pen.x) * Basis(Vector3.BACK, pen.y), Vector3.ZERO); r.fondu_k = minf(1.0, r.fondu_k + dt / m.fond)
		var M: Dictionary = Rider.CLR.marche; var C: Dictionary = Rider.CLR.court; var lm: float = absf(M.pos[-1].z - M.pos[0].z); var lc: float = absf(C.pos[-1].z - C.pos[0].z); var kc := smoothstep(1.85, 2.7, al); ph = fposmod(ph + pa / lerpf(lm, lc, kc), 1.0)
		var fm: float = ph * (M.n - 1.0); var fc: float = fposmod(ph + float(C.get("ph", 0.0)) - float(M.get("ph", 0.0)), 1.0) * (C.n - 1.0); var hm := Rider.bassin(M, fm); var hc := Rider.bassin(C, fc); r.joue(M, fm, Vector3(lerpf(hm.x, hc.x, kc), lerpf(hm.y, hc.y, kc), 0.0), C, fc, kc)
	aide_t -= dt
	if aide_t <= 0.0 and g.hud.msg_t <= 0.0 and Vector2(pos.x - b.position.x, pos.z - b.position.z).length() < 2.6 + lz: aide_t = 6.0; g.hud.say("F  اركب      Shift  اجري", Color(0.75, 0.9, 1.0), 2.2)
## murs, poteaux, glissieres, bord des ponts, voitures, personnes et son propre vehicule : il glisse le long
func _bute(p0: Vector3, p1: Vector3) -> Vector3:
	var q := p1
	for it in 2:
		var v := Vector2(q.x, q.z); var C: Array = g.city.cell(v)
		for w in C[0]:
			var z := Geometry2D.get_closest_point_to_segment(v, w[0], w[1]); var d := v - z; var L := d.length(); var lim: float = RAYON + (float(w[2]) if w[3] == 5 else 0.0); if L < lim and L > 0.0005: v += d / L * (lim - L)
		for c_ in C[1]: var d := v - Vector2(c_.x, c_.y); var L := d.length(); var lim: float = c_.z + RAYON * 0.8; if L < lim and L > 0.0005: v += d / L * (lim - L)
		q = Vector3(v.x, q.y, v.y); q += m._hors_auto(q, RAYON)
		var l := _base().affine_inverse() * q; var hx := lx + RAYON if auto else 0.42; var hz := lz + RAYON if auto else 1.15
		if absf(l.x) < hx and absf(l.z) < hz:
			if hx - absf(l.x) < hz - absf(l.z): l.x = hx * (signf(l.x) if l.x != 0.0 else -1.0)
			else: l.z = hz * signf(l.z)
			var y := q.y; q = _base() * l; q.y = y
		for n_: Pnj in Pnj.tous: var d := q - n_.ici(); d.y = 0.0; var L := d.length(); if L < 0.58 and L > 0.01: q += d / L * (0.58 - L)
		if not g.city.K.tab.is_empty(): var td: Array = g.city.K.tablier(q.x, q.y + 0.4, q.z); if not td.is_empty() and absf(td[1]) > td[2] - 0.35: var n2: Vector2 = -td[3] * signf(td[1]) * (absf(td[1]) - (td[2] - 0.35)); q.x += n2.x; q.z += n2.y
	if p0 != p1 and g.city.blocked(Vector2(p0.x, p0.z), Vector2(q.x, q.z)): return p0
	var y1: float = g.city.ground_y(q + Vector3.UP * 0.5); if absf(y1 - p0.y) > 0.6: return p0
	if Vector2(q.x - b.position.x, q.z - b.position.z).length() > LAISSE:
		if aide_t < 4.0: aide_t = 8.0; g.hud.say("بعدت بزاف على المركبة تاعك", Color(1, 0.8, 0.45), 2.2)
		return p0
	return q
func _vise_cam() -> Vector3: return (b.position.lerp(pos, 0.6) if et in ["sort", "entre", "descend", "remonte", "tourne"] else pos) + Vector3.UP * 1.42
func filme(cam: Camera3D, dt: float) -> void:      # troisieme personne : la souris tourne autour de lui, la camera se rapproche si un mur gene
	if fini: return
	var o := _vise_cam(); of = o if of == Vector3.ZERO or of.distance_to(o) > 6.0 else of.lerp(o, 1.0 - exp(-dt * 9.0))
	if et in ["sort", "entre", "descend", "remonte"] and g.orb_t > 0.6: g.orb = lerp_angle(g.orb, wrapf(b.yaw + 0.75 * -s - cy, -PI, PI), 1.0 - exp(-dt * 2.2))      # de trois quarts arriere, cote portiere
	var a: float = cy + float(g.orb); var ti := clampf(0.20 + float(g.orp), -0.25, 1.15); var vo := Vector3(sin(a) * cos(ti), sin(ti), cos(a) * cos(ti)); var but: float = (3.1 + (1.5 if auto and et != "libre" else 0.0)) * clampf(float(g.zoom), 0.6, 1.8); var lib := but
	for i in range(1, 9):
		var l := but * i / 8.0; var p := of + vo * l; if g.city.blocked(Vector2(of.x, of.z), Vector2(p.x, p.z)) or p.y < g.city.base_y(p) + 0.25 or l > 1.0 and m._hors_auto(p - Vector3.UP * 1.2, 0.15) != Vector3.ZERO and p.y < g.city.base_y(p) + 1.7: lib = maxf(0.7, but * (i - 1) / 8.0); break
	oc = minf(oc, lib) if lib < oc else lerpf(oc, lib, 1.0 - exp(-dt * 3.5)); g.orb_t += 0.0
	var c0 := of + vo * oc; c0.y = maxf(c0.y, g.city.base_y(c0) + 0.25); cam.position = c0; cam.look_at(of + Vector3.UP * 0.08); cam.fov = lerpf(cam.fov, 58.0 + 5.0 * smoothstep(2.0, 3.9, al), 1.0 - exp(-dt * 5.0)); cam.h_offset = 0.0; cam.v_offset = 0.0
	if absf(cam.near - 0.1) > 0.001: cam.near = 0.1
