class_name Balade
extends Visite
## PC : le joueur sort de sa voiture (ou descend de sa moto) quand il veut et marche librement dans la ville : touche F, ou Triangle a la manette.
## La porte s'ouvre vraiment, un pied sort apres l'autre, la tete passe sous le toit. A pied : marche, course, camera libre, murs, voitures et passants solides.
const MARCHE := 1.80; const TROT := 2.75; const COURSE := 5.10; const VIF := 1.35;      # marche, petit trot quand il insiste, course ; VIF : gestes plus rapides autour du vehicule
const RAYON := 0.30; const LAISSE := 140.0; const OUVERT := 1.12
var auto := false; var lx := 0.5; var lz := 1.1; var P0 := {}; var cy := 0.0; var psi1 := 0.0; var ouv := 0.0; var mv := false; var ec := 1.0; var aide_t := 1.2; var of := Vector3.ZERO; var oc := 3.2; var ferme := false
static func lance(jeu: Node, demande := false, vers := Vector3.INF) -> Balade:      # demande : il a choisi de descendre voir quelqu'un, meme si on lui parle encore
	var b_: Bike = jeu.bike; var h_ = jeu.hawma
	if not Gfx.PIED or jeu.vis != null or jeu.auto or jeu.hud.mode != "play" or b_.fall > 0.0 or b_.rider == null or not b_.rider.visible: return null
	if absf(b_.v) > 0.8: jeu.hud.say("حبّس باش تهبط", Color(1, 0.8, 0.45), 1.6); return null
	if not jeu.garde.chase.is_empty() or jeu.garde.en_controle() or h_.actif and (h_.fige or not demande and (h_.cine.on or h_.recit.parle())): return null
	var v := Balade.new(jeu, null); v.auto = b_.auto != null; v.prox = jeu.life.cars.filter(func(c_): return c_.pos.distance_squared_to(b_.position) < 900.0); var ok := false
	if v.auto: v.lx = b_.auto.hw; v.lz = b_.auto.hl; v.s = -1.0; var p := v._dehors(); ok = not v._dans_auto(p) and not jeu.garde.mur(b_.position, p) and absf(p.y - b_.position.y) < 0.6
	else:
		var c1 := -1.0 if vers == Vector3.INF or b_.fwd().cross(Vector3.UP).dot(vers - b_.position) < 0.0 else 1.0      # du cote de la personne qu'il va voir
		for z: float in [c1, -c1]: v.s = z; var p := v._monte_pt(); if not v._dans_auto(p) and not jeu.garde.mur(b_.position, p): ok = true; break
	if not ok:      # coince entre un arbre, un mur ou une voiture : il pousse un peu son vehicule, puis il descend
		var p0 := b_.position; var fw := b_.fwd(); var rt := fw.cross(Vector3.UP)
		for z: Vector3 in [rt * 0.5, -rt * 0.5, fw * 0.9, -fw * 0.9, rt * 1.0, -rt * 1.0, fw * 1.8, -fw * 1.8]:
			if jeu.garde.mur(p0, p0 + z) or jeu.garde.mur(p0 + z, p0 + z * 1.5): continue
			b_.position = Vector3(p0.x + z.x, p0.y, p0.z + z.z); b_.position.y = jeu.city.ground_y(b_.position + Vector3.UP * 0.5)
			for c_: float in [-1.0] if v.auto else [-1.0, 1.0]: v.s = c_; var p := v._dehors() if v.auto else v._monte_pt(); if not v._dans_auto(p) and not jeu.garde.mur(b_.position, p) and absf(p.y - b_.position.y) < 0.6: ok = true; break
			if ok: break
		if not ok: b_.position = p0
	if not ok:
		jeu.hud.say("ما كاش بلاصة باش تهبط هنا", Color(1, 0.8, 0.45), 1.8); if demande: jeu.inv.rep = "E"      # la mission continue sans descendre
		return null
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
		if not b.auto.hd.has("porte"): yaw = b.yaw + psi1; _droit_pose(); file = [["libre"]]; _suivant()      # modele leger, sans porte mobile : il est dehors
	else: pos = _monte_pt(); yaw = b.yaw; file = [["descend"], ["casque", "ote"], ["libre"]] if _a_casque() else [["descend"], ["libre"]]; _suivant()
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
	retour = true
	if ou == "pilote" and not auto: var q := _caisse_pt(); var L2 := _chemin(pos, q); file = [["marche", L2 if not L2.is_empty() else [q]], ["coffre", "range"], ["marche", [z]]]      # le colis d'abord dans la caisse
	else: file = [["marche", L]]; if ou == "pilote": ou = ""; _son("choc", -24.0)
	if not auto: file.append_array([["casque", "met"], ["tourne"], ["remonte"]] if _sans_casque() else [["tourne"], ["remonte"]])
	else: file.append(["entre"])
	mv = false; _suivant()
## ---- une mission : il va voir quelqu'un lui-meme, parle, echange, et revient par ses propres moyens ----
var doit := false; var fl: MeshInstance3D = null      # le colis est encore dans la caisse ; fleche au-dessus du but
func va_voir(q: Pnj, avec: bool, f := "", lourd := 0.0, box := true) -> bool:
	if retour or q == null or q.a == null: return false
	if n == q and is_instance_valid(colis): return true
	n = q; salut = false; X = {}; h = g.hawma if g.hawma != null and g.hawma.actif else null; caisse = caisse or box; var kd := Colis.genre(f, lourd); tz = Colis.TAILLE[kd]; if is_instance_valid(colis): colis.queue_free()
	colis = MeshInstance3D.new(); colis.mesh = Colis.modele(kd, f.contains("édicament") or f.contains("sirop")); colis.top_level = true; colis.visible = false; g.add_child(colis); ou = ""
	if n.colis != null: nc = n.colis.position; n.pose_colis(); ou = "pnj"; n.geste = "donne"
	doit = avec; return true
func repart() -> void:
	if retour or n == null or et != "face" or not X.is_empty(): return
	retour = true; n.regard = b.position; if n.a != null: n.a.main_d = Vector3.INF; n.a.parle = false
	if ou != "pnj": n.geste = "salut"
	g.plan = {}; cy = yaw; g.orb = 0.0; g.orp = 0.0; of = Vector3.ZERO; cl = 1.0; file = [["libre"]]; _suivant()
func place() -> bool: return et == "face" and te > 0.5
func libre() -> bool: return et == "libre" and n == null and not retour
func _pres() -> bool: return Vector2(pos.x - b.position.x, pos.z - b.position.z).length() < (1.5 + lz if auto else 2.4)
## ce que l'ecran lui dit : [touche, phrase, distance]
func guide() -> Array:
	if et != "libre": return []
	var eng := "للطوموبيل" if auto else "للموطو"
	if doit: return ["", "جيب السلعة من " + ("الطوموبيل" if auto else "الصندوق"), pos.distance_to(b.position)]
	if n != null and not retour: return ["", "روح لـ " + Pnj.nom(n.qui), pos.distance_to(n.position)]
	if _pres(): return ["F", "اركب", -1.0]
	return ["", "ارجع " + eng, pos.distance_to(b.position)] if retour else []
func _fleche(dt: float) -> void:
	var but: Vector3 = b.position + Vector3.UP * (2.15 if auto else 1.95) if doit or retour else n.position + Vector3.UP * 2.15 if n != null else Vector3.INF; var vu := et == "libre" and but != Vector3.INF and Vector2(but.x - pos.x, but.z - pos.z).length() > 2.6
	if fl == null and vu: fl = MeshInstance3D.new(); var pm := PrismMesh.new(); pm.size = Vector3(0.30, 0.24, 0.07); fl.mesh = pm; var mt := StandardMaterial3D.new(); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.albedo_color = Color(0.863, 1.0, 0.439); fl.material_override = mt; fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; fl.top_level = true; g.add_child(fl)
	if fl != null: fl.visible = vu; if vu: fl.global_transform = Transform3D(Basis(Vector3.UP, tps * 1.6) * Basis(Vector3.BACK, PI), but + Vector3.UP * (0.10 * sin(tps * 3.2)))
## le but est atteint a pied : la caisse pour prendre le colis, la personne pour lui parler
func _arrive() -> void:
	if doit and _pres():
		if auto: doit = false; ou = "pilote"; c = Vector3(0, 1.10, -0.335); pk = 0.0; _son("pick"); return
		prox = g.life.cars.filter(func(c_): return c_.pos.distance_squared_to(pos) < 900.0); doit = false; var q := _caisse_pt(); var L := _chemin(pos, q); if L.is_empty(): L = [q]
		file = [["marche", L], ["coffre", "prend"], ["libre"]]; mv = false; _suivant(); return
	if n == null or retour or doit: return
	var d := pos - n.position; d.y = 0.0; if d.length() > 1.85: return
	prox = g.life.cars.filter(func(c_): return c_.pos.distance_squared_to(pos) < 900.0)
	for a: float in [0.0, 0.4, -0.4, 0.8, -0.8, 1.3, -1.3, 1.9, -1.9]:      # a un metre, en face, sans personne ni voiture a cet endroit
		var w := n.position + d.normalized().rotated(Vector3.UP, a) * ECART; w.y = g.city.ground_y(w + Vector3.UP * 0.5)
		if Pnj.prise(w, n, 0.70) or _dans_auto(w) or g.garde.mur(n.position, w): continue
		file = [["marche", [w]], ["face"]]; mv = false; _suivant(); return
	file = [["face"]]; mv = false; _suivant()
## filet de securite : s'il se retrouve a pied sans avoir fait le geste (place manquante, scene coupee)
func _casque(mis: bool) -> void:
	if auto or not Gfx.PC or not is_instance_valid(r) or r.helmet == null: return
	if mis: _recoiffe()
	elif r.helmet.visible: _copie_casque(); _pose_casque(); r.helmet.visible = false
func _suivant() -> void:
	if file.is_empty() and et in ["remonte", "entre"]: _fin(); return
	super()
	if et == "libre": mv = false; _raccord(0.2); m.pl.clear(); _casque(false)
	elif et == "remonte": _casque(true)
	elif et == "entre" and not b.auto.hd.has("porte"): _son("choc", -19.0); _fin()
	elif et == "entre": psi1 = wrapf(yaw - b.yaw, -PI, PI); m.pl.clear(); _raccord(0.3)
func _fin() -> void:
	super(); _porte(0.0); _casque(true); if ps != null: ps.queue_free(); ps = null
	if fl != null: fl.queue_free(); fl = null
	g.orb = 0.0; g.orp = 0.0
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
	if n != null and not is_instance_valid(n): n = null; X = {}; if et == "face": retour = true; file = [["libre"]]; _suivant()
	if b.fall > 0.0 or not is_instance_valid(r) or r != b.rider or not r.is_inside_tree():
		fini = true; _porte(0.0); _casque(true)
		if is_instance_valid(colis): colis.queue_free()
		if fl != null: fl.queue_free(); fl = null
		return true
	if n != null: n.regard = pos
	if et in ["sort", "entre", "descend", "remonte", "casque", "tourne"]: dt *= VIF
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
		"coffre": ok = _coffre(dt)
		"casque": ok = _casque_geste(dt)
		"face": _face(dt)
		"libre":
			_flane(dt); if et == "libre": _arrive()
		"tombe": ok = _chute(dt)
	if not fini and is_instance_valid(colis): _objet(dt)
	_fleche(dt); if ok: _suivant()
	return fini
## ---- a pied, au clavier ou a la manette ----
func _flane(dt: float) -> void:
	var k := func(a, c_): return 1.0 if Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(c_) else 0.0
	var e := Vector2(k.call(KEY_RIGHT, KEY_D) - k.call(KEY_LEFT, KEY_A) + g._axis(JOY_AXIS_LEFT_X, 0.17), k.call(KEY_UP, KEY_W) - k.call(KEY_DOWN, KEY_S) - g._axis(JOY_AXIS_LEFT_Y, 0.17)) if g.hud.mode == "play" and not g.headless else Vector2.ZERO
	e += Vector2(g.hud.stick.x, -g.hud.stick.y)
	var L := minf(1.0, e.length()); var court: bool = Input.is_physical_key_pressed(KEY_SHIFT) or g.cde("gaz") > 0.4 or g.hud.held("court"); if essai.is_valid(): var z_: Array = essai.call(); e = z_[0]; L = minf(1.0, e.length()); court = z_[1]
	if mch == null:
		mch = Marcheur.new(r); mch.pas = _pas; mch.prend(yaw)
	elif not mv: mch.prend(yaw)
	mv = true; ec_ = 0.0; mch.yaw = yaw; var vue := cy + float(g.orb); var d := Basis(Vector3.UP, vue) * Vector3(e.x, 0, -e.y)
	# il marche ; s'il continue tout droit, il presse le pas ; Ctrl garde la marche, Maj fait courir
	droit_t = droit_t + dt if L > 0.75 and not Input.is_physical_key_pressed(KEY_CTRL) and not _but_pres() else 0.0
	var allure_ := (3.3 if ou == "pilote" else COURSE) if court else (2.2 if ou == "pilote" else TROT) if droit_t > 1.3 else MARCHE
	var dep := mch.avance(dt, d if L > 0.08 else Vector3.ZERO, lerpf(0.55, 1.0, L) * allure_, pente); yaw = mch.yaw; al = mch.v
	# saut : une courte flexion, puis l'impulsion ; en l'air il garde son elan
	elan_t -= dt; var ap: bool = (Input.is_physical_key_pressed(KEY_SPACE) or g.cde("main") > 0.4) and g.hud.mode == "play" and not g.headless; if essai.is_valid() and z_saut: ap = true
	if ap and not ap0 and not en_air and elan_t <= -0.25 and ou != "pilote": elan_t = 0.11; mch.fv += 2.4
	ap0 = ap
	if elan_t > 0.0 and elan_t - dt <= 0.0: en_air = true; vs = 2.55 + 0.10 * al; elan = dep / maxf(dt, 0.001); mch.fv -= 2.6; if not g.headless: _pas(0, 0.5)
	if en_air and dt > 0.0: dep = elan * dt
	var q := _bute(pos, pos + dep); var pa := Vector2(q.x - pos.x, q.z - pos.z).length(); var y0 := pos.y
	if dt > 0.0 and dep.length() > 0.004 and pa < dep.length() * 0.55:      # un obstacle l'arrete
		if al > 3.2 and not g.headless: _son("choc", -24.0)
		mch.bute(pa / dt); al = mch.v
	pos = q
	if en_air:
		vs -= 9.81 * dt; pos.y += vs * dt; var ys: float = g.city.ground_y(pos + Vector3.UP * 0.5); mch.air = move_toward(mch.air, 1.0 if vs > -2.2 else 0.25, dt * 6.5)
		if pos.y <= ys and vs < 0.0: pos.y = ys; en_air = false; mch.air = 0.0; mch.recoit(-vs); choc_cam = 1.6; if not g.headless: _pas(0, 1.0); _pas(1, 0.8)
	else: _sol(dt)
	if dt > 0.0 and pa > 0.002 and not en_air: pente = lerpf(pente, clampf((pos.y - y0) / pa, -0.5, 0.5), 1.0 - exp(-dt * 5.0))
	_coudoie(dt); if Gfx.PC and dt > 0.0 and _renverse(): return
	var rx := wrapf((atan2(-d.x, -d.z) if L > 0.08 else vue) - yaw, -PI, PI); if absf(rx) > 1.9: rx = 0.0      # il regarde ou il va ; a l'arret, ce que regarde le joueur
	mch.pose(dt, pa, _T(), _h, Vector2(rx, 0.0 if L > 0.08 else -float(g.orp) * 0.6))
	pk = move_toward(pk, 1.0 if ou == "pilote" else 0.0, dt * 3.0); if ou == "pilote": c = c.lerp(Vector3(0, 1.10 + mch.bal.y * 0.8, -0.335), 1.0 - exp(-dt * 7.0))
	_mains(dt, _bords(c) if ou == "pilote" else REPOS, 14.0); if pk > 0.0: r.mains(H, smoothstep(0.0, 1.0, pk))
	aide_t -= dt
var droit_t := 0.0
func _but_pres() -> bool:      # pres de la personne ou de la moto, il reste au pas
	return n != null and is_instance_valid(n) and pos.distance_to(n.position) < 5.0 or pos.distance_to(b.position) < 3.2
var en_air := false; var vs := 0.0; var elan := Vector3.ZERO; var elan_t := -1.0; var ap0 := false; var z_saut := false
var pente := 0.0; var ec_ := 0.0; var essai := Callable(); var coud_t := 0.0
func _h(p: Vector3) -> float: return g.city.ground_y(p + Vector3.UP * 0.5)
## une voiture qui n'a pas pu s'arreter : il est renverse, puis il se releve (meme corps physique que les passants)
var corps: Pantin = null; var clip := {}; var ph_c := ""
func _renverse() -> bool:
	for c_ in g.life.cars:
		if c_.v < 2.2 or c_.e == -1 or absf(c_.pos.y - pos.y) > 1.6: continue
		var d: Vector3 = pos - c_.pos; var f: float = d.dot(c_.dir); var la: float = d.x * c_.dir.z - d.z * c_.dir.x
		if f < c_.hl * 0.4 or f > c_.hl + 0.42 or absf(la) > c_.hw + 0.20: continue
		var v_: Vector3 = c_.dir * c_.v; if c_.v < 3.4: mch.pousse(signf(la) * 1.2, -1.4); pos += c_.dir * 0.06; return false      # au pas, elle le bouscule
		_tombe(v_); c_.v *= 0.55; c_.stun = maxf(float(c_.stun), 1.2); return true
	return false
func _tombe(v_: Vector3) -> void:
	var d := v_.normalized(); var L := v_.length(); Rider.clips_pilote(); r.global_transform = _T(); var P_ := Pantin.points(r)
	corps = Pantin.new(g.city, g.life, P_, d * minf(L * 0.50, 8.5) + Vector3.UP * (0.30 + L * 0.04), Vector3.UP.cross(d) * -(0.6 + L * 0.12), minf(float(b.wet), 1.0))
	for i in [Pantin.GG, Pantin.GD, Pantin.PG, Pantin.PD, Pantin.HG, Pantin.HD_]: corps.p[i] -= d * L * 0.34 * Pantin.PAS
	et = "tombe"; te = 0.0; ph_c = "corps"; en_air = false; mv = false; al = 0.0; _son("crash" if L > 7.0 else "choc", -12.0); choc_cam = 2.0
	if g.hawma.actif: g.hawma._choc(minf(40.0, L * 4.0))
	g.hud.say("رد بالك من السيارات!", Color(1.0, 0.6, 0.45), 2.6)
func _chute(dt: float) -> bool:
	match ph_c:
		"corps":
			corps.avance(dt); pos = Vector3(corps.x[0].x, corps.sol[0], corps.x[0].z); r.global_transform = _T(); corps.applique(r)
			if corps.fini(): ph_c = "sol"; te = 0.0
		"sol":
			if te > 0.9:
				clip = Rider.CLR.ventre if corps.sur_le_ventre() else Rider.CLR.dos; r.fondu_k = 1.0; r.global_transform = Transform3D.IDENTITY; r.joue(clip, 0.0, Rider.bassin(clip, 0.0)); var q := Pantin.points(r); var dl := q[Pantin.CO] - q[Pantin.BA]; var dm := corps.cap_tete(); yaw = atan2(-dm.x, -dm.z) - atan2(-dl.x, -dl.z)
				var h_ := Basis(Vector3.UP, yaw) * q[Pantin.BA]; pos = Vector3(corps.x[0].x - h_.x, 0, corps.x[0].z - h_.z); pos.y = g.city.ground_y(Vector3(pos.x, corps.sol[0] + 0.5, pos.z)); r.global_transform = _T(); corps.applique(r); r.fige(); r.fondu_k = 0.0; ph_c = "leve"; te = 0.0
		"leve":
			r.fondu_k = minf(1.0, r.fondu_k + dt / 0.6); var f := minf(te * 1.25 * float(clip.fps), clip.n - 1.0); r.global_transform = _T(); r.joue(clip, f, Rider.bassin(clip, f))
			if f >= clip.n - 2.0:
				var h2 := Rider.bassin(clip, f); pos = r.global_transform * Vector3(-h2.x, 0, -h2.z); pos.y = g.city.ground_y(pos + Vector3.UP * 0.5); corps = null; ph_c = ""; r.global_transform = _T(); r.fige(); file = [["libre"]]; return true
	return false
## un passant heurte en courant perd l'equilibre ; en marchant, on se frole de l'epaule
func _coudoie(dt: float) -> void:
	coud_t -= dt; if al < 0.9 or coud_t > 0.0: return
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	for p in g.life.peds:
		var d: Vector3 = p.pos - pos; if absf(d.y) > 1.2 or d.x * d.x + d.z * d.z > 0.36 or d.dot(f) < 0.05 or p.et == 9: continue
		var c := signf(f.cross(Vector3.UP).dot(d)); coud_t = 0.8; mch.pousse(-c * 0.9, -0.5 - 0.4 * al); mch.v *= 0.55
		if al > 3.6 and g.renverses.size() < 4 and Gfx.PC and Agent.dispo(p.k): g.renverses.append(Renverse.new(g, p, f * al * 0.55 + f.cross(Vector3.UP) * c * 0.7, true)); _son("choc", -22.0)
		return
## bruit de pas : talon puis semelle, plus clair sur le mouille
static var _pw: Array = []; var ps: AudioStreamPlayer = null
static func _sons_pas() -> Array:
	if not _pw.is_empty(): return _pw
	var rg := RandomNumberGenerator.new(); rg.seed = 7
	for n in 5:
		var N := 22050; var D := PackedByteArray(); var M := int(N * 0.15); D.resize(M * 2); var b1 := 0.0; var b2 := 0.0; var f0 := rg.randf_range(0.20, 0.32); var t2 := rg.randf_range(0.035, 0.055); var fr_ := rg.randf_range(85.0, 120.0)
		for i in M:
			var t := float(i) / N; var w := rg.randf_range(-1.0, 1.0); b1 += (w - b1) * f0; b2 += (b1 - b2) * 0.10; var grain := b1 - b2; var e := exp(-t * 95.0) + 0.55 * exp(-maxf(0.0, t - t2) * 60.0) * smoothstep(t2 - 0.006, t2 + 0.004, t)
			D.encode_s16(i * 2, int(clampf(grain * e * 0.9 + sin(TAU * fr_ * t) * exp(-t * 48.0) * 0.38, -1.0, 1.0) * 26000.0 * smoothstep(0.0, 0.002, t)))
		var s_ := AudioStreamWAV.new(); s_.format = AudioStreamWAV.FORMAT_16_BITS; s_.mix_rate = N; s_.data = D; _pw.append(s_)
	return _pw
func _pas(_k: int, f: float) -> void:
	nb_pas += 1; choc_cam = maxf(choc_cam, f); if g.headless: return
	if ps == null: ps = AudioStreamPlayer.new(); g.add_child(ps); ps.max_polyphony = 3
	var W := _sons_pas(); ps.stream = W[randi() % W.size()]; ps.pitch_scale = randf_range(0.90, 1.10) * lerpf(1.0, 1.25, clampf(float(b.wet), 0.0, 1.0)); ps.volume_db = lerpf(-27.0, -14.0, f); ps.play()
var nb_pas := 0; var choc_cam := 0.0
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
	var y1: float = g.city.ground_y(q + Vector3.UP * 0.5); if y1 - p0.y > 0.6 or not en_air and p0.y - y1 > 0.6: return p0
	if Vector2(q.x - b.position.x, q.z - b.position.z).length() > LAISSE:
		if aide_t < 4.0: aide_t = 8.0; g.hud.say("بعدت بزاف على المركبة تاعك", Color(1, 0.8, 0.45), 2.2)
		return p0
	return q
func _vise_cam() -> Vector3: return b.position.lerp(pos, 0.6) + Vector3.UP * 1.42 if et in ["sort", "entre", "descend", "remonte", "tourne", "coffre", "casque"] else pos + Vector3.UP * (0.75 if et == "tombe" and ph_c != "leve" else 1.50)
var cl := 0.0; var cw := 0.0; var bob := Vector3.ZERO; var vy := 0.0; var cp := 0.0
## la camera marche avec lui : derriere l'epaule, elle suit ses virages des que la souris se repose, porte un peu de son pas, recule quand il court
func filme(cam: Camera3D, dt: float) -> void:
	if fini: return
	if et == "face": super(cam, dt); return      # seulement quand il parle a quelqu'un : un cadre pour les deux
	var lb := et == "libre"; cl = move_toward(cl, 1.0 if lb or et == "marche" else 0.0, dt * 1.6); var k := smoothstep(0.0, 1.0, cl); var co := smoothstep(2.4, 4.8, al) * k
	var o := _vise_cam(); if of == Vector3.ZERO or of.distance_to(o) > 6.0: of = o
	var s1 := 1.0 - exp(-dt * lerpf(9.0, 13.0, k)); of = Vector3(lerpf(of.x, o.x, s1), lerpf(of.y, o.y, 1.0 - exp(-dt * 6.5)), lerpf(of.z, o.z, s1))
	if et in ["sort", "entre", "descend", "remonte", "casque"] and g.orb_t > 0.6: g.orb = lerp_angle(g.orb, wrapf(b.yaw + 0.75 * -s - cy, -PI, PI), 1.0 - exp(-dt * 2.2))      # de trois quarts arriere, cote portiere
	# elle revient dans son dos ; s'il marche vers elle, elle le laisse venir
	var ec1 := wrapf(yaw - cy - float(g.orb), -PI, PI); var wv := clampf(ec1 * 1.9, -1.0, 1.0) * lerpf(1.7, 2.5, co) * smoothstep(0.35, 1.1, al) * (1.0 - smoothstep(2.2, 2.9, absf(ec1))) * smoothstep(0.5, 1.3, float(g.orb_t)) if lb or et == "marche" else 0.0
	cw = lerpf(cw, wv, 1.0 - exp(-dt * 4.5)); g.orb = wrapf(float(g.orb) + cw * dt, -PI, PI); if lb and g.orb_t > 1.6 and al > 0.5: g.orp = lerpf(g.orp, 0.0, 1.0 - exp(-dt * 1.1))
	cp = lerpf(cp, clampf(pente * 0.45, -0.16, 0.16) if lb else 0.0, 1.0 - exp(-dt * 2.0)); var a: float = cy + float(g.orb); var ti := clampf(lerpf(0.20, 0.13, k) + float(g.orp) - cp, -0.30, 1.15); var vo := Vector3(sin(a) * cos(ti), sin(ti), cos(a) * cos(ti)); var dr := Vector3(cos(a), 0, -sin(a))
	var but: float = lerpf(3.1 + (1.5 if auto else 0.0), 2.45 + 0.85 * co, k) * clampf(float(g.zoom), 0.6, 1.8); var ep := 0.36 * k * clampf(but / 2.4, 0.5, 1.2); var lib := but
	# l'epaule d'abord, puis le recul : jamais dans un mur, une voiture ou le sol
	var X_ := _base().affine_inverse(); var lc := X_ * of; if auto and absf(lc.x) < lx + 1.3 and absf(lc.z) < lz + 2.2 and (X_.basis * dr).x * lc.x < 0.0: ep = -ep      # sa voiture est a droite : l'autre epaule
	for i in range(1, 5):
		var z := of + dr * (ep * i / 4.0 + 0.18 * signf(ep)); if g.city.blocked(Vector2(of.x, of.z), Vector2(z.x, z.z)): ep = ep * (i - 1) / 4.0; break
	epl = lerpf(epl, ep, 1.0 - exp(-dt * (12.0 if absf(ep) < absf(epl) and ep * epl > 0.0 else 3.5))); var of2 := of + dr * epl
	var o_ := Vector2(of2.x, of2.z); var v_ := Vector2(vo.x, vo.z) * (but + 0.35); lib = clampf(g.city.degage(o_, o_ + v_) * (but + 0.35) - 0.35, 0.45, but)      # mur : distance exacte
	for i in range(1, 11):
		var l := but * i / 10.0; if l > lib: break
		var p := of2 + vo * (l + 0.15); var lp := X_ * p; if k > 0.5 and auto and absf(lp.x) < lx + 0.15 and absf(lp.z) < lz + 0.15 and lp.y < 1.85 or p.y < g.city.base_y(p) + 0.25 or l > 1.0 and m._hors_auto(p - Vector3.UP * 1.2, 0.15) != Vector3.ZERO and p.y < g.city.base_y(p) + 1.7: lib = maxf(0.55, but * (i - 1) / 10.0); break
	oc = lerpf(oc, lib, 1.0 - exp(-dt * (18.0 if lib < oc else 3.0)))
	# le pas se sent dans l'image : une partie du mouvement du bassin, et un petit choc a chaque appui en courant
	choc_cam = move_toward(choc_cam, 0.0, dt * 5.0); var bb: Vector3 = mch.bal if mch != null and lb else Vector3.ZERO; bob = bob.lerp(bb * lerpf(0.42, 0.62, co) * k, 1.0 - exp(-dt * 16.0))
	var c0 := of2 + vo * oc + dr * bob.x + Vector3.UP * (bob.y - choc_cam * 0.010 * co); c0.y = maxf(c0.y, g.city.base_y(c0) + 0.25); cam.position = c0
	cam.look_at(c0 - vo * 4.0 + Vector3.UP * (bob.y * 0.5)); cam.rotate_object_local(Vector3.BACK, clampf(bob.x * 0.22 + cw * 0.012 * k, -0.03, 0.03)); cam.fov = lerpf(cam.fov, lerpf(58.0, 61.0 + 9.0 * co, k), 1.0 - exp(-dt * 4.0)); cam.h_offset = 0.0; cam.v_offset = 0.0
	if absf(cam.near - 0.1) > 0.001: cam.near = 0.1
var epl := 0.0
